class_name Pyro
## What burns and what flies: fires on ships, aircraft and water with their smoke, launches, guns against missiles, pieces that fall, flares and chaff.
## Only for the eye. Blasts are in game/blasts.gd, motors and trails in game/exhaust.gd.
##
## Two sorts of things. Flames and lights (blaze, gleam, air) are put down anew in every frame.
## Puffs of smoke, embers and tracers (smoke) only say once how they begin, the shader does the rest.

const FIRELIGHT := Color(1.0, 0.43, 0.13)
const WIND := Vector2(46, -21)            ## Pixels a second, as the fires in art/fires.py were filmed.
const SOOT := Color(0.098, 0.079, 0.069)  ## Brown: grey smoke in front of yellow flames looks green.
const FOUGHT := Color(0.215, 0.195, 0.18)  ## Smoke of a fire the crew puts water on.
const STEAM := Color(0.92, 0.95, 0.97)
const DROP := 150.0                       ## How fast pieces fall.
const UP := ["sm2", "s300f", "kinzhal"]   ## Out of cells in the deck.
const ROUND := {"usa": Color(1.0, 0.62, 0.25), "russia": Color(0.62, 1.0, 0.42)}

var b: Battle
var exhaust: Exhaust
var gleam: Flames                         ## Light on the water, below the ships.
var blaze: Flames                         ## Fires, above the ships and their smoke.
var air: Flames                           ## Above the aircraft.
var smoke: Blasts.Pool
var night := 0.0
var z := 1.0                              ## The zoom.
var bits: Array[Bit] = []
var _heat := {}                           ## id of a ship: how much every section burns, follows the battle slowly.
var _warm := {}                           ## id of a ship: her steel is lit by fire.
var _guns := {}                           ## id of a ship: Gun
var _lit: Array = []                      ## Flames out of launchers: [view, place on her, direction, from, seconds, length, width, colour]
var _puff := 0.0
var _jets: Array = []                    ## Water, drawn over the fires.


## A piece of something that falls into the sea, and may skip on it.
class Bit:
	var p: Vector2            ## Over the sea; h pixels higher on the screen.
	var h: float
	var v: Vector2
	var vh: float
	var turn := 0.0
	var spin := 0.0
	var size := 6.0
	var hot := 1.0            ## How much it burns.
	var skips := 1
	var pic := ""             ## A picture instead of a torn piece.
	var key := 0
	var seed_ := randf()
	var t := 0.0


class Gun:
	var at: Sim.Ship
	var to: Sim.Missile
	var mount := Vector2.ZERO ## Metres forward, to starboard.
	var until := 0.0
	var since := 0.0
	var owed := 0.0
	var aim := Vector2.ZERO
	var seed_ := randf() * 100.0


func _init(battle: Battle) -> void:
	b = battle
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	smoke = Blasts.Pool.new().setup(6144, q, preload("res://shaders/smoke.gdshader"))
	smoke.material.set_shader_parameter("puffs", load("res://assets/fx/puffs.png"))
	var sh: Shader = preload("res://shaders/flames.gdshader")
	gleam = Flames.new().setup(sh)
	blaze = Flames.new().setup(sh)
	air = Flames.new().setup(sh)
	for f: Flames in [gleam, blaze, air]:
		f.material.set_shader_parameter("films", load("res://assets/fx/fires.png"))
		f.material.set_shader_parameter("wisps", load("res://assets/fx/wisps.png"))
	exhaust = Exhaust.new(battle)
	RenderingServer.frame_pre_draw.connect(_flush)


func mood(m: Mood) -> void:
	var l: Color = m.now.light
	var g: Color = m.now.glint
	night = clampf(1.35 * (1.0 - l.get_luminance()) + 0.35 * float(m.now.lamps), 0.0, 1.0)
	var wind := WIND * (1.0 + 0.8 * float(m.now.rough))
	smoke.material.set_shader_parameter("sun", (l + g * 0.5) * (1.0 if m.kind != "storm" else 0.75))
	smoke.material.set_shader_parameter("sky", Color(0.50, 0.57, 0.64) * l)
	smoke.material.set_shader_parameter("wind", wind)
	smoke.material.set_shader_parameter("night", night)
	for f: Flames in [gleam, blaze, air]:
		f.material.set_shader_parameter("light", l)
		f.material.set_shader_parameter("night", night)
	exhaust.mood(l, night, wind)


func _flush() -> void:
	gleam.flush()
	blaze.flush()
	air.flush()
	exhaust.motors.flush()


func step(delta: float) -> void:
	z = b.cam.zoom.x
	for f: Flames in [gleam, blaze, air]:
		f.clear()
		f.material.set_shader_parameter("clock", b.now)
	smoke.advance(b.now)
	smoke.material.set_shader_parameter("far", 1.0 / maxf(0.2, z))
	exhaust.step()
	for v: ShipView in b.ship_views.values():
		if v.dying < 0.0 and v.visible: _ship(v, delta)
	_launchers()
	_shoot(delta)
	_fall(delta)
	b.blasts.burn(delta)


