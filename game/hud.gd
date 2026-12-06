class_name Hud
extends Control
## The command panel. Everything is drawn fresh each frame; every button registers the area it was drawn in.

const FONT := preload("res://assets/fonts/DejaVuSansCondensed.ttf")
const BOLD := preload("res://assets/fonts/DejaVuSansCondensed-Bold.ttf")
const INK := Color(0.82, 0.9, 0.92)
const DIM := Color(0.5, 0.62, 0.66)
const GREEN := Color(0.4, 1.0, 0.62)
const GOLD := Color(1.0, 0.82, 0.38)
const ALARM := Color(1, 0.25, 0.18)
const LOW := 17               ## The smallest text. At 1600 x 900 that is 14 pixels on the screen.
const FEED_S := 11.0          ## Seconds a message stays.
const SETTLE := 0.6           ## Seconds the strike plan takes no clicks after a click on the sea opened or changed it.
const ROLE := [Color(0.45, 0.8, 1.0), Color(0.45, 0.95, 0.6), Color(1.0, 0.55, 0.35)]

var b: Battle
var menu := false
var _give_up_at := -99.0              ## When Surrender was clicked once.
var over := -1.0
var mouse := Vector2(-99, -99)
var _hot: Array = []          ## [rect, left click, right click, tip]
var _pings: Array = []
var command: Command           ## The bar at the bottom.
var _map := Rect2()
var _on_map := false
var covers: Array[Rect2] = []  ## Where the panels and messages are. Nothing on the map is written there.
var _cover: Array[Rect2] = []
var _rest := 0.0               ## How long the mouse has been on the same ship.
var _rest_on: Sim.Ship
var _press := {}              ## Buttons that were just pressed, for a short flash.
var _plans := {}
var _plan_at := -99.0
var _sliders := Sliders.new()
var _ship_pic := Node2D.new()  ## The picked ship in the damage panel, with its own material so it shows fire and water.
var _pic_of := -1
var _drawn := 1.0              ## Seconds since it was drawn.
var salvo := {}                ## What the planner would do now.
var _guns: Array = []
var log_open := false
var guide: Guide               ## The first steps of a new player.
var _chat: LineEdit            ## Only with other people.
var _log_from := 0             ## How far the log is scrolled back.
var _log_at := Rect2()
var _slide := {}               ## The bar being dragged: {rect, key, n, per}
const MARK := {"radar": "RADAR", "power": "POWER", "engine": "ENG", "sam0": "SAM", "sam1": "SAM", "asm": "SSM", "gun": "GUN", "ciws": "CIWS", "control": "DC", "cats": "CATS", "wires": "WIRES", "rudder": "STEER", "hangar": "HANG", "sonar": "SONAR", "tubes": "TORP", "tanks": "TANKS"}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	command = Command.new(self)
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
	if b.link:
		_chat = Lobby.entry("Message, Enter sends it", 120)
		_chat.visible = false
		_chat.text_submitted.connect(func(t: String) -> void:
			if b.link and t.strip_edges(): b.link.ask({"t": "say", "text": t})
			_hush())
		_chat.focus_exited.connect(_hush)
		add_child(_chat)
	_ship_pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ship_pic.draw.connect(func() -> void:
		if b.picked: Art.draw(_ship_pic, b.picked.type, Vector2.ZERO, 0.0, 940.0 if b.picked.hull.n > 12 else 680.0))
	add_child(_ship_pic)


## The line for messages to the other players.
func talk() -> void:
	if not _chat: return
	_chat.visible = true
	_chat.position = Vector2(10, size.y - Battle.BOTTOM - 48)
	_chat.size = Vector2(560, 38)
	_chat.grab_focus()


func talking() -> bool:
	return _chat != null and _chat.visible


func _hush() -> void:
	_chat.text = ""
	if _chat.visible:
		_chat.visible = false
		_chat.release_focus()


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
	if not b.frozen_hud and not Battle.test:
		mouse = get_local_mouse_position()
	_rest = _rest + delta if b.hovered and b.hovered == _rest_on else 0.0
	_rest_on = b.hovered
	if b.now - _plan_at > 0.2 or b.now < _plan_at or b.paused:
		_plan_at = b.now
		_plans.clear()
		if b.target and b.leads():
			for pct: int in [25, 50, 100]:
				_plans[pct] = b.sim.plan_strike(b.me, b.target, pct, b.together)
		_replan()
	_sliders.visible = menu and over < 0.0
	# Text and icons are the most expensive part of a frame, and twenty or thirty times a second is enough for them.
	# If possible not in the same frame as a tick of the battle.
	_drawn += delta
	if _drawn >= (0.045 if b.ticked else 0.03) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or over >= 0.0:
		_drawn = 0.0
		queue_redraw()


func _replan() -> void:
	salvo = {}
	_guns = []
	if b.planning and b.leads():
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


func _input(e: InputEvent) -> void:
	if talking():
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
			_hush()
			get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton or e is InputEventKey:
		_drawn = 1.0


func _gui_input(e: InputEvent) -> void:
	if b.frozen_hud:
		return
	if e is InputEventMouseButton:
		if log_open and _log_at.has_point(e.position) and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if e.pressed: _log_from = maxi(0, _log_from + (3 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -3))
			accept_event()
			return
		if not e.pressed:
			if e.button_index == MOUSE_BUTTON_LEFT:
				command.drop(e.position)
				_slide = {}
			if e.button_index != MOUSE_BUTTON_WHEEL_UP and e.button_index != MOUSE_BUTTON_WHEEL_DOWN:
				_on_map = false
			return
		if not menu and over < 0.0 and command.press(e.position, e.button_index):
			accept_event()
			return
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.position.y > size.y - Battle.BOTTOM and not _map.has_point(e.position):
			accept_event()      # Next to the lanes nothing happens, also not to the map.
			return
		if e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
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
		if _slide:
			_drag_fire(e.position)
			accept_event()
		elif _on_map:
			b.look_at_map(_from_map(e.position))
			accept_event()


## The mouse is on the sea, not on a panel.
func on_sea() -> bool:
	return Rect2(Vector2.ZERO, size - Vector2(0, Battle.BOTTOM)).has_point(mouse) and not _hot.any(func(h: Array) -> bool: return h[0].has_point(mouse))


func _from_map(p: Vector2) -> Vector2:
	return ((p - _map.position) / _map.size).clamp(Vector2.ZERO, Vector2.ONE) * Battle.SIZE


func _to_map(p: Vector2) -> Vector2:
	return _map.position + (p / Battle.SIZE) * _map.size


# ---------------------------------------------------------------- pieces

