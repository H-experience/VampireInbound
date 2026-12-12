extends Control
## Pick a side and a difficulty, then fight.

const WHAT := {"easy": "For your first battles. The enemy is slow and holds back", "normal": "The enemy strikes when it can and spends what it has", "hard": "The enemy reacts at once and spends every point at once"}
## Only what the battle does not show on its own buttons.
const KEYS := [["Right-click", "sail there"], ["Click an enemy", "plan a strike"], ["W A S D", "look around"], ["Wheel", "zoom"], ["Space", "pause"], ["Tab", "speed"], ["H", "damaged ships"], ["Alt", "names"], ["F11", "full screen"]]

const STAY := 9.0
const FADE := 1.6

var _views: Array[Texture2D] = []      ## See _scenes(). Made with qa/reel.gd --clean=1.
var _side := "usa"                   ## Or "random": a battle draws its side, a quick match lets the server choose.
var _level := "easy"
var _hot: Array = []
var _t := 0.0
var _sliders: Sliders
var _units := {}
var _page: Control               ## The arsenal or the last battles, on top of the menu.
var _fought := false             ## There are battles to look at again.
var _edit: LineEdit              ## The new name, while it is being changed.


func _ready() -> void:
	Art.swap = false
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for f in ResourceLoader.list_directory("res://assets/scenes"):
		if f.get_extension() == "webp": _views.append(load("res://assets/scenes/" + f))
	_views.shuffle()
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
	if _edit:
		if e.pressed and e.keycode == KEY_ESCAPE: _named(false)
		return
	if e.pressed and e.keycode in [KEY_ENTER, KEY_KP_ENTER] and not is_instance_valid(_page):
		_start()


func arsenal() -> void:
	var a := Arsenal.new()
	a.side = _side if _side in Data.NATIONS else "usa"
	a.pick = "f14b" if a.side == "usa" else "su33"
	_page = a
	a.done = a.queue_free
	a.z_index = 5
	add_child(a)


## The side to play now: the chosen one, or a random one.
func nation() -> String:
	return _side if _side in Data.NATIONS else ["usa", "russia"][randi() % 2]


## Searches for a stranger for a 1v1, while this player can do anything else.
func quick() -> void:
	if Seek.state != Seek.S.OFF:
		Seek.cancel()
		return
	Sfx.last = {"side": _side, "level": _level}
	Sfx.save()
	Seek.search()


## Two computers fight, and the camera finds the action.
func watch() -> void:
	Battle.config = Director.another("hard")
	Loading.open(get_tree())


func lobby() -> void:
	var a := Lobby.new()
	_page = a
	a.done = a.queue_free
	a.side = nation()
	a.z_index = 5
	add_child(a)


func career() -> void:
	var a := Ranks.new()
	a.nation = _side if _side in Data.NATIONS else "usa"
	_page = a
	a.done = a.queue_free
	a.z_index = 5
	add_child(a)


## Top left: rank, name and how far to the next rank. Opens the career.
func _badge(m: Vector2) -> void:
	var xp := Career.xp()
	var rk := Career.rank_of(xp)
	var n := _side if _side in Data.NATIONS else "usa"
	var r := Rect2(24, 24, 380, 92)
	draw_rect(r, Color(0.1, 0.18, 0.21, 0.94) if r.has_point(m) else Color(0.03, 0.07, 0.09, 0.85))
	draw_rect(r, Color(Career.GOLD, 0.6 if r.has_point(m) else 0.3), false, 2)
	Career.insignia(self, rk, Rect2(r.position + Vector2(12, 10), Vector2(46, 72)), n)
	_txt(r.position + Vector2(74, 32), Career.title(rk, n), 20, Career.GOLD)
	_txt(r.position + Vector2(74, 56), Net.name_, 17, Color(0.85, 0.92, 0.93), 0.0, false)
	var bar := Rect2(r.position + Vector2(74, 68), Vector2(r.size.x - 90, 8))
	draw_rect(bar, Color(1, 1, 1, 0.1))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * Career.progress(xp), bar.size.y)), Career.GOLD)
	var medals: int = Career.data.medals.size()
	var ms := "%d medal%s" % [medals, "" if medals == 1 else "s"]
	if medals: _txt(Vector2(r.end.x - 12 - _wide(ms, false), r.position.y + 56), ms, 17, Color(0.7, 0.8, 0.82), 0.0, false)
	_hot.append([r, career])
	var cn := Rect2(24, 122, _wide("Change name", false) + 20, 28)
	draw_rect(cn, Color(0.1, 0.18, 0.21, 0.94) if cn.has_point(m) else Color(0.03, 0.07, 0.09, 0.7))
	draw_rect(cn, Color(1, 1, 1, 0.3 if cn.has_point(m) else 0.12), false, 1)
	_txt(cn.position + Vector2(10, 20), "Change name", 17, Color(0.85, 0.92, 0.93), 0.0, false)
	_hot.append([cn, rename])