func seen(p: Vector2, room := 0.0) -> bool:
	return b.on_screen.grow(room).has_point(p) or (b.peek.visible and b.peek.rect.grow(room).has_point(p))


# ---------------------------------------------------------------- what everything is made of

## A puff of smoke. size: how wide it gets. from: which part of that it begins with. lit: how much the fire below lights it. wind: 1 for smoke that rolls off.
func puff(p: Vector2, size: float, secs: float, c: Color, v := Vector2.ZERO, from := 0.35, lit := 0.0, wind := 1.0, wait := 0.0) -> void:
	smoke.add(wait, secs, Transform2D(v, Vector2(size, from), p), c, secs, minf(wind, 1.4), float(clampi(int(lit * 10.0), 0, 15)) + randf() * 0.998)


func ember(p: Vector2, v: Vector2, secs: float, size := 2.2) -> void:
	smoke.add(0.0, secs, Transform2D(v, Vector2(size, 0.0), p), Color(1.0, 0.45, 0.12, 1.0), secs, 2.0, randf() * 0.998)


## A drop of water that catches the light.
func water(p: Vector2, v: Vector2) -> void:
	smoke.add(0.0, 0.6, Transform2D(v, Vector2(randf_range(1.3, 2.2), 0.0), p), Color(0.62, 0.72, 0.78, 0.55 - 0.3 * night), 0.6, 2.0, randf() * 0.998)


## A round that glows on its way. long: in pixels.
func tracer(p: Vector2, v: Vector2, secs: float, c: Color, long := 24.0, wide := 3.2, wait := 0.0) -> void:
	smoke.add(wait, secs, Transform2D(v, Vector2(wide, long), p), c, secs, 3.0, randf() * 0.998)


## Light of a fire on what is around it. high: above the sea, in pixels.
func shine(p: Vector2, r: float, much: float, seed_ := 0.0, high := 12.0, c := FIRELIGHT) -> void:
	blaze.glow(p, r * 0.62, Color(c, much * (0.10 + 0.22 * night)), 0.35, seed_)
	gleam.put(Flames.SHEEN, p + Vector2(0, high), Vector2(r * 2.3, 0), Vector2(0, r * 2.3 * Art.TILT), Color(c, much * (0.20 + 0.50 * night)), 0.3, seed_)


## One spot that burns, put down again in every frame. f: 0 to 1. wide: for larger ones. id: so that each has its own flames.
func burn(p: Vector2, f: float, delta: float, id: int, wide := 1.0, soot := SOOT, much := 1.0) -> void:
	if f <= 0.01 or not seen(p, 100.0): return
	var s := id * 0.618 - floorf(id * 0.618)
	if f < 0.10:
		blaze.glow(p, (9.0 + 120.0 * f) * wide, Color(1.0, 0.33, 0.08, 0.25 + 0.45 * night), 0.5, s)
	else:
		# Where a lot burns every fire is smaller, and they rise and fall one by one: a ragged front and not a torch.
		var big := wide * (0.5 + 0.5 * much)
		var up := 1.0 if much > 0.95 else 0.62 + 0.5 * sin(id * 4.7 + b.now * (0.5 + 0.4 * s)) * sin(id * 2.3 - b.now * 0.31)
		blaze.fire(Flames.SMALL, p + Vector2(sin(id * 3.1) * 5.0, 2.0) * wide, (34.0 + 46.0 * f) * big * (0.75 + 0.3 * up), 0.75 + 0.4 * f, s, smoothstep(0.05, 0.16, f), 19.0 + 4.0 * s)
		if f > 0.28 and z > 0.22 and up > 0.42:
			blaze.fire(Flames.FIRE, p + Vector2(0, 1), (42.0 + 78.0 * f) * big * up, 0.75 + 0.3 * f, fposmod(s + 0.43, 1.0), smoothstep(0.26, 0.45, f) * smoothstep(0.42, 0.55, up), 20.0 + 3.0 * s)
	if delta <= 0.0: return
	if randf() < delta * (2.2 + 1.4 * f) * much:
		var g := (95.0 + 120.0 * f) * wide * randf_range(0.65, 1.45)
		puff(p + Vector2(randf_range(2, 14), randf_range(-26, -10)) * wide * (0.4 + f), g, randf_range(6.0, 13.0) + 4.0 * f * randf(), Color(soot, 0.75 + 0.25 * f), Vector2(randf_range(-6, 16), -randf_range(12, 40) * (0.6 + f)), 0.2, 0.5 + 0.9 * f)
	if z > 0.45 and randf() < delta * 5.0 * f * much:
		ember(p + Vector2(randf_range(-8, 12), randf_range(-24, 0)) * wide, Vector2(randf_range(-14, 26), -randf_range(25, 80)), randf_range(0.7, 2.0), randf_range(1.5, 2.6))


