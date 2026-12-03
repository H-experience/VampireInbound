class_name Sliders
extends Control
## Music, sounds and screen shake. The same panel sits in the main menu and in the pause menu.

const ROWS := [["music", "Music"], ["sfx", "Sounds"], ["shake", "Screen shake"]]
const ROW := 34.0
var _drag := -1


func _init() -> void:
	custom_minimum_size = Vector2(420, ROW * 3)
	size = custom_minimum_size


func _bar(i: int) -> Rect2:
	return Rect2(140, i * ROW + 11, size.x - 140 - 58, 12)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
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
