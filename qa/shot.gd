extends Node
## Plays a battle by itself and saves pictures.  godot res://qa/shot.tscn -- --side=usa --at=5,40,80 --out=/path
func _ready() -> void:
	Journal.keep = false
	var a := {"side": "usa", "at": "5,40,80", "out": "build", "seed": "3", "zoom": "0.8", "speed": "4", "mood": "day", "watch": "", "size": "1"}
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		a[kv[0]] = kv[1]
	DirAccess.make_dir_recursive_absolute(a.out)
	Battle.config = {"nation": a.side, "level": "normal", "seed": int(a.seed), "mood": a.mood, "watch": a.watch != "", "size": int(a.size)}
	var b: Battle = load("res://game/battle.tscn").instantiate()
	add_child(b)
	b.frozen_hud = true
	if not a.watch:
		b.admirals.append(Admiral.new(b.sim, 0, "normal", 9))
		b.cam.zoom = Vector2.ONE * float(a.zoom)
		b.speed = 2
	for t: String in a.at.split(","):
		while b.now < float(t):
			if not a.watch: b.look_at_map(b.pos(b.me.carrier.x, b.me.carrier.y) + Vector2(300, 0))
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [a.out, a.side, t])
		print("shot at ", t, " fps ", Engine.get_frames_per_second(), " missiles ", b.sim.missiles.size())
	get_tree().quit()