func txt(p: Vector2, s: String, sz := LOW, c := INK, f: Font = FONT, align := 0, w := 0.0) -> void:
	var x := p.x
	if align:
		x += (w - command.wide(s, sz, f)) * (0.5 if align == 1 else 1.0)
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
	_cover = []
	var w := size.x
	var h := size.y
	var y := h - Battle.BOTTOM
	_cover.append(Rect2(0, y, w, Battle.BOTTOM))
	_minimap(Rect2(11, y + 48, 384, 230.4))
	command.draw(406, y + 14, w - 416, Battle.BOTTOM - 22)
	_top(w)
	_feed(y)
	_hint(w, y)
	_banner(w)
	_damage_panel(w, y)
	_planner(w, y)
	_kill_log(w, y)
	if not menu and over < 0.0: b.peek.frame(self)
	covers = _cover
	_tips()
	command.ghost()
	if over >= 0.0:
		_end(w, h)
	elif menu:
		_menu(w, h)


func _minimap(r: Rect2) -> void:
	_map = r
	var go := [["WHOLE MAP", "M", KEY_M, "Shows the whole sea, or goes back to your carrier."], ["CARRIER", "F", KEY_F, "Looks at your carrier." if b.me.alive else "Looks at your ships and the carriers of your friends, one after the other."], ["LAST ALARM", "V", KEY_V, "Looks at the place of the last alarm."]]
	var x := r.position.x - 3
	var names := 0.0
	for g: Array in go: names += command.wide(g[0], LOW, BOLD)
	for i in 3:
		var q := Rect2(x, r.position.y - 33, command.wide(go[i][0], LOW, BOLD) + (r.size.x + 2 - names) / 3, 26)
		button("go" + go[i][1], q, Color(0.45, 0.75, 0.8), false, true, func() -> void:
			b._key(go[i][2])
			if i == 0 and b.cam.zoom.x > 0.3: b._key(KEY_F), Callable(), go[i][3])
		txt(q.position + Vector2(0, 19), go[i][0], LOW, INK, BOLD, 1, q.size.x - 23)
		command.cap(Vector2(q.end.x - 3, q.position.y + 3), go[i][1])
		x += q.size.x + 2
	plate(r.grow(3), Color(0.12, 0.18, 0.2))
	draw_rect(r, Color(0.02, 0.07, 0.1))
	var k := r.size.x / Sim.W
	_sight(r, b.sim.sensors(b.me.team), k)
	for z: Dictionary in b.sim.zones:
		draw_arc(_to_map(b.pos(z.x, z.y)), Sim.ZONE_R * k, 0, TAU, 24, Color(0.6, 0.7, 0.7, 0.6) if z.owner < 0 else Art.paint(z.owner), 2.0)
	for m in b.sim.missiles:
		if m.kind == 0 and b._can_see(m):
			draw_rect(Rect2(_to_map(Vector2(m.x, m.y) * Battle.K) - Vector2.ONE, Vector2(2.5, 2.5)), Color(1, 0.9, 0.4) if m.team == b.me.team else Color(1, 0.35, 0.8))
	for p in b.sim.planes:
		if (p.st == Sim.P.AIR or p.st == Sim.P.HOME) and (p.team == b.me.team or b.sim.visible(p)):
			var q := _to_map(b.pos(p.x, p.y))
			if r.has_point(q):
				draw_rect(Rect2(q - Vector2.ONE, Vector2(2.5, 2.5)), Art.paint(p.team).lightened(0.45))
	for s in b.sim.ships:
		var mine := s.team == b.me.team
		if not mine and not b.sim.known(s):
			continue
		var q := _to_map(b.pos(s.x, s.y) if mine or b.sim.visible(s) else b.pos(s.lx, s.ly))
		var e := 4.5 if s.slot < 0 else 3.0
		var sc := Color(Art.paint(s.team), 1.0 if mine or b.sim.visible(s) else 0.5)
		if b.ally(s):      # As on the sea: your ships are round, those of friends are rings, theirs are diamonds.
			draw_circle(q, e, sc.darkened(0.75))
			draw_arc(q, e - 0.5, 0, TAU, 16, sc.lightened(0.1), 2.0)
		elif mine:
			draw_circle(q, e, sc)
			if s.slot < 0: draw_arc(q, e, 0, TAU, 16, Color.WHITE, 1.0)
		else:
			var dia := PackedVector2Array([q - Vector2(0, e * 1.4), q + Vector2(e * 1.4, 0), q + Vector2(0, e * 1.4), q - Vector2(e * 1.4, 0)])
			draw_colored_polygon(dia, sc)
			if s.slot < 0:
				dia.append(dia[0])
				draw_polyline(dia, Color.WHITE, 1.0)
	for s in b.sim.subs:
		var mine := s.team == b.me.team
		if not mine and b.sim.tick - s.seen > Deep.LOST and not b.reveal:
			continue
		var q := _to_map(b.pos(s.x, s.y) if mine or b.sim.visible(s) else b.pos(s.lx, s.ly))
		var c := Color(Art.paint(s.team).lightened(0.25), 1.0 if mine or b.sim.visible(s) else 0.55)
		draw_line(q - Vector2(5, 0), q + Vector2(5, 0), Color(1, 1, 1, c.a), 1.5)
		draw_colored_polygon(PackedVector2Array([q + Vector2(-4, 1), q + Vector2(4, 1), q + Vector2(2, 4.5), q + Vector2(-2, 4.5)]), c if not b.ally(s) else c.darkened(0.5))
	for t in b.sim.torps:
		if b.depths.shows(t):
			draw_rect(Rect2(_to_map(b.pos(t.x, t.y)) - Vector2.ONE, Vector2(2.5, 2.5)), Color(1, 0.9, 0.4) if t.team == b.me.team else Color(1, 0.35, 0.8))
	for p: Array in _pings:
		draw_arc(_to_map(p[0]), 4 + 22 * fmod(p[2], 0.8) / 0.8, 0, TAU, 20, Color(p[1], 1.0 - p[2] / 2.4), 2.0)
	var vp := Vector2(size.x, size.y - Battle.BOTTOM) / b.cam.zoom.x
	var c := b.cam.position - Vector2(0, Battle.BOTTOM / 2 / b.cam.zoom.x)
	var v := Rect2(_to_map(c - vp / 2), vp / Battle.SIZE * r.size).intersection(r)
	draw_rect(v, Color(1, 1, 1, 0.85), false, 1.5)


var _sensors := PackedInt64Array()
var _circles := PackedVector2Array()      ## What we see on the small map: circles of 24 points, cut off at its edge.
var _order := PackedInt32Array()


func _sight(r: Rect2, a: PackedInt64Array, k: float) -> void:
	if a != _sensors:
		_sensors = a
		_circles.clear()
		_order.clear()
		for i in range(0, a.size(), 5):
			var c := r.position + Vector2(a[i], a[i + 1]) * k
			var first := _circles.size()
			for j in 24:
				_circles.append((c + Vector2.from_angle(j * TAU / 24) * (a[i + 2] * k)).clamp(r.position, r.end))
				if j > 1:
					_order.append(first)
					_order.append(first + j - 1)
					_order.append(first + j)
	if _circles:
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _order, _circles, [Color(0.12, 0.3, 0.34, 0.35)])