## What others call this player: in quick matches, games with friends and on the ladder.
func rename() -> void:
	if _edit: return
	_edit = LineEdit.new()
	_edit.text = Net.name_
	_edit.max_length = 20
	_edit.add_theme_font_size_override("font_size", 26)
	_edit.size = Vector2(440, 52)
	_edit.text_submitted.connect(func(_t: String) -> void: _named(true))
	add_child(_edit)
	_edit.grab_focus()
	_edit.select_all()


func _named(ok: bool) -> void:
	if not _edit: return
	var n := Orders.text(_edit.text, 20).strip_edges()
	if ok and n:
		Net.name_ = n
		Net.save()
	_edit.queue_free()
	_edit = null


## Top right, always: the best of the 1v1 quick matches, and where this player stands.
func _ladder(m: Vector2) -> void:
	if not Seek.can(): return
	var r := Rect2(size.x - 404, 24, 380, 336)
	draw_rect(r, Color(0.03, 0.07, 0.09, 0.85))
	draw_rect(r, Color(Hud.GOLD, 0.3), false, 2)
	_txt(r.position + Vector2(16, 32), "LADDER  ·  1V1 QUICK MATCH", 18, Hud.GOLD)
	var y := r.position.y + 66
	if not Seek.top_at:
		_txt(Vector2(r.position.x + 16, y), "Asking the server...", 17, Color(0.55, 0.7, 0.72), 0.0, false)
	elif Seek.top.is_empty():
		_txt(Vector2(r.position.x + 16, y), "Nobody yet. Win a quick match", 17, Color(0.7, 0.8, 0.82), 0.0, false)
		_txt(Vector2(r.position.x + 16, y + 24), "and your name is up here", 17, Color(0.7, 0.8, 0.82), 0.0, false)
	for i in Seek.top.size():
		var e: Array = Seek.top[i]
		var mine: bool = Seek.place == i + 1 and e[3] == Seek.ladder_name
		var c := Hud.GOLD if mine else (Color(0.9, 0.95, 0.95) if i < 3 else Color(0.72, 0.82, 0.84))
		if mine: draw_rect(Rect2(r.position.x + 6, y - 19, r.size.x - 12, 25), Color(Hud.GOLD, 0.12))
		_txt(Vector2(r.position.x + 16, y), "%d" % (i + 1), 17, c)
		_txt(Vector2(r.position.x + 50, y), e[3], 17, c, 0.0, i < 3 or mine)
		var g := "%d-%d" % [e[2], e[1] - e[2]]
		_txt(Vector2(r.end.x - 96 - _wide(g, false), y), g, 17, Color(0.5, 0.62, 0.64), 0.0, false)
		var rt := str(e[0])
		_txt(Vector2(r.end.x - 16 - _wide(rt, true), y), rt, 17, c)
		y += 25
	var you := "You: play a quick match to get on it"
	if Seek.place:
		you = "You: #%d  ·  %d  ·  %s%d last match" % [Seek.place, Seek.rating, "+" if Seek.change >= 0 else "", Seek.change]
	elif Seek.rating:
		you = "You: %d, no match yet" % Seek.rating
	draw_line(Vector2(r.position.x + 12, r.end.y - 38), Vector2(r.end.x - 12, r.end.y - 38), Color(1, 1, 1, 0.12), 1.0)
	_txt(Vector2(r.position.x + 16, r.end.y - 13), you, 17, Hud.GOLD if Seek.place else Color(0.7, 0.8, 0.82), 0.0, false)
	if Seek.ladder_name and Seek.ladder_name != Net.name_ and Seek.place:
		var as_ := "as " + Seek.ladder_name
		_txt(Vector2(r.end.x - 16 - _wide(as_, false), r.end.y - 13), as_, 17, Color(0.55, 0.7, 0.72), 0.0, false)


