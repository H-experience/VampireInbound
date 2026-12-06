extends Node
## A battle with fingers only: a long press sails, a drag moves the view, a pinch zooms, a long press on the top bar pauses.
## godot --headless res://tests/touch.tscn

var fails := 0
var b: Battle


func check(ok: bool, what: String) -> void:
	print("  ok    " if ok else "  FAIL  ", what)
	if not ok: fails += 1


func frames(n := 1) -> void:
	for i in n: await get_tree().process_frame


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func finger(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = win(p)
	e.pressed = down
	Input.parse_input_event(e)
	await frames(2)


func slide(i: int, from: Vector2, to: Vector2, steps := 12) -> void:
	for s in steps:
		var e := InputEventScreenDrag.new()
		e.index = i
		var p := from.lerp(to, (s + 1.0) / steps)
		e.relative = (win(to) - win(from)) / steps
		e.position = win(p)
		Input.parse_input_event(e)
		await frames(1)


func tap(p: Vector2) -> void:
	await finger(0, p, true)
	await finger(0, p, false)


func fired() -> bool:
	return b.me.stat.strikes > 0 or b.sim.log.any(func(l: Array) -> bool: return l[2].t in ["salvo", "strike", "now"])


## An enemy where the strike plan opens: tapping it twice only plans, FIRE fires.
func _plan() -> void:
	Battle.test = 5      # The mouse at the edge of the window does not move the view meanwhile.
	for s in b.sim.fleets[1].ships:
		s.x = b.me.carrier.x + 14 * Sim.U + s.slot * 20000; s.y = b.me.carrier.y + s.slot * 20000
		s.px = s.x; s.py = s.y; s.lx = s.x; s.ly = s.y; s.seen = b.sim.tick
	b.cam.zoom = Vector2.ONE * 0.5
	await frames(10)
	var foe: Sim.Ship = b.sim.fleets[1].ships[1]
	b.aim_at(foe)
	await wait(0.3)
	var go := Rect2()
	for h: Array in b.hud._hot:
		if h[3].contains("Carries out the plan"): go = h[0]
	b.planning = false
	b.aim = []
	for i in 5:      # The enemy under the FIRE button that is not there yet.
		b.cam.position += (b.get_canvas_transform() * b.pos(foe.x, foe.y) - go.get_center()) / b.cam.zoom.x
		await frames(2)
	var at := b.get_canvas_transform() * b.pos(foe.x, foe.y)
	check(go.has_point(at), "an enemy where FIRE will be (%s in %s)" % [at, go])
	await tap(at)
	check(b.planning and b.aim.size() == 1 and b.aim[0][0] == foe, "a tap on her opens the plan")
	await wait(0.15)
	await tap(at)
	await wait(0.2)
	check(b.planning and not fired(), "a second tap at once fires nothing")
	await wait(Hud.SETTLE)
	await tap(at)
	await wait(0.2)
	check(not b.planning and b.me.stat.strikes == 1, "FIRE does")
	Battle.test = 0


## Fingers touch the window, which is smaller than the game when the game is scaled.
func win(p: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * p


func _ready() -> void:
	Journal.keep = false
	Battle.config = {"nation": "usa", "level": "easy", "seed": 5, "mood": "day"}
	b = load("res://game/battle.tscn").instantiate()
	add_child(b)
	await frames(5)
	var top := Vector2(b.hud.size.x / 2, 20)
	await finger(0, top, true)
	await wait(0.8)
	await finger(0, top, false)
	check(b.paused, "a long press on the top bar pauses")
	var menu := Vector2(b.hud.size.x / 2 - 198 - 45, 20)
	await finger(0, menu, true)
	await finger(0, menu, false)
	check(b.hud.menu, "MENU opens the menu")
	b._key(KEY_ESCAPE)
	await frames(2)
	check(not b.hud.menu and not b.paused, "Esc closes it again")
	var sea := Vector2(700, 300)
	var marker := Vector2(b.me.mx, b.me.my)
	await finger(0, sea, true)
	await wait(0.8)
	await finger(0, sea, false)
	check(Vector2(b.me.mx, b.me.my) != marker, "a long press on the sea sails there")
	var cam := b.cam.position
	await finger(0, sea, true)
	await slide(0, sea, sea + Vector2(-300, 120))
	await finger(0, sea + Vector2(-300, 120), false)
	check(b.cam.position.distance_to(cam) > 100.0, "dragging a finger moves the view")
	var zoom := b.cam.zoom.x
	await finger(0, Vector2(600, 300), true)
	await finger(1, Vector2(800, 300), true)
	await slide(1, Vector2(800, 300), Vector2(1000, 300))
	await finger(1, Vector2(1000, 300), false)
	await finger(0, Vector2(600, 300), false)
	check(b.cam.zoom.x > zoom * 1.3, "spreading two fingers zooms in (%.2f to %.2f)" % [zoom, b.cam.zoom.x])
	await _plan()
	print("All good" if fails == 0 else "%d failed" % fails)
	get_tree().quit(1 if fails else 0)
