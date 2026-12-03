class_name Hud
extends Control
## The command panel. Everything is drawn fresh each frame; every button registers the area it was drawn in.

const FONT := preload("res://assets/fonts/DejaVuSansCondensed.ttf")
const BOLD := preload("res://assets/fonts/DejaVuSansCondensed-Bold.ttf")
const INK := Color(0.82, 0.9, 0.92)
const DIM := Color(0.5, 0.62, 0.66)
const GREEN := Color(0.4, 1.0, 0.62)
const GOLD := Color(1.0, 0.82, 0.38)
const ROLE := [Color(0.45, 0.8, 1.0), Color(0.45, 0.95, 0.6), Color(1.0, 0.55, 0.35)]

var b: Battle
var menu := false
var over := -1.0
var mouse := Vector2(-99, -99)
var _hot: Array = []          ## [rect, left click, right click, tip]
var _pings: Array = []
var _split := -1              ## Which divider of the air plan is being dragged.
var _bar := Rect2()
var _map := Rect2()
var _on_map := false
var _press := {}              ## Buttons that were just pressed, for a short flash.
var _plans := {}
var _plan_at := -99.0
var _air_set: Array = []
var _sliders := Sliders.new()
var _ship_pic := Node2D.new()  ## The picked ship in the damage panel, with its own material so it shows fire and water.
var _pic_of := -1
var salvo := {}                ## What the planner would do now.
var _guns: Array = []
var log_open := false
var _log_from := 0             ## How far the log is scrolled back.
var _log_at := Rect2()
var _slide := {}               ## The bar being dragged: {rect, key, n, per}
const MARK := {"radar": "RADAR", "power": "POWER", "engine": "ENG", "sam0": "SAM", "sam1": "SAM", "asm": "SSM", "gun": "GUN", "ciws": "CIWS", "control": "DC", "cats": "CATS", "wires": "WIRES", "rudder": "STEER", "hangar": "HANG", "sonar": "SONAR", "tubes": "TORP", "tanks": "TANKS"}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_PASS
	var steel := ColorRect.new()
	steel.show_behind_parent = true
	steel.mouse_filter = MOUSE_FILTER_IGNORE
	steel.material = ShaderMaterial.new()
	steel.material.shader = preload("res://shaders/steel.gdshader")
	steel.set_anchors_preset(PRESET_BOTTOM_WIDE)
	steel.offset_top = -Battle.BOTTOM
	steel.resized.connect(func() -> void: steel.material.set_shader_parameter("size", steel.size))
	add_child(steel)
	_sliders.visible = false
	add_child(_sliders)
	_ship_pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ship_pic.draw.connect(func() -> void:
		if b.picked: Art.draw(_ship_pic, b.picked.type, Vector2.ZERO, 0.0, 600.0))
	add_child(_ship_pic)


func ping(p: Vector2, c: Color) -> void:
	_pings.append([p, c, 0.0])


func _process(delta: float) -> void:
	for p: Array in _pings:
		p[2] += delta
	_pings = _pings.filter(func(p: Array) -> bool: return p[2] < 2.4)
	for k: String in _press.keys():
		_press[k] -= delta
		if _press[k] <= 0.0:
			_press.erase(k)
	if over >= 0.0:
		over += delta
	if not b.frozen_hud:
		mouse = get_local_mouse_position()
	if b.now - _plan_at > 0.2 or b.now < _plan_at or b.paused:
		_plan_at = b.now
		_plans.clear()
		if b.target and b.me.alive:
			for pct: int in [25, 50, 100]:
				_plans[pct] = b.sim.plan_strike(b.me, b.target, pct)
		_replan()
	_sliders.visible = menu and over < 0.0
	queue_redraw()


func _replan() -> void:
	salvo = {}
	_guns = []
	if b.planning and b.me.alive:
		_guns = b.sim.shooters(b.me, b.aim)
		salvo = b.sim.plan_salvo(b.me, b.aim, b.fire, b.together, b.escort)


func _set_fire(key: String, n: int, most: int) -> void:
	if n >= most: b.fire.erase(key)
	else: b.fire[key] = maxi(0, n)
	_replan()


func _drag_fire(at: Vector2) -> void:
	var q: Rect2 = _slide.rect
	var part := clampf((at.x - q.position.x) / q.size.x, 0.0, 1.0)
	_set_fire(_slide.key, roundi(part * _slide.n / float(_slide.per)) * int(_slide.per), _slide.n)


func _gui_input(e: InputEvent) -> void:
	if b.frozen_hud:
		return
	if e is InputEventMouseButton:
		if log_open and _log_at.has_point(e.position) and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if e.pressed: _log_from = maxi(0, _log_from + (3 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -3))
			accept_event()
			return
		if not e.pressed:
			if _split >= 0:
				_send_air()
			_split = -1
			_slide = {}
			_on_map = false
			return
		if e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if _bar.grow(10).has_point(e.position) and e.button_index == MOUSE_BUTTON_LEFT and not menu:
				var x: float = (e.position.x - _bar.position.x) / _bar.size.x * 100.0
				var air := _air()
				_split = 0 if absf(x - air[0]) <= absf(x - air[0] - air[1]) else 1
				if air[1] == 0:
					_split = 0 if x < air[0] else 1
				_drag_air(e.position)
				accept_event()
				return
			if _map.has_point(e.position) and not menu:
				var p := _from_map(e.position)
				if e.button_index == MOUSE_BUTTON_LEFT:
					_on_map = true
					b.look_at_map(p)
				else:
					b.set_marker(p)
				accept_event()
				return
			for i in range(_hot.size() - 1, -1, -1):
				if _hot[i][0].has_point(e.position):
					var f: Callable = _hot[i][1 if e.button_index == MOUSE_BUTTON_LEFT else 2]
					if f.is_valid():
						f.call()
					accept_event()
					return
			if e.position.y > size.y - Battle.BOTTOM or menu or over > 2.0:
				accept_event()
	elif e is InputEventMouseMotion:
		if _split >= 0:
			_drag_air(e.position)
			accept_event()
		elif _slide:
			_drag_fire(e.position)
			accept_event()
		elif _on_map:
			b.look_at_map(_from_map(e.position))
			accept_event()


func _air() -> Array:
	return _air_set if _split >= 0 and _air_set else b.me.air


func _drag_air(p: Vector2) -> void:
	var x := clampi(roundi((p.x - _bar.position.x) / _bar.size.x * 20.0) * 5, 0, 100)
	var a: Array = b.me.air.duplicate() if _air_set.is_empty() else _air_set
	if _split == 0:
		var second: int = maxi(x, a[0] + a[1])
		_air_set = [x, second - x, 100 - second]
	else:
		var first: int = mini(x, a[0])
		_air_set = [first, x - first, 100 - x]


func _send_air() -> void:
	if _air_set:
		b.order({"t": "air", "scout": _air_set[0], "defend": _air_set[1]})
		Sfx.play("click", -4.0, 0.0)
	_air_set = []


func _from_map(p: Vector2) -> Vector2:
	return ((p - _map.position) / _map.size).clamp(Vector2.ZERO, Vector2.ONE) * Battle.SIZE


func _to_map(p: Vector2) -> Vector2:
	return _map.position + (p / Battle.SIZE) * _map.size


# ---------------------------------------------------------------- pieces