## Over everything while the name is changed.
func _rename_box(m: Vector2) -> void:
	_hot.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0.01, 0.02, 0.7))
	var r := Rect2(size.x / 2 - 260, size.y / 2 - 130, 520, 250)
	draw_rect(r, Color(0.03, 0.07, 0.09, 0.98))
	draw_rect(r, Hud.GOLD, false, 2)
	_txt(r.position + Vector2(0, 44), "YOUR NAME", 26, Hud.GOLD, r.size.x)
	_txt(r.position + Vector2(0, 74), "Others see it in quick matches, games with friends and on the ladder", 15, Color(0.6, 0.75, 0.76), r.size.x, false)
	_edit.position = r.position + Vector2(40, 96)
	for b: Array in [[Rect2(r.position + Vector2(40, 176), Vector2(210, 50)), "Save", func() -> void: _named(true), Color(0.12, 0.42, 0.24)],
			[Rect2(r.position + Vector2(270, 176), Vector2(210, 50)), "Cancel", func() -> void: _named(false), Color(0.16, 0.22, 0.25)]]:
		draw_rect(b[0], b[3].lightened(0.15) if b[0].has_point(m) else b[3])
		draw_rect(b[0], Color(1, 1, 1, 0.4), false, 2)
		_txt(b[0].position + Vector2(0, 33), b[1], 20, Color.WHITE, b[0].size.x)
		_hot.append([b[0], b[2]])


func licenses() -> void:
	var a := Licenses.new()
	_page = a
	a.done = a.queue_free
	a.z_index = 5
	add_child(a)


## Step by step against a small enemy that only fires back once.
func tutorial() -> void:
	Sfx.last = {"side": _side, "level": _level}
	Sfx.save()
	Battle.config = {"nation": nation(), "level": "tutorial", "seed": 7, "mood": "day", "tutorial": true}
	Loading.open(get_tree())


func battles() -> void:
	var a := Battles.new()
	_page = a
	a.done = a.queue_free
	a.z_index = 5
	add_child(a)


func _start() -> void:
	Sfx.last = {"side": _side, "level": _level}
	Sfx.save()
	Battle.config = {"nation": nation(), "level": _level, "seed": 0, "first": true}
	Loading.open(get_tree())


func _txt(p: Vector2, s: String, sz: int, c: Color, w := 0.0, bold := true) -> void:
	var f: Font = Hud.BOLD if bold else Hud.FONT
	var x := p.x + ((w - f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x) / 2 if w else 0.0)
	draw_string(f, Vector2(x, p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)


## Pictures from battles behind it all, one fades into the next and all of them drift.
func _scenes() -> void:
	if _views.is_empty(): return
	var now := int(_t / STAY)
	var age := fmod(_t, STAY)
	for n: int in [now - 1, now] if age < FADE and now else [now]:
		var pic := _views[n % _views.size()]
		var old := age + (now - n) * STAY
		var big := pic.get_size() * maxf(size.x / pic.get_width(), size.y / pic.get_height()) * (1.07 + 0.006 * old)
		var way := Vector2.from_angle(n * 2.4) * 0.028 * size * (old / STAY - 0.6)
		draw_texture_rect(pic, Rect2((size - big) / 2.0 + way, big), false, Color(1, 1, 1, smoothstep(0.0, FADE, old)))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.035, 0.05, 0.32))
	var dark := Color(0.005, 0.02, 0.03, 0.82)
	var none := Color(dark, 0.0)
	draw_polygon([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, 260), Vector2(0, 260)], [dark, dark, none, none])
	draw_polygon([Vector2(0, size.y - 470), Vector2(size.x, size.y - 470), size, Vector2(0, size.y)], [none, none, dark, dark])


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
	_units[k].visible = not _edit      # They are nodes: above the box for the name.
	_units[k].scale = Vector2.ONE * l / Art.meta[n].px