## Fire on a ship that is afloat, by section, and what the crew does about it.
func _ship(v: ShipView, delta: float) -> void:
	var h := v.s.hull
	var had: PackedFloat32Array = _heat.get(v.s.id, PackedFloat32Array())
	if had.size() != h.n: had.resize(h.n)
	var all := 0.0
	for i in h.n:
		had[i] = lerpf(had[i], h.fire[i] / 1000.0, 1.0 - exp(-1.6 * delta))
		all += had[i]
	_heat[v.s.id] = had
	if all > 0.01 or _warm.get(v.s.id, false):
		var steel := PackedFloat32Array()
		steel.resize(16)
		for i in h.n:
			for k in h.n: steel[i] = maxf(steel[i], had[k] * exp(-absf(i - k) * 0.6))
			steel[i] *= 0.35 + 1.5 * night
		v.hull.material.set_shader_parameter("hot", steel)
		_warm[v.s.id] = all > 0.01
	var room := v.l + 500.0
	if all <= 0.01:
		if delta > 0.0 and seen(v.position, room):
			for i in h.n:
				if h.burnt[i] > 250 and randf() < delta * 0.5: puff(v.position + v.section(i, randf_range(-0.02, 0.02)), randf_range(50, 80), 5.0, Color(0.24, 0.23, 0.22, 0.4), Vector2(0, -12), 0.25)
		return
	if not seen(v.position, room): return
	var big := v.s.slot < 0
	var wide := 1.18 if big else 1.0
	var fights: bool = h.works("power") > 0 and not h.busy.is_empty()
	var much := minf(1.0, 4.5 / maxf(0.1, all))      # One column, however much burns in it.
	for i in h.n:
		var f := had[i]
		if f <= 0.01: continue
		var id := v.s.id * 31 + i
		var side := sin(id * 2.4) * (0.035 if big else 0.018)
		var p := v.position + v.section(i, side)
		var fought: bool = fights and i in h.busy
		burn(p, f, delta, id, wide, FOUGHT if fought else SOOT, much)
		if f > 0.4 and big: burn(v.position + v.section(i, -side - 0.02), f * 0.7, 0.0, id + 977, wide, SOOT, much)
		if i % 2 == 0 or f > 1.4 * had[i - 1]:
			shine(p - Vector2(0, 8), (95.0 + 130.0 * f) * wide, minf(1.0, 0.35 + f), id * 0.31, 16.0)
		if fought: _hose(v, i, p, f, delta)
	for q: Array in _jets: blaze.put(Flames.HOSE, q[0], q[1], q[2], Color(0.93, 0.97, 1.0, 0.62), 1.0, q[3])
	_jets.clear()
	if night > 0.2 and all > 0.5: gleam.put(Flames.SHEEN, v.position + Vector2(0, 10), Vector2(v.l * 2.6, 0), Vector2(0, v.l * 1.7), Color(FIRELIGHT, minf(0.55, all * 0.16) * night), 0.25, v.s.id * 0.7)


## Two jets of water into the fire, and the steam where they hit.
func _hose(v: ShipView, i: int, p: Vector2, f: float, delta: float) -> void:
	if z > 0.55:
		var n := v.s.hull.n
		for k in 2:
			var at := i + (3 if k else -3)
			if at < 0 or at >= n: at = clampi(i + (2 if k else -2), 0, n - 1)
			var from := v.position + v.section(at, 0.03 * (k * 2 - 1))
			var d := p + Vector2(sin(b.now * 0.9 + i + k * 2.0) * 7.0, cos(b.now * 0.7 + k) * 4.0) - from
			d *= 0.85
			if d.length() < 12.0: continue
			var up := d.orthogonal().normalized()                              # The arc stands up on the screen, or to the side if the water runs up or down.
			if up.y > 0.0: up = -up
			var high := 7.0 + d.length() * 0.13
			_jets.append([from + d / 2 + up * high / 2, d, -up * high, i * 0.17 + k * 0.4])
	if delta > 0.0 and randf() < delta * (1.4 + 2.0 * f):
		puff(p + Vector2(randf_range(-8, 8), -6), randf_range(46, 84) * (0.7 + 0.5 * f), randf_range(2.6, 4.4), Color(STEAM, 0.6), Vector2(randf_range(-10, 16), -randf_range(26, 50)), 0.2, 0.6)


