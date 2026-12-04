extends Node
## Plays a battle between two computers without showing it, then its best moments. Saves pictures of every moment to --out.
## godot --resolution 1600x900 res://qa/reel.tscn -- --side=usa --seed=501 --only=2 --out=build/tmp/reel
func _ready() -> void:
	var a := {"side": "usa", "level": "normal", "seed": "501", "out": "", "only": "99", "mood": ""}
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		a[kv[0]] = kv[1]
	Sfx.keep = false
	Journal.keep = false
	var n := int(a.seed)
	var s := Sim.new([{"team": 0, "nation": a.side}, {"team": 1, "nation": "russia" if a.side == "usa" else "usa"}], n)
	var ai := [Admiral.new(s, 0, "normal", 9), Admiral.new(s, 1, a.level, n)]
	var j := Journal.new(s, 0, a.level, n)
	while s.winner < 0 and s.tick < 40 * 1200:
		for x: Admiral in ai: x.step()
		s.step()
		j.take()
		s.events.clear()
	j.finish()
	s.dispose()
	if a.mood: j.head.mood = a.mood
	var t := Tally.new(j)
	var tree := get_tree()
	await tree.process_frame
	Reel.start(tree, t)
	var r := Reel.on
	r.all = r.all.slice(0, int(a.only))
	for m: Dictionary in r.all: print("%s to %s  %.1f  %s" % [Tally.clock(m.t0), Tally.clock(m.t1), m.score, m.text])
	var shot := 0
	var due := 1.5
	while Reel.on:
		await tree.process_frame
		if not Reel.on: break
		if not r.battle: due = 1.5
		elif a.out and r._wait > Reel.ROLL + due:
			DirAccess.make_dir_recursive_absolute(a.out)
			tree.root.get_texture().get_image().save_png("%s/%02d.png" % [a.out, shot])
			shot += 1
			due += 3.0
	if tree.current_scene != self: print("The scene from before did not come back")
	tree.quit()