func _draw() -> void:
	_hot.clear()
	var w := size.x
	var h := size.y
	var m := get_local_mouse_position()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.08, 0.115))
	_scenes()
	_txt(Vector2(0, 130), "VAMPIRE INBOUND", 76, Color(0.93, 0.97, 0.96), w)
	_txt(Vector2(0, 172), "You command the carrier group. Your crews do the rest.", 22, Color(0.55, 0.75, 0.75), w, false)
	var cw := 520.0
	var x := w / 2 - cw - 14
	for n: String in ["usa", "russia"]:
		var r := Rect2(x, 222, cw, 470)
		var on := _side == n or _side == "random"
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
	var rr := Rect2(w / 2 - 75, 182, 150, 36)      # On the seam between the two.
	var rand := _side == "random"
	draw_rect(rr, Color(0.3, 0.22, 0.06) if rand else (Color(0.1, 0.16, 0.19) if rr.has_point(m) else Color(0.04, 0.085, 0.11, 0.94)))
	draw_rect(rr, Hud.GOLD if rand else Color(1, 1, 1, 0.22 if rr.has_point(m) else 0.12), false, 2)
	_txt(rr.position + Vector2(0, 25), "RANDOM", 18, Hud.GOLD if rand else Color(0.7, 0.78, 0.8), 150)
	x = w / 2 - 3 * 170 / 2.0 - 10
	for l: String in ["easy", "normal", "hard"]:
		var r := Rect2(x, 716, 170, 54)
		var on := _level == l
		draw_rect(r, Color(0.12, 0.3, 0.3) if on else Color(0.04, 0.085, 0.11, 0.94))
		draw_rect(r, Color(0.4, 1, 0.7) if on else Color(1, 1, 1, 0.22 if r.has_point(m) else 0.1), false, 2)
		_txt(r.position + Vector2(0, 35), l.capitalize(), 21, Color.WHITE if on else Color(0.7, 0.78, 0.8), 170)
		_hot.append([r, func() -> void: _level = l])
		x += 180
	var tu := Rect2(x + 30, 716, 190, 54)
	var glow := 0.0 if _fought else 0.5 + 0.5 * sin(_t * 3.0)      # New players see it first.
	draw_rect(tu, Color(0.3, 0.22, 0.06) if tu.has_point(m) else Color(0.16, 0.12, 0.04, 0.94))
	draw_rect(tu, Color(Hud.GOLD, 0.55 + 0.45 * glow), false, 2 + 2 * glow)
	_txt(tu.position + Vector2(0, 35), "Tutorial", 21, Hud.GOLD, 190)
	var go := Rect2(w / 2 - 180, 818, 360, 74)
	draw_rect(go, Color(0.85, 0.25, 0.16) if go.has_point(m) else Color(0.68, 0.18, 0.12))
	draw_rect(go, Color(1, 0.6, 0.5), false, 3)
	_txt(go.position + Vector2(0, 49), "SET SAIL", 34, Color.WHITE, 360)
	_hot.append([go, _start])
	_hot.append([tu, tutorial])      # After SET SAIL, which tests and clips find by its place.
	_sliders.position = Vector2(w / 2 - 846, 698)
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
	if Seek.open_games and Seek.can():      # Public games that wait for players, see Lobby.
		_txt(mp.position + Vector2(0, 80), "%d open game%s" % [Seek.open_games, "" if Seek.open_games == 1 else "s"], 17, Hud.GOLD, 200)
	_hot.append([mp, lobby])
	var wa := Rect2(w / 2 + 410, 828, 200, 54)
	draw_rect(wa, Color(0.12, 0.24, 0.28) if wa.has_point(m) else Color(0.05, 0.11, 0.14))
	draw_rect(wa, Color(1, 1, 1, 0.25), false, 2)
	_txt(wa.position + Vector2(0, 35), "Watch a battle", 21, Color.WHITE, 200)
	_hot.append([wa, watch])
	if Seek.can():      # Under SET SAIL: the other way to fight.
		var qm := Rect2(w / 2 - 180, 902, 360, 44)
		var on := Seek.state != Seek.S.OFF
		draw_rect(qm, Color(0.3, 0.22, 0.06) if qm.has_point(m) else Color(0.16, 0.12, 0.04, 0.94))
		draw_rect(qm, Color(Hud.GOLD, 0.9 if on else 0.6), false, 2)
		var n := "%d searching" % Seek.searching if Seek.searching else ("%d in 1v1 battles" % Seek.playing if Seek.playing else "against a human")
		_txt(qm.position + Vector2(0, 29), "CANCEL THE SEARCH" if on else "QUICK MATCH 1V1  ·  " + n, 17, Hud.GOLD, 360)
		_hot.append([qm, quick])
	var v := "Version %s" % ProjectSettings.get_setting("application/config/version")
	_txt(Vector2(w - 24 - _wide(v, false), h - 18), v, 17, Color(0.45, 0.58, 0.6), 0.0, false)
	var tu_on := Rect2(x + 30, 716, 190, 54).has_point(m)
	_txt(Vector2(0, 798), "Twelve steps against a small fleet, from the first order to a sunken carrier" if tu_on else WHAT[_level], 18, Color(0.6, 0.75, 0.76), w, false)
	var li := Rect2(16, h - 40, _wide("Licenses", true) + 16, 30)
	_txt(li.position + Vector2(8, 22), "Licenses", 17, Color(0.85, 0.94, 0.94) if li.has_point(m) else Color(0.55, 0.7, 0.72))
	draw_line(li.position + Vector2(8, 26), li.position + Vector2(li.size.x - 8, 26), Color(0.55, 0.7, 0.72, 0.6 if li.has_point(m) else 0.3), 1.0)
	_hot.append([li, licenses])
	_hot.append([rr, func() -> void: _side = "random"])
	_txt(Vector2(li.end.x + 14, h - 18), "Free fan project, not affiliated with or endorsed by any manufacturer, navy or government.", 15, Color(0.42, 0.55, 0.57), 0.0, false)
	_keys(Vector2(w / 2, 1010))
	_badge(m)
	_ladder(m)
	if _edit: _rename_box(m)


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