## Oil that burns on the water.
func slick(p: Vector2, f: float, delta: float, id: int, wide := 1.0) -> void:
	if f <= 0.03 or not seen(p, 100.0): return
	var s := id * 0.618 - floorf(id * 0.618)
	for k in 2:
		var q := p + Vector2(cos(id + k * 2.6) * 17.0, sin(id * 1.7 + k * 2.1) * 9.0) * wide
		blaze.put(Flames.FIRE if k else Flames.SMALL, q, Vector2((62.0 + 34.0 * f) * wide, 0), Vector2(0, (34.0 + 30.0 * f) * wide), Color(1, 1, 1, minf(1.0, f * 3.0)), 0.9 + 0.4 * f, fposmod(s + k * 0.37, 1.0), 18.0)
	shine(p, 100.0 * wide, minf(1.0, f * 1.4), id * 0.4, 4.0)
	if delta > 0.0 and randf() < delta * 1.7:
		puff(p + Vector2(8, -14) * wide, randf_range(60, 110) * wide, randf_range(6.0, 9.5), Color(SOOT, 0.55 * minf(1.0, f * 2.0)), Vector2(4, -22), 0.24, 0.9)


# ---------------------------------------------------------------- launches

## A missile leaves a ship or a submarine.
func launch(m: Sim.Missile, from: Sim.Ship) -> void:
	var l: Battle.Shot = b.msl_looks.get(m.id)
	if not l: l = b._shot(m)
	l.h = b._plan_height(m, -1.0)
	l.was = l.h
	var v: ShipView = b.ship_views.get(from.id)
	var p := b.pos(m.x, m.y)
	var off := Vector2.ZERO
	var big := 1.0
	var fwd := Vector2.from_angle(from.dir * TAU / 1024.0)
	var up: bool = m.type in UP
	var gone := Vector2.from_angle(m.dir * TAU / 1024.0)
	if from is Sim.Sub:
		if b.depths.boats.has(from.id): p = b.depths.spot(b.depths.boats[from.id], randf_range(-0.2, 0.28), randf_range(-0.03, 0.03))
	elif v:
		p = v.position
		var sec := -1
		var kind := "asm" if m.kind == 0 else "sam0"
		if m.kind == 1 and from.sams.size() > 1 and from.sams[1][0] == m.type: kind = "sam1"
		var cells := []
		for q in from.hull.parts:
			if q.kind == kind and q.broken == 0: cells.append(q.cell)
		sec = cells.pick_random() if cells else from.hull.n / 4
		off = v.section(sec, randf_range(-0.02, 0.02) if up or m.type == "granit" else 0.045 * (1.0 if fwd.cross(gone) > 0.0 else -1.0)) + v.along(randf_range(-0.02, 0.02)) - v.along(0.0)
		p += off
	l.hop = true
	l.start = p
	l.up = up
	l.hop_s = minf(1.15 if up else (1.5 if m.kind == 0 else 0.8), 0.6 * m.d0 / maxf(1.0, m.speed * Sim.TPS))
	l.high = {"sm2": 62.0, "s300f": 70.0, "kinzhal": 44.0, "granit": 58.0, "moskit": 16.0, "bazalt": 24.0}.get(m.type, 18.0)
	l.a0 = p - b.pos(m.x, m.y)
	l.a1 = l.a0
	if not seen(p, 200.0): return
	if m.kind == 0: big = 2.1 if m.type in ["granit", "moskit", "bazalt"] else 1.25
	elif m.type == "s300f": big = 1.15
	elif m.type in ["sparrow", "kinzhal"]: big = 0.75
	var c: Color = Battle.LOOK[m.type][5]
	b.blasts.flash(p, 70.0 * big, 0.12)
	b.blasts.shine(p + Vector2(0, 8), 150.0 * big, 0.9 * sqrt(big), Color(1.0, 0.62, 0.28))
	if from is Sim.Sub:
		_broach(p, big)
		return
	var much := 1.0 if z > 0.5 else 0.55
	if up:
		# The flame comes up beside the missile, and what the deck throws back rolls over both sides.
		_lit.append([v, off + Vector2(randf_range(-5, 5), -2), Vector2(0.06, -1.0), b.now, 0.42, 74.0 * big, 17.0 * big, c])
		for k in int(5 * big * much) + 2:
			var a := randf() * TAU
			puff(p + Vector2(randf_range(-5, 5), randf_range(-4, 3)), randf_range(44, 84) * big, randf_range(1.1, 2.2), Color(0.93, 0.925, 0.91, 0.5), Vector2(cos(a), sin(a) * 0.7) * randf_range(40, 170) * sqrt(big) + WIND * 0.9, 0.18, 1.3, 1.4, randf() * 0.12)
		for k in 2: puff(p - Vector2(0, 14 + 18 * k), 52.0 * big, randf_range(1.2, 2.0), Color(0.95, 0.94, 0.92, 0.65), Vector2(0, -50) + WIND * 0.6, 0.2, 1.4, 1.4, 0.05 * k)
	else:
		# Out of a tube: the blast goes the other way, along the deck and over the side.
		var back := -(gone + fwd * 0.4).normalized() * Vector2(1, Art.TILT)
		_lit.append([v, off, back, b.now, 0.5 if m.kind == 0 else 0.22, 88.0 * big, 20.0 * big, c])
		for k in int(9 * big * much) + 2:
			puff(p + back * randf_range(0, 16) * big, randf_range(56, 100) * big, randf_range(1.8, 3.6) * (1.0 if m.kind == 0 else 0.65), Color(0.91, 0.90, 0.88, 0.7 if m.kind == 0 else 0.5), (back.rotated(randf_range(-0.75, 0.75)) * randf_range(60, 240) + Vector2(0, -randf() * 22)) * sqrt(big) + WIND * 0.4, 0.16, 1.4, 1.3, randf() * 0.2)
	for k in int(5 * big * much): ember(p, Vector2.from_angle(randf() * TAU) * randf_range(40, 160) * Vector2(1, 0.7) - Vector2(0, 30), randf_range(0.3, 0.8), 2.4)


