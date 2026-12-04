extends Node
## Plays a battle between two computers without showing it, then saves a picture of every page of the debrief.
## godot --resolution 1600x900 res://qa/debrief.tscn -- --side=usa --seed=501 --minutes=40 --out=build/tmp
func _ready() -> void:
	var a := {"side": "usa", "level": "normal", "seed": "501", "minutes": "40", "out": "build/tmp", "file": ""}
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		a[kv[0]] = kv[1]
	Sfx.keep = false
	DirAccess.make_dir_recursive_absolute(a.out)
	var file: String = a.out + "/battle_%s_%s.jsonl" % [a.side, a.seed]
	var j: Journal
	if FileAccess.file_exists(file):      # The same battle again is quicker from the file.
		j = Journal.read(file)
	else:
		var n := int(a.seed)
		var s := Sim.new([{"team": 0, "nation": a.side}, {"team": 1, "nation": "russia" if a.side == "usa" else "usa"}], n)
		var ai := [Admiral.new(s, 0, "normal", 9), Admiral.new(s, 1, a.level, n)]
		j = Journal.new(s, 0, a.level, n)
		while s.winner < 0 and s.tick < int(a.minutes) * 1200:
			for x: Admiral in ai: x.step()
			s.step()
			j.take()
			s.events.clear()
		j.finish()
		Journal.folder = a.out + "/saved"
		j.save()
		DirAccess.copy_absolute(j.path, file)
		s.dispose()
	var d := Debrief.open(j, self)
	d.buttons = [["Main menu", Callable()], ["Fight again", Callable()]]
	d.frozen = true
	d._age = 9.0
	var size := get_viewport().get_visible_rect().size
	var look := {"1_overview": [0, Vector2(-9, -9)], "2_timeline": [1, Vector2(0.5, 0.35)], "3_strikes": [2, Vector2(-9, -9)], "4_weapons": [3, Vector2(0.2, 0.4)], "5_ships": [4, Vector2(-9, -9)], "6_aircraft": [5, Vector2(-9, -9)], "7_log": [6, Vector2(0.3, 0.5)]}
	for k: String in look:
		d._go(look[k][0])
		if k == "7_log": d._look_up(int(j.head.tick) * 6 / 10)
		d.mouse = look[k][1] * size
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%d_%s.png" % [a.out, a.side, get_window().size.x, k])
		if Performance.get_monitor(Performance.TIME_PROCESS) > 0.02: print(k, " is slow: ", Performance.get_monitor(Performance.TIME_PROCESS))
	print("saved to ", a.out)
	get_tree().quit()
