extends Node
## How long a frame takes. With --fixed-fps every run plays the same frames, so two versions can be compared frame by frame.
##   godot --disable-vsync --fixed-fps 60 --resolution 1920x1080 res://tests/fps.tscn                  0, 300 and 1000 missiles at every zoom
##   godot --disable-vsync --fixed-fps 60 --resolution 1920x1080 res://tests/fps.tscn -- --play=90     a battle as it is played, for so many seconds, and what its slowest frames did
## "work" is the time this program had the processor (only on Linux). The rest is waiting, also for other programs on the same machine.
## --blasts=40 lets so many things blow up every second, in the first form.
## --times=file writes down every frame in microseconds and its work, --names=1 switches the nameplates on, --speed=2 plays at four times the speed.

const WARM := 60             ## Frames after each change that don't count.
var _pre := 0
var _post := 0
var _frame := 0              ## Microseconds from picture to picture,
var _proc := 0               ## and the part of it in scripts.
var _work := 0
var _had := 0
var _all := PackedStringArray()
var _a := {"play": "0", "times": "", "names": "0", "speed": "0", "seed": "3", "blasts": "0", "frames": "240", "zoom": "0.5"}


func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		_a[kv[0]] = kv[1]
	Journal.keep = false
	Sfx.keep = false
	Sfx.level.names = float(_a.names)
	seed(7)
	Battle.config = {"nation": "usa", "level": "normal", "seed": int(_a.seed), "mood": _a.get("mood", "day")}
	var b: Battle = load("res://game/battle.tscn").instantiate()
	add_child(b)
	b.frozen_hud = true
	b.admirals.append(Admiral.new(b.sim, 0, "normal", 9))
	b.speed = int(_a.speed)
	RenderingServer.frame_pre_draw.connect(func() -> void: _pre = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func() -> void:
		var n := Time.get_ticks_usec()
		_frame = n - _post
		_proc = _pre - _post
		var f := FileAccess.open("/proc/self/schedstat", FileAccess.READ)
		var had := int(f.get_line().get_slice(" ", 0)) / 1000 if f else 0
		_work = had - _had
		_had = had
		_post = n)
	if int(_a.play):
		await _play(b)
	else:
		for z: float in [0.2, 0.5, 1.0]:
			for n: int in [0, 300, 1000]:
				await _stage(b, z, n)
	if _a.times:
		FileAccess.open(_a.times, FileAccess.WRITE).store_string("\n".join(_all))
	get_tree().quit()


## Anti-ship missiles everywhere, and ships that nothing can sink.
func _stage(b: Battle, z: float, n: int) -> void:
	b.cam.zoom = Vector2.ONE * z
	b.sim.missiles.clear()
	var sum := 0
	var proc := 0
	var work := 0
	var took: Array[int] = []
	for i in int(_a.frames) + WARM:
		while b.sim.missiles.size() < n:
			var f: Sim.Ship = b.sim.fleets[b.sim.rnd(2)].ships[0]
			var to: Sim.Ship = b.sim.fleets[1 - f.team].ships[0]
			to.hull.hands = 1 << 20; f.hull.hands = 1 << 20
			to.lx = to.x; to.ly = to.y; to.seen = b.sim.tick
			b.sim._launch_asm(f, "granit", to, b.sim._fan(), f.dir)
			b.sim.missiles[-1].x = b.sim.rnd(100) * Sim.U; b.sim.missiles[-1].y = b.sim.rnd(60) * Sim.U; b.sim.missiles[-1].evade = 100
		for k in int(_a.blasts) * (i + 1) / 60 - int(_a.blasts) * i / 60:
			var p := b.pos(b.me.carrier.x, b.me.carrier.y) + Vector2(randf_range(-900, 900), randf_range(-500, 500))
			match k % 4 + i % 3:
				0: b.explode(p, 1.0, true)
				1: b._splash(p, 1.0)
				_: b.blasts.air(p, 0.5, 12.0)
		b.look_at_map(b.pos(b.me.carrier.x, b.me.carrier.y))
		await RenderingServer.frame_post_draw
		if i < WARM:
			continue
		took.append(_frame)
		sum += _frame
		proc += _proc
		_all.append("%.1f_%d %d %d" % [z, n, _frame, _work])
		work += _work
	took.sort()
	print("zoom %.1f, %4d missiles: %5.1f ms a frame (work %.1f, scripts %.1f), one in 20 takes %.1f, worst %.1f   draw calls %d" % [z, n, sum / 1000.0 / took.size(), work / 1000.0 / took.size(), proc / 1000.0 / took.size(),
		took[took.size() * 95 / 100] / 1000.0, took[-1] / 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])


func _play(b: Battle) -> void:
	b.cam.zoom = Vector2.ONE * float(_a.zoom)
	var rows := 0
	var slow := []
	var sum := 0
	var over := 0
	var n := 0
	for i in int(_a.play) * 60:
		var s := b.me.ships[0] if b.me.ships else b.me.carrier
		if not s: break
		b.look_at_map(b.pos(s.x, s.y) + Vector2(300, 0))
		await RenderingServer.frame_post_draw
		var what := {}
		for k in range(rows, b.journal.rows.size()):
			what[b.journal.rows[k].k] = what.get(b.journal.rows[k].k, 0) + 1
		rows = b.journal.rows.size()
		_all.append("play %d %d" % [_frame, _work])
		slow.append([_work if _work else _frame, _frame, i, b.sim.tick, b.sim.missiles.size(), what])
		sum += _frame
		over += int(_frame > 16667)
		n += 1
	slow.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	print("%d frames: %.1f ms on average, %d longer than 16.7, %d with more than 16.7 of work" % [n, sum / 1000.0 / n, over, slow.filter(func(x: Array) -> bool: return x[0] > 16667).size()])
	for x: Array in slow.slice(0, 25):
		print("  %6.1f ms of work in %.1f  frame %d, tick %d, %d missiles  %s" % [x[0] / 1000.0, x[1] / 1000.0, x[2], x[3], x[4], x[5]])
