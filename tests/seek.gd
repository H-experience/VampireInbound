extends Node
## One of two real games that find each other through the quick match. Started by tests/seek.py, which compares what they print.
## --role=menu searches from the main menu. --role=solo plays against the computer, is asked, clicks Search and accepts with Enter.

var _a := {"role": "menu", "secs": "30", "film": "", "out": ""}
var _shot := -1
var _last := -1
var _ok := {}


func _ready() -> void:
	Sfx.keep = false
	Journal.keep = false
	Net.keep = false
	for x in OS.get_cmdline_user_args(): _a[x.trim_prefix("--").get_slice("=", 0)] = x.get_slice("=", 1)
	Net.name_ = "Anna" if _a.role == "menu" else "Ben"
	Seek.ask_at = 6000 if _a.film else 2500
	if _a.film: RenderingServer.frame_post_draw.connect(_frame)
	get_parent().remove_child.call_deferred(self)
	get_tree().root.add_child.call_deferred(self)
	_go.call_deferred()


func _say(t: String) -> void:
	print("SEEK %s %s" % [_a.role, t])


## 30 pictures a second, as they really came, counted from the same moment (film) in both games.
func _frame() -> void:
	var i := floori((Time.get_unix_time_from_system() - float(_a.film)) * 30.0)
	if i < 0 or i == _shot: return
	_shot = i
	var img := get_viewport().get_texture().get_image()
	var f := "%s/%s_f%05d.jpg" % [_a.out, _a.role, i]
	WorkerThreadPool.add_task(func() -> void: img.save_jpg(f, 0.9))


## Only for the film: time to look.
func _beat(s: float) -> void:
	if _a.film: await get_tree().create_timer(s).timeout


func _until(f: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + secs * 1000.0
	while not f.call() and Time.get_ticks_msec() < end: await get_tree().process_frame
	return f.call()


func _click(r: Rect2) -> void:
	for down: bool in [true, false]:
		var m := InputEventMouseButton.new()
		m.button_index = MOUSE_BUTTON_LEFT
		m.pressed = down
		m.position = r.get_center()
		m.global_position = m.position
		get_tree().root.push_input(m, true)
		await get_tree().process_frame


func _go() -> void:
	if not await _until(func() -> bool: return Seek._open, 10.0): return _end("no line to the server")
	if _a.role == "menu":
		get_tree().change_scene_to_file("res://game/menu.tscn")
		await _until(func() -> bool: return get_tree().current_scene and get_tree().current_scene.has_method("quick"), 5.0)
		await _beat(2.5)
		get_tree().current_scene.quick()
		_say("searches from the menu: %s" % (Seek.state == Seek.S.WAIT))
	else:
		Battle.config = {"nation": "russia", "level": "easy", "seed": 4}
		Loading.open(get_tree())
		if not await _until(func() -> bool: return Seek.asking, 20.0): return _end("was not asked in the battle")
		_say("is asked in a battle against the computer")
		await _beat(4.0)
		var r: Array = Seek._hot.filter(func(h: Array) -> bool: return h[1] == Seek._yes)
		if r.is_empty(): return _end("no Search button")
		await _click(r[0][0])
		_say("clicked Search: %s" % (Seek.state != Seek.S.OFF))
	if not await _until(func() -> bool: return Seek.state == Seek.S.FOUND, 30.0): return _end("found nobody")
	_say("found %s, plays %s" % [Seek.foe, Seek.nation])
	await get_tree().create_timer(3.5 if _a.film else 1.0).timeout
	if _a.role == "menu":
		var r: Array = Seek._hot.filter(func(h: Array) -> bool: return h[1] == Seek.accept)
		await _click(r[0][0])
	else:
		var k := InputEventKey.new()
		k.keycode = KEY_ENTER
		k.pressed = true
		get_tree().root.push_input(k, true)
	var inside := func() -> bool:
		var b := get_tree().current_scene as Battle
		return b != null and b.link != null and b.is_processing() and b.sim.tick > 0
	if not await _until(inside, 30.0): return _end("did not get into the battle")
	var b := get_tree().current_scene as Battle
	_say("in a quick match as %s against %s, duel %s" % [b.me.nation, b.names[1 - b.me.id] if b.names.size() > 1 else "?", Battle.config.get("duel", false)])
	var end := Time.get_ticks_msec() + float(_a.secs) * 1000.0
	while Time.get_ticks_msec() < end and b.link:
		if b.sim.tick != _last and b.sim.tick % 100 == 0:
			_say("tick %d print %d" % [b.sim.tick, b.sim.fingerprint()])
		_last = b.sim.tick
		await get_tree().process_frame
	if _a.role == "menu":      # Anna gives up through the menu, with the second click it asks for.
		b._key(KEY_ESCAPE)
		await _beat(2.0)
		for i in 2:
			var r: Array = b.hud._hot.filter(func(h: Array) -> bool: return h[0].size.x == 300 and h[0].position.y == b.hud.size.y / 2 - 320 + 146)
			if r.is_empty():      # Headless nothing is drawn, so there are no buttons.
				b.surrender()
				break
			r[0][1].call()
			await _beat(1.0)
	if not await _until(func() -> bool: return b.sim.winner >= 0, 15.0): return _end("nobody won")
	var won: Sim.Fleet = b.sim.fleets.filter(func(f: Sim.Fleet) -> bool: return f.team == b.sim.winner)[0]
	var gave: Sim.Fleet = b.sim.fleets.filter(func(f: Sim.Fleet) -> bool: return f.team == b.sim.surrendered)[0]
	_say("%s won, %s surrendered" % [won.nation, gave.nation])
	await get_tree().create_timer(9.0 if _a.film else 3.0).timeout      # The other one needs the last turns too.
	_end("")


func _end(why: String) -> void:
	_say("FAIL " + why if why else "done")
	if _a.film:      # The last pictures are still being written.
		RenderingServer.frame_post_draw.disconnect(_frame)
		await get_tree().create_timer(1.0).timeout
	Net.leave()
	get_tree().quit(1 if why else 0)