var _care_at := Rect2()


## The ship the admiral looks after, cut open: water, fire, what is broken and where the crew is.
func _damage_panel(w: float, y: float) -> void:
	_care_at = Rect2()
	var s := b.picked
	_ship_pic.visible = s != null and s.fleet == b.me and not menu and over < 0.0
	if not _ship_pic.visible:
		return
	var h := s.hull
	var long := 940.0 if h.n > 12 else 680.0      # A carrier has more sections, they need the room for their names.
	var mid := long / 2 + 29
	var deep_ := long * 0.1 - 60.0
	var r := Rect2(w - long - 68, y - 356 - deep_, long + 58, 348 + deep_)
	_cover.append(r)
	_care_at = r
	draw_rect(r, Color(0.025, 0.06, 0.08, 0.93))
	draw_rect(r, Color(0.35, 0.6, 0.62), false, 1.5)
	_hot.append([r, func() -> void: pass, Callable(), ""])
	txt(r.position + Vector2(16, 28), s.name, 20, Color.WHITE, BOLD)
	txt(r.position + Vector2(16, 49), Data.label(s.type), LOW, DIM)
	var sx := maxf(230.0, BOLD.get_string_size(s.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 40)      # What she is doing, beside her name.
	var close := Rect2(r.end.x - 38, r.position.y + 8, 30, 28)
	button("close", close, Color(0.5, 0.7, 0.75), false, true, func() -> void: b.picked = null, Callable(), "Leave her to her crew.")
	txt(close.position + Vector2(0, 20), "X", LOW, INK, BOLD, 1, 30)
	var state := h.doing if h.doing else "All well"
	var bad := h.hopeless > 4
	command.fit(r.position + Vector2(sx, 28), "May abandon ship: " + h.reason if bad and h.reason else state, 18, Color(1, 0.45, 0.35) if bad else (GOLD if h.doing else GREEN), BOLD, r.size.x - sx - 48)
	var facts := PackedStringArray()
	if h.boat: facts.append("at the surface" if s.up else "under pressure, water comes in fast" if h.flooded() > 2 else "submerged")
	if absi(h.list) >= 10: facts.append("leans %d° to %s" % [absi(h.list) / 10, "starboard" if h.list > 0 else "port"])
	if h.flooded() > 2: facts.append("%d t of water" % (int(Data.SHIPS[s.type].tons) * h.total_water() / Hull.FULL / 10 * 10))
	if h.crew < 990: facts.append("crew %d%%" % (h.crew / 10))
	if h.works("power") == 0: facts.append("no electricity")
	if facts: command.fit(r.position + Vector2(sx, 49), ", ".join(facts), LOW, INK, FONT, r.size.x - sx - 48)
	# The ship itself, bow to the right.
	if _pic_of != s.id:
		_pic_of = s.id
		_ship_pic.material = Art.material(s.team)
		var half: float = Art.meta[s.type].px / 2.0
		_ship_pic.material.set_shader_parameter("halfsize", Vector2(half, half * (0.23 if s.slot < 0 else 0.125)))
		_ship_pic.material.set_shader_parameter("sections", float(h.n))
	_ship_pic.position = r.position + Vector2(mid, 164 + deep_ / 2)
	_ship_pic.queue_redraw()
	_ship_pic.material.set_shader_parameter("float_", Vector3.ZERO)
	if b.ship_views.has(s.id):
		b.ship_views[s.id].show_damage(_ship_pic.material)
	# The sections below it.
	var cw := long * 0.96 / h.n
	var x0 := r.position.x + mid + long / 2 * 0.96
	var top := r.position.y + 222 + deep_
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
			var mw := command.wide(MARK[p.kind], LOW, BOLD)
			var k := minf(1.0, q.size.x / mw)
			draw_set_transform(Vector2(q.position.x + (q.size.x - mw * k) / 2, ty), 0.0, Vector2(k, 1.0))
			draw_string_outline(BOLD, Vector2.ZERO, MARK[p.kind], HORIZONTAL_ALIGNMENT_LEFT, -1, LOW, 4, Color(0.02, 0.04, 0.05, 0.8))
			draw_string(BOLD, Vector2.ZERO, MARK[p.kind], HORIZONTAL_ALIGNMENT_LEFT, -1, LOW, c)
			draw_set_transform(Vector2.ZERO)
			if p.broken > 0:
				draw_rect(Rect2(q.position.x + 3, ty + 3, q.size.x - 6, 3), Color(0, 0, 0, 0.6))
				draw_rect(Rect2(q.position.x + 3, ty + 3, (q.size.x - 6) * (1.0 - p.broken / 1000.0), 3), c)
			tips.append(p.name + (" works" if p.broken == 0 and not dead else (" has no electricity" if p.broken == 0 else (" needs new parts: go home, or buy them" if p.wreck else " is broken, %d%% repaired" % (100 - p.broken / 10)))))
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
	txt(Vector2(r.position.x + 16, r.end.y - 9), "Green dots: the crew. Click a section to send them there.", LOW, DIM)
	if h.wrecks() > 0:
		var cost := b.sim.spares_cost(s)
		var q := Rect2(r.end.x - 212, r.end.y - 30, 204, 25)
		button("spares", q, GOLD, false, b.me.points >= cost * 1000, func() -> void:
			b.order({"t": "spares", "ship": s.id})
			Sfx.play("click", -4.0, 0.0), Callable(), "Flies new parts out to her, so the crew can repair what is destroyed (red).\nGoing home does the same for free, but takes her out of the fight.")
		txt(q.position + Vector2(0, 18), "New parts: %d points" % cost, LOW, Color.WHITE if b.me.points >= cost * 1000 else DIM, BOLD, 1, q.size.x)


func _waiting() -> bool:
	return (b.me.ships + b.me.subs).any(func(s: Sim.Ship) -> bool: return not s.asm_queue.is_empty()) or b.me.planes.any(func(p: Sim.Jet) -> bool: return p.on_strike and p.asm_n > 0)


## Who fires how much at whom, and when it arrives.
func _planner(w: float, y: float) -> void:
	if not b.planning or menu or over >= 0.0 or not b.leads() or b.aim.is_empty():
		return
	var rows := maxi(1, _guns.size())
	var r := Rect2(w - 758, y - 8 - 214 - maxi(rows * 46, b.aim.size() * 34), 748, 214 + maxi(rows * 46, b.aim.size() * 34))
	_cover.append(r)
	draw_rect(r, Color(0.045, 0.05, 0.06, 0.94))
	draw_rect(r, Color(0.75, 0.38, 0.3), false, 1.5)
	_hot.append([r, func() -> void: pass, Callable(), ""])
	txt(r.position + Vector2(16, 28), "STRIKE PLAN", 19, Color(1, 0.55, 0.4), BOLD)
	var close := Rect2(r.end.x - 38, r.position.y + 8, 30, 28)
	button("closeplan", close, Color(0.75, 0.55, 0.5), false, true, func() -> void: b.planning = false, Callable(), "Close the plan. Nothing is fired.")
	txt(close.position + Vector2(0, 20), "X", LOW, INK, BOLD, 1, 30)
	# Left: the targets.
	var x := r.position.x + 16
	var top := r.position.y + 62
	txt(Vector2(x, top - 8), "Targets", LOW, DIM)
	var given: Dictionary = salvo.get("given", {})
	for i in b.aim.size():
		var a: Array = b.aim[i]
		var t: Sim.Ship = a[0]
		var q := Rect2(x, top + i * 34, 300, 30)
		var foe := Art.paint(t.team)
		draw_rect(q, foe.darkened(0.8))
		var n: int = given.get(t.id, 0)
		_hot.append([q, func() -> void: b.look_at_map(b.pos(t.lx, t.ly)), func() -> void: b.aim_at(t), "%s, %s\nLeft-click: look there. Right-click: take it off the list." % [t.name, Data.label(t.type)]])
		command.fit(q.position + Vector2(8, 21), t.name, LOW, foe.lightened(0.7), BOLD, 170)
		txt(q.position + Vector2(0, 21), str(n), 17, GOLD if n else DIM, BOLD, 2, 222)
		_step("less%d" % i, Rect2(q.end.x - 68, q.position.y + 2, 30, 26), "-", a[1] > 1, func() -> void: a[1] -= 1; _replan(), "A smaller share of the missiles")
		_step("more%d" % i, Rect2(q.end.x - 34, q.position.y + 2, 30, 26), "+", a[1] < 9, func() -> void: a[1] += 1; _replan(), "A bigger share of the missiles")
	txt(Vector2(x, top + b.aim.size() * 34 + 16), "Click more enemies to add them" if b.aim.size() < 6 else "Six targets are the most", LOW, DIM)
	# Right: who fires.
	x = r.position.x + 336
	var wide := r.end.x - 16 - x
	txt(Vector2(x, top - 8), "Missiles", LOW, DIM)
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
			if g.get("sub", false): who = "Submarines"
			Art.draw_icon(self, g.key if g.get("sub", false) else _ship_with(g.key), b.me.team, Rect2(q.position + Vector2(2, 2), Vector2(38, 38)))
		txt(q.position + Vector2(46, 17), who + ", " + arm.name, LOW, INK, BOLD)
		var bar := Rect2(q.position.x + 80, q.position.y + 25, wide - 80 - 124, 10)
		if g.n > 0:
			draw_rect(bar, Color(0, 0, 0, 0.6))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * n / g.n, 10)), Color(1, 0.5, 0.25))
			for k in range(1, int(g.n / g.per)):
				if g.n / g.per <= 40: draw_rect(Rect2(bar.position.x + bar.size.x * k * g.per / g.n, bar.position.y, 1, 10), Color(0, 0, 0, 0.5))
			draw_rect(Rect2(bar.position.x + bar.size.x * n / g.n - 3, bar.position.y - 4, 6, 18), Color.WHITE)
			txt(q.position + Vector2(0, 27), "%d / %d" % [n, g.n], LOW, GOLD if n else DIM, BOLD, 2, wide - 8)
			var tip := "%d of %d missiles. Drag, or click - and +." % [n, g.n]
			if g.get("sub", false): tip += "\nFiring shows the enemy where they are."
			if g.air: tip += "\nEach aircraft carries %d." % g.per
			if g.far: tip += "\n%d more are too far away." % g.far
			_hot.append([bar.grow_individual(6, 7, 6, 7), func() -> void:
				_slide = {"rect": bar, "key": g.key, "n": g.n, "per": g.per}
				_drag_fire(mouse), Callable(), tip])
			_step("f-" + g.key, Rect2(q.position.x + 46, q.position.y + 21, 24, 18), "-", n > 0, func() -> void: _set_fire(g.key, n - g.per, g.n), tip)
			_step("f+" + g.key, Rect2(bar.end.x + 10, q.position.y + 21, 24, 18), "+", n < g.n, func() -> void: _set_fire(g.key, n + g.per, g.n), tip)
		else:
			txt(q.position + Vector2(46, 36), "too far away, bring the fleet closer" if g.far else ("none on strike duty and ready" if g.air else "empty or already firing"), LOW, GOLD.darkened(0.15) if g.far else DIM)
	if _guns.is_empty():
		txt(Vector2(x, top + 24), "Nobody has an anti-ship missile left.", LOW, DIM)
	# Settings.
	var by := r.end.y - 112
	var hw := (r.size.x - 32 - 16) / 3
	var sets := [
		["ALL AT ONCE", b.together, func() -> void: b.together = true; _replan(), "Ships hold their fire until the aircraft fly past them, and everything arrives in the same seconds. Also for R, E and Q.\nHardest to stop, but it takes longer and the target may move away."],
		["IN TWO WAVES", not b.together, func() -> void: b.together = false; _replan(), "Ships fire now, the aircraft follow. Quicker, and the first wave empties the enemy's launchers."],
		["FIGHTER ESCORT", b.escort, func() -> void: b.escort = not b.escort; _replan(), "Fighters on strike duty fly ahead of the aircraft that carry the missiles. Off: they stay on board."]]
	for i in 3:
		var q := Rect2(r.position.x + 16 + i * (hw + 8), by, hw, 32)
		button("set%d" % i, q, Color(0.45, 0.75, 0.95), sets[i][1], true, sets[i][2], Callable(), sets[i][3])
		txt(q.position + Vector2(0, 22), sets[i][0], LOW, Color.WHITE if sets[i][1] else DIM, BOLD, 1, hw)
	# Fire.
	var go := Rect2(r.position.x + 16, r.end.y - 68, r.size.x - 32, 54)
	var n: int = salvo.get("n", 0)
	button("fire", go, Color(1.0, 0.3, 0.18), n > 0, n > 0, b.fire_plan, Callable(), "Carries out the plan. Then the STRIKE box shows how it forms up. Until a missile has left, you can still call it off.")
	txt(go.position + Vector2(18, 35), "EXECUTE PLAN: %d MISSILE%s" % [n, "" if n == 1 else "S"] if n else "NOTHING TO FIRE", 22, Color.WHITE if n else DIM, BOLD)
	if n:
		var first: int = salvo.first / Sim.TPS
		var last: int = salvo.eta / Sim.TPS
		first += Sim.LATE / Sim.TPS
		last += Sim.LATE / Sim.TPS
		txt(go.position + Vector2(0, 34), ("there in %d s" % last if absi(last - first) < 4 else "there in %d s and %d s" % [first, last]), 17, GOLD, BOLD, 2, go.size.x - 44)
		command.cap(Vector2(go.end.x - 14, go.get_center().y - 10), "R")
	# A click on an enemy opens the plan or makes it taller, and the panel may then be under the mouse.
	# Another click right after it (a double-click, or the same ship once more) only plans, it never lands on FIRE.
	if Time.get_ticks_msec() / 1000.0 - b.aimed < SETTLE:
		_hot.append([r, func() -> void: pass, Callable(), ""])


