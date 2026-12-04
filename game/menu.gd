extends Control
## Pick a side and a difficulty, then fight.

const WHAT := {"easy": "For your first battles. The enemy is slow and holds back", "normal": "The enemy strikes when it can and spends what it has", "hard": "The enemy reacts at once and spends every point at once"}
## Only what the battle does not show on its own buttons.
const KEYS := [["Right-click", "sail there"], ["Click an enemy", "plan a strike"], ["W A S D", "look around"], ["Wheel", "zoom"], ["Space", "pause"], ["Tab", "speed"], ["H", "damaged ships"], ["Alt", "names"], ["F11", "full screen"]]

var _side := "usa"
var _level := "easy"
var _hot: Array = []
var _t := 0.0
var _sliders: Sliders
var _units := {}
var _page: Control               ## The arsenal or the last battles, on top of the menu.
var _fought := false             ## There are battles to look at again.


func _ready() -> void:
	Art.swap = false
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_side = Sfx.last.side
	_level = Sfx.last.level
	_sliders = Sliders.new()
	add_child(_sliders)
	_fought = not Journal.files().is_empty()
	Sfx.menu_music()
	if Net.link: lobby()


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
	if e.pressed and e.keycode in [KEY_ENTER, KEY_KP_ENTER] and not is_instance_valid(_page):
		_start()


func arsenal() -> void:
	var a := Arsenal.new()
	a.side = _side
	a.pick = "f14b" if _side == "usa" else "su33"
	_page = a
	a.done = a.queue_free
	a.z_index = 5
	add_child(a)


## Two computers fight, and the camera finds the action.
func watch() -> void:
	Battle.config = Director.another("hard")
	Loading.open(get_tree())


func lobby() -> void:
	var a := Lobby.new()
	_page = a
	a.done = a.queue_free
	a.side = _side
	a.z_index = 5
	add_child(a)


func battles() -> void:
	var a := Battles.new()
	_page = a
	a.done = a.queue_free
	a.z_index = 5
	add_child(a)


func _start() -> void:
	Sfx.last = {"side": _side, "level": _level}
	Sfx.save()
	Battle.config = {"nation": _side, "level": _level, "seed": 0, "first": true}
	Loading.open(get_tree())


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
		draw_circle(p, 5, Color(Art.TEAM[int(_side == "usa")].lightened(0.15), 0.8 * pow(1.0 - age, 2.0)))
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
		var r := Rect2(x, 716, 170, 54)
		var on := _level == l
		draw_rect(r, Color(0.12, 0.3, 0.3) if on else Color(0.04, 0.085, 0.11, 0.94))
		draw_rect(r, Color(0.4, 1, 0.7) if on else Color(1, 1, 1, 0.22 if r.has_point(m) else 0.1), false, 2)
		_txt(r.position + Vector2(0, 35), l.capitalize(), 21, Color.WHITE if on else Color(0.7, 0.78, 0.8), 170)
		_hot.append([r, func() -> void: _level = l])
		x += 180
	var go := Rect2(w / 2 - 180, 818, 360, 74)
	draw_rect(go, Color(0.85, 0.25, 0.16) if go.has_point(m) else Color(0.68, 0.18, 0.12))
	draw_rect(go, Color(1, 0.6, 0.5), false, 3)
	_txt(go.position + Vector2(0, 49), "SET SAIL", 34, Color.WHITE, 360)
	_hot.append([go, _start])
	_sliders.position = Vector2(w / 2 - 846, 728)
	if _fought:
		var lb := Rect2(w / 2 + 620, 828, 200, 54)
		draw_rect(lb, Color(0.12, 0.24, 0.28) if lb.has_point(m) else Color(0.05, 0.11, 0.14))
		draw_rect(lb, Color(1, 1, 1, 0.25), false, 2)
		_txt(lb.position + Vector2(0, 35), "Last battles", 21, Color.WHITE, 200)
		_hot.append([lb, battles])
	var ar := Rect2(w / 2 + 200, 828, 200, 54)
	draw_rect(ar, Color(0.12, 0.24, 0.28) if ar.has_point(m) else Color(0.05, 0.11, 0.14))
	draw_rect(ar, Color(1, 1, 1, 0.25), false, 2)
	_txt(ar.position + Vector2(0, 35), "Arsenal", 21, Color.WHITE, 200)
	_hot.append([ar, arsenal])
	var mp := Rect2(w / 2 - 400, 828, 200, 54)
	draw_rect(mp, Color(0.12, 0.24, 0.28) if mp.has_point(m) else Color(0.05, 0.11, 0.14))
	draw_rect(mp, Color(1, 1, 1, 0.25), false, 2)
	_txt(mp.position + Vector2(0, 35), "Multiplayer", 21, Color.WHITE, 200)
	_hot.append([mp, lobby])
	var wa := Rect2(w / 2 + 410, 828, 200, 54)
	draw_rect(wa, Color(0.12, 0.24, 0.28) if wa.has_point(m) else Color(0.05, 0.11, 0.14))
	draw_rect(wa, Color(1, 1, 1, 0.25), false, 2)
	_txt(wa.position + Vector2(0, 35), "Watch a battle", 21, Color.WHITE, 200)
	_hot.append([wa, watch])
	var v := "Version %s" % ProjectSettings.get_setting("application/config/version")
	_txt(Vector2(w - 24 - _wide(v, false), h - 18), v, 17, Color(0.45, 0.58, 0.6), 0.0, false)
	_txt(Vector2(0, 798), WHAT[_level], 18, Color(0.6, 0.75, 0.76), w, false)
	_keys(Vector2(w / 2, 978))


## The keys, as they are drawn in the battle.
func _keys(p: Vector2) -> void:
	var wide := -30.0
	for k: Array in KEYS: wide += _wide(k[0], true) + 14 + 8 + _wide(k[1], false) + 30
	var x := p.x - wide / 2
	for k: Array in KEYS:
		var r := Rect2(x, p.y - 18, _wide(k[0], true) + 14, 25)
		draw_rect(r, Color(0.03, 0.06, 0.08, 0.9))
		draw_rect(r, Color(0.6, 0.8, 0.8, 0.45), false, 1.0)
		_txt(Vector2(x + 7, p.y), k[0], 17, Color(0.85, 0.94, 0.94))
		_txt(Vector2(r.end.x + 8, p.y), k[1], 17, Color(0.6, 0.75, 0.77), 0.0, false)
		x += r.size.x + 8 + _wide(k[1], false) + 30


func _wide(s: String, bold: bool) -> float:
	return (Hud.BOLD if bold else Hud.FONT).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
