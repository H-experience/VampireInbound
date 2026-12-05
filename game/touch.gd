extends Node
## Touch screens, without making the game about them. Godot already turns one finger into the left mouse button
## (input_devices/pointing/emulate_mouse_from_touch). This adds what a mouse has and a finger has not:
## a long press is a right-click (sail there, keep buying), and two fingers pinching turn the wheel (zoom).
## Dragging one finger over the sea moves the view, see Battle._unhandled_input().

const HOLD := 0.5          ## Seconds for a long press.
const STILL := 24.0        ## Pixels a finger may move and still be holding.
const STEP := 1.15         ## Pinched this much further or closer: one turn of the wheel, as much as Battle zooms.

var _down := {}            ## Finger: where it is.
var _start := Vector2.ZERO
var _held := -1.0          ## Seconds the only finger has been down, -1 when it does not count.
var _span := 0.0           ## Distance of two fingers at the last turn of the wheel.


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed: _down[e.index] = e.position
		else: _down.erase(e.index)
		_held = 0.0 if e.pressed and _down.size() == 1 else -1.0
		_start = e.position
		if _down.size() == 2: _span = _two()
	elif e is InputEventScreenDrag:
		_down[e.index] = e.position
		if _held >= 0.0 and e.position.distance_to(_start) > STILL: _held = -1.0
		if _down.size() == 2 and _span > 0.0:
			var now := _two()
			while now > _span * STEP or now < _span / STEP:
				_wheel(MOUSE_BUTTON_WHEEL_UP if now > _span else MOUSE_BUTTON_WHEEL_DOWN)
				_span *= STEP if now > _span else 1.0 / STEP


func _process(delta: float) -> void:
	if _held < 0.0: return
	_held += delta
	if _held >= HOLD:
		_held = -1.0
		for down: bool in [true, false]: _button(MOUSE_BUTTON_RIGHT, _start, down)
		Sfx.play("click", -8.0, 0.0)


func _two() -> float:
	var p: Array = _down.values()
	return (p[0] as Vector2).distance_to(p[1])


func _wheel(b: MouseButton) -> void:
	var p: Array = _down.values()
	var mid: Vector2 = (p[0] + p[1]) / 2.0
	_button(b, mid, true)
	_button(b, mid, false)


func _button(b: MouseButton, p: Vector2, down: bool) -> void:
	var m := InputEventMouseButton.new()
	m.button_index = b
	m.position = p
	m.global_position = p
	m.pressed = down
	get_tree().root.push_input(m, true)      # Already in the coordinates of the game, not of the window.