func _step(id: String, q: Rect2, s: String, can: bool, f: Callable, tip: String) -> void:
	button(id, q, Color(1, 0.6, 0.4), false, can, f, Callable(), tip)
	txt(q.position + Vector2(0, q.size.y * 0.5 + 6), s, 17, Color.WHITE if can else DIM, BOLD, 1, q.size.x)


func _ship_with(weapon: String) -> String:
	for s in b.me.ships + b.me.subs:
		if s.asm == weapon: return s.type
	return b.me.carrier.type


## A strike was ordered and something of it has not been fired yet.
func holding() -> bool:
	return not b.me.op.is_empty() and _waiting()


func _tick(q: Rect2, label: String, key: String, tip: String) -> void:
	var on: bool = Sfx.level[key] > 0.0
	button(key, q, Color(0.45, 0.8, 0.7), on, true, func() -> void:
		Sfx.set_level(key, 0.0 if on else 1.0)
		Sfx.save()
		_log_from = 0, Callable(), tip)
	txt(q.position + Vector2(0, q.size.y / 2 + 6), label, LOW, Color.WHITE if on else DIM, BOLD, 1, q.size.x)


## Who got whom, top right. Closed it only shows the latest for a while.
func _kill_log(w: float, y: float) -> void:
	if menu or over >= 0.0:
		return
	var tab := Rect2(w - 98, 8, 90, 26)
	button("log", tab, Color(0.45, 0.75, 0.8), log_open, true, func() -> void: log_open = not log_open, Callable(), "The kill log. Shows only kills unless you change the filters.")
	txt(tab.position + Vector2(14, 19), "LOG", LOW, INK, BOLD)
	command.cap(tab.position + Vector2(84, 3), "L")
	_cover.append(tab)
	var eye := Rect2(w - 216, 8, 112, 26)
	button("watch", eye, Color(0.45, 0.75, 0.8), false, true, func() -> void: b.director.turn(true), Callable(), "Looks for the action by itself, and the panels go away. Your orders with keys still work. K comes back.")
	txt(eye.position + Vector2(12, 19), "WATCH", LOW, INK, BOLD)
	command.cap(eye.position + Vector2(106, 3), "K")
	_cover.append(eye)
	var rows := b.kills.filter(func(o: Dictionary) -> bool:
		return Sfx.level["log_" + o.kind] > 0.0 and Sfx.level["log_ours" if o.lost == b.me.team else "log_theirs"] > 0.0)
	var top := 42.0
	var most := 7
	if log_open:
		# Keeps clear of the panels that open at the bottom.
		most = 9 if b.planning or b.picked else 18
		_log_at = Rect2(w - 596, 4, 592, 82 + most * 22)
		_cover.append(_log_at)
		draw_rect(_log_at, Color(0.025, 0.06, 0.08, 0.9))
		draw_rect(_log_at, Color(0.35, 0.6, 0.62), false, 1.5)
		_hot.insert(maxi(0, _hot.size() - 1), [_log_at, func() -> void: pass, Callable(), ""])
		button("log", tab, Color(0.45, 0.75, 0.8), true, true, func() -> void: log_open = false, Callable(), "Close the log.")
		txt(tab.position + Vector2(14, 19), "LOG", LOW, INK, BOLD)
		command.cap(tab.position + Vector2(84, 3), "L")
		txt(_log_at.position + Vector2(12, 24), "KILL LOG", LOW, GREEN, BOLD)
		var x := _log_at.position.x + 10
		for t: Array in [["KILLS", "log_kill", 74, "Aircraft shot down and ships lost"], ["DAMAGE", "log_damage", 96, "Ships hit and aircraft wounded"], ["STOPPED", "log_stop", 104, "Anti-ship missiles that were shot down"], ["OUR LOSSES", "log_ours", 134, "What happened to us"], ["ENEMY LOSSES", "log_theirs", 158, "What happened to them"]]:
			_tick(Rect2(x, 40, t[2], 26), t[0], t[1], t[3])
			x += t[2] + 2
		top = 74.0
		_log_from = clampi(_log_from, 0, maxi(0, rows.size() - most))
		if rows.is_empty():
			txt(Vector2(_log_at.position.x + 12, top + 22), "Nothing yet.", LOW, DIM)
	else:
		_log_at = Rect2()
		rows = _together(rows)
	var last := rows.size() - 1 - (_log_from if log_open else 0)
	for i in most:
		if last - i < 0:
			break
		var o: Dictionary = rows[last - i]
		var a := 1.0 if log_open else clampf(9.0 - (b.now - o.t), 0.0, 1.0)
		if a <= 0.0:
			break
		var q := Rect2(w - 592, top + i * 22, 584, 21)
		var mine: bool = o.lost == b.me.team
		var foe: Color = Art.paint(1 - b.me.team).lightened(0.35)
		var own: Color = Art.paint(b.me.team).lightened(0.45)
		var parts := [[o.who, foe if mine else own, BOLD], [o.with, GOLD, FONT],
			[{"kill": "killed", "damage": "hit", "stop": "stopped"}[o.kind], Color(0.75, 0.8, 0.82), FONT], [o.what + (" x%d" % o.n if o.n > 1 else ""), own if mine else foe, BOLD]]
		var x := q.end.x - 6
		for k in range(3, -1, -1):
			if parts[k][0] == "":
				continue
			var tw: float = parts[k][2].get_string_size(parts[k][0], HORIZONTAL_ALIGNMENT_LEFT, -1, LOW).x
			x -= tw
			parts[k].append(x)
			x -= 8
		if not log_open:
			draw_rect(Rect2(x, q.position.y, q.end.x - x, 21), Color(0.02, 0.05, 0.07, 0.7 * a))
			_cover.append(Rect2(x, q.position.y, q.end.x - x, 21))
		elif q.has_point(mouse):
			draw_rect(q, Color(1, 1, 1, 0.07))
		for p: Array in parts:
			if p.size() > 3:
				txt(Vector2(p[3], q.position.y + 16), p[0], LOW, Color(p[1], a), p[2])
		if log_open:
			txt(q.position + Vector2(6, 16), "%02d:%02d" % [o.at / 1200, o.at / Sim.TPS % 60], LOW, DIM)
			_hot.append([q, func() -> void: b.look_at_map(o.p), Callable(), "Click: look there"])


