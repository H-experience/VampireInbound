class_name Battles
extends Control
## The last battles, opened from the main menu. A click shows the debrief again.

var done: Callable
var _all: Array = []             ## [path, head]
var _hot: Array = []
var _open: Debrief


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for f: String in Journal.files():
		var h := Journal.peek(f)
		if h: _all.append([f, h])


## 1 against 1 needs no numbers.
static func level(h: Dictionary) -> String:
	return str(h.level).capitalize() + (", %d against %d" % [h.players.size() / 2, h.players.size() / 2] if h.players.size() > 2 else "")


func _process(_d: float) -> void:
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for h: Array in _hot:
			if h[0].has_point(e.position):
				Sfx.play("click", -4.0, 0.0)
				h[1].call()
				break
	accept_event()


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE and not _open:
		get_viewport().set_input_as_handled()
		done.call()


func show_(file: String) -> void:
	var j := Journal.read(file)
	if not j:
		return
	_open = Debrief.open(j, self)
	_open.esc = func() -> void:
		_open.queue_free()
		_open = null
		Art.swap = false
	_open.buttons = [["Back", _open.esc]] + Reel.button(_open)


func _t(p: Vector2, s: String, sz: int, c := Hud.INK, f: Font = Hud.FONT) -> void:
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)


func _draw() -> void:
	if _open: return
	_hot.clear()
	var m := get_local_mouse_position()
	draw_rect(Rect2(Vector2.ZERO, size), Debrief.BACK)
	var x := size.x / 2 - 700
	_t(Vector2(x, 88), "LAST BATTLES", 46, Color.WHITE, Hud.BOLD)
	_t(Vector2(x + 400, 86), "Click one to see its debrief again" if _all else "None yet", 20, Debrief.DIM)
	var back := Rect2(x + 1250, 50, 150, 46)
	draw_rect(back, Color(0.16, 0.25, 0.28) if back.has_point(m) else Color(0.09, 0.15, 0.18))
	draw_rect(back, Color(1, 1, 1, 0.25), false, 2)
	_t(back.position + Vector2(52, 31), "Back", 20, Color.WHITE, Hud.BOLD)
	_hot.append([back, func() -> void: done.call()])
	var cols := [130, 312, 520, 720, 840, 940, 1170]
	var heads := ["Date", "You were", "Level", "Result", "Length", "Your side lost", "Enemy lost"]
	for i in heads.size():
		_t(Vector2(x + cols[i], 144), heads[i], 17, Debrief.DIM)
	var step := minf(48.0, (size.y - 190) / Journal.KEEP)
	for i in _all.size():
		var h: Dictionary = _all[i][1]
		var me: int = h.side
		var flag := 1 if h.players[me].nation == "russia" else 0
		var r := Rect2(x, 156 + i * step, 1400, step - 4)
		draw_rect(r, Color(0.09, 0.17, 0.205) if r.has_point(m) else Debrief.PANEL)
		draw_rect(Rect2(r.position, Vector2(6, r.size.y)), Art.paint(flag))
		Command.pic(self, Data.NATIONS[h.players[me].nation].carrier, flag, Rect2(r.position + Vector2(16, 2), Vector2(104, r.size.y - 4)))
		var won := {"won": ["Victory", Hud.GREEN], "lost": ["Defeat", Color(1, 0.5, 0.4)]}.get(h.end, ["Left early", Debrief.DIM]) as Array
		var text := [str(h.date).left(16), "%s against %s" % [Data.NATIONS[h.players[me].nation].name, Data.NATIONS[h.players[1 - me].nation].name], level(h), won[0], Tally.clock(h.tick)]
		for s: int in [me, 1 - me]:
			text.append("%s, %d aircraft" % [Tally.many(h.lost[s][0], "ship"), h.lost[s][1]])
		for k in text.size():
			_t(Vector2(x + cols[k], r.position.y + r.size.y / 2 + 7), text[k], 18, won[1] if k == 3 else Hud.INK, Hud.BOLD if k == 3 else Hud.FONT)
		_hot.append([r, show_.bind(_all[i][0])])
