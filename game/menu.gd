extends Control
## Pick a side and a difficulty, then fight.

var _side := "usa"
var _level := "normal"
var _hot: Array = []
var _t := 0.0
var _sliders: Sliders
var _units := {}
var _fought := false             ## There are battles to look at again.
static var last := {"side": "usa", "level": "normal"}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_side = last.side
	_level = last.level
	_sliders = Sliders.new()
	add_child(_sliders)
	_fought = not Journal.files().is_empty()
	Sfx.menu_music()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for h: Array in _hot:
			if h[0].has_point(e.position):
				Sfx.play("click", -4.0, 0.0)
				h[1].call()
				return


func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_start()


func arsenal() -> void:
	var a := Arsenal.new()
	a.side = _side
	a.pick = "f14b" if _side == "usa" else "su33"
	a.done = a.queue_free
	a.z_index = 5
	add_child(a)


func battles() -> void:
	var a := Battles.new()
	a.done = a.queue_free
	a.z_index = 5
	add_child(a)


func _start() -> void:
	last = {"side": _side, "level": _level}
	Battle.config = {"nation": _side, "level": _level, "seed": 0}
	get_tree().change_scene_to_file("res://game/battle.tscn")


func _txt(p: Vector2, s: String, sz: int, c: Color, w := 0.0, bold := true) -> void:
	var f: Font = Hud.BOLD if bold else Hud.FONT
	var x := p.x + ((w - f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x) / 2 if w else 0.0)
	draw_string(f, Vector2(x, p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)


## The picture of a unit as its own node, because it needs the team colours.
func _unit(n: String, team: int, p: Vector2, dir: float, l: float) -> void:
	var k := "%s%d" % [n, team]
	if not _units.has(k):
		var s := Sprite2D.new()
		s.material = Art.material(team)
		s.texture = Art.tex[n]
		s.region_enabled = true
		s.region_rect = Art.frame(n, dir)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(s)
		_units[k] = s
	_units[k].position = p
	_units[k].scale = Vector2.ONE * l / Art.meta[n].px


func _draw() -> void:
	_hot.clear()
	var w := size.x
	var h := size.y
	var m := get_local_mouse_position()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.08, 0.115))
	# A radar sweep behind it all.
	var c := Vector2(w / 2, h * 0.52)
	for i in range(1, 7):
		draw_arc(c, i * h * 0.15, 0, TAU, 96, Color(0.2, 0.6, 0.55, 0.14), 2)
	for i in 40:
		var a := _t * 0.6 - i * 0.012
		draw_line(c, c + Vector2.from_angle(a) * h * 0.9, Color(0.3, 1, 0.75, 0.10 * (1.0 - i / 40.0)), 10)
	for i in 14:
		var p := c + Vector2.from_angle(i * 2.399) * h * (0.18 + 0.05 * (i * 7 % 13))
		var age := fposmod(_t * 0.6 - (p - c).angle(), TAU) / TAU
		draw_circle(p, 5, Color(1, 0.4, 0.3, 0.8 * pow(1.0 - age, 2.0)))
	_txt(Vector2(0, 130), "VAMPIRE INBOUND", 76, Color(0.93, 0.97, 0.96), w)
	_txt(Vector2(0, 172), "You command the carrier group. Your crews do the rest.", 22, Color(0.55, 0.75, 0.75), w, false)
	var cw := 520.0
	var x := w / 2 - cw - 14
	for n: String in ["usa", "russia"]:
		var r := Rect2(x, 222, cw, 470)
		var on := _side == n
		var tc: Color = Color(0.3, 0.6, 1) if n == "usa" else Color(1, 0.35, 0.28)
		draw_rect(r, Color(tc.darkened(0.78), 0.96) if on else Color(0.04, 0.085, 0.11, 0.94))
		draw_rect(r, tc if on else Color(1, 1, 1, 0.22 if r.has_point(m) else 0.1), false, 3)
		_txt(r.position + Vector2(0, 50), Data.NATIONS[n].name.to_upper(), 34, Color.WHITE if on else Color(0.7, 0.78, 0.8), cw)
		_txt(r.position + Vector2(0, 80), "Waves of jets and a deep missile shield" if n == "usa" else "Giant missiles that each tear a hole", 18, Color(0.7, 0.8, 0.83), cw, false)
		var team := 0 if n == "usa" else 1
		_unit(Data.NATIONS[n].carrier, team, r.position + Vector2(cw / 2, 160), 0.0 if team == 0 else PI, 430)
		_unit(Data.NATIONS[n].escorts[0], team, r.position + Vector2(cw / 2 - 110, 262), 0.0 if team == 0 else PI, 240)
		_unit(Data.NATIONS[n].escorts[1], team, r.position + Vector2(cw / 2 + 140, 262), 0.0 if team == 0 else PI, 190)
		var js := ["f14b", "fa18c", "e2c"] if n == "usa" else ["su33", "tu22m3", "ka31"]
		for i in 3:
			Art.draw_icon(self, js[i], team, Rect2(r.position + Vector2(cw * (0.2 + 0.3 * i) - 78, 296), Vector2(156, 108)))
			_txt(r.position + Vector2(cw * (0.2 + 0.3 * i) - 80, 420), Data.PLANES[js[i]].name, 16, Color(0.82, 0.88, 0.9), 160, false)
		_txt(r.position + Vector2(0, 450), "Harpoon, Phoenix, SM-2, Los Angeles submarines" if n == "usa" else "Granit, Moskit, Kh-22, Oscar II submarines", 16, tc.lightened(0.4), cw)
		_hot.append([r, func() -> void: _side = n])
		x += cw + 28
	x = w / 2 - 3 * 170 / 2.0 - 10
	for l: String in ["easy", "normal", "hard"]:
		var r := Rect2(x, 722, 170, 54)
		var on := _level == l
		draw_rect(r, Color(0.12, 0.3, 0.3) if on else Color(0.04, 0.085, 0.11, 0.94))
		draw_rect(r, Color(0.4, 1, 0.7) if on else Color(1, 1, 1, 0.22 if r.has_point(m) else 0.1), false, 2)
		_txt(r.position + Vector2(0, 35), l.capitalize(), 21, Color.WHITE if on else Color(0.7, 0.78, 0.8), 170)
		_hot.append([r, func() -> void: _level = l])
		x += 180
	var go := Rect2(w / 2 - 180, 806, 360, 78)
	draw_rect(go, Color(0.85, 0.25, 0.16) if go.has_point(m) else Color(0.68, 0.18, 0.12))
	draw_rect(go, Color(1, 0.6, 0.5), false, 3)
	_txt(go.position + Vector2(0, 51), "SET SAIL", 34, Color.WHITE, 360)
	_hot.append([go, _start])
	_sliders.position = Vector2(w / 2 - 640, 780)
	if _fought:
		var lb := Rect2(w / 2 + 410, 818, 200, 54)
		draw_rect(lb, Color(0.12, 0.24, 0.28) if lb.has_point(m) else Color(0.05, 0.11, 0.14))
		draw_rect(lb, Color(1, 1, 1, 0.25), false, 2)
		_txt(lb.position + Vector2(0, 35), "Last battles", 21, Color.WHITE, 200)
		_hot.append([lb, battles])
	var ar := Rect2(w / 2 + 200, 818, 200, 54)
	draw_rect(ar, Color(0.12, 0.24, 0.28) if ar.has_point(m) else Color(0.05, 0.11, 0.14))
	draw_rect(ar, Color(1, 1, 1, 0.25), false, 2)
	_txt(ar.position + Vector2(0, 35), "Arsenal", 21, Color.WHITE, 200)
	_hot.append([ar, arsenal])
	_txt(Vector2(0, 930), "Right-click: move the fleet     Click an enemy: aim the strike     Q E R: fire 25, 50, 100%     Wheel: zoom     M: whole map     Alt: names     L: kill log     Space: pause", 17, Color(0.5, 0.65, 0.68), w, false)
	_txt(Vector2(0, 958), "W A S D: camera     F: find the fleet     V: last alarm     G: submarines hunt or guard     Tab: game speed     F11: full screen", 17, Color(0.5, 0.65, 0.68), w, false)
