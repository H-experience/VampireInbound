class_name Sliders
extends Control
## Music, sounds, screen shake, nameplates, the first steps, the action window, quick matches in battles against the computer,
## and how the own fleet starts a battle. The same panel sits in the main menu and in the pause menu.

const ROWS := [["music", "Music"], ["sfx", "Sounds"], ["shake", "Screen shake"]]
const ROW := 34.0
var _drag := -1


func _init() -> void:
	custom_minimum_size = Vector2(420, ROW * 8)
	size = custom_minimum_size


func _bar(i: int) -> Rect2:
	return Rect2(140, i * ROW + 11, size.x - 140 - 58, 12)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed and e.position.y > ROW * 7:
			_start(e.position.x)
			Sfx.save()
			Sfx.play("click", -4.0, 0.0)
			queue_redraw()
		elif e.pressed and e.position.y > ROW * 3:
			var k: String = ["names", "first", "window", "seek"][clampi(int(e.position.y / ROW) - 3, 0, 3)]
			Sfx.set_level(k, 1.0 - Sfx.level[k])
			Sfx.save()
			Sfx.play("click", -4.0, 0.0)
			queue_redraw()
		elif e.pressed:
			_drag = clampi(int(e.position.y / ROW), 0, 2)
			_move(e.position.x)
		elif _drag >= 0:
			if ROWS[_drag][0] == "sfx":
				Sfx.play("pop", -6.0)
			_drag = -1
			Sfx.save()
		accept_event()
	elif e is InputEventMouseMotion and _drag >= 0:
		_move(e.position.x)
		accept_event()


func _move(x: float) -> void:
	var b := _bar(_drag)
	Sfx.set_level(ROWS[_drag][0], snappedf((x - b.position.x) / b.size.x, 0.01))
	queue_redraw()


func _draw() -> void:
	for i in 3:
		var v: float = Sfx.level[ROWS[i][0]]
		var b := _bar(i)
		draw_string(Hud.FONT, Vector2(0, b.position.y + 12), ROWS[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Hud.INK)
		draw_rect(b, Color(0, 0, 0, 0.5))
		draw_rect(Rect2(b.position, Vector2(b.size.x * v, b.size.y)), Color(0.25, 0.72, 0.55))
		draw_rect(b, Color(1, 1, 1, 0.2), false, 1.0)
		draw_rect(Rect2(b.position + Vector2(b.size.x * v - 5, -6), Vector2(10, 24)), Color(0.85, 0.95, 0.92))
		draw_string(Hud.BOLD, Vector2(b.end.x + 14, b.position.y + 12), "Off" if v <= 0.0 else "%d%%" % roundi(v * 100), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Hud.GOLD if v > 0.0 else Hud.DIM)
	_tick("names", tick_box(), "Nameplates", "or hold Alt. Alt twice keeps them")
	_tick("first", tick_box(1), "First steps", "what to do in your first battle")
	_tick("window", tick_box(2), "Action window", "shows hits while you look elsewhere")
	_tick("seek", tick_box(3), "Quick match", "search for a 1v1 in every battle")
	_start_row()


## The row "Start": - and + for scouts and strike jets, and what the submarines do.
func _start_boxes() -> Array:
	var y := ROW * 7 + 7
	return [[Rect2(120, y, 20, 20), "scouts", -1], [Rect2(206, y, 20, 20), "scouts", 1], [Rect2(236, y, 20, 20), "strike", -1], [Rect2(322, y, 20, 20), "strike", 1], [Rect2(350, y - 1, 96, 22), "hunt", 0]]


func _start(x: float) -> void:
	for b: Array in _start_boxes():
		if x >= b[0].position.x - 4 and x <= b[0].end.x + 4:
			if b[1] == "hunt": Sfx.start.hunt = not Sfx.start.hunt
			else: Sfx.start[b[1]] = clampi(Sfx.start[b[1]] + b[2], 0, Sfx.MOST[b[1]])


func _start_row() -> void:
	var y := ROW * 7 + 7
	draw_string(Hud.FONT, Vector2(0, y + 16), "Start", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Hud.INK)
	for b: Array in _start_boxes():
		var q: Rect2 = b[0]
		draw_rect(q, Color(0, 0, 0, 0.5))
		draw_rect(q, Color(1, 1, 1, 0.35), false, 1.5)
		var t: String = ("Subs: hunt" if Sfx.start.hunt else "Subs: guard") if b[1] == "hunt" else ("-" if b[2] < 0 else "+")
		draw_string(Hud.BOLD, Vector2(q.position.x, q.position.y + 16), t, HORIZONTAL_ALIGNMENT_CENTER, q.size.x, 14 if b[1] == "hunt" else 16, Hud.GOLD)
	draw_string(Hud.BOLD, Vector2(140, y + 16), "%d scout%s" % [Sfx.start.scouts, "" if Sfx.start.scouts == 1 else "s"], HORIZONTAL_ALIGNMENT_CENTER, 66, 15, Hud.INK)
	draw_string(Hud.BOLD, Vector2(256, y + 16), "%d strike" % Sfx.start.strike, HORIZONTAL_ALIGNMENT_CENTER, 66, 15, Hud.INK)


func _tick(key: String, q: Rect2, what: String, more: String) -> void:
	draw_string(Hud.FONT, Vector2(0, q.position.y + 16), what, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Hud.INK)
	draw_rect(q, Color(0, 0, 0, 0.5))
	draw_rect(q, Color(1, 1, 1, 0.35), false, 1.5)
	if Sfx.level[key] > 0.0:
		draw_polyline(PackedVector2Array([q.position + Vector2(4, 10), q.position + Vector2(9, 15), q.position + Vector2(17, 4)]), Color(0.4, 1.0, 0.62), 3.5)
	draw_string(Hud.FONT, Vector2(q.end.x + 12, q.position.y + 16), more, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Hud.DIM)


func tick_box(i := 0) -> Rect2:
	return Rect2(140, ROW * (3 + i) + 7, 20, 20)
