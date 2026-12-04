extends Node
## One of several real games that play against each other on this computer, with menus, pictures and all.
## Started by tests/duo.py, which compares what they print.
## godot res://tests/duo.tscn -- --role=host --secs=60 --out=build/tmp/duo [--guests=1 --size=1 --seed=3]

var _a := {"role": "host", "secs": "40", "out": "", "guests": "1", "size": "1", "seed": "3", "then": "", "name": "", "keep": "", "at": "127.0.0.1", "film": ""}
var _last := -1
var _rng := RandomNumberGenerator.new()
var _click_at := 0.0
var _seen := {}
var _round := 1
var _shot := -1
var _mate: Mate                  ## Plays seriously instead of clicking around.


class Mate extends Admiral:
	var b: Battle

	func _say(o: Dictionary) -> void:
		b.order(o)


func _ready() -> void:
	Sfx.keep = false
	Journal.keep = false
	Net.keep = false
	for x in OS.get_cmdline_user_args(): _a[x.trim_prefix("--").get_slice("=", 0)] = x.get_slice("=", 1)
	if _a.keep and "build/tmp" in OS.get_user_data_dir():      # Only in a folder of its own.
		Net.keep = true
		Sfx.keep = true
	_rng.seed = hash(_a.role + _a.name)
	if _a.film:
		seed(1)
		RenderingServer.frame_post_draw.connect(_frame)
	get_parent().remove_child.call_deferred(self)
	get_tree().root.add_child.call_deferred(self)
	_go.call_deferred()


func _say(t: String) -> void:
	print("DUO %s %s" % [_a.role + _a.name, t])


func _pic(n: String) -> void:
	if not _a.out or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s_%s.png" % [_a.out, _a.role, _a.name, n])


## 30 pictures a second, as they really came. They count from the same moment (film) in both games.
func _frame() -> void:
	var i := floori((Time.get_unix_time_from_system() - float(_a.film)) * 30.0)
	if i < 0 or i == _shot: return
	_shot = i
	var img := get_viewport().get_texture().get_image()
	var f := "%s/%s%s_f%05d.jpg" % [_a.out, _a.role, _a.name, i]
	WorkerThreadPool.add_task(func() -> void: img.save_jpg(f, 0.92))


func _wait(s: float) -> void: await get_tree().create_timer(s).timeout


func battle() -> Battle: return get_tree().current_scene as Battle


func _process(d: float) -> void:
	var b := battle()
	if not b or not b.journal or not b.linked() or not b.is_processing(): return
	if b.sim.tick != _last:
		_last = b.sim.tick
		if _last % 100 == 0 and not _seen.has([_round, _last]):
			_seen[[_round, _last]] = true
			_say("battle %d tick %d print %d" % [_round, _last, b.sim.fingerprint()])
		if _a.then == "twice" or _a.film:
			if not _mate or _mate.b != b:
				_mate = Mate.new(b.sim, b.me.id, "hard", b.me.id)
				_mate.b = b
			_mate.step()
	if _mate: return
	_click_at -= d
	if _click_at > 0.0 or not b.me.alive: return
	_click_at = _rng.randf_range(1.0, 4.0)
	match _rng.randi() % 8:
		0: b.set_marker(Vector2(_rng.randf(), _rng.randf()) * Battle.SIZE)
		1, 2: b._key([KEY_U, KEY_I, KEY_O, KEY_P][_rng.randi() % 4])
		3, 4: b._key(KEY_1 + _rng.randi() % 8)
		5: b._key([KEY_Q, KEY_E, KEY_R][_rng.randi() % 3])
		6: b._key(KEY_H)
		7:
			b.plan(true)
			if b.aim: b.fire_plan()