## The same again within a few seconds is one line with a number.
func _together(rows: Array) -> Array:
	var out: Array = []
	for o: Dictionary in rows.slice(maxi(0, rows.size() - 30)):
		if b.now - o.t > 9.0: continue
		var same := -1
		for i in out.size():
			var q: Dictionary = out[i]
			if q.kind == o.kind and q.lost == o.lost and q.who == o.who and q.with == o.with and q.what == o.what: same = i
		var c := o.duplicate()
		if same >= 0: c.n += out.pop_at(same).n
		out.append(c)
	return out


func _top(w: float) -> void:
	var d := b.sim.defcon()
	var r := Rect2(w / 2 - 198, 0, 396, 44)
	_cover.append(r)
	plate(r, Color(0.04, 0.07, 0.085, 0.9))
	var cols := [Color(1, 0.25, 0.2), Color(1, 0.5, 0.25), Color(1, 0.8, 0.35), Color(0.5, 0.9, 0.6), Color(0.45, 0.75, 1)]
	txt(Vector2(r.position.x + 14, 29), "DEFCON", LOW, DIM, BOLD)
	for i in 5:
		var n := 5 - i
		var q := Rect2(r.position.x + 95 + i * 27, 10, 24, 24)
		draw_rect(q, cols[n - 1] if n == d else Color(1, 1, 1, 0.06))
		txt(q.position + Vector2(0, 18), str(n), LOW, Color(0.03, 0.05, 0.06) if n == d else DIM, BOLD, 1, 24)
	txt(Vector2(r.position.x + 243, 29), "%02d:%02d" % [b.sim.tick / 1200, b.sim.tick / Sim.TPS % 60], 19, INK, BOLD)
	txt(Vector2(r.position.x, 29), "PAUSED" if b.paused else "%dx" % Battle.SPEEDS[b.speed], LOW, GOLD if b.paused or b.speed else DIM, BOLD, 2, 382)
	if b.linked() or b.sim.fleets.size() > 2 and over < 0.0: _others(r)
	var menu_r := Rect2(r.position.x - 84, 0, 78, 44)      # Esc, for those without keys.
	_cover.append(menu_r)
	button("menu", menu_r, Color(0.4, 0.8, 0.8), false, true, func() -> void: b._key(KEY_ESCAPE), Callable(), "The menu. Esc does the same.")
	txt(menu_r.position + Vector2(0, 29), "MENU", LOW, INK, BOLD, 1, menu_r.size.x)
	_hot.append([r, b.faster, b._key.bind(KEY_SPACE), "The lower the DEFCON, the faster points, launchers and jets. At DEFCON 1 no ships arrive, nothing is repaired and air defence missiles are not refilled.\nSpace or a right-click pauses, Tab or a click changes the speed.%s" % ("\nThe speed changes once all players want it. Enter: write to them." if b.linked() else "")])