func txt(p: Vector2, s: String, sz := 15, c := INK, f: Font = FONT, align := 0, w := 0.0) -> void:
	var x := p.x
	if align:
		var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		x += (w - tw) * (0.5 if align == 1 else 1.0)
	draw_string(f, Vector2(x, p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)


func plate(r: Rect2, c := Color(0.07, 0.115, 0.135), light := 0.12) -> void:
	draw_rect(r, c)
	draw_line(r.position, r.position + Vector2(r.size.x, 0), Color(1, 1, 1, light), 2)
	draw_line(r.position, r.position + Vector2(0, r.size.y), Color(1, 1, 1, light * 0.6), 2)
	draw_line(r.end, r.end - Vector2(r.size.x, 0), Color(0, 0, 0, 0.5), 2)
	draw_line(r.end, r.end - Vector2(0, r.size.y), Color(0, 0, 0, 0.5), 2)


func button(id: String, r: Rect2, c: Color, on: bool, can: bool, left: Callable, right := Callable(), tip := "") -> void:
	var hover := r.has_point(mouse)
	var base := c.darkened(0.72 if not on else 0.45)
	if not can:
		base = Color(0.085, 0.1, 0.11)
	elif hover:
		base = base.lightened(0.1)
	if _press.has(id):
		base = base.lerp(Color.WHITE, _press[id] * 3.0)
	plate(r, base, 0.2 if can else 0.06)
	if on:
		draw_rect(r.grow(-1), c, false, 2.5)
	_hot.append([r, func() -> void:
		_press[id] = 0.15
		left.call(), right, tip])


func _draw() -> void:
	_hot.clear()
	var w := size.x
	var h := size.y
	var y := h - Battle.BOTTOM
	var x := 10.0
	_minimap(Rect2(x, y + 14, 366, 220 - 2))
	x += 376
	# The four panels share the remaining width.
	var left := w - x - 10
	var ws := [0.235, 0.225, 0.315, 0.225]
	var panels := [_fleet, _airplan, _shop, _strike]
	for i in 4:
		var pw: float = left * ws[i] - 8
		var r := Rect2(x, y + 14, pw, Battle.BOTTOM - 22)
		draw_rect(r.grow(2), Color(0, 0, 0, 0.45))
		plate(r, Color(0.05, 0.083, 0.1))
		panels[i].call(r.grow(-10))
		x += pw + 8
	_top(w)
	_feed(y)
	_hint(w, y)
	_banner(w)
	_damage_panel(w, y)
	_planner(w, y)
	_kill_log(w, y)
	_tips()
	if over >= 0.0:
		_end(w, h)
	elif menu:
		_menu(w, h)


func _minimap(r: Rect2) -> void:
	_map = r
	plate(r.grow(3), Color(0.12, 0.18, 0.2))
	draw_rect(r, Color(0.02, 0.07, 0.1))
	var a := b.sim.sensors(b.me.team)
	var k := r.size.x / Sim.W
	for i in range(0, a.size(), 5):
		_clipped_circle(r, r.position + Vector2(a[i], a[i + 1]) * k, a[i + 2] * k, Color(0.12, 0.3, 0.34, 0.35))
	for z: Dictionary in b.sim.zones:
		draw_arc(_to_map(b.pos(z.x, z.y)), Sim.ZONE_R * k, 0, TAU, 24, Color(0.6, 0.7, 0.7, 0.6) if z.owner < 0 else Art.TEAM[z.owner], 2.0)
	for m in b.sim.missiles:
		if m.kind == 0 and b._can_see(m):
			draw_rect(Rect2(_to_map(b.pos(m.x, m.y)) - Vector2.ONE, Vector2(2.5, 2.5)), Color(1, 0.9, 0.4) if m.team == b.me.team else Color(1, 0.35, 0.8))
	for p in b.sim.planes:
		if (p.st == Sim.P.AIR or p.st == Sim.P.HOME) and (p.team == b.me.team or b.sim.visible(p)):
			var q := _to_map(b.pos(p.x, p.y))
			if r.has_point(q):
				draw_rect(Rect2(q - Vector2.ONE, Vector2(2.5, 2.5)), Art.TEAM[p.team].lightened(0.45))
	for s in b.sim.ships:
		var mine := s.team == b.me.team
		if not mine and not b.sim.known(s):
			continue
		var q := _to_map(b.pos(s.x, s.y) if mine or b.sim.visible(s) else b.pos(s.lx, s.ly))
		var e := 4.5 if s.slot < 0 else 3.0
		draw_rect(Rect2(q - Vector2(e, e), Vector2(e, e) * 2), Color(Art.TEAM[s.team], 1.0 if mine or b.sim.visible(s) else 0.5))
		if s.slot < 0:
			draw_rect(Rect2(q - Vector2(e, e), Vector2(e, e) * 2), Color.WHITE, false, 1)
	for s in b.sim.subs:
		var mine := s.team == b.me.team
		if not mine and b.sim.tick - s.seen > Deep.LOST and not b.reveal:
			continue
		var q := _to_map(b.pos(s.x, s.y) if mine or b.sim.visible(s) else b.pos(s.lx, s.ly))
		var c := Color(Art.TEAM[s.team].lightened(0.25), 1.0 if mine or b.sim.visible(s) else 0.55)
		draw_line(q - Vector2(5, 0), q + Vector2(5, 0), Color(1, 1, 1, c.a), 1.5)
		draw_colored_polygon(PackedVector2Array([q + Vector2(-4, 1), q + Vector2(4, 1), q + Vector2(2, 4.5), q + Vector2(-2, 4.5)]), c)
	for t in b.sim.torps:
		if b.depths.shows(t):
			draw_rect(Rect2(_to_map(b.pos(t.x, t.y)) - Vector2.ONE, Vector2(2.5, 2.5)), Color(0.6, 1, 0.95) if t.team == b.me.team else Color(1, 0.35, 0.3))
	for p: Array in _pings:
		draw_arc(_to_map(p[0]), 4 + 22 * fmod(p[2], 0.8) / 0.8, 0, TAU, 20, Color(p[1], 1.0 - p[2] / 2.4), 2.0)
	var vp := Vector2(size.x, size.y - Battle.BOTTOM) / b.cam.zoom.x
	var c := b.cam.position - Vector2(0, Battle.BOTTOM / 2 / b.cam.zoom.x)
	var v := Rect2(_to_map(c - vp / 2), vp / Battle.SIZE * r.size).intersection(r)
	draw_rect(v, Color(1, 1, 1, 0.85), false, 1.5)


func _clipped_circle(r: Rect2, c: Vector2, rad: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		pts.append((c + Vector2.from_angle(i * TAU / 24) * rad).clamp(r.position, r.end))
	if Geometry2D.triangulate_polygon(pts).size() > 0:
		draw_colored_polygon(pts, col)


func _fleet(r: Rect2) -> void:
	txt(r.position + Vector2(0, 14), "FLEET", 15, GREEN, BOLD)
	txt(r.position + Vector2(0, 14), "right-click the sea to move", 13, DIM, FONT, 2, r.size.x)
	var names := [["Hunt silently", "Z", "Radars off. The enemy sees you at half the distance. If you are found, the radars come on by themselves."],
		["Fight", "X", "Radars on. You see far and stop missiles early, but you are easier to find."],
		["Fall back", "C", "The fleet sails home, where launchers reload four times as fast and ships are repaired."]]
	var cols := [Color(0.4, 0.75, 1.0), Color(1.0, 0.55, 0.35), Color(0.95, 0.85, 0.45)]
	var bw := (r.size.x - 8) / 3
	for i in 3:
		var q := Rect2(r.position.x + i * (bw + 4), r.position.y + 22, bw, 46)
		button("st%d" % i, q, cols[i], b.me.stance == i, true, func() -> void:
			b.order({"t": "stance", "v": i})
			Sfx.play("click", -4.0, 0.0), Callable(), names[i][2])
		txt(q.position + Vector2(0, 21), names[i][0], 14, Color.WHITE if b.me.stance == i else INK, BOLD, 1, bw)
		txt(q.position + Vector2(0, 38), names[i][1], 12, DIM, FONT, 1, bw)
	var y := r.position.y + 86
	var subs := b.me.subs.size()
	var rows := b.me.ships.size() + (subs + 1.2 if subs else 0.0)
	var step := minf(19.0, (r.end.y - y + 8) / maxf(rows, 1))
	for s in b.me.ships:
		var line := Rect2(r.position.x, y - step + 5, r.size.x, step)
		if s == b.picked or line.has_point(mouse):
			draw_rect(line, Color(1, 1, 1, 0.07))
		txt(Vector2(r.position.x, y), s.name.trim_prefix("USS "), 13, INK if s.slot >= 0 else GOLD)
		var bx := r.position.x + r.size.x * 0.5
		var cw := r.size.x * 0.2 / s.hull.n
		for i in s.hull.n:      # The ship from stern to bow: grey is fine, blue is water, orange is fire, yellow is broken.
			draw_rect(Rect2(bx + (s.hull.n - 1 - i) * cw, y - 9, cw - 1, 8), _cell_colour(s.hull, i))
		if s.asm_max:
			txt(Vector2(r.position.x, y), "%d/%d" % [s.asm_n, s.asm_max], 13, ROLE[2] if s.asm_n else DIM, FONT, 2, r.size.x * 0.85)
		var sam := 0
		for g: Array in s.sams:
			sam += g[1]
		txt(Vector2(r.position.x, y), str(sam), 13, Color(0.6, 0.85, 1.0) if sam > 10 else Color(1, 0.4, 0.3), FONT, 2, r.size.x)
		_hot.append([line, func() -> void:
			b.picked = s
			b.look_at_map(b.pos(s.x, s.y)), Callable(), "%s, %s\nOrange: %s left. Blue: air defence missiles left.\nThe strip is the ship from stern to bow: blue is water, orange is fire, yellow is something broken.\nClick to look after her: her crew works three times as fast." % [Data.label(s.type), Data.SHIPS[s.type].role.to_lower(), Data.WEAPONS[s.asm].name if s.asm else "no anti-ship missiles"]])
		y += step
	if subs == 0:
		return
	# Submarines only get one order, for all of them.
	y += step * 0.2
	txt(Vector2(r.position.x, y), "SUBMARINES  G", 12, Color(0.6, 1.0, 0.9), BOLD)
	for i in 2:
		var q := Rect2(r.position.x + r.size.x * (0.5 + 0.25 * i), y - step + 5, r.size.x * 0.25 - 3, step - 2)
		var on: bool = b.me.hunt == (i == 0)
		button("sub%d" % i, q, Color(0.3, 0.85, 0.8), on, true, b.hunt.bind(i == 0), Callable(), ["They leave on their own, look for the enemy and fire torpedoes, at the carrier if they find it.\nNobody sees them until they fire or somebody hears them.", "They stay around your carrier and fire at everything that comes close, also at submarines."][i])
		txt(q.position + Vector2(0, q.size.y * 0.5 + 4), ["HUNT", "GUARD"][i], 12, Color.WHITE if on else DIM, BOLD, 1, q.size.x)
	y += step
	for s: Sim.Sub in b.me.subs:
		var line := Rect2(r.position.x, y - step + 5, r.size.x, step)
		if s == b.picked or line.has_point(mouse):
			draw_rect(line, Color(1, 1, 1, 0.07))
		txt(Vector2(r.position.x, y), s.name.trim_prefix("USS "), 13, Color(0.75, 1.0, 0.95))
		var what := "damaged" if s.wound else ("heard!" if b.sim.visible(s) else ("getting away" if b.sim.tick < s.away_until else ("reloading" if s.torps == 0 else "hidden")))
		what = "surfaced!" if s.up else what
		txt(Vector2(r.position.x + r.size.x * 0.3, y), what, 12, Color(1, 0.6, 0.4) if s.wound or b.sim.visible(s) else DIM)
		var cw := r.size.x * 0.17 / s.hull.n
		for i in s.hull.n:
			draw_rect(Rect2(r.position.x + r.size.x * 0.53 + (s.hull.n - 1 - i) * cw, y - 9, cw - 1, 8), _cell_colour(s.hull, i))
		txt(Vector2(r.position.x, y), "%d/%d" % [s.asm_n, s.asm_max], 13, ROLE[2] if s.asm_n else DIM, FONT, 2, r.size.x * 0.85)
		txt(Vector2(r.position.x, y), str(s.torps), 13, Color(0.5, 1.0, 0.9) if s.torps else DIM, FONT, 2, r.size.x)
		_hot.append([line, func() -> void:
			b.picked = s
			b.planning = false
			b.look_at_map(b.pos(s.x, s.y)), Callable(), "%s, %s\nOrange: %s left, they are part of your strikes. Green: torpedoes ready to fire.\nFiring missiles shows everybody where it is.\nClick to look after it: the crew works three times as fast." % [Data.label(s.type), Data.SHIPS[s.type].role.to_lower(), Data.WEAPONS[s.asm].name]])
		y += step


func _cell_colour(h: Hull, i: int) -> Color:
	var c := Color(0.36, 0.5, 0.5)
	for p in h.parts:
		if p.cell == i and p.broken > 0:
			c = Color(0.95, 0.8, 0.3) if not p.wreck else Color(0.75, 0.3, 0.25)
	if h.water[i] > 6000:
		c = c.lerp(Color(0.2, 0.55, 1.0), clampf(h.water[i] / 50000.0, 0.45, 1.0))
	if h.fire[i] > 0:
		c = Color(1, 0.45 + 0.2 * sin(b.now * 9.0 + i), 0.12)
	return c


## The ship the admiral looks after, cut open: water, fire, what is broken and where the crew is.
func _damage_panel(w: float, y: float) -> void:
	var s := b.picked
	_ship_pic.visible = s != null and s.team == b.me.team and not menu and over < 0.0
	if not _ship_pic.visible:
		return
	var h := s.hull
	var r := Rect2(w - 668, y - 350, 658, 342)
	draw_rect(r, Color(0.025, 0.06, 0.08, 0.93))
	draw_rect(r, Color(0.35, 0.6, 0.62), false, 1.5)
	_hot.append([r, func() -> void: pass, Callable(), ""])
	txt(r.position + Vector2(16, 28), s.name, 20, Color.WHITE, BOLD)
	txt(r.position + Vector2(16, 48), Data.label(s.type), 13, DIM)
	var close := Rect2(r.end.x - 38, r.position.y + 8, 30, 28)
	button("close", close, Color(0.5, 0.7, 0.75), false, true, func() -> void: b.picked = null, Callable(), "Leave her to her crew.")
	txt(close.position + Vector2(0, 20), "X", 15, INK, BOLD, 1, 30)
	var state := h.doing if h.doing else "All well"
	var bad := h.hopeless > 4
	txt(r.position + Vector2(230, 28), "May abandon ship: " + h.reason if bad and h.reason else state, 15 if bad else 16, Color(1, 0.45, 0.35) if bad else (GOLD if h.doing else GREEN), BOLD)
	var facts := PackedStringArray()
	if h.boat: facts.append("at the surface" if s.up else "under pressure, water comes in fast" if h.flooded() > 2 else "submerged")
	if absi(h.list) >= 10: facts.append("leans %d° to %s" % [absi(h.list) / 10, "starboard" if h.list > 0 else "port"])
	if h.flooded() > 2: facts.append("%d t of water" % (int(Data.SHIPS[s.type].tons) * h.total_water() / Hull.FULL / 10 * 10))
	if h.crew < 990: facts.append("crew %d%%" % (h.crew / 10))
	if h.works("power") == 0: facts.append("no electricity")
	txt(r.position + Vector2(230, 48), ", ".join(facts), 14, INK)
	# The ship itself, bow to the right.
	if _pic_of != s.id:
		_pic_of = s.id
		_ship_pic.material = Art.material(s.team)
		var half: float = Art.meta[s.type].px / 2.0
		_ship_pic.material.set_shader_parameter("halfsize", Vector2(half, half * (0.23 if s.slot < 0 else 0.125)))
		_ship_pic.material.set_shader_parameter("sections", float(h.n))
	_ship_pic.position = r.position + Vector2(329, 164)
	_ship_pic.queue_redraw()
	_ship_pic.material.set_shader_parameter("float_", Vector3.ZERO)
	if b.ship_views.has(s.id):
		b.ship_views[s.id].show_damage(_ship_pic.material)
	# The sections below it.
	var cw := 600.0 * 0.96 / h.n
	var x0 := r.position.x + 329 + 300 * 0.96
	var top := r.position.y + 218
	var high := 84.0
	for i in h.n:
		var q := Rect2(x0 - (i + 1) * cw, top, cw - 2, high)
		var mine := b.me.care_cell == i and b.me.care == s.id
		draw_rect(q, Color(0.13, 0.19, 0.21).lerp(Color(0.05, 0.04, 0.035), h.burnt[i] / 1000.0))
		if h.water[i] > 0:
			var d := high * h.water[i] / float(Hull.FULL)
			draw_rect(Rect2(q.position.x, q.end.y - d, q.size.x, d), Color(0.12, 0.42, 0.85, 0.85))
			draw_line(Vector2(q.position.x, q.end.y - d), Vector2(q.end.x, q.end.y - d), Color(0.6, 0.85, 1.0), 1.5)
		if h.fire[i] > 0:
			var f := h.fire[i] / 1000.0
			for k in 3:
				var fx := q.position.x + q.size.x * (k + 0.5) / 3.0
				var up := high * (0.16 + 0.7 * f) * (0.8 + 0.2 * sin(b.now * 11.0 + k * 2.0 + i))
				var fw := q.size.x / 5.0
				draw_colored_polygon(PackedVector2Array([Vector2(fx - fw, q.end.y), Vector2(fx, q.end.y - up), Vector2(fx + fw, q.end.y)]), Color(1, 0.42, 0.1, 0.85))
				draw_colored_polygon(PackedVector2Array([Vector2(fx - fw * 0.5, q.end.y), Vector2(fx, q.end.y - up * 0.55), Vector2(fx + fw * 0.5, q.end.y)]), Color(1, 0.85, 0.4, 0.9))
		if h.hole[i] > 0:
			var deep := 3.0 + minf(9.0, h.hole[i] / 18.0)
			draw_colored_polygon(PackedVector2Array([q.end - Vector2(q.size.x * 0.5 + deep, 0), q.end - Vector2(q.size.x * 0.5, deep * 1.3), q.end - Vector2(q.size.x * 0.5 - deep, 0)]), Color(1, 0.2, 0.15))
		var ty := q.position.y + 14
		var tips := PackedStringArray(["Section %d of %d, counted from the bow" % [i + 1, h.n]])
		for p in h.parts:
			if p.cell != i:
				continue
			var dead := h.works("power") == 0 and not p.kind in ["power", "rudder", "hangar"]
			var c := Color(0.55, 0.95, 0.65) if p.broken == 0 else (Color(1, 0.8, 0.3) if not p.wreck else Color(1, 0.35, 0.28))
			if p.broken == 0 and dead: c = DIM
			txt(Vector2(q.position.x, ty), MARK[p.kind], 12 if cw > 44 else 10, c, BOLD, 1, q.size.x)
			if p.broken > 0:
				draw_rect(Rect2(q.position.x + 3, ty + 3, q.size.x - 6, 3), Color(0, 0, 0, 0.6))
				draw_rect(Rect2(q.position.x + 3, ty + 3, (q.size.x - 6) * (1.0 - p.broken / 1000.0), 3), c)
			tips.append(p.name + (" works" if p.broken == 0 and not dead else (" has no electricity" if p.broken == 0 else (" needs new parts: fall back, or buy them" if p.wreck else " is broken, %d%% repaired" % (100 - p.broken / 10)))))
			ty += 21
		if h.hole[i] > 0: tips.append("The hull is open")
		if h.fire[i] > 0: tips.append("On fire")
		if i in h.mags: tips.append("Magazine, flooded to be safe" if h.wet.has(i) else "Magazine: a fire here must be stopped first")
		if i in h.busy:
			for k in 2: draw_circle(Vector2(q.get_center().x - 5 + k * 10, q.end.y + 8), 3.5, GREEN)
		if mine or q.has_point(mouse):
			draw_rect(q, GREEN if mine else Color(1, 1, 1, 0.4), false, 2.0)
		tips.append("Click: everybody here first" if not mine else "Click: let the crew decide again")
		_hot.append([q, func() -> void:
			b.order({"t": "care", "ship": s.id, "cell": -1 if mine else i})
			Sfx.play("click", -4.0, 0.0), Callable(), "\n".join(tips)])
	txt(Vector2(r.position.x + 16, r.end.y - 9), "Green dots: the crew. Click a section to send everybody there.", 13, DIM)
	if h.wrecks() > 0:
		var cost := b.sim.spares_cost(s)
		var q := Rect2(r.end.x - 196, r.end.y - 30, 188, 25)
		button("spares", q, GOLD, false, b.me.points >= cost * 1000, func() -> void:
			b.order({"t": "spares", "ship": s.id})
			Sfx.play("click", -4.0, 0.0), Callable(), "Flies new parts out to her, so the crew can repair what is destroyed (red).\nFalling back does the same for free, but takes her out of the fight.")
		txt(q.position + Vector2(0, 18), "New parts: %d points" % cost, 14, Color.WHITE if b.me.points >= cost * 1000 else DIM, BOLD, 1, q.size.x)


func _waiting() -> bool:
	return (b.me.ships + b.me.subs).any(func(s: Sim.Ship) -> bool: return not s.asm_queue.is_empty()) or b.me.planes.any(func(p: Sim.Jet) -> bool: return p.on_strike and p.asm_n > 0)


## Who fires how much at whom, and when it arrives.
func _planner(w: float, y: float) -> void:
	if not b.planning or menu or over >= 0.0 or not b.me.alive or b.aim.is_empty():
		return
	var rows := maxi(1, _guns.size())
	var r := Rect2(w - 758, y - 8 - 214 - maxi(rows * 46, b.aim.size() * 34), 748, 214 + maxi(rows * 46, b.aim.size() * 34))
	draw_rect(r, Color(0.045, 0.05, 0.06, 0.94))
	draw_rect(r, Color(0.75, 0.38, 0.3), false, 1.5)
	_hot.append([r, func() -> void: pass, Callable(), ""])
	txt(r.position + Vector2(16, 28), "STRIKE PLAN", 19, Color(1, 0.55, 0.4), BOLD)
	var close := Rect2(r.end.x - 38, r.position.y + 8, 30, 28)
	button("closeplan", close, Color(0.75, 0.55, 0.5), false, true, func() -> void: b.planning = false, Callable(), "Close the plan. Nothing is fired.")
	txt(close.position + Vector2(0, 20), "X", 15, INK, BOLD, 1, 30)
	# Left: the targets.
	var x := r.position.x + 16
	var top := r.position.y + 62
	txt(Vector2(x, top - 8), "Targets", 14, DIM)
	var given: Dictionary = salvo.get("given", {})
	for i in b.aim.size():
		var a: Array = b.aim[i]
		var t: Sim.Ship = a[0]
		var q := Rect2(x, top + i * 34, 300, 30)
		draw_rect(q, Color(0.2, 0.08, 0.07))
		var n: int = given.get(t.id, 0)
		_hot.append([q, func() -> void: b.look_at_map(b.pos(t.lx, t.ly)), func() -> void: b.aim_at(t), "%s, %s\nLeft-click: look there. Right-click: take it off the list." % [t.name, Data.label(t.type)]])
		txt(q.position + Vector2(8, 21), t.name, 14, INK, BOLD)
		txt(q.position + Vector2(0, 21), str(n), 17, GOLD if n else DIM, BOLD, 2, 222)
		_step("less%d" % i, Rect2(q.end.x - 68, q.position.y + 2, 30, 26), "-", a[1] > 1, func() -> void: a[1] -= 1; _replan(), "A smaller share of the missiles")
		_step("more%d" % i, Rect2(q.end.x - 34, q.position.y + 2, 30, 26), "+", a[1] < 9, func() -> void: a[1] += 1; _replan(), "A bigger share of the missiles")
	txt(Vector2(x, top + b.aim.size() * 34 + 16), "Click more enemies on the map to add them." if b.aim.size() < 6 else "Six targets are the most.", 13, DIM)
	# Right: who fires.
	x = r.position.x + 336
	var wide := r.end.x - 16 - x
	txt(Vector2(x, top - 8), "Missiles", 14, DIM)
	for i in _guns.size():
		var g: Dictionary = _guns[i]
		var q := Rect2(x, top + i * 46, wide, 42)
		var n := clampi(b.fire.get(g.key, g.n), 0, g.n)
		var arm: Dictionary = Data.WEAPONS[g.weapon]
		draw_rect(q, Color(0.1, 0.12, 0.14))
		var who := "Ships"
		if g.air:
			Art.draw_icon(self, g.key, b.me.team, Rect2(q.position + Vector2(2, 2), Vector2(38, 38)))
			who = Data.PLANES[g.key].name.split(" ")[0]
		else:
			if g.sub: who = "Submarines"
			Art.draw_icon(self, g.key if g.sub else _ship_with(g.key), b.me.team, Rect2(q.position + Vector2(2, 2), Vector2(38, 38)))
		txt(q.position + Vector2(46, 17), who + ", " + arm.name, 13, INK, BOLD)
		var bar := Rect2(q.position.x + 80, q.position.y + 25, wide - 80 - 124, 10)
		draw_rect(bar, Color(0, 0, 0, 0.6))
		if g.n > 0:
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * n / g.n, 10)), Color(1, 0.5, 0.25))
			for k in range(1, int(g.n / g.per)):
				if g.n / g.per <= 40: draw_rect(Rect2(bar.position.x + bar.size.x * k * g.per / g.n, bar.position.y, 1, 10), Color(0, 0, 0, 0.5))
			draw_rect(Rect2(bar.position.x + bar.size.x * n / g.n - 3, bar.position.y - 4, 6, 18), Color.WHITE)
			txt(q.position + Vector2(0, 27), "%d / %d" % [n, g.n], 16, GOLD if n else DIM, BOLD, 2, wide - 8)
			var tip := "%d of %d missiles. Drag, or click - and +." % [n, g.n]
			if g.sub: tip += "\nFiring shows the enemy where they are."
			if g.air: tip += "\nEach aircraft carries %d." % g.per
			if g.far: tip += "\n%d more are too far away." % g.far
			_hot.append([bar.grow_individual(6, 7, 6, 7), func() -> void:
				_slide = {"rect": bar, "key": g.key, "n": g.n, "per": g.per}
				_drag_fire(mouse), Callable(), tip])
			_step("f-" + g.key, Rect2(q.position.x + 46, q.position.y + 21, 24, 18), "-", n > 0, func() -> void: _set_fire(g.key, n - g.per, g.n), tip)
			_step("f+" + g.key, Rect2(bar.end.x + 10, q.position.y + 21, 24, 18), "+", n < g.n, func() -> void: _set_fire(g.key, n + g.per, g.n), tip)
		else:
			txt(q.position + Vector2(46, 35), "too far away, bring the fleet closer" if g.far else ("not ready" if g.air else "empty or already firing"), 13, DIM)
	if _guns.is_empty():
		txt(Vector2(x, top + 24), "Nobody carries anti-ship missiles.", 14, DIM)
	# Settings.
	var by := r.end.y - 112
	var hw := (r.size.x - 32 - 16) / 3
	var sets := [
		["ALL AT ONCE", b.together, func() -> void: b.together = true; _replan(), "Ships hold their fire until the aircraft are in place, and everything arrives in the same seconds.\nHardest to stop, but it takes longer and the target may move away."],
		["IN TWO WAVES", not b.together, func() -> void: b.together = false; _replan(), "Ships fire now, the aircraft follow. Quicker, and the first wave empties the enemy's launchers."],
		["FIGHTER ESCORT", b.escort, func() -> void: b.escort = not b.escort; _replan(), "Fighters on strike duty fly ahead of the aircraft that carry the missiles. Off: they stay on board."]]
	for i in 3:
		var q := Rect2(r.position.x + 16 + i * (hw + 8), by, hw, 32)
		button("set%d" % i, q, Color(0.45, 0.75, 0.95), sets[i][1], true, sets[i][2], Callable(), sets[i][3])
		txt(q.position + Vector2(0, 21), sets[i][0], 14, Color.WHITE if sets[i][1] else DIM, BOLD, 1, hw)
	# Fire.
	var go := Rect2(r.position.x + 16, r.end.y - 68, r.size.x - 32, 54)
	var n: int = salvo.get("n", 0)
	button("fire", go, Color(1.0, 0.3, 0.18), n > 0, n > 0, b.fire_plan, Callable(), "Fires as planned. Until a missile has left, you can still call it off.")
	txt(go.position + Vector2(18, 35), "FIRE %d MISSILE%s" % [n, "" if n == 1 else "S"] if n else "NOTHING TO FIRE", 22, Color.WHITE if n else DIM, BOLD)
	if n:
		var first: int = salvo.first / Sim.TPS
		var last: int = salvo.eta / Sim.TPS
		first += Sim.LATE / Sim.TPS
		last += Sim.LATE / Sim.TPS
		txt(go.position + Vector2(0, 34), ("there in %d s" % last if absi(last - first) < 4 else "there in %d s and %d s" % [first, last]) + "   R", 16, GOLD, BOLD, 2, go.size.x - 16)


