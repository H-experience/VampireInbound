class_name Ranks
extends Control
## The career from the main menu: the ladder of ranks, the medals and a few numbers. See Career.

var done: Callable
var nation := "usa"


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	Career.load_()


func _t(p: Vector2, s: String, sz: int, c: Color, bold := false, w := 0.0, how := 0) -> void:
	var f: Font = Hud.BOLD if bold else Hud.FONT
	var x := p.x + ((w - f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x) * (0.5 if how == 1 else 1.0) if how else 0.0)
	draw_string(f, Vector2(x, p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)


func _wide() -> float:
	return minf(size.x - 80, 1700)


func _close() -> Rect2:
	return Rect2((size.x + _wide()) / 2 - 140, 34, 140, 46)


func _draw() -> void:
	var m := get_local_mouse_position()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.045, 0.06, 0.97))
	var w := _wide()
	var x0 := (size.x - w) / 2
	var d := Career.data
	var xp: int = d.xp
	var now := Career.rank_of(xp)
	_t(Vector2(x0, 70), "CAREER", 34, Color.WHITE, true)
	_t(Vector2(x0 + 190, 70), "%s   ·   %s   ·   %d XP" % [Career.title(now, nation), Net.name_, xp], 22, Career.GOLD, true)
	var x := _close()
	draw_rect(x, Color(0.12, 0.24, 0.28) if x.has_point(m) else Color(0.05, 0.11, 0.14))
	draw_rect(x, Color(1, 1, 1, 0.25), false, 2)
	_t(x.position + Vector2(0, 31), "Back", 20, Color.WHITE, true, x.size.x, 1)
	for i in 2:      # Both navies, the chosen one first.
		var n: String = [nation, "russia" if nation == "usa" else "usa"][i]
		var r := Rect2(x0 + i * w * 0.27, 110, w * 0.27 - 16, size.y - 150)
		draw_rect(r, Color(0.04, 0.085, 0.108))
		_t(r.position + Vector2(18, 34), ("US NAVY" if n == "usa" else "SOVIET NAVY"), 19, Color.WHITE, true)
		var step := (r.size.y - 60) / Career.RANKS.size()
		for k in Career.RANKS.size():
			var ri := Career.RANKS.size() - 1 - k
			var y := r.position.y + 52 + k * step
			var got: bool = xp >= Career.RANKS[ri][0]
			if ri == now: draw_rect(Rect2(r.position.x + 6, y, r.size.x - 12, step - 4), Color(Career.GOLD, 0.14))
			Career.insignia(self, ri, Rect2(r.position.x + 18, y + 4, (step - 12) * 0.62, step - 12), n)
			var c := Color.WHITE if got else Color(0.6, 0.71, 0.75, 0.55)
			_t(Vector2(r.position.x + 30 + (step - 12) * 0.62, y + step * 0.5), Career.title(ri, n), 18, c, ri == now)
			_t(Vector2(r.position.x + 30 + (step - 12) * 0.62, y + step * 0.5 + 20), "%d XP" % Career.RANKS[ri][0], 15, Color(c, c.a * 0.7))
	var mr := Rect2(x0 + w * 0.54, 110, w * 0.46, size.y - 150)
	draw_rect(mr, Color(0.04, 0.085, 0.108))
	_t(mr.position + Vector2(18, 34), "MEDALS   %d of %d" % [d.medals.size(), Career.MEDALS.size()], 19, Color.WHITE, true)
	var ids := Career.MEDALS.keys()
	var cw := (mr.size.x - 36) / 4.0
	var ch := minf((mr.size.y - 240) / 3.0, 210.0)
	for i in ids.size():
		var id: String = ids[i]
		var q := Rect2(mr.position.x + 18 + (i % 4) * cw, mr.position.y + 54 + (i / 4) * ch, cw - 10, ch - 10)
		var has: bool = d.medals.has(id)
		Career.medal(self, id, Rect2(q.position + Vector2(q.size.x / 2 - 30, 6), Vector2(60, ch - 88)), has)
		_t(Vector2(q.position.x, q.end.y - 48), Career.MEDALS[id][0], 17, Color.WHITE if has else Color(0.6, 0.71, 0.75, 0.6), true, q.size.x, 1)
		draw_multiline_string(Hud.FONT, Vector2(q.position.x, q.end.y - 30), Career.MEDALS[id][1], HORIZONTAL_ALIGNMENT_CENTER, q.size.x, 14, 2, Color(0.6, 0.71, 0.75, 0.9 if has else 0.5))
	var sy := mr.position.y + 54 + 3 * ch + 30
	var nums := [["Battles to the end", d.battles], ["Victories", d.wins], ["Ships sunk", d.sunk], ["Aircraft shot down", d.down], ["Missiles stopped", d.stopped]]
	for i in nums.size():
		var nx := mr.position.x + 18 + i * (mr.size.x - 36) / nums.size()
		_t(Vector2(nx, sy + 30), str(nums[i][1]), 30, Color.WHITE, true)
		_t(Vector2(nx, sy + 56), nums[i][0], 15, Color(0.6, 0.71, 0.75))
	_t(Vector2(mr.position.x + 18, mr.end.y - 22), "XP from battles that reach their end. More against Hard or human admirals. Ranks make no ship stronger.", 15, Color(0.6, 0.71, 0.75, 0.8))


func _process(_d: float) -> void:
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _close().has_point(e.position):
		Sfx.play("click", -4.0, 0.0)
		done.call()


func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		done.call()
