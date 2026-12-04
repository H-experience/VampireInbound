extends Node
## Pictures of a battle with several fleets on each side, as a player sees it. All fleets are led by the computer, some under the names of people.
## godot --resolution 1600x900 res://qa/teams.tscn -- --size=2 --me=0 --at=60,300 --zoom=0.8,0.3 --out=build/tmp
## --lose=0,2    the carriers of these fleets blow up at --when=100 (seconds)
## --end=1       plays on to the end and shows the debrief as well
## --frames=600  measures so many frames at every stop instead

const NAMES := ["Anna", "Boris", "Ben", "Computer", "Computer", "Carla", "Dimitri", "Computer"]


class Show extends Match:
	func called(i: int) -> String: return NAMES[i]
	func bots() -> Array: return range(seats.size())


var _a := {"size": "2", "me": "0", "nation": "usa", "seed": "3", "at": "20", "zoom": "0.8", "lose": "", "when": "100", "end": "0", "frames": "0", "out": "build/tmp", "log": "0", "level": "normal", "pick": ""}
var b: Battle


func _ready() -> void:
	Journal.keep = false
	Sfx.keep = false
	Net.keep = false
	for s in OS.get_cmdline_user_args():
		_a[s.trim_prefix("--").get_slice("=", 0)] = s.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_a.out)
	var m := Show.new()
	m.hosting = true
	m.resize(int(_a.size))
	for i in m.seats.size(): m.seats[i].merge({"nation": _a.nation if i % 2 == 0 else Match.other(_a.nation), "who": Match.Who.CPU if NAMES[i] == "Computer" else Match.Who.HUMAN, "name": NAMES[i], "level": _a.level}, true)
	m.you = int(_a.me)
	m.seed_ = int(_a.seed)
	m.on = true
	Net.link = m
	Battle.config = {"nation": m.seats[m.you].nation, "level": "online", "seed": m.seed_}
	b = load("res://game/battle.tscn").instantiate()
	add_child(b)
	b.frozen_hud = true
	b.hud.log_open = int(_a.log) > 0
	for i in 10: await get_tree().process_frame      # The admirals come with the first frames.
	if _a.end == "1": _quick(40 * 60 * Sim.TPS)
	for t: String in _a.at.split(","):
		if b.sim.winner >= 0: break
		_quick(int(float(t) * Sim.TPS) - 60)
		for i in 60: await get_tree().process_frame
		for z: String in _a.zoom.split(","):
			b.cam.zoom = Vector2.ONE * float(z)
			b.look_at_map(Battle.SIZE / 2 if float(z) < 0.3 else b.pos(b.flag().x, b.flag().y) + Vector2(200, 0))
			if _a.pick: b.hud.mouse = b.get_canvas_transform() * b.pos(b.sim.fleets[int(_a.pick)].carrier.x, b.sim.fleets[int(_a.pick)].carrier.y)
			if int(_a.frames): await _measure(z)
			for i in 40: await get_tree().process_frame
			await _pic("%sv%s_me%s_%s_%s" % [_a.size, _a.size, _a.me, t, z])
	if _a.end == "1":
		for i in 240: await get_tree().process_frame
		await _pic("%sv%s_me%s_end" % [_a.size, _a.size, _a.me])
		b.hud._watched = 1.5
		for i in 150: await get_tree().process_frame
		var d := b.hud.debrief
		d.frozen = true
		for i in d.tabs().size():
			d._go(i)
			for k in 3: await get_tree().process_frame
			await _pic("%sv%s_me%s_debrief%d" % [_a.size, _a.size, _a.me, i])
	get_tree().quit()


func _quick(to: int) -> void:
	while b.sim.tick < to and b.sim.winner < 0:
		if _a.lose and b.sim.tick == int(float(_a.when) * Sim.TPS):
			for i: String in _a.lose.split(","):
				var c: Sim.Ship = b.sim.fleets[int(i)].carrier
				c.hull.fate = Hull.Fate.SUNK
				b.sim._fate(c)
		b._step()
		b.now += 1.0 / Sim.TPS


func _measure(z: String) -> void:
	var took := []
	for i in 600: await get_tree().process_frame      # Smoke and wrecks of the time that was skipped have to go first.
	var work := []               # The time this program had the processor, see tests/fps.gd.
	var had := 0
	var last := Time.get_ticks_usec()
	for i in int(_a.frames):
		await RenderingServer.frame_post_draw
		took.append(Time.get_ticks_usec() - last)
		last = Time.get_ticks_usec()
		var f := FileAccess.open("/proc/self/schedstat", FileAccess.READ)
		var n := int(f.get_line().get_slice(" ", 0)) / 1000 if f else 0
		work.append(n - had)
		had = n
	took = took.slice(30)
	work = work.slice(30)
	work.sort()
	took.sort()
	var sum: int = took.reduce(func(x: int, y: int) -> int: return x + y, 0)
	print("tick %d, zoom %s, %d ships, %d aircraft, %d missiles: %.1f ms of work, one in 20 has %.1f, the worst %.1f; %.1f ms a frame, one in 20 takes %.1f, the worst %.1f" % [b.sim.tick, z, b.sim.ships.size(), b.sim.planes.size(), b.sim.missiles.size(), work.reduce(func(x: int, y: int) -> int: return x + y, 0) / 1000.0 / work.size(), work[work.size() * 95 / 100] / 1000.0, work[-1] / 1000.0, sum / 1000.0 / took.size(), took[took.size() * 95 / 100] / 1000.0, took[-1] / 1000.0])


func _pic(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_a.out, n])
	print("%s  tick %d  feed %s" % [n, b.sim.tick, b.feed.map(func(f: Array) -> String: return f[0])])
