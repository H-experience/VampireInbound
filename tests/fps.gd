extends Node
var _pre := 0
var _post := 0
var _draw := 0
var _proc := 0
var _dsum := 0
var _psum := 0
## How long a frame takes in a busy battle.   godot --disable-vsync --resolution 1920x1080 res://tests/fps.tscn
func _ready() -> void:
	Journal.keep = false
	Battle.config = {"nation": "usa", "level": "normal", "seed": 3}
	var b: Battle = load("res://game/battle.tscn").instantiate()
	add_child(b)
	b.frozen_hud = true
	b.admirals.append(Admiral.new(b.sim, 0, "normal", 9))
	RenderingServer.frame_pre_draw.connect(func() -> void: _pre = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func() -> void:
		var n := Time.get_ticks_usec()
		_draw = maxi(_draw, n - _pre); _dsum += n - _pre
		_proc = maxi(_proc, _pre - _post); _psum += _pre - _post
		_post = n)
	for z: float in [0.2, 0.5, 1.0]:
		for n: int in [0, 300, 1000]:
			b.cam.zoom = Vector2.ONE * z
			_draw = 0; _proc = 0; _dsum = 0; _psum = 0
			var frames := 0; var t0 := Time.get_ticks_usec(); var worst := 0; var last := t0
			while Time.get_ticks_usec() - t0 < 4000000:
				while b.sim.missiles.size() < n:
					var f: Sim.Ship = b.sim.fleets[b.sim.rnd(2)].ships[0]
					var to: Sim.Ship = b.sim.fleets[1 - f.team].ships[0]
					to.hull.hands = 1 << 20; f.hull.hands = 1 << 20
					to.lx = to.x; to.ly = to.y; to.seen = b.sim.tick
					b.sim._launch_asm(f, "granit", to, b.sim._fan(), f.dir)
					b.sim.missiles[-1].x = b.sim.rnd(100) * Sim.U; b.sim.missiles[-1].y = b.sim.rnd(60) * Sim.U; b.sim.missiles[-1].evade = 100
				b.look_at_map(b.pos(b.me.carrier.x, b.me.carrier.y))
				await get_tree().process_frame
				frames += 1
				var now := Time.get_ticks_usec(); worst = maxi(worst, now - last); last = now
			print("   scripts %.1f avg %.1f worst   render %.1f avg %.1f worst" % [_psum / 1000.0 / frames, _proc / 1000.0, _dsum / 1000.0 / frames, _draw / 1000.0])
			_cost(b)
			print("zoom %.1f, %4d missiles: %.1f ms a frame, worst %.1f" % [z, n, 4000.0 / frames, worst / 1000.0])
	get_tree().quit()

func _cost(b: Battle) -> void:
	var o := ""
	for f: Array in [["step", b.sim.step], ["trails", b._trails], ["jets", b._jets.bind(0.016)], ["water", b._water], ["target", b.best_target], ["advance", func() -> void: for p: Puffs in [b.foam, b.smoke, b.light]: p.advance(b.now)], ["plans", func() -> void: for q: int in [25, 50, 100]: if b.target: b.sim.plan_strike(b.me, b.target, q)]]:
		var t := Time.get_ticks_usec()
		for i in 10: f[1].call()
		o += "%s %.1f  " % [f[0], (Time.get_ticks_usec() - t) / 10000.0]
	b.sim.events.clear()
	print("   ms: ", o, " draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " process ", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, " planes ", b.sim.planes.size())