## Out of the sea: the water rises, breaks, and the motor lights in it.
func _broach(p: Vector2, big: float) -> void:
	b.blasts.column(p, 0.62 * big)
	b.blasts.foam(p, 40.0 * big, 7.0, 0.1)
	for k in int(7 * big):
		var a := randf() * TAU
		puff(p + Vector2(randf_range(-8, 8), randf_range(-26, 0)), randf_range(50, 90) * sqrt(big), randf_range(2.2, 4.0), Color(STEAM, 0.75), Vector2(cos(a) * randf_range(20, 110), sin(a) * 50 - 24), 0.2, 1.2, 0.8, 0.1 + randf() * 0.25)


## Where a missile that has just left its ship is drawn: first over its cell, then it catches up with the battle.
func rise(l: Battle.Shot) -> void:
	var m := l.m
	var u := clampf(float(b.sim.tick - m.born) / Sim.TPS / maxf(0.1, l.hop_s), 0.0, 1.0)
	l.a0 = l.a1
	if l.a1 == Vector2.ZERO and u >= 1.0:
		l.hop = false
		return
	var k := smoothstep(0.08, 1.0, u) if l.up else smoothstep(0.0, 1.0, u)
	l.a1 = (l.start - b.pos(m.x, m.y)) * (1.0 - k) - Vector2(0, l.high * sin(PI * pow(u, 0.56 if l.up else 0.66)))
	if u >= 1.0: l.a1 = Vector2.ZERO


## The booster has done its work and falls off.
func drop(l: Battle.Shot, at: Vector2) -> void:
	if not seen(at) or z < 0.3: return
	var m := l.m
	var o := _bit(b.pos(m.x, m.y), maxf(6.0, l.h), Vector2(m.x - m.px, m.y - m.py) * Battle.K * Sim.TPS * 0.55, 12.0)
	o.size = l.long * 0.36
	o.hot = 0.5
	o.skips = 0
	o.pic = "booster"
	o.turn = l.way
	o.spin = randf_range(3, 7) * (1.0 if randf() < 0.5 else -1.0)
	for k in 3: puff(at - Vector2.from_angle(l.way) * l.long * 0.4, 46, 1.8, Color(0.93, 0.93, 0.92, 0.7), Vector2.from_angle(randf() * TAU) * 36, 0.2, 1.0)


func _launchers() -> void:
	for f: Array in _lit:
		var t: float = (b.now - f[3]) / f[4]
		if not is_instance_valid(f[0]) or t > 1.0: continue
		var p: Vector2 = (f[0] as ShipView).position + f[1]
		var a := (1.0 - smoothstep(0.55, 1.0, t)) * smoothstep(-0.1, 0.1, t)
		var d: Vector2 = f[2]
		var long: float = f[5] * (0.55 + 0.55 * sin(PI * minf(1.0, t + 0.25)))
		blaze.put(Flames.BURNER, p + d * long * 0.5, -d * long, d.orthogonal() * f[6] * 2.4, Color(f[7], a), 1.35, t * 3.0)
		blaze.glow(p, f[5] * 0.95, Color(1.0, 0.66, 0.34, a * (0.30 + 0.5 * night)), 0.2, t, 0.25)
	_lit = _lit.filter(func(f: Array) -> bool: return is_instance_valid(f[0]) and b.now - f[3] < f[4])


# ---------------------------------------------------------------- guns against missiles