func _step(id: String, q: Rect2, s: String, can: bool, f: Callable, tip: String) -> void:
	button(id, q, Color(1, 0.6, 0.4), false, can, f, Callable(), tip)
	txt(q.position + Vector2(0, q.size.y * 0.5 + 6), s, 17, Color.WHITE if can else DIM, BOLD, 1, q.size.x)


func _ship_with(weapon: String) -> String:
	for s in b.me.ships + b.me.subs:
		if s.asm == weapon: return s.type
	return b.me.carrier.type


func _airplan(r: Rect2) -> void:
	txt(r.position + Vector2(0, 14), "AIR PLAN", 15, GREEN, BOLD)
	txt(r.position + Vector2(0, 14), "drag the dividers", 13, DIM, FONT, 2, r.size.x)
	_bar = Rect2(r.position + Vector2(0, 26), Vector2(r.size.x, 40))
	var a := _air()
	var x := _bar.position.x
	var names := ["SCOUT", "DEFEND", "STRIKE"]
	for i in 3:
		var w: float = _bar.size.x * a[i] / 100.0
		plate(Rect2(x, _bar.position.y, w, 40), ROLE[i].darkened(0.5), 0.2)
		if w > 54:
			txt(Vector2(x, _bar.position.y + 25), names[i], 14, ROLE[i].lightened(0.4), BOLD, 1, w)
		x += w
	x = _bar.position.x
	for i in 2:
		x += _bar.size.x * a[i] / 100.0
		draw_rect(Rect2(x - 4, _bar.position.y - 5, 8, 50), Color(0.9, 0.95, 0.96) if _split == i else Color(0.65, 0.75, 0.78))
		draw_line(Vector2(x, _bar.position.y + 10), Vector2(x, _bar.position.y + 30), Color(0.1, 0.15, 0.18), 2)
	_hot.append([_bar, func() -> void: pass, Callable(), "Scouts look for the enemy. Defenders circle ahead of the fleet and shoot down jets and missiles.\nStrike jets wait armed on deck until you press STRIKE."])
	# Who is where.
	var hurt := false
	var n := {}
	for p in b.me.planes:
		var k := 2 if p.st == Sim.P.AIR or p.st == Sim.P.HOME else (0 if p.st == Sim.P.READY or p.st == Sim.P.QUEUED or p.st == Sim.P.CAT else 1)
		if not n.has(p.type):
			n[p.type] = [0, 0, 0, 0]
		if p.mend or p.burns > 0:
			k = 3
			hurt = true
		n[p.type][k] += 1
	var cw := r.size.x * 0.16
	var y := r.position.y + 92
	var show: Array = [0, 1, 3, 2] if hurt else [0, 1, 2]
	if hurt:
		cw = r.size.x * 0.14
	for i in show.size():
		txt(Vector2(r.end.x - cw * (show.size() - i), y - 4), ["ready", "rearm", "flying", "repair"][show[i]], 12, DIM, FONT, 1, cw)
	y += 20
	var step := minf(25.0, (r.end.y - y + 24) / maxf(1, n.size()))
	for t: String in n:
		Art.draw_icon(self, t, b.me.team, Rect2(r.position.x - 4, y - 19, 38, 27))
		txt(Vector2(r.position.x + 36, y), Data.PLANES[t].name.get_slice(" ", 0), 14)
		for i in show.size():
			txt(Vector2(r.end.x - cw * (show.size() - i), y), str(n[t][show[i]]), 15, [GREEN, GOLD, Color(0.6, 0.85, 1), Color(1, 0.5, 0.35)][show[i]] if n[t][show[i]] else DIM.darkened(0.3), BOLD, 1, cw)
		y += step