## Beside the clock: who else is in the battle, and how far away. With several fleets also who still has a carrier.
func _others(r: Rect2) -> void:
	var m := b.link
	if b.linked() and b.wish > b.speed and b.me.alive: txt(Vector2(r.position.x, 64), "You want %dx, the others do not yet" % Battle.SPEEDS[b.wish], LOW, DIM, FONT, 1, r.size.x)
	var two := b.sim.fleets.size() == 2
	for side in 2:
		var room := (r.position.x - 24) if side == 0 else (size.x - r.end.x - 24 - 98)      # The button of the log is in the corner.
		var x := 0.0
		var y := 8.0
		for f in b.sim.fleets:
			if (f.team == b.me.team) != (side == 0) or f == b.me and not two: continue
			var i := f.id
			var t := b.who(f)
			var ms := 0
			var bad := false
			if b.linked():
				var si := m.seat_of(i)
				var s: Dictionary = m.seats[si]
				ms = m.ping if not m.hosting and si == 0 else (s.ping if m.hosting else 0)
				bad = s.who == Match.Who.HUMAN and s.away or si == 0 and m.lost_at > 0
				if s.who != Match.Who.HUMAN: ms = 0
				if s.who == Match.Who.CPU and not t.begins_with("Computer"): t += " (computer)"
			if bad: t += "  no connection"
			elif not f.alive: t += "  lost"
			elif ms and (two or ms > 250): t += "  %d ms" % ms
			var tw := minf(command.wide(t, LOW, BOLD) + 30, room)
			if x + tw > room:
				x = 0.0
				y += 32.0
			var q := Rect2(r.position.x - 12 - x - tw if side == 0 else r.end.x + 12 + x, y, tw, 28)
			draw_rect(q, Color(0.12, 0.2, 0.23, 0.95) if q.has_point(mouse) and not two else Color(0.04, 0.07, 0.085, 0.85))
			draw_rect(Rect2(q.position if side else Vector2(q.end.x - 4, y), Vector2(4, 28)), Art.paint(f.team) if f.alive else DIM.darkened(0.4))
			command.fit(q.position + Vector2(13, 20), t, LOW, ALARM if bad else (GOLD if ms > 250 else (INK if f.alive else DIM)), BOLD, tw - 26)
			if not f.alive: draw_line(q.position + Vector2(13, 14), q.position + Vector2(13 + command.wide(b.who(f), LOW, BOLD), 14), DIM, 1.5)
			_cover.append(q)
			if not two:
				var go := b.watch.bind(f) if side == 0 and f.alive else func() -> void: pass
				_hot.append([q, go, Callable(), "%s, %s.%s" % [b.who(f), f.carrier.name if f.alive else "has lost the carrier", "\nClick: look there." if side == 0 and f.alive else ""]])
			x += tw + 8