func fire_at(s: Sim.Ship, m: Sim.Missile) -> void:
	var v: ShipView = b.ship_views.get(s.id)
	if not v: return
	var g: Gun = _guns.get(s.id)
	if not g or b.now > g.until:
		g = Gun.new()
		g.at = s
		g.since = b.now
		_guns[s.id] = g
	if g.to != m:
		g.to = m
		g.since = maxf(g.since, b.now - 0.4)
		# The mount that sees it best.
		var to := b._msl_at(m) - v.position
		var best := -INF
		for q in s.hull.parts:
			if q.kind == "ciws" and q.broken == 0:
				var x := 0.46 - 0.92 * (q.cell + 0.5) / s.hull.n
				var dot := v.along(x).dot(to.normalized())
				if dot > best:
					best = dot
					g.mount = Vector2(x, 0.05 if s.slot < 0 else 0.028)
		var out := v.along(0.0, 1.0).normalized().dot(to)
		g.mount.y = absf(g.mount.y) * signf(out if out != 0.0 else 1.0)
	g.until = b.now + 0.32


## A hose of tracers: every round flies straight on, the gun wanders towards the target.
func _shoot(delta: float) -> void:
	for id: int in _guns.keys():
		var g: Gun = _guns[id]
		var v: ShipView = b.ship_views.get(id)
		if b.now > g.until or not v or v.dying >= 0.0:
			_guns.erase(id)
			continue
		if not v.visible or not seen(v.position, 400.0): continue
		var p := v.position + v.along(g.mount.x, g.mount.y) - Vector2(0, 5)
		var m := g.to
		if m.alive:
			var q := b._msl_at(m)
			var speed := Vector2(m.x - m.px, m.y - m.py) * Battle.K * Sim.TPS
			g.aim = q + speed * minf(1.0, p.distance_to(q) / 900.0) * 0.8
		var d := g.aim - p
		var far := maxf(40.0, d.length())
		var on := exp(-(b.now - g.since) * 1.3)                            # It finds the target bit by bit.
		var t := b.now * 5.0 + g.seed_
		var off := (sin(t) * 0.6 + sin(t * 2.3 + 1.0) * 0.4) * (0.028 + 0.13 * on)
		var a := d.angle() + off
		var dir := Vector2.from_angle(a)
		var c: Color = ROUND[v.s.fleet.nation]
		blaze.put(Flames.BURNER, p + dir * 15.0, -dir * 30.0, dir.orthogonal() * 17.0, Color(1.0, 0.75, 0.4, 0.7 + 0.3 * randf()), 1.4, randf())
		blaze.glow(p + dir * 5.0, 26.0 + 30.0 * night, Color(1.0, 0.72, 0.4, (0.35 + 0.4 * night) * randf_range(0.5, 1.0)), 0.0, 0.0, 0.3)
		if delta <= 0.0: continue
		g.owed += delta * (80.0 if z > 0.45 else 30.0)
		while g.owed >= 1.0:
			g.owed -= 1.0
			var w := a + randfn(0.0, 0.011)
			var way := Vector2.from_angle(w)
			var past := maxf(far * randf_range(1.02, 1.55), randf_range(170.0, 330.0))
			var secs := past / 900.0
			tracer(p + way * 12.0, way * 900.0, secs, Color(c, 0.95), 25.0 if z > 0.45 else 46.0, 3.6, g.owed / 80.0)
			if randf() < 0.14 and z > 0.35 and far > 60.0:                   # Into the sea behind it.
				puff(p + way * past + Vector2(0, 9), randf_range(13, 22), 0.6, Color(0.92, 0.98, 1.0, 0.9), Vector2(0, -randf_range(30, 62)), 0.25, 0.0, 0.1, secs)
		if randf() < delta * 9.0: puff(p + dir * 12.0, randf_range(26, 44), 1.6, Color(0.72, 0.71, 0.69, 0.35), dir * 34.0, 0.25, 0.4, 0.9)


## The gun of a jet.
func burst(p: Vector2, q: Vector2) -> void:
	var d := (q - p).normalized()
	for i in 22:
		var w := d.rotated(randfn(0.0, 0.035) + 0.07 * (1.0 - i / 22.0))
		tracer(p + d * 24.0, w * 760.0, p.distance_to(q) * randf_range(1.1, 1.7) / 760.0, Color(1.0, 0.68, 0.3, 0.95), 24.0, 2.8, i * 0.024)


# ---------------------------------------------------------------- pieces that fall

func _bit(p: Vector2, h: float, v: Vector2, vh: float) -> Bit:
	var o := Bit.new()
	o.p = p
	o.h = h
	o.v = v
	o.vh = vh
	o.turn = randf() * TAU
	o.spin = randf_range(-14, 14)
	o.key = 1000000 + randi() % 1000000000
	bits.append(o)
	return o