func _shop(r: Rect2) -> void:
	txt(r.position + Vector2(0, 14), "REINFORCE", 15, GREEN, BOLD)
	txt(r.position + Vector2(0, 16), "%d points   +%.0f/s" % [b.me.points / 1000, b.me.earned / 1000.0], 17, GOLD, BOLD, 2, r.size.x)
	var shop: Array = Data.NATIONS[b.me.nation].shop
	var cols := ceili(shop.size() / 2.0)
	var bw := (r.size.x - 4 * (cols - 1)) / cols
	var bh := (r.size.y - 52) / 2
	for i in shop.size():
		var it: Dictionary = shop[i]
		var id: String = it.id
		var ship := Data.SHIPS.has(id)
		var why := b.sim.cant_buy(b.me, id)
		var rep: bool = b.me.repeat.has(id)
		var q := Rect2(r.position.x + i % cols * (bw + 4), r.position.y + 26 + i / cols * (bh + 4), bw, bh)
		var d: Dictionary = Data.SHIPS[id] if ship else Data.PLANES[id]
		button("buy" + id, q, GOLD if rep else Color(0.35, 0.65, 0.75), rep, why == "", b.buy.bind(id), func() -> void:
			b.order({"t": "repeat", "item": id, "on": not rep})
			Sfx.play("click", -4.0, 0.0), "%s%s. %s.\n%s%s\nRight-click: keep buying it automatically." % ["%d x " % it.n if it.n > 1 else "", d.name, d.role, Arsenal.load_text(id), "\nFlies in from a land base and waits behind your carrier until you send it on a strike. Then it goes home." if d.get("raid", false) else ("\nHunts on its own or guards the fleet, see FLEET. Its missiles are part of your strikes." if d.get("sub", false) else ("\nLooks for submarines around the fleet on its own and attacks them." if d.get("asw", false) else ""))])
		# Units are shown in colour, like production icons.
		var pic := Rect2(q.position + Vector2(4, 4), Vector2(bw - 8, q.size.y - 26))
		draw_rect(pic, Color(0.06, 0.2, 0.28) if ship else Color(0.16, 0.33, 0.45))
		draw_rect(Rect2(pic.position, Vector2(pic.size.x, pic.size.y * 0.4)), Color(1, 1, 1, 0.06))
		Art.draw_icon(self, id, b.me.team, pic.grow_individual(-12, 0, -4, 0))
		if why != "":
			draw_rect(pic, Color(0.02, 0.04, 0.05, 0.55))
			if why == "Not enough points":
				var t := clampf(b.me.points / 1000.0 / it.cost, 0, 1)
				draw_rect(Rect2(pic.position.x, pic.end.y - 5, pic.size.x * t, 5), GOLD)
		txt(q.position + Vector2(8, 18), str(i + 1), 13, INK)
		txt(q.position + Vector2(0, 18), "AUTO" if rep else ("x%d" % it.n if it.n > 1 else ""), 13, GOLD, BOLD, 2, bw - 8)
		txt(Vector2(q.position.x + 6, q.end.y - 7), d.name.replace(" class", "").replace("Arleigh ", "").replace("Los Angeles", "Los-Angeles").replace("Oscar II", "Oscar-II").get_slice(" ", 0).replace("-II", " II").replace("Los-", "Los "), 13 if bw > 110 else 11, INK)
		txt(Vector2(q.position.x, q.end.y - 7), str(it.cost), 14, GOLD if b.me.points >= it.cost * 1000 else DIM, BOLD, 2, bw - 6)
	var z := 0
	for k: Dictionary in b.sim.zones:
		z += int(k.owner == b.me.team)
	txt(Vector2(r.position.x, r.end.y - 4), "%d of %d sea zones held. Each one brings more points." % [z, b.sim.zones.size()], 13, DIM)