func _feed(y: float) -> void:
	var n := 0
	for i in range(b.feed.size() - 1, -1, -1):
		var f: Array = b.feed[i]
		var a := clampf(FEED_S - (b.now - f[2]), 0.0, 1.0)
		if a <= 0.0:
			break
		var c: Color = f[1]
		var r := Rect2(10, y - (guide.room() if guide and guide.on() else 84.0) - n * 28, FONT.get_string_size(f[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 24, 26)      # Above the line where the tips are.
		draw_rect(r, Color(0.02, 0.05, 0.07, 0.72 * a))
		draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color(c, a).lerp(Color(1, 1, 1, a), clampf(1.0 - (b.now - f[2]) * 2.0, 0.0, 1.0)))
		txt(r.position + Vector2(14, 19), f[0], 18, Color(c, a))
		_cover.append(r)
		n += 1


## One short tip at a time, only while it applies. Replaces a tutorial.
func _hint(w: float, y: float) -> void:
	var s := ""
	var me := b.me
	if not me.alive or over >= 0.0:
		return
	if guide and guide.on(): guide.shine()
	if mouse.y > y and _hot.any(func(h: Array) -> bool: return h[3] != "" and h[0].has_point(mouse)):      # The explanation comes up in the same place.
		return
	var hurt: Array = b.hurt().filter(func(o: Sim.Ship) -> bool: return o.hull.trouble() > 12)
	var first := guide and guide.on()
	if first: s = guide.line()
	if s: pass
	elif hurt and not b.picked:
		s = "%s is damaged. Press H to look after her: her crew then works three times as fast." % hurt[0].name
	elif holding() and me.stat.strikes < 4 and not me.op.get("now", false) and me.op.fire - b.sim.tick > 10 * Sim.TPS:
		s = "The strike waits until everything can arrive together. FIRE NOW sends it at once, but in smaller waves that are easier to stop."
	elif b.sim.torps.any(func(t: Sim.Torpedo) -> bool: return t.team != me.team and t.seen and not t.target is Sim.Sub):
		s = "A submarine is close. Your helicopters look for it by themselves. More of them, from REINFORCE, hear more of the sea."
	elif b.now > 45.0 and b.now < 60.0 and me.hunt and not me.subs.is_empty() and not me.subs[0].wound:
		s = "%s is hunting on its own. Press G if your submarines should guard the fleet." % me.subs[0].name
	elif b.inbound > 5 and me.alive and me.planes.filter(func(p: Sim.Jet) -> bool: return p.spot >= 0).size() >= 10:
		s = "Your deck is full, and parked jets burn when the carrier is hit. Press I to get more of them into the air."
	elif b.inbound > 0:
		s = "Your ships defend themselves. Press I to send more jets to DEFEND: they stop missiles further out."
	elif b.target and _plans.get(100, {"n": 0}).n >= 12 and me.stat.strikes < 2 and not _busy():
		s = "The enemy is in range. Press R to plan a strike with everything, then R again to carry it out."
	elif b.target and _plans.get(100, {"n": 0}).n == 0 and me.stat.strikes < 2 and not _busy():
		s = "Enemy found, but out of range. Right-click the sea towards them to bring the fleet closer."
	elif me.points > 300000 and b._bought.is_empty() and me.repeat.is_empty() and b.sim.defcon() > 1 and b.now > 20.0:
		s = "You have %d points. Click a picture in REINFORCE to buy it, right-click it to keep buying." % (me.points / 1000)
	elif b.now > 5.0 and me.mx == me.hx and me.stance != Sim.Stance.BACK and b.now < 240.0:
		s = "Right-click a circle on the small map to sail there. These sea zones bring points for jets and ships."
	elif not b.target and b.now > 130.0 and b.now < 300.0 and me.air[0] < 40:
		s = "Your scouts are searching the dark part of the map. Press U to send more of them."
	elif me.points > 400000 and me.repeat.is_empty() and b.sim.defcon() > 1:
		s = "You have points to spend. Right-click a unit to keep buying it automatically."
	elif me.stat.strikes > 0 and me.stance != Sim.Stance.BACK and _asm_left() < 0.15 and b.now < 600.0:
		s = "Launchers almost empty. GO HOME reloads them four times as fast."
	if b.planning or b.picked:      # The panels need the room.
		return
	if first: guide.draw(w, y, s)
	if s == "" or first:
		return
	var tw := FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var r := Rect2(w / 2 - tw / 2 - 18, y - 46, tw + 36, 34)
	_cover.append(r)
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


## A headline on a dark strip that fades out to both sides, with a line below it that says more.
func headline(w: float, text: String, sub: String, c: Color, a: float) -> void:
	var tw := BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	var sw := FONT.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var half := maxf(tw, sw) / 2
	var r := Rect2(w / 2 - half - 24, 92, half * 2 + 48, 98 if sub else 66)
	var dark := Color(0.03, 0.02, 0.02, 0.74 * a)
	draw_rect(r, dark)
	for k: float in [-1.0, 1.0]:
		var x := w / 2 + k * (half + 24)
		draw_polygon(PackedVector2Array([Vector2(x, r.position.y), Vector2(x + k * 130, r.position.y), Vector2(x + k * 130, r.end.y), Vector2(x, r.end.y)]), PackedColorArray([dark, Color(dark, 0), Color(dark, 0), dark]))
	if a > 0.3: _cover.append(r)
	txt(Vector2(0, 141), text, 46, Color(c, a), BOLD, 1, w)
	txt(Vector2(0, 175), sub, 22, Color(1, 0.95, 0.88, a), FONT, 1, w)


func _banner(w: float) -> void:
	if over >= 0.0:
		if over > 1.2 and over <= _watched:
			var won := b.sim.winner == b.me.team
			var c := b.last_lost
			headline(w, "VICTORY" if won else "DEFEAT", ("%s is lost" % c.name if b.sim.fleets.size() == 2 else "%s, led by %s, was the last %s" % [c.name, "you" if c.fleet == b.me else b.who(c.fleet), "enemy carrier" if won else "carrier of your side"]) if c else "", GREEN if won else ALARM, clampf(over - 1.2, 0.0, 1.0))
		return
	if b.banner_t > 0.0:
		headline(w, b.banner, b.banner_sub, Color.WHITE if b.banner_bad and fmod(b.banner_t, 0.5) < 0.12 else (ALARM if b.banner_bad else GOLD), minf(1.0, b.banner_t * 1.5))
	elif b.linked() and b.link.lost_at and not menu:
		headline(w, "CONNECTION LOST", "Trying to reach the host again. Space: sail on against the computer", ALARM, 1.0)
	elif b.linked() and b.paused and not menu and b.link.halt:
		headline(w, b.link.halt.to_upper(), "Look around and give orders. Space: go on" if b.link.paused_by else ("Space: go on without them" if b.sim.tick else "The battle starts when everybody is there"), INK, 1.0)
	elif b.paused and not menu and not (guide is Tutorial and guide.at == Tutorial.T.HELLO):      # The welcome has its own title.
		headline(w, "PAUSED", "Look around and give orders. Space: go on", INK, 1.0)
	if b.inbound > 0:
		var s := "%d missile%s inbound    %s" % [b.inbound, "" if b.inbound == 1 else "s", "first impact in %d s" % int(b.inbound_eta) if b.inbound_eta >= 1.0 else "impact now"]
		var tw := BOLD.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		_cover.append(Rect2(w / 2 - tw / 2 - 16, 52, tw + 32, 32))
		draw_rect(Rect2(w / 2 - tw / 2 - 16, 52, tw + 32, 32), Color(0.35, 0.04, 0.03, 0.85))
		txt(Vector2(w / 2 - tw / 2, 75), s, 20, Color(1, 0.85, 0.8), BOLD)
	elif b.theirs and b.banner_t <= 0.0:      # Friends have their own alarm. Here it is only good to know.
		var s := "Missiles heading for " + ", ".join(b.theirs.keys().map(func(f: Sim.Fleet) -> String: return "%s: %d" % [b.who(f), b.theirs[f][0]]))
		var tw := command.wide(s, LOW, BOLD)
		_cover.append(Rect2(w / 2 - tw / 2 - 14, 52, tw + 28, 28))
		draw_rect(Rect2(w / 2 - tw / 2 - 14, 52, tw + 28, 28), Color(0.05, 0.09, 0.12, 0.8))
		txt(Vector2(w / 2 - tw / 2, 72), s, LOW, Battle.ALLY, BOLD)


func _tips() -> void:
	if over >= 0.0:
		return
	for i in range(_hot.size() - 1, -1, -1):
		if _hot[i][0].has_point(mouse) and _hot[i][3]:
			var lines: PackedStringArray = _hot[i][3].split("\n")
			var tw := 0.0
			for l in lines:
				tw = maxf(tw, FONT.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x)
			var r := Rect2(clampf(mouse.x - tw / 2, 8, size.x - tw - 32), size.y - Battle.BOTTOM - 20 - lines.size() * 23, tw + 24, lines.size() * 23 + 12)
			if _hot[i][0].position.y < 60:
				r.position.y = 92
			elif _hot[i][0].position.y < size.y - Battle.BOTTOM:      # In a panel: above what it explains, so that the rest stays in view.
				r.position.y = _hot[i][0].position.y - r.size.y - (24 if _hot[i][0].size.y < 28 else 8)
			if _care_at.has_point(_hot[i][0].get_center()):      # Above the whole panel, the picture of the ship would hide it.
				r.position = Vector2(minf(r.position.x, size.x - r.size.x - 8), _care_at.position.y - r.size.y - 8)
			if _log_at.has_point(_hot[i][0].get_center()):      # Beside the log, not on top of it.
				r.position = Vector2(_log_at.position.x - r.size.x - 8, clampf(mouse.y - 10, 8, _log_at.end.y))
			draw_rect(r, Color(0.03, 0.06, 0.075, 0.97))
			draw_rect(r, Color(0.4, 0.6, 0.65), false, 1.5)
			for j in lines.size():
				txt(r.position + Vector2(12, 23 + j * 23), lines[j], 17)
			return
	if _rest > 0.3 and _rest_on and not b.planning:      # A ship on the map.
		var s := _rest_on
		var mine := s.fleet == b.me
		var lines := ["%s, %s" % [Data.label(s.type), Data.SHIPS[s.type].role.to_lower()], "Click: look after her" if mine else ("%s leads her" % b.who(s.fleet) if b.ally(s) else "Click: plan a strike")]
		if mine or b.ally(s): lines.push_front(s.name)
		elif b.sim.fleets.size() > 2: lines.insert(1, "Led by " + b.who(s.fleet))
		var tw := 0.0
		for l: String in lines: tw = maxf(tw, FONT.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x)
		var r := Rect2((mouse + Vector2(22, 18)).min(Vector2(size.x - tw - 32, size.y - Battle.BOTTOM - 24 - lines.size() * 23)), Vector2(tw + 24, lines.size() * 23 + 12))
		draw_rect(r, Color(0.03, 0.06, 0.075, 0.9))
		for j in lines.size(): txt(r.position + Vector2(12, 23 + j * 23), lines[j], 17, INK if j < lines.size() - 1 else GREEN)


func _box(r: Rect2, label: String, f: Callable) -> void:
	button(label, r, Color(0.4, 0.8, 0.8), r.has_point(mouse), true, f)
	txt(r.position + Vector2(0, r.size.y / 2 + 7), label, 19, Color.WHITE, BOLD, 1, r.size.x)


func _menu(w: float, h: float) -> void:
	draw_rect(Rect2(0, 0, w, h), Color(0, 0.02, 0.04, 0.65))
	var r := Rect2(w / 2 - 250, h / 2 - 320, 500, 614)
	plate(r)
	txt(r.position + Vector2(0, 50), "THE BATTLE GOES ON" if b.linked() else "PAUSED", 30, GREEN, BOLD, 1, 500)
	_sliders.position = r.position + Vector2(40, 308)
	_hot.clear()
	_box(Rect2(r.position + Vector2(100, 80), Vector2(300, 56)), "Continue", func() -> void:
		menu = false
		b.paused = false)
	var duel: bool = Battle.config.get("duel", false)
	var clock := Time.get_ticks_msec() / 1000.0
	var sure := clock - _give_up_at < 3.0      # Surrender takes a second click.
	var give := func() -> void:
		if Time.get_ticks_msec() / 1000.0 - _give_up_at < 3.0: b.surrender()
		else: _give_up_at = Time.get_ticks_msec() / 1000.0
	if duel:
		_box(Rect2(r.position + Vector2(100, 146), Vector2(300, 56)), "Really surrender?" if sure else "Surrender", give)
		_box(Rect2(r.position + Vector2(100, 212), Vector2(300, 56)), "Leave: you lose", b.leave)
		return
	_box(Rect2(r.position + Vector2(100, 146), Vector2(146, 56) if b.leads() else Vector2(300, 56)), "Lobby" if b.link else "New battle", b.again)
	if b.leads(): _box(Rect2(r.position + Vector2(254, 146), Vector2(146, 56)), "Really?" if sure else "Surrender", give)
	_box(Rect2(r.position + Vector2(100, 212), Vector2(300, 56)), "Leave the game" if b.link else "Main menu", b.leave)


var _watched := 5.0     ## How long the debrief waits for the carrier.
var debrief: Debrief


## Seen enough of the sinking.
func result() -> void:
	if over > 1.0: _watched = minf(_watched, over - 0.001)


func _end(w: float, h: float) -> void:
	# The carrier goes down first, the debrief comes when she is gone or when you have seen enough.
	if over <= _watched and not debrief:
		for v: ShipView in b.ship_views.values():
			if v.s.slot < 0 and v.dying >= 0.0 and over < 70.0:
				_watched = maxf(_watched, over + 1.5)
	var a := clampf(over - _watched, 0.0, 1.0)
	if a <= 0.0:
		if over > 5.0:
			_hot.clear()
			_hot.append([Rect2(0, 0, w, h), result, Callable(), ""])
			txt(Vector2(0, h - Battle.BOTTOM - 24), "Click for the result", 20, Color(1, 1, 1, 0.85 * clampf(over - 5.0, 0.0, 1.0)), FONT, 1, w)
		return
	if not debrief:
		b.journal.save()
		debrief = Debrief.open(b.journal, get_parent(), b.career())
		var duel: bool = Battle.config.get("duel", false)
		debrief.buttons = [["Main menu", b.leave], ["Next match" if duel else "Back to the lobby" if b.link else "Fight again", b.again]] + Reel.button(debrief)
		if not b.link and not duel and Seek.can() and Seek.state == Seek.S.OFF and not Battle.config.get("tutorial", false):
			debrief.buttons.insert(2, ["Quick match", func() -> void: Seek.search()])
		debrief.esc = b.leave
		# Once it covers everything, the battle behind it can stop.
		create_tween().tween_callback(func() -> void:
			b.paused = true
			b.visible = false
			visible = false).set_delay(1.0)
