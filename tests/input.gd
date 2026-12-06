extends Node
## Plays through the real window with real mouse and key events, from the menu to the end screen and back.
## godot res://tests/input.tscn     (needs a screen)
var fails := 0
var b: Battle

func check(ok: bool, what: String) -> void:
	print("  ok    " if ok else "  FAIL  ", what)
	if not ok: fails += 1

func wait(s := 0.15) -> void:
	await get_tree().create_timer(s).timeout

func _send(e: InputEvent) -> void:
	get_viewport().push_input(e, true)

func move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p; e.global_position = p
	_send(e)
	if b: b.hud.mouse = p

func press(p: Vector2, button := MOUSE_BUTTON_LEFT, down := true) -> void:
	var e := InputEventMouseButton.new()
	e.position = p; e.global_position = p; e.button_index = button; e.pressed = down
	_send(e)

func click(p: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	move(p); press(p, button); press(p, button, false)
	await wait()

func slide(s: Sliders, row: int, v: float) -> void:
	var r := s._bar(row)
	await click(s.get_global_transform() * Vector2(r.position.x + r.size.x * v, r.get_center().y))

func key(k: int) -> void:
	for d: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k; e.keycode = k; e.pressed = d
		_send(e)
	await wait()

func hot(tip: String) -> Vector2:
	for h: Array in b.hud._hot:
		if h[3].contains(tip): return h[0].get_center()
	return Vector2(-1, -1)

## Scouts, defenders and strike jets.
func roles() -> Array:
	var n := [0, 0, 0]
	for p in b.me.planes:
		if p.role < 3 and not p.raid: n[p.role] += 1
	return n

func box(label: String) -> Vector2:
	# End screen and pause menu buttons, by their order.
	for i in b.hud._hot.size(): if b.hud._hot[i][3] == "" and i == int(label): return b.hud._hot[i][0].get_center()
	return Vector2(-1, -1)

func _tab(d: Debrief, i: int) -> void:
	await click(d._hot[d.buttons.size() + i][0].get_center())

## A button of the filters of the log, by its place.
func _on(d: Debrief, label: String) -> Vector2:
	return d._hot[7 + d.buttons.size() + ["Both", "Us", "Them", "Everything", "Highlights"].find(label)][0].get_center()

## The first steps of a new player, in a wrong order.
func _steps() -> void:
	var g := b.hud.guide
	check(g != null and g.on() and g.done.is_empty() and Sfx.last == {"side": "usa", "level": "easy"}, "the first battle shows the first steps")
	if not g: return
	await wait(4.2)
	check(g.line().contains("small map") and g.now == Guide.SAIL, "first: sail (%s)" % g.line())
	await key(KEY_2)
	await wait(0.2)
	check(g.done.keys() == [Guide.BUY], "buying counts, whenever it happens %s" % [g.done])
	var at := b.cam.position
	var z: Dictionary = b.sim.zones[0]
	await click(b.hud._to_map(b.pos(z.x, z.y)), MOUSE_BUTTON_RIGHT)
	await wait(1.5)
	check(g.done.has(Guide.SAIL), "a right-click on a circle of the small map")
	check(b.cam.position != at, "the view stays with the fleet")
	b.look_at_map(Battle.SIZE * 0.7); await wait(0.1)
	at = b.cam.position; await wait(0.5)
	check(b.cam.position == at, "until the player looks somewhere else")
	check(g.line().contains("Press F"), "and then it says how to get back (%s)" % g.line())
	await key(KEY_F); await wait(0.2)
	check(b._stay and g.line().contains("scouts"), "F goes back to the fleet (%s)" % g.line())
	await click(b.hud.size / 2.0)
	await click(hot("No more first steps")); await wait()
	check(not g.on() and hot("No more first steps").x < 0, "one click closes them")


func scene() -> Node:
	return get_tree().current_scene

func _ready() -> void:
	Sfx.keep = false
	Battle.test = 21
	Journal.folder = "user://test_battles_%d" % OS.get_process_id()
	for f: String in Journal.files(): DirAccess.remove_absolute(f)
	Sfx.level.names = 0.0
	Sfx.level.first = 1.0
	Sfx.last = {"side": "russia", "level": "hard"}
	# Step aside, so the game can change scenes as usual.
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://game/menu.tscn")
	await wait(0.4)
	var m := scene()
	check(m._hot.size() >= 7, "the menu is there")
	check(m._side == "russia" and m._level == "hard", "with what was played last")
	await click(m._hot[1][0].get_center())
	check(m._side == "russia", "Russia can be picked")
	await click(m._hot[0][0].get_center())
	await click(m._hot[2][0].get_center())
	check(m._side == "usa" and m._level == "easy", "USA and easy can be picked")
	await click(m._hot.filter(func(h: Array) -> bool: return h[1] == m.arsenal)[0][0].get_center())
	var a: Node = m.get_child(-1)
	check(a is Arsenal, "the arsenal opens")
	await click(a._hot[9][0].get_center())
	check(a.pick != "f14b", "another item can be picked (%s)" % a.pick)
	await key(KEY_ESCAPE)
	check(not (m.get_child(-1) is Arsenal), "Escape closes it")
	var was_: float = Sfx.level.sfx
	await slide(m._sliders, 1, 0.5)
	check(absf(Sfx.level.sfx - 0.5) < 0.03, "the sound slider in the main menu (%.2f)" % Sfx.level.sfx)
	Sfx.set_level("sfx", was_); Sfx.save()
	await click(m._hot[5][0].get_center())
	for i in 200:      # The first time on a machine the shaders take a few seconds.
		await wait(0.1)
		if scene() is Battle and not get_tree().root.get_children().any(func(n: Node) -> bool: return n is Loading): break
	await wait(0.6)
	b = scene() as Battle
	check(b != null and b.me.nation == "usa", "SET SAIL starts the battle")
	if not b: return _end()
	await _steps()
	var mid := Vector2(1200, 300)
	await click(mid, MOUSE_BUTTON_RIGHT)
	check(absi(b.me.mx - b.me.hx) > 10000, "right-click moves the fleet marker")
	await key(KEY_X)
	check(b.me.stance == Sim.Stance.FIGHT, "X: fight")
	await click(hot("Radars off."))
	check(b.me.stance == Sim.Stance.HUNT, "the silent button")
	var was: Array = b.me.air.duplicate()
	var jets := roles()
	await click(hot("Two more jets for SCOUT"))
	check(roles() == [jets[0] + 2, jets[1] - 2, jets[2]], "+ makes two defenders scouts %s, then %s" % [jets, roles()])
	await click(hot("Two jets from SCOUT"))
	check(roles() == jets, "and - takes them back")
	var lane := b.hud.command._lanes
	move(lane[2].get_center()); press(lane[2].get_center()); await wait()
	move(lane[0].get_center()); await wait()
	press(lane[0].get_center(), MOUSE_BUTTON_LEFT, false); await wait()
	check(roles() == [jets[0] + 2, jets[1], jets[2] - 2], "jets can be dragged from STRIKE to SCOUT %s" % [roles()])
	move(lane[1].get_center())
	var zoomed := b.cam.zoom.x
	press(lane[1].get_center(), MOUSE_BUTTON_WHEEL_UP); press(lane[1].get_center(), MOUSE_BUTTON_WHEEL_UP, false); await wait()
	check(roles() == [jets[0] + 2, jets[1] + 2, jets[2] - 4] and b.cam.zoom.x == zoomed, "the wheel over DEFEND sends two more there %s" % [roles()])
	await click(hot("Many defenders"))
	check(b.me.air == [10, 70, 20], "PROTECT shares them out")
	await key(KEY_U); check(b.me.air == [45, 40, 15], "U: find them")
	await key(KEY_O); check(b.me.air == [10, 15, 75], "O: all out")
	await key(KEY_SPACE)
	for i in 3: await click(hot("Two more jets for DEFEND"))
	check(b.paused and b.me.air[1] > 30, "orders count at once while the battle is paused %s" % [b.me.air])
	var hunting := b.me.hunt
	b.hunt(not hunting); check(b.me.hunt != hunting, "also those to the submarines")
	b.hunt(hunting); check(b.me.hunt == hunting, "and they can be taken back")
	await key(KEY_SPACE); await key(KEY_P)
	check(b.me.air == was, "P: back to the plan of the start")
	await click(hot("Looks at your carrier")); await key(KEY_C); await wait()
	check(b.me.stance == Sim.Stance.BACK, "C: go home")
	await key(KEY_Z); check(b.me.stance == Sim.Stance.HUNT, "Z: silent")
	await click(hot(b.me.ships[1].name))
	check(b.picked == b.me.ships[1], "a click on a ship's card looks after her")
	b.picked = null; await wait()
	var planes := b.me.planes.size()
	await key(KEY_1); await wait(0.2)
	check(b.me.points < 200000 and b.me.arrivals + b.me.planes.size() > planes, "1 buys jets")
	await click(hot("Strike fighter"), MOUSE_BUTTON_RIGHT)
	check(b.me.repeat.has("fa18c"), "right-click keeps buying")
	await click(hot("Strike fighter"), MOUSE_BUTTON_RIGHT)
	check(not b.me.repeat.has("fa18c"), "and again stops it")
	await key(KEY_SPACE)
	var t := b.sim.tick; await wait(0.3)
	check(b.paused and b.sim.tick == t, "space pauses")
	await key(KEY_SPACE); await key(KEY_TAB)
	check(not b.paused and b.speed == 1, "and continues, Tab speeds up")
	var z := b.cam.zoom.x
	press(mid, MOUSE_BUTTON_WHEEL_UP); press(mid, MOUSE_BUTTON_WHEEL_UP, false); await wait()
	check(b.cam.zoom.x > z, "the wheel zooms")
	await key(KEY_M)
	check(b.cam.zoom.x < 0.25, "M shows the map")
	await key(KEY_M); await key(KEY_F)
	var at := b.cam.position
	await click(b.hud._map.position + b.hud._map.size * 0.6)
	check(b.cam.position.distance_to(at) > 500, "a click on the small map moves the view")
	# An enemy in sight, close enough to shoot at.
	for s in b.sim.fleets[1].ships:
		s.x = b.me.carrier.x + 14 * Sim.U + s.slot * 20000; s.y = b.me.carrier.y + s.slot * 20000
		s.px = s.x; s.py = s.y; s.lx = s.x; s.ly = s.y; s.seen = b.sim.tick
	await wait(0.4)
	var foe: Sim.Ship = b.sim.fleets[1].ships[1]
	b.look_at_map(b.pos(foe.x, foe.y)); await wait()
	await click(b.get_canvas_transform() * b.pos(foe.x, foe.y))
	check(b.target == foe, "a click on an enemy aims the strike")
	check(b.planning and b.aim.size() == 1, "and opens the plan")
	await click(b.get_canvas_transform() * b.pos(foe.x, foe.y))
	check(b.planning and b.me.stat.strikes == 0 and b.me.op.is_empty(), "a second click on her fires nothing")
	var foe2: Sim.Ship = b.sim.fleets[1].ships[2]
	await click(b.get_canvas_transform() * b.pos(foe2.x, foe2.y)); await wait(Hud.SETTLE)
	check(b.aim.size() == 2 and b.me.stat.strikes == 0, "a second enemy can be added, and nothing is fired")
	await click(hot("A bigger share")); await wait(0.1)
	check(b.aim[0][1] == 2, "and the shares changed")
	var rail: Rect2 = Rect2()
	for h: Array in b.hud._hot:
		if h[3].contains("Drag, or") and h[0].size.x > 60 and rail.size.x == 0: rail = h[0]
	b.paused = true      # Otherwise jets are armed meanwhile, and they count as well.
	move(rail.get_center()); press(rail.get_center()); move(rail.position + Vector2(rail.size.x - 2, 5)); await wait(0.2)
	var n: int = b.hud.salvo.n
	move(rail.position + Vector2(rail.size.x * 0.25, 5)); await wait()
	press(rail.get_center(), MOUSE_BUTTON_LEFT, false); await wait(0.1)
	check(b.hud.salvo.n < n and b.hud.salvo.n > 0, "dragging the bar fires fewer (%d, then %d)" % [n, b.hud.salvo.n])
	b.paused = false
	await click(hot("Ships fire now")); check(not b.together, "two waves")
	await click(hot("Ships hold their fire")); check(b.together, "all at once")
	await key(KEY_ESCAPE); check(not b.planning and not b.hud.menu, "Escape closes the plan")
	await key(KEY_T); check(b.planning, "T opens it again")
	await click(hot("Carries out the plan")); await wait(0.2)
	check(b.me.stat.strikes == 1 and not b.planning, "FIRE starts the strike")
	check(b.hud.holding() and hot("Stop waiting").x > 0, "the panel shows how far it is")
	await click(hot("Stop waiting")); await wait(0.3)
	check(b.me.stat.asm > 0, "FIRE NOW does (%d missiles)" % b.me.stat.asm)
	await click(hot("Calls off")); await wait(0.3)
	check(not b.hud._waiting(), "and it can be called off")
	b.me.stat.strikes = 0
	# A damaged ship.
	var sick: Sim.Ship = b.me.ships[1]
	sick.hull.hit(b.sim, 4, 90, true, 1); sick.hull.parts[0].broken = 1000; sick.hull.parts[0].wreck = true
	await wait(0.2); await key(KEY_H); await wait(0.3)
	check(b.picked == sick and b.me.care == sick.id, "H looks after the damaged ship")
	await click(hot("Section 5 of")); await wait(0.2)
	check(b.me.care_cell == 4, "a click on a section sends the crew there")
	var had := b.me.points
	await click(hot("Flies new parts")); await wait(0.2)
	check(sick.hull.wrecks() == 0 and b.me.points < had, "new parts can be bought")
	await click(hot("Leave her")); await wait(0.2)
	check(b.picked == null and b.me.care == -1, "the panel closes")
	await key(KEY_R); await wait(0.5)
	check(b.planning and b.me.stat.strikes == 0, "R only plans")
	await key(KEY_R); await wait(0.5)
	check(b.me.stat.strikes == 1 and b.me.stat.asm > 0, "R again carries it out (%d missiles)" % b.me.stat.asm)
	# Submarines.
	key(KEY_G); await wait()
	check(not b.me.hunt, "G: submarines guard")
	click(b.hud._hot.filter(func(q: Array) -> bool: return q[3].begins_with("They leave on their own"))[0][0].get_center()); await wait()
	check(b.me.hunt, "and the button lets them hunt")
	b.sim._add_sub(b.me, "losangeles", b.me.hx, b.me.hy); await wait()
	click(b.hud._hot.filter(func(q: Array) -> bool: return q[3].contains("Los Angeles class, attack"))[0][0].get_center()); await wait()
	check(b.picked is Sim.Sub, "a click on one looks after it")
	b.picked = null; await wait()
	# The action window and the film view.
	var far := Battle.SIZE - b.cam.position
	b.peek.shot = {"key": "test", "p": far, "zoom": 1.0, "score": 99.0, "text": "Something happens"}
	b.peek._look = 9.0; await wait(0.4)
	check(b.peek.visible and hot("Click: look there").x > 0, "the action window opens")
	await click(Peek.AT + Peek.SIZE / 2.0)
	check(b.cam.position.distance_to(far) < 700, "a click on it goes there")
	b.peek.shot = {"key": "test", "p": far, "zoom": 1.0, "score": 99.0, "text": "Something happens"}
	b.peek._look = 9.0; await wait(0.3)
	await click(hot("No more action window")); check(Sfx.level.window == 0.0, "and it can be closed for good")
	Sfx.set_level("window", 1.0)
	await key(KEY_K); await wait(0.6); check(b.director.on and not b.hud.visible, "K looks for the action")
	await key(KEY_ESCAPE); await wait(0.6); check(not b.director.on and b.hud.visible and not b.hud.menu, "Escape brings the panels back")
	# Names and the kill log.
	for d: int in [0, 1]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_ALT; e.keycode = KEY_ALT; e.pressed = d == 0
		_send(e); await wait()
		check(b.names_held == (d == 0), "names while Alt is down" if d == 0 else "and not after it")
	await wait(0.5); key(KEY_ALT); key(KEY_ALT); await wait()
	check(Sfx.level.names == 1.0, "pressing Alt twice keeps them")
	await wait(0.5); key(KEY_ALT); key(KEY_ALT); await wait()
	check(Sfx.level.names == 0.0, "and twice again does not")
	await key(KEY_L); check(b.hud.log_open, "L opens the kill log")
	var damage: float = Sfx.level.log_damage
	await click(hot("Ships hit and")); check(Sfx.level.log_damage != damage, "the filters can be clicked")
	await key(KEY_L); check(not b.hud.log_open, "L closes it")
	await key(KEY_ESCAPE)
	check(b.hud.menu and b.paused, "Escape opens the menu")
	var tick_: Rect2 = b.hud._sliders.tick_box()
	await click(b.hud._sliders.get_global_transform() * b.hud._sliders.tick_box(1).get_center())
	check(Sfx.level.first == 1.0, "the box for the first steps")
	await click(b.hud._sliders.get_global_transform() * b.hud._sliders.tick_box(1).get_center())
	await click(b.hud._sliders.get_global_transform() * tick_.get_center())
	check(Sfx.level.names == 1.0, "the box for nameplates")
	var lv: Dictionary = Sfx.level.duplicate()
	await slide(b.hud._sliders, 0, 0.3)
	check(absf(Sfx.level.music - 0.3) < 0.03, "the music slider in the pause menu (%.2f)" % Sfx.level.music)
	await slide(b.hud._sliders, 2, 0.0)
	check(Sfx.level.shake == 0.0, "screen shake can be turned off")
	for k: String in lv: Sfx.set_level(k, lv[k])
	Sfx.save()
	await click(b.hud._hot[0][0].get_center())
	check(not b.hud.menu and not b.paused, "Continue closes it")
	# The end.
	var c := b.sim.fleets[1].carrier
	c.hull.fate = Hull.Fate.ABANDONED
	b.sim._launch_asm(b.me.ships[1], "harpoon", c, 0, 0)
	b.sim.missiles[-1].x = c.x - 12000; b.sim.missiles[-1].y = c.y; b.sim.missiles[-1].tried = true; b.sim.missiles[-1].evade = 100
	for i in 200:
		await wait(0.1)
		if b.hud.over > 6.5: break
	check(b.sim.winner == 0 and b.hud.over > 6.0 and b.hud._hot.size() == 1, "the carrier goes down before the end screen comes")
	if b.hud.over > 6.0:
		await click(b.hud.size / 2.0); await wait(1.8)
		var d: Debrief = b.hud.debrief
		check(d != null and b.paused and Journal.files().size() == 1, "a click brings the debrief, and the battle is written down")
		if not d: return _end()
		var stat := b.me.stat                # The fleets shoot on while the carrier goes down, the debrief ends with the battle.
		var told: Dictionary = d.t.side[0]
		check(told.strikes >= 1 and told.asm > 0 and told.asm <= stat.asm and told.hits <= stat.hits and told.ships == 1, "its numbers are right %s" % told)
		for i in 7:
			await _tab(d, i)
			check(d.tab == i, "page " + Debrief.TABS[i])
		var all := d._rows.size()
		await click(_on(d, "Highlights")); check(d._rows.size() < all and d.only_big, "the log can be filtered (%d of %d)" % [d._rows.size(), all])
		await click(_on(d, "Everything")); check(d._rows.size() == all, "and shows everything again")
		press(d.size * Vector2(0.3, 0.5), MOUSE_BUTTON_WHEEL_DOWN); await wait()
		check(d._roll.log == 3, "the wheel scrolls")
		await key(KEY_END); check(d._roll.log == all - d._lists["log"][2], "End goes to the end")
		press(Vector2(d._lists["log"][3].get_center())); await wait()
		check(d._roll.log < all - d._lists["log"][2], "and the bar can be pulled")
		press(Vector2(d._lists["log"][3].get_center()), MOUSE_BUTTON_LEFT, false)
		await key(KEY_LEFT); check(d.tab == 5, "the arrow keys turn the pages")
		await key(KEY_R); check(d.tab == 5 and not b.hud.menu, "the battle does not hear the keys")
		# The best moments.
		d.buttons += [["Best moments", func() -> void: Reel.start(get_tree(), d.t)]] if d.buttons.size() == 2 else []
		d.queue_redraw(); await wait()
		var old := scene()
		await click(d._hot[2][0].get_center())
		for i in 300:
			await wait(0.1)
			if Reel.on and Reel.on.battle and Reel.on._dark < 0.1: break
		check(Reel.on != null and Reel.on.battle != null and Reel.on.battle.director.on and not old.is_inside_tree(), "the best moments are shown")
		await key(KEY_ESCAPE); await wait(0.3)
		check(Reel.on == null and scene() == old and d.is_visible_in_tree(), "Escape goes back to the debrief")
		await click(d._hot[1][0].get_center()); await wait(0.5)
		check(scene() is Battle and scene() != b and scene().sim.tick < 100, "Fight again")
		b = scene() as Battle
		await key(KEY_ESCAPE)
		await click(b.hud._hot[2][0].get_center()); await wait(0.4)
		b = null
		check(scene().name == "Menu" or scene().has_method("arsenal"), "Main menu")
		var menu := scene()
		check(Journal.files().size() == 1, "a battle of a few seconds is not kept")
		await click(menu._hot[6][0].get_center()); await wait(0.3)
		await key(KEY_ENTER); check(scene() == menu, "Enter does not start a battle behind it")
		var l: Node = menu.get_child(-1)
		check(l is Battles and l._all.size() == 1, "the last battles open")
		await click(l._hot[1][0].get_center()); await wait(1.0)
		check(l._open != null and l._open.j.rows.size() > 50, "and one of them shows its debrief")
		await key(KEY_ESCAPE); await key(KEY_ESCAPE)
		check(not (menu.get_child(-1) is Battles), "Escape twice closes both")
		await click(menu._hot.filter(func(h: Array) -> bool: return h[1] == menu.watch)[0][0].get_center())
		for i in 100:
			await wait(0.1)
			if scene() is Battle and not get_tree().root.get_children().any(func(n: Node) -> bool: return n is Loading): break
		await wait(0.5)
		check(scene() is Battle and scene().director.on and scene().admirals.size() == scene().sim.fleets.size(), "a battle can be watched (%s)" % [[scene(), scene().get("director") and scene().director.on, scene().get("admirals")]])
		await key(KEY_ESCAPE); await wait(0.5)
		check(scene().has_method("arsenal") and Journal.files().size() == 1, "Escape ends it, and it is not kept")
	_end()

func _end() -> void:
	for f: String in Journal.files(): DirAccess.remove_absolute(f)
	DirAccess.remove_absolute(Journal.folder)
	print("All good" if fails == 0 else "%d failed" % fails)
	get_tree().quit()