## A strike was ordered and something of it has not been fired yet.
func holding() -> bool:
	return not b.me.op.is_empty() and _waiting()


## What the strike is doing right now and how long it still takes.
func _progress(r: Rect2) -> void:
	var op: Dictionary = b.me.op
	var o := b.sim.strike_state(b.me)
	var t := b.sim.tick
	var wait: int = maxi(0, op.fire - t) / Sim.TPS
	var hit: int = maxi(0, op.hit - t) / Sim.TPS
	var what := "FIRING  %d of %d" % [o.fired, o.fired + o.left]
	var why := "Everybody fires so that it all arrives together."
	if o.fired == 0 and o.deck > 0:
		what = "TAKING OFF  %d of %d jets" % [op.jets - o.deck, op.jets]
		why = "The ships hold %d missiles until the jets are in place." % o.tubes if o.tubes else "First missiles in %d s." % wait
	elif o.fired == 0:
		what = "FORMING UP  %d aircraft" % o.up if o.up else "SHIPS READY"
		why = "First missiles in %d s, the slowest go first." % wait if wait else "Closing in until the target is in reach."
	elif o.tubes == 0 and o.up + o.deck > 0:
		why = "%d aircraft still have to get in reach." % (o.up + o.deck)
	txt(r.position + Vector2(0, 16), what, 15, Color.WHITE, BOLD)
	txt(r.position + Vector2(0, 16), "hits in %d s" % hit if hit else "any moment", 15, GOLD, BOLD, 2, r.size.x)
	var bar := Rect2(r.position.x, r.position.y + 25, r.size.x, 16)
	var all := float(maxi(1, op.hit - op.from))
	var k := clampf((t - op.from) / all, 0.0, 1.0)
	var f := clampf((op.fire - op.from) / all, 0.0, 1.0)
	draw_rect(bar, Color(0, 0, 0, 0.6))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * minf(k, f), 16)), Color(0.3, 0.6, 0.8))
	if k > f:
		draw_rect(Rect2(bar.position.x + bar.size.x * f, bar.position.y, bar.size.x * (k - f), 16), Color(1, 0.5, 0.2))
	draw_rect(Rect2(bar.position.x + bar.size.x * f - 1, bar.position.y - 3, 3, 22), Color.WHITE)
	txt(Vector2(bar.position.x, bar.end.y + 14), "get ready" if f > 0.25 else "", 12, DIM, FONT, 1, bar.size.x * f)
	txt(Vector2(bar.position.x + bar.size.x * f, bar.end.y + 14), "missiles fly", 12, DIM, FONT, 1, bar.size.x * (1.0 - f))
	txt(Vector2(r.position.x, bar.end.y + 34), why, 13, INK)
	var q := Rect2(r.position.x, r.end.y - 46, r.size.x, 46)
	var going: bool = op.get("now", false)
	button("now", q, Color(1.0, 0.3, 0.18), not going, not going, func() -> void: b.order({"t": "now"}), Callable(), "Stop waiting for each other. Ships and aircraft in reach fire at once, the rest fires as soon as it gets there.\nThe enemy has an easier time with several small waves.")
	txt(q.position + Vector2(16, 31), "FIRING AS THEY COME" if going else "FIRE NOW", 16 if going else 20, DIM if going else Color.WHITE, BOLD)
	if not going:
		txt(q.position + Vector2(0, 30), "R", 16, GOLD, BOLD, 2, q.size.x - 14)