func _go() -> void:
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://game/menu.tscn")
	await _wait(0.5)
	get_tree().current_scene.lobby()
	var l: Lobby = get_tree().current_scene._page
	var m: Match
	Net.name_ = _a.name if _a.name else {"host": "Anna", "guest": "Ben"}[_a.role]
	if _a.role == "host":
		await _pic("door")
		l.host()
		if l._note:
			_say("FAIL " + l._note)
			get_tree().quit(1)
			return
		m = Net.link
		m.resize(int(_a.size))
		for i in range(1, int(_a.size) * 2): m.set_seat(i, Match.Who.OPEN if i <= int(_a.guests) else Match.Who.CPU, "hard")
		while not m.can_start(): await _wait(0.1)
		await _wait(1.0)
		m.ask({"t": "say", "text": "Good luck!"})
		await _wait(0.6)
		await _pic("lobby")
		m.start(int(_a.seed))
		l._go()
	else:
		await _wait(1.5)
		if _a.then == "find":
			_say("found %s" % [l._found.values().map(func(g: Array) -> Array: return g.slice(0, 4))])
			await _pic("door")
		l.join(_a.at)
		m = Net.link
		while m.you < 0 and not m.error: await _wait(0.1)
		if _a.then == "broken": _say("error " + m.error)
		m.ask({"t": "set", "on": true})
		await _wait(0.5)
		m.ask({"t": "say", "text": "You too."})
		await _pic("lobby")
	while not battle() or battle().sim.tick < 20: await _wait(0.1)
	_say("in battle, fleet %d, kill log %d" % [battle().me.id, battle().kills.size()])
	await _wait(3.0)
	await _pic("start")
	if _a.role == "guest" and _a.then == "crash":
		await _wait(float(_a.secs))
		_say("crash")
		OS.kill(OS.get_process_id())
	if _a.then == "twice":
		await _twice(m)
		return
	if _a.film:
		for i in 2:
			battle().faster()
			await _wait(0.2)
	if _a.role == "guest" and _a.then == "alone":
		while battle().link: await _wait(0.1)
		_say("alone at tick %d: %s" % [battle().sim.tick, battle().banner_sub])
		await _wait(3.0)
		var was := battle()
		was.again()
		while battle() == was or not battle() or battle().sim.tick < 40: await _wait(0.1)
		_say("fights again, level %s" % Battle.config.level)
		await _pic("again")
	if _a.role == "guest" and _a.then == "pause":
		battle()._key(KEY_SPACE)
		await _wait(1.5)
		await _pic("pause")
		battle()._key(KEY_SPACE)
	if _a.role == "guest" and _a.then == "spoil": battle().sim._rng += 1
	var until := Time.get_ticks_msec() + float(_a.secs) * 1000.0
	while Time.get_ticks_msec() < until and (not battle() or battle().link and battle().sim.winner < 0): await _wait(0.1)
	await _pic("late")
	var b := battle()
	_say("end tick %d linked %s feed %s" % [b.sim.tick, b.link != null, b.feed.map(func(f: Array) -> String: return f[0]).slice(-3)])
	await _wait(1.0)
	_say("quit")
	get_tree().quit()


## A battle to the end, the debrief, the lobby, a second one, and the host has enough of it.
func _twice(m: Match) -> void:
	for i in 2:
		battle().faster()
		await _wait(0.3)
	var b := battle()
	while b.sim.winner < 0: await _wait(0.1)
	_say("won by %d" % b.sim.winner)
	while not b.hud.debrief:
		b.hud.result()
		await _wait(0.1)
	await _wait(3.0)
	await _pic("debrief")
	if (_a.role == "host") == (int(_a.seed) % 2 == 1): await _wait(5.0)      # One of them looks at it for longer.
	b.again()
	_say("back in the lobby")
	await _wait(1.0)
	await _pic("lobby2")
	_round = 2
	_last = -1
	if _a.role == "host":
		while not m.can_start(): await _wait(0.1)
		m.start(int(_a.seed) + 1)
		get_tree().current_scene._page._go()
	else:
		while m.on: await _wait(0.1)
		m.ask({"t": "set", "on": true})
	while not battle() or battle().sim.tick < 200: await _wait(0.1)
	await _pic("second")
	if _a.role == "host":
		await _wait(5.0)
		battle().again()
	var until := Time.get_ticks_msec() + 20000
	while battle() and Time.get_ticks_msec() < until: await _wait(0.1)
	await _wait(1.5)
	_say("FAIL the battle stands still" if battle() else "in the lobby again: %s" % [m.log[-1][2] if m.log else ""])
	await _pic("lobby3")
	if _a.role == "host": await _wait(6.0)
	_say("quit")
	get_tree().quit()