## A missile that was shot down: it goes on the way it went, in burning pieces.
func shatter(m: Sim.Missile) -> void:
	var l: Battle.Shot = b.msl_looks.get(m.id)
	var p := b.pos(m.x, m.y)
	var h := b.height(m)
	if not l or not seen(p) or z < 0.28 or bits.size() > 90: return
	var v := Vector2(m.x - m.px, m.y - m.py) * Battle.K * Sim.TPS
	var big := clampf(l.long / 34.0, 0.6, 1.3)
	var body := _bit(p, h, v * randf_range(0.55, 0.8), randf_range(-6, 34))      # What is left of it.
	body.pic = m.type
	body.size = l.long
	body.turn = l.way
	body.spin = randf_range(3, 11) * (1.0 if randf() < 0.5 else -1.0)
	body.skips = 2 if m.skim else 1
	for i in (2 if z < 0.5 or bits.size() > 45 else 4) + int(big * 1.6):
		var o := _bit(p, h, v * randf_range(0.3, 0.95) + Vector2.from_angle(randf() * TAU) * randf_range(20, 110), randf_range(-10, 90))
		o.size = randf_range(4, 10) * big
		o.hot = randf_range(0.35, 1.0)
		o.skips = randi() % 3


func _fall(delta: float) -> void:
	for o in bits:
		if delta > 0.0:
			o.t += delta
			o.v *= exp(-0.35 * delta)
			o.vh -= DROP * delta
			o.p += o.v * delta
			o.h += o.vh * delta
			o.turn += o.spin * delta
			o.hot *= exp(-0.28 * delta)
			if o.h <= 0.0: _wet(o)
		var q := o.p - Vector2(0, o.h)
		if not seen(q, 60.0): continue
		var back := -(o.v - Vector2(0, o.vh))
		var d := back.normalized()
		if o.hot > 0.15:
			# The film leans a little to the right of upwards; here that has to point backwards.
			var s := (14.0 + o.size * 1.9) * (0.5 + 0.7 * o.hot)
			var r := d.rotated(1.06)
			blaze.put(Flames.SMALL, q, r * s, -r.orthogonal() * s, Color(1, 1, 1, minf(1.0, o.hot * 2.5)), 1.1 + 0.4 * o.hot, o.seed_, 30.0)
			blaze.glow(q, 16.0 + 26.0 * o.hot * (1.0 + night), Color(FIRELIGHT, (0.16 + 0.4 * night) * o.hot), 0.4, o.seed_)
			if o.h < 60.0: gleam.put(Flames.SHEEN, o.p + Vector2(0, 5), Vector2(100, 0), Vector2(0, 76), Color(FIRELIGHT, (0.15 + 0.5 * night) * o.hot * (1.0 - o.h / 60.0)), 0.3, o.seed_)
		if o.pic == "": air.put(Flames.SHARD, q, Vector2.from_angle(o.turn) * o.size, Vector2.from_angle(o.turn).orthogonal() * o.size * (0.35 + 0.65 * absf(sin(o.turn * 0.7))), Color(0.16, 0.15, 0.14), minf(1.0, o.hot * 1.5), o.seed_)
		exhaust.streak(o.key, q, 12.0 + o.size * 0.9, 1.2 + 1.6 * o.hot, Color(0.13, 0.125, 0.12, 0.3 + 0.5 * o.hot))
	bits = bits.filter(func(o: Bit) -> bool: return o.h > 0.0 and o.t < 9.0)


## It hits the sea. Fast and flat it skips like a stone.
func _wet(o: Bit) -> void:
	var fast := o.v.length()
	if seen(o.p) and z > 0.28:
		var r := 8.0 + o.size * 1.1
		for k in 3: puff(o.p + Vector2(randf_range(-3, 3), 0), r * randf_range(0.9, 1.5), randf_range(0.4, 0.7), Color(0.92, 0.97, 0.99, 0.7), o.v * 0.12 + Vector2(randf_range(-16, 16), -r * randf_range(3.0, 6.0)), 0.25, 0.0, 0.2)
		b.blasts.foam(o.p, r * 1.1, 2.4)
		if o.size > 24.0: b.blasts.column(o.p, o.size / 130.0)
		puff(o.p - Vector2(0, 4), 16.0 + o.size * 1.5, 1.5, Color(STEAM, 0.6), o.v * 0.2 + Vector2(0, -16), 0.3, 0.3)
	if o.skips > 0 and fast > 85.0 and -o.vh < fast * 1.1:
		o.skips -= 1
		o.h = 0.5
		o.vh = minf(62.0, -o.vh * 0.5 + 12.0)
		o.v *= 0.66
		o.hot *= 0.65
		o.spin *= 1.3
	else:
		exhaust.forget(o.key)
		o.h = -1.0


## What keeps its picture, drawn by the battle above the sea.
func draw(ci: CanvasItem) -> void:
	for o in bits:
		if o.pic == "" or not seen(o.p): continue
		var q := o.p - Vector2(0, o.h)
		if o.pic == "booster":
			var d := Vector2.from_angle(o.turn) * Vector2(1, Art.TILT) * o.size / 2
			ci.draw_line(q - d, q + d, Color(0.28, 0.28, 0.28), 4.6)
			ci.draw_line(q - d - Vector2(0, 1), q + d - Vector2(0, 1), Color(0.62, 0.62, 0.6), 2.0)
		else: Art.draw(ci, o.pic, q, Art.true_dir(o.turn), o.size, Color.WHITE.lerp(Color(0.4, 0.34, 0.3), minf(1.0, o.t)))