func _tick(q: Rect2, label: String, key: String, tip: String) -> void:
	var on: bool = Sfx.level[key] > 0.0
	button(key, q, Color(0.45, 0.8, 0.7), on, true, func() -> void:
		Sfx.set_level(key, 0.0 if on else 1.0)
		Sfx.save()
		_log_from = 0, Callable(), tip)
	txt(q.position + Vector2(0, q.size.y / 2 + 5), label, 12, Color.WHITE if on else DIM, BOLD, 1, q.size.x)


## Who got whom, top right. Closed it only shows the latest for a while.
func _kill_log(w: float, y: float) -> void:
	if menu or over >= 0.0:
		return
	var tab := Rect2(w - 98, 8, 90, 26)
	button("log", tab, Color(0.45, 0.75, 0.8), log_open, true, func() -> void: log_open = not log_open, Callable(), "The kill log. Shows only kills unless you change the filters.")
	txt(tab.position + Vector2(0, 18), "LOG   L", 13, INK, BOLD, 1, 90)
	var rows := b.kills.filter(func(o: Dictionary) -> bool:
		return Sfx.level["log_" + o.kind] > 0.0 and Sfx.level["log_ours" if o.lost == b.me.team else "log_theirs"] > 0.0)
	var top := 42.0
	var most := 7
	if log_open:
		# Keeps clear of the panels that open at the bottom.
		most = 9 if b.planning or b.picked else 18
		_log_at = Rect2(w - 468, 4, 464, 78 + most * 22)
		draw_rect(_log_at, Color(0.025, 0.06, 0.08, 0.9))
		draw_rect(_log_at, Color(0.35, 0.6, 0.62), false, 1.5)
		_hot.insert(maxi(0, _hot.size() - 1), [_log_at, func() -> void: pass, Callable(), ""])
		button("log", tab, Color(0.45, 0.75, 0.8), true, true, func() -> void: log_open = false, Callable(), "Close the log.")
		txt(tab.position + Vector2(0, 18), "LOG   L", 13, INK, BOLD, 1, 90)
		txt(_log_at.position + Vector2(12, 24), "KILL LOG", 16, GREEN, BOLD)
		var x := _log_at.position.x + 10
		for t: Array in [["KILLS", "log_kill", 66, "Aircraft shot down and ships lost"], ["DAMAGE", "log_damage", 76, "Ships hit and aircraft wounded"], ["STOPPED", "log_stop", 80, "Anti-ship missiles that were shot down"], ["OUR LOSSES", "log_ours", 100, "What happened to us"], ["ENEMY LOSSES", "log_theirs", 112, "What happened to them"]]:
			_tick(Rect2(x, 40, t[2], 24), t[0], t[1], t[3])
			x += t[2] + 2
		top = 72.0
		_log_from = clampi(_log_from, 0, maxi(0, rows.size() - most))
		if rows.is_empty():
			txt(Vector2(_log_at.position.x + 12, top + 22), "Nothing yet.", 14, DIM)
	else:
		_log_at = Rect2()
	var last := rows.size() - 1 - (_log_from if log_open else 0)
	for i in most:
		if last - i < 0:
			break
		var o: Dictionary = rows[last - i]
		var a := 1.0 if log_open else clampf(9.0 - (b.now - o.t), 0.0, 1.0)
		if a <= 0.0:
			break
		var q := Rect2(w - 464, top + i * 22, 456, 21)
		var mine: bool = o.lost == b.me.team
		var foe: Color = Art.TEAM[1 - b.me.team].lightened(0.35)
		var own: Color = Art.TEAM[b.me.team].lightened(0.45)
		var parts := [[o.who, foe if mine else own, BOLD], [o.with, GOLD, FONT],
			[{"kill": "killed", "damage": "hit", "stop": "stopped"}[o.kind], Color(0.75, 0.8, 0.82), FONT], [o.what + (" x%d" % o.n if o.n > 1 else ""), own if mine else foe, BOLD]]
		var x := q.end.x - 6
		for k in range(3, -1, -1):
			if parts[k][0] == "":
				continue
			var tw: float = parts[k][2].get_string_size(parts[k][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			x -= tw
			parts[k].append(x)
			x -= 8
		if not log_open:
			draw_rect(Rect2(x, q.position.y, q.end.x - x, 21), Color(0.02, 0.05, 0.07, 0.62 * a))
		elif q.has_point(mouse):
			draw_rect(q, Color(1, 1, 1, 0.07))
		for p: Array in parts:
			if p.size() > 3:
				txt(Vector2(p[3], q.position.y + 16), p[0], 14, Color(p[1], a), p[2])
		if log_open:
			txt(q.position + Vector2(6, 16), "%02d:%02d" % [o.at / 1200, o.at / Sim.TPS % 60], 13, DIM)
			_hot.append([q, func() -> void: b.look_at_map(o.p), Callable(), "Click: look there"])


func _strike(r: Rect2) -> void:
	txt(r.position + Vector2(0, 14), "STRIKE", 15, Color(1, 0.5, 0.35), BOLD)
	var t := b.target
	if not t:
		txt(r.position + Vector2(0, 60), "No enemy found yet", 18, INK, BOLD, 1, r.size.x)
		txt(r.position + Vector2(0, 84), "Your scouts are searching.", 14, DIM, FONT, 1, r.size.x)
		txt(r.position + Vector2(0, 104), "More scouts find them faster.", 14, DIM, FONT, 1, r.size.x)
	else:
		var waits := _waiting()
		var q := Rect2(r.end.x - 130, r.position.y - 4, 130, 24)
		if waits:
			button("recall", q, GOLD, false, true, func() -> void: b.order({"t": "recall"}), Callable(), "Calls off everything that has not been fired yet. Jets in the air come home, bombers go back to waiting.")
			txt(q.position + Vector2(0, 17), "CALL OFF", 14, GOLD, BOLD, 1, q.size.x)
		else:
			button("plan", q, Color(1, 0.5, 0.35), b.planning, true, func() -> void: b.plan(not b.planning), Callable(), "Choose the targets, who fires how many missiles, and when they arrive.\nA click on an enemy opens this too.")
			txt(q.position + Vector2(0, 17), "PLAN IT   T", 14, INK, BOLD, 1, q.size.x)
		txt(r.position + Vector2(0, 38), t.name, 17, Color(1, 0.75, 0.65), BOLD)
		var age := (b.sim.tick - t.seen) / Sim.TPS
		txt(r.position + Vector2(0, 38), "in sight" if b.sim.visible(t) else "seen %d s ago" % age, 14, GREEN if b.sim.visible(t) else GOLD, FONT, 2, r.size.x)
	if t and b.ship_views.has(t.id) and (b.sim.visible(t) or b.reveal):
		var seen: String = b.ship_views[t.id].looks()
		if seen: txt(r.position + Vector2(0, 55), "Looks: " + seen, 13, Color(1, 0.7, 0.4))
	if holding():
		_progress(Rect2(r.position + Vector2(0, 60), r.size - Vector2(0, 60)))
		return
	var op: Dictionary = b.me.op
	if t and op and b.sim.tick < op.hit and b.me.alive:
		draw_rect(Rect2(r.position + Vector2(0, 43), Vector2(r.size.x, 17)), Color(0.05, 0.083, 0.1))
		txt(r.position + Vector2(0, 55), "Missiles on their way, hits in %d s" % ((op.hit - b.sim.tick) / Sim.TPS), 13, GOLD, BOLD)
	var y := r.position.y + 62
	var bh := (r.size.y - 62 - 8) / 3
	var keys := ["R", "E", "Q"]
	var pcts := [100, 50, 25]
	for i in 3:
		var p: Dictionary = _plans.get(pcts[i], {"n": 0, "eta": 0})
		if not t:
			break
		var q := Rect2(r.position.x, y + i * (bh + 4), r.size.x, bh)
		var can: bool = p.n > 0
		var heat := 1.0 if i == 0 else (0.75 if i == 1 else 0.55)
		button("go%d" % i, q, Color(1.0, 0.3, 0.18) * Color(heat, heat, heat), can and i == 0, can, b.strike.bind(pcts[i]), Callable(),
			"Fires %s of everything that reaches the target. Ships fire at once. Jets form up and follow as one big wave.\nFiring gives your position away, and empty launchers take time to refill." % ["all", "half", "a quarter"][i])
		txt(q.position + Vector2(10, bh * 0.5 + 7), "%d%%" % pcts[i], 19, Color.WHITE if can else DIM, BOLD)
		txt(q.position + Vector2(66, bh * 0.5 + 6), "%d missile%s" % [p.n, "" if p.n == 1 else "s"] if can else ("strike under way" if _busy() else "nothing ready in range"), 15, INK if can else DIM, BOLD if can else FONT)
		if can:
			txt(q.position + Vector2(0, bh * 0.5 + 6), "%s   %s" % ["%d s" % ((p.eta + Sim.LATE) / Sim.TPS) if absi(p.eta - p.first) < 80 else "%d + %d s" % [(p.first + Sim.LATE) / Sim.TPS, (p.eta + Sim.LATE) / Sim.TPS], keys[i]], 14, GOLD, FONT, 2, r.size.x - 10)


func _top(w: float) -> void:
	var d := b.sim.defcon()
	var r := Rect2(w / 2 - 190, 0, 380, 44)
	plate(r, Color(0.04, 0.07, 0.085, 0.9))
	var cols := [Color(1, 0.25, 0.2), Color(1, 0.5, 0.25), Color(1, 0.8, 0.35), Color(0.5, 0.9, 0.6), Color(0.45, 0.75, 1)]
	txt(Vector2(r.position.x + 14, 29), "DEFCON", 15, DIM, BOLD)
	for i in 5:
		var n := 5 - i
		var q := Rect2(r.position.x + 84 + i * 27, 10, 24, 24)
		draw_rect(q, cols[n - 1] if n == d else Color(1, 1, 1, 0.06))
		txt(q.position + Vector2(0, 18), str(n), 15, Color(0.03, 0.05, 0.06) if n == d else DIM, BOLD, 1, 24)
	txt(Vector2(r.position.x + 230, 29), "%02d:%02d" % [b.sim.tick / 1200, b.sim.tick / Sim.TPS % 60], 19, INK, BOLD)
	txt(Vector2(r.position.x, 29), "PAUSED" if b.paused else "%dx" % Battle.SPEEDS[b.speed], 15, GOLD if b.paused or b.speed else DIM, BOLD, 2, 366)
	_hot.append([r, func() -> void: b.speed = (b.speed + 1) % 3, Callable(), "The lower the DEFCON, the faster points, launchers and jets. At DEFCON 1 no ships arrive, nothing is repaired and air defence missiles are not refilled.\nSpace pauses, Tab or a click changes the speed."])


func _feed(y: float) -> void:
	var n := 0
	for i in range(b.feed.size() - 1, -1, -1):
		var f: Array = b.feed[i]
		var a := clampf(11.0 - (b.now - f[2]), 0.0, 1.0)
		if a <= 0.0:
			break
		var p := Vector2(16, y - 18 - n * 23)
		draw_string_outline(FONT, p, f[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color(0, 0.03, 0.05, 0.75 * a))
		draw_string(FONT, p, f[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(f[1], a))
		n += 1


## One short tip at a time, only while it applies. Replaces a tutorial.
func _hint(w: float, y: float) -> void:
	var s := ""
	var me := b.me
	if not me.alive or over >= 0.0:
		return
	var hurt: Sim.Ship = null
	for o in me.ships + me.subs:
		if o.hull.trouble() > 12 and (not hurt or o.hull.trouble() > hurt.hull.trouble()): hurt = o
	if hurt and not b.picked:
		s = "%s is damaged. Click her, or press H: her crew works three times as fast while you look after her." % hurt.name
	elif holding() and me.stat.strikes < 4 and not me.op.get("now", false) and me.op.fire - b.sim.tick > 10 * Sim.TPS:
		s = "The strike waits until everything can arrive together. Press R if you cannot wait."
	elif b.sim.torps.any(func(t: Sim.Torpedo) -> bool: return t.team != me.team and t.seen and not t.target is Sim.Sub):
		s = "A submarine is close. Helicopters find it, and the more you have, the more of the sea they hear."
	elif b.now > 45.0 and b.now < 60.0 and me.hunt and not me.subs.is_empty() and not me.subs[0].wound:
		s = "%s is hunting on its own. Press G if your submarines should guard the fleet." % me.subs[0].name
	elif b.inbound > 5 and me.alive and me.planes.filter(func(p: Sim.Jet) -> bool: return p.spot >= 0).size() >= 10:
		s = "Your deck is full, and parked jets burn when the carrier is hit. More DEFEND jets get them into the air."
	elif b.inbound > 0:
		s = "Your ships defend themselves. More DEFEND jets stop missiles further out."
	elif b.target and _plans.get(100, {"n": 0}).n >= 12 and me.stat.strikes < 2 and not _busy():
		s = "Enemy found. Click it to plan a strike, or press R to fire everything."
	elif b.target and _plans.get(100, {"n": 0}).n == 0 and me.stat.strikes < 2 and not _busy():
		s = "Too far away. Right-click the sea to bring the fleet closer."
	elif b.now > 12.0 and me.mx == me.hx and me.stance != Sim.Stance.BACK and b.now < 240.0:
		s = "Right-click a sea zone to take it. Zones bring points for more jets and ships."
	elif me.points > 400000 and me.repeat.is_empty() and b.sim.defcon() > 1:
		s = "You have points to spend. Right-click a unit to keep buying it automatically."
	elif me.stat.strikes > 0 and me.stance != Sim.Stance.BACK and _asm_left() < 0.15 and b.now < 600.0:
		s = "Launchers almost empty. FALL BACK reloads them four times as fast."
	if s == "" or b.planning or b.picked:      # The panels need the room.
		return
	var tw := FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var r := Rect2(w / 2 - tw / 2 - 18, y - 46, tw + 36, 34)
	draw_rect(r, Color(0.03, 0.09, 0.09, 0.82))
	draw_rect(r, Color(0.4, 1, 0.65, 0.5), false, 1.5)
	txt(r.position + Vector2(18, 23), s, 17, Color(0.82, 1, 0.9))


func _busy() -> bool:
	return (b.me.ships + b.me.subs).any(func(s: Sim.Ship) -> bool: return not s.asm_queue.is_empty()) or b.me.planes.any(func(p: Sim.Jet) -> bool: return p.on_strike)


func _asm_left() -> float:
	var n := 0.0
	var m := 0.001
	for s in b.me.ships + b.me.subs:
		n += s.asm_n
		m += s.asm_max
	return n / m


func _banner(w: float) -> void:
	if b.banner_t > 0.0:
		var a := minf(1.0, b.banner_t * 1.5)
		var red := b.banner.begins_with("VAMP")
		var c := Color(1, 0.25, 0.18) if red else GOLD
		if red and fmod(b.banner_t, 0.5) < 0.12:
			c = Color.WHITE
		var tw := BOLD.get_string_size(b.banner, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
		draw_rect(Rect2(0, 92, w, 66), Color(0.03, 0.02, 0.02, 0.45 * a))
		draw_string(BOLD, Vector2(w / 2 - tw / 2, 141), b.banner, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(c, a))
	if b.inbound > 0:
		var s := "%d inbound    first impact in %d s" % [b.inbound, int(b.inbound_eta)]
		var tw := BOLD.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_rect(Rect2(w / 2 - tw / 2 - 16, 52, tw + 32, 32), Color(0.35, 0.04, 0.03, 0.85))
		txt(Vector2(w / 2 - tw / 2, 75), s, 20, Color(1, 0.85, 0.8), BOLD)


func _tips() -> void:
	for i in range(_hot.size() - 1, -1, -1):
		if _hot[i][0].has_point(mouse) and _hot[i][3]:
			var lines: PackedStringArray = _hot[i][3].split("\n")
			var tw := 0.0
			for l in lines:
				tw = maxf(tw, FONT.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
			var r := Rect2(clampf(mouse.x - tw / 2, 8, size.x - tw - 32), size.y - Battle.BOTTOM - 20 - lines.size() * 21, tw + 24, lines.size() * 21 + 12)
			if _hot[i][0].position.y < 60:
				r.position.y = 54
			if _log_at.has_point(_hot[i][0].get_center()):      # Beside the log, not on top of it.
				r.position = Vector2(_log_at.position.x - r.size.x - 8, clampf(mouse.y - 10, 8, _log_at.end.y))
			draw_rect(r, Color(0.03, 0.06, 0.075, 0.97))
			draw_rect(r, Color(0.4, 0.6, 0.65), false, 1.5)
			for j in lines.size():
				txt(r.position + Vector2(12, 22 + j * 21), lines[j], 15)
			return


func _box(r: Rect2, label: String, f: Callable) -> void:
	button(label, r, Color(0.4, 0.8, 0.8), r.has_point(mouse), true, f)
	txt(r.position + Vector2(0, r.size.y / 2 + 7), label, 19, Color.WHITE, BOLD, 1, r.size.x)


func _menu(w: float, h: float) -> void:
	draw_rect(Rect2(0, 0, w, h), Color(0, 0.02, 0.04, 0.65))
	var r := Rect2(w / 2 - 250, h / 2 - 270, 500, 476)
	plate(r)
	txt(r.position + Vector2(0, 50), "PAUSED", 30, GREEN, BOLD, 1, 500)
	_sliders.position = r.position + Vector2(40, 308)
	_hot.clear()
	_box(Rect2(r.position + Vector2(100, 80), Vector2(300, 56)), "Continue", func() -> void:
		menu = false
		b.paused = false)
	_box(Rect2(r.position + Vector2(100, 146), Vector2(300, 56)), "New battle", b.again)
	_box(Rect2(r.position + Vector2(100, 212), Vector2(300, 56)), "Main menu", b.leave)


var _watched := 5.0     ## How long the end screen waits for the carrier.


func _end(w: float, h: float) -> void:
	# The carrier goes down first, the numbers come when she is gone or when you have seen enough.
	if over <= _watched:
		for v: ShipView in b.ship_views.values():
			if v.s.slot < 0 and v.dying >= 0.0 and over < 70.0:
				_watched = maxf(_watched, over + 1.5)
	var a := clampf(over - _watched, 0.0, 1.0)
	if a <= 0.0:
		if over > 5.0:
			_hot.clear()
			_hot.append([Rect2(0, 0, w, h), func() -> void: _watched = over - 0.001, Callable(), ""])
			txt(Vector2(0, h - Battle.BOTTOM - 24), "Click for the result", 16, Color(1, 1, 1, 0.6 * clampf(over - 5.0, 0.0, 1.0)), FONT, 1, w)
		return
	var won := b.sim.winner == b.me.team
	draw_rect(Rect2(0, 0, w, h), Color(0, 0.02, 0.04, 0.6 * a))
	var r := Rect2(w / 2 - 330, h / 2 - 270, 660, 470)
	plate(r, Color(0.05, 0.085, 0.1, a))
	txt(r.position + Vector2(0, 66), "VICTORY" if won else "DEFEAT", 50, GREEN if won else Color(1, 0.4, 0.3), BOLD, 1, 660)
	txt(r.position + Vector2(0, 98), "%s after %d:%02d" % ["The enemy carrier is gone" if won else "Your carrier is gone", b.sim.tick / 1200, b.sim.tick / Sim.TPS % 60], 17, INK, FONT, 1, 660)
	var rows := [["Strikes", "strikes"], ["Anti-ship missiles fired", "asm"], ["Hits", "hits"], ["Ships sunk", "ships"], ["Aircraft shot down", "planes"], ["Missiles stopped", "stopped"]]
	var foe := b.sim.fleets[1].stat
	txt(r.position + Vector2(370, 140), "You", 16, GREEN, BOLD, 2, 90)
	txt(r.position + Vector2(490, 140), "Enemy", 16, Color(1, 0.55, 0.45), BOLD, 2, 100)
	for i in rows.size():
		var y := 170 + i * 30
		txt(r.position + Vector2(60, y), rows[i][0], 18)
		txt(r.position + Vector2(370, y), str(b.me.stat[rows[i][1]]), 19, INK, BOLD, 2, 90)
		txt(r.position + Vector2(490, y), str(foe[rows[i][1]]), 19, INK, BOLD, 2, 100)
	_hot.clear()
	_box(Rect2(r.position + Vector2(60, 388), Vector2(260, 56)), "Fight again", b.again)
	_box(Rect2(r.position + Vector2(340, 388), Vector2(260, 56)), "Main menu", b.leave)