# ---------------------------------------------------------------- aircraft

## The flame and the light of a burner. d: forwards on the screen, long: of the jet.
func burner(p: Vector2, d: Vector2, long: float, a: float, seed_: float, f: Flames = null) -> void:
	var l := long * 0.52
	(f if f else air).put(Flames.BURNER, p - d * l * 0.46, d * l, d.orthogonal() * long * 0.2, Color(1.0, 0.55, 0.22, a), 1.0 + 0.35 * night, seed_)


## What the air does around a jet that turns hard, and what a burning one looks like. q: where it is drawn, l: how long.
func plane(p: Sim.Jet, v: Array, q: Vector2, l: float) -> void:
	var dir: float = v[0]
	var d := Vector2.from_angle(dir)
	if p.wound == Sim.W_.FIRE: comet(q - d * l * 0.22, d * p.speed * Battle.K * Sim.TPS, 1.25 if p.raid else 0.8, 1.0, p.id)
	var g := smoothstep(26.0, 62.0, absf(v[1])) * clampf(p.speed / 110.0, 0.0, 1.0)
	if g > 0.05 and z > 0.4 and not p.asw and not p.aew:
		var side := d.orthogonal() * cos(deg_to_rad(v[1]))
		air.put(Flames.VAPOUR, q - d * l * 0.10, d * l * 0.72, side * l * 0.62, Color(0.97, 0.98, 1.0, 0.85 * v[2]), g * (0.55 + 0.45 * sin(b.now * 11.0 + p.id) * sin(b.now * 7.3)), p.id * 0.3)


## Something that falls or flies and burns: the flame is blown back, thick smoke follows.
func comet(p: Vector2, v: Vector2, size: float, fire: float, id: int) -> void:
	if not seen(p, 60.0): return
	var d := -v.normalized() if v.length() > 5.0 else Vector2(0, -1)
	var s := 92.0 * size * (0.45 + 0.55 * fire)
	var r := d.rotated(1.06)
	blaze.put(Flames.SMALL, p, r * s, -r.orthogonal() * s, Color(1, 1, 1, minf(1.0, fire * 2.0)), 1.3, id * 0.37, 32.0)
	r = d.rotated(0.9)
	blaze.put(Flames.FIRE, p + d * 6.0 * size, r * s * 0.95, -r.orthogonal() * s * 0.8, Color(1, 1, 1, minf(1.0, fire * 1.5) * 0.9), 1.1, id * 0.21, 34.0)
	blaze.glow(p, 60.0 * size * (1.0 + 0.6 * night), Color(FIRELIGHT, (0.18 + 0.42 * night) * fire), 0.4, id * 0.7, 0.0)


# ---------------------------------------------------------------- flares and chaff

## Something small with a rocket motor. f: a spark of the battle, gets a number of its own for its trail.
func rocket(f: Array, q: Vector2, d: Vector2, width: float, secs: float, c: Color, flame: float) -> void:
	while f.size() < 6: f.append(0)
	if f.size() == 6: f.append(1000000 + randi() % 1000000000)
	exhaust.streak(f[6], q, width, secs, c)
	if flame <= 0.0 or not seen(q): return
	burner(q - d.normalized() * 3.0, d.normalized(), flame, 1.0, f[6] % 97)
	air.glow(q, flame * 0.9, Color(1.0, 0.72, 0.4, 0.3 + 0.35 * night), 0.3, f[6] % 89)


func flare(p: Vector2, size: float, t: float, seed_: float) -> void:
	var a := 1.0 - smoothstep(0.75, 1.0, t)
	air.glow(p, (12.0 + 7.0 * (1.0 - t)) * size, Color(1.0, 0.72, 0.42, a), 0.25, seed_, 0.9)
	air.glow(p, (44.0 + 70.0 * night) * size, Color(1.0, 0.52, 0.24, a * (0.22 + 0.28 * night)), 0.3, seed_ + 0.3)
	if night > 0.2: gleam.put(Flames.SHEEN, p + Vector2(0, 90), Vector2(300, 0), Vector2(0, 230), Color(1.0, 0.55, 0.28, 0.16 * a * night), 0.2, seed_)


func chaff(p: Vector2, size: float, t: float, seed_: float) -> void:
	var r := (34.0 + 52.0 * sqrt(t)) * size
	air.put(Flames.CHAFF, p, Vector2(r * 2.0, 0), Vector2(0, r * 1.7), Color(1, 1, 1, (1.0 - smoothstep(0.55, 1.0, t)) * smoothstep(0.0, 0.08, t)), t, seed_)
