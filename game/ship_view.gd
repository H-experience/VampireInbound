class_name ShipView
extends Node2D
## One ship on screen: hull, jets parked on deck, hit flashes and how it goes down.
## A sound ship is a sprite. One that leans or lies deep is a 3D model that looks the same, see Sinking.

const DECK := {"nimitz": 20.0, "kuznetsov": 18.0}
const CATS := {"nimitz": [[72, 10, 162, 8], [72, -10, 162, -9], [-18, -18, 60, -30]], "kuznetsov": [[-20, 1, 152, 0], [28, 13, 152, 3], [28, -11, 152, -3]]}
const HOLD := {"nimitz": 0.5, "kuznetsov": 0.22}
const PARKED := [Sim.P.READY, Sim.P.QUEUED, Sim.P.REARM]
const WIRE := {"nimitz": [[-160, -2], [-60, -13], -0.13], "kuznetsov": [[-146, -3], [-50, -14], -0.13]}

var s: Sim.Ship
var b                      ## The battle.
var l: float
var m1: float              ## Pixels for one metre.
var heading := 0.0
var hull := Sprite2D.new()
var deck := Node2D.new()
var white := 0.0
var jolt := Vector2.ZERO
var dying := -1.0
var shown := 0.0
var lean := Vector3.ZERO    ## How she lies: degrees to starboard, degrees the bow hangs down, metres deeper than she should. Follows the battle slowly.
var roll := 0.0            ## Her list in radians, with the swell.
var pose := Transform3D()  ## The same for 3D: x to the east, y up, z to the south, in metres.
var soak := 0.0            ## How much of that there is to see, 0 to 1.
var solid := 0.0           ## 0 is the sprite, 1 the model.
var fate := 0
var down := {}             ## Systems that were out when we last looked.
var model: Sinking         ## Takes over from the sprite when she leans, and shows how she goes down.
var _raw := 0.0
var _drift := Vector2.ZERO
var _painted := false      ## Her damage has been shown at least once.
var parked: Array = []     ## What stood on deck when we last looked: [type, spot, id]. The sim forgets them when she sinks.
var husks: Array = []      ## Burnt-out jets: [type, spot, tick, broke behind the cockpit, id, what the model made of it]
var rolling := {}          ## Jets on the catapults and in the wires: {id: [type, metres forward, to starboard, direction]}


func setup(ship: Sim.Ship, battle) -> ShipView:
	s = ship
	b = battle
	l = Data.SHIPS[s.type].size * b.PX * b.BIG
	hull.material = Art.material(s.team)
	m1 = l / Art.meta[s.type].length
	hull.texture = Art.tex[s.type]
	hull.region_enabled = true
	hull.scale = Vector2.ONE * l / Art.meta[s.type].px
	hull.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hull.material.set_shader_parameter("seed", fmod(s.id * 7.31, 50.0))
	var half: float = Art.meta[s.type].px / 2.0
	hull.material.set_shader_parameter("halfsize", Vector2(half, half * (0.23 if s.slot < 0 else 0.125)))
	hull.material.set_shader_parameter("sections", float(s.hull.n))
	deck.material = Art.material(s.team)
	deck.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	deck.draw.connect(_draw_deck)
	add_child(hull)
	add_child(deck)
	_raw = s.dir * TAU / 1024.0
	heading = Art.true_dir(_raw)
	return self


## Where a spot of the ship is on screen, from its middle: metres forward, to starboard and up.
func spot(x: float, y: float, z := 0.0) -> Vector2:
	var v := Vector2(x, y).rotated(heading) * m1
	return Vector2(v.x, v.y * Art.TILT - z * m1 * Art.RISE)


## The middle of a section, counted from the bow.
func section(i: int, side := 0.0) -> Vector2:
	return along(0.46 - 0.92 * (i + 0.5) / s.hull.n, side)


## The same, but along the hull from -0.5 (stern) to 0.5 (bow).
func along(t: float, side := 0.0) -> Vector2:
	return on_ship(t * l / m1, side * l / m1, DECK.get(s.type, 9.0))


## As spot(), but on the ship as she lies in the water now.
func on_ship(x: float, y: float, z: float) -> Vector2:
	if not model:
		return spot(x, y, z)
	var w := pose * Vector3(x, z, y)
	return Vector2(w.x, w.z * Art.TILT - w.y * Art.RISE) * m1


## Where she points, without any list.
func level() -> Transform3D:
	return Transform3D(Basis(Vector3(cos(heading), 0, sin(heading)), Vector3.UP, Vector3(-sin(heading), 0, cos(heading))), Vector3.ZERO)


func hit(dir: Vector2, power: float) -> void:
	white = minf(1.0, white + 0.5 + power)
	jolt += dir * (3.0 + 8.0 * power)


func _turn() -> void:
	var rest := [0.0]
	hull.region_rect = Art.frame(s.type, heading, 0.0, rest)
	hull.rotation = rest[0]


func update(delta: float, alpha: float) -> void:
	if dying >= 0.0:
		_sink(delta)
		return
	position = b.at(s, alpha)
	_raw = lerp_angle(_raw, s.dir * TAU / 1024.0, minf(1.0, delta * 8.0))
	heading = Art.true_dir(_raw)
	_turn()
	white = move_toward(white, 0.0, delta * 5.0)
	jolt = jolt.lerp(Vector2.ZERO, minf(1.0, delta * 6.0))
	# Riding the swell a little.
	hull.position = jolt + Vector2(0, sin(b.now * 1.1 + s.id) * (0.8 if s.slot < 0 else 1.6))
	deck.position = hull.position
	lean = lean.lerp(_settled(s.hull), 1.0 - exp(-0.8 * delta))
	if visible or not _painted:
		hull.material.set_shader_parameter("white", white)
		hull.material.set_shader_parameter("heading", heading)
		if b.ticked or not _painted: _scorch(hull.material)
		_painted = true
	var see: bool = s.team == b.me.team or b.reveal or b.sim.visible(s)
	shown = move_toward(shown, 1.0 if see else 0.0, delta * 3.0)
	modulate.a = shown
	visible = shown > 0.01
	if s.slot < 0 and s.alive:
		parked.clear()
		for p in s.fleet.planes:
			if p.alive and p.spot >= 0:
				parked.append([p.type, p.spot, p.id])
	_model(delta)
	if s.slot < 0 and visible:
		deck.visible = b.cam.zoom.x > 0.3
		if deck.visible:
			deck.queue_redraw()


## How deep she lies and how far she leans for this damage. Small lists are drawn larger than they are, or nobody would see them.
func _settled(h: Hull) -> Vector3:
	var big := s.slot < 0
	var list := h.list / 10.0
	return Vector3(signf(list) * (23.0 if big else 29.0) * (1.0 - exp(-absf(list) / 15.0)), signf(h.trim) * (2.6 if big else 3.4) * (1.0 - exp(-absf(h.trim) / 90.0)),
		DECK.get(s.type, 8.0) * (0.42 if big else 0.78) * (1.0 - exp(-h.flooded() / 55.0)))


## Water next to a ship that lies deep: it washes along her, most of all on the low side.
func wash() -> void:
	if not model or dying >= 0.0 or soak < 0.2 or b.cam.zoom.x < 0.3:
		return
	for i in 2 if s.slot < 0 else 1:
		var low := signf(lean.x) if randf() < 0.8 else -signf(lean.x)
		var x := randf_range(-0.46, 0.44)
		var w := pose * Vector3(x * l / m1, DECK.get(s.type, 8.0) * 0.8, low * model.wide * (0.95 if x < 0.2 else 1.1 - x * 1.6))
		b.foam.add(position + Vector2(w.x, w.z * Art.TILT) * m1, randf_range(13, 27) * (1.4 if s.slot < 0 else 1.0), randf_range(1.3, 2.6), Puffs.SMOKE, Color(0.86, 0.95, 0.97, 0.25 + 0.45 * soak))


## Changes between the sprite and the model. Both look the same as long as she hardly leans, so that is when it happens.
func _model(delta: float) -> void:
	var much: float = absf(lean.x) / 4.0 + absf(lean.y) + lean.z / (DECK.get(s.type, 8.0) * 0.15)
	soak = clampf(much / 3.0, 0.0, 1.0)
	if not model and (much < 0.3 or not visible):
		return
	_lie()
	if not model:
		solid = 0.0 if much < 0.8 else 1.0
		_build()
	solid = move_toward(solid, 1.0 if much > 0.12 else 0.0, delta * 1.6)
	model.position = hull.position
	model.float_on(delta)
	hull.modulate.a = 1.0 - smoothstep(0.5, 1.0, solid)
	hull.visible = solid < 1.0
	if solid == 0.0 and much <= 0.12:
		model.queue_free()
		model = null
		for k: Array in husks: k.resize(5)


func _build() -> void:
	model = Sinking.new().setup(self)
	add_child(model)
	move_child(deck, -1)


func _lie() -> void:
	roll = deg_to_rad(lean.x + sin(b.now * 0.75 + s.id) * 0.9 * soak)      # Full of water she rolls slowly.
	pose = level() * Transform3D(Sinking._turned(deg_to_rad(-lean.y), roll), Vector3(0, -lean.z, 0))


## For the panel, which shows with the shader of the sprites how she lies.
func show_damage(m: ShaderMaterial) -> void:
	_scorch(m)
	m.set_shader_parameter("float_", Vector3(s.hull.list / 260.0, s.hull.trim / 170.0, s.hull.flooded() / 190.0))


func _scorch(m: ShaderMaterial) -> void:
	var char_ := PackedFloat32Array()
	for x in s.hull.burnt:
		char_.append(clampf(x / 700.0, 0.0, 1.0))
	char_.resize(16)
	m.set_shader_parameter("burnt", char_)


## What somebody who looks at it can tell.
func looks() -> String:
	var h := s.hull
	var a := PackedStringArray()
	var fires := h.burning()
	if fires: a.append("on fire" if fires < 4 else "burning badly")
	if absi(h.list) > 50: a.append("leaning")
	if h.flooded() > 35: a.append("low in the water")
	if s.speed < 20 and h.works("engine") == 0: a.append("stopped")
	return ", ".join(a)


static func tint(p: Sim.Jet) -> Color:
	return Color(0.55, 0.5, 0.47) if p.burns > 0 else (Color(0.78, 0.74, 0.7) if p.mend else Color.WHITE)


## Fire and smoke from a jet on deck. q is where it stands on the map.
func burn(p: Sim.Jet, q: Vector2) -> void:
	if b.paused or s.team != b.me.team and shown < 0.9:
		return
	if p.burns > 0:
		if randf() < 0.5:
			b.smoke.add(q + Vector2.from_angle(randf() * TAU) * 7.0, randf_range(16, 32), randf_range(0.35, 0.6), Puffs.FIRE, Color.WHITE)
		if randf() < 0.22:
			b.smoke.add(q - Vector2(0, 12), randf_range(26, 46), randf_range(1.6, 3.0), Puffs.PLUME, Color(0.07, 0.065, 0.06, 0.6))
		if randf() < 0.1:
			b.light.add(q, 90, 0.2, Puffs.GLOW, Color(1, 0.55, 0.2, 0.5))
	elif p.mend and randf() < 0.02:
		b.smoke.add(q - Vector2(0, 6), randf_range(12, 20), 1.6, Puffs.PLUME, Color(0.3, 0.3, 0.3, 0.4))


## The same from one that burnt out t seconds ago.
func smoulder(q: Vector2, t: float) -> void:
	if randf() < 0.16 * (1.0 - t / 14.0) and not b.paused and shown > 0.5:
		b.smoke.add(q - Vector2(0, 8), randf_range(22, 40), randf_range(1.6, 3.2), Puffs.PLUME, Color(0.07, 0.065, 0.06, 0.5))
		if t < 7.0:
			b.smoke.add(q, randf_range(12, 22), 0.5, Puffs.FIRE, Color.WHITE)


## A jet that moves on deck, pressed flat as the deck is. much: 1 on its wheels, 0 in the air.
func _draw_jet(type: String, at: Vector2, dir: float, size: float, much: float) -> void:
	if not model or much <= 0.0:
		Art.draw(deck, type, at, dir, size)
		return
	var rest := [0.0]
	var r := Art.frame(type, dir, 0.0, rest)
	var k: float = size / Art.meta[type].px
	var zero := on_ship(0, 0, 0)
	var way := Transform2D(on_ship(1, 0, 0) - zero, on_ship(0, 1, 0) - zero, Vector2.ZERO) * Transform2D(spot(1, 0), spot(0, 1), Vector2.ZERO).affine_inverse()
	deck.draw_set_transform_matrix(Transform2D(Vector2.RIGHT.lerp(way.x, much), Vector2.DOWN.lerp(way.y, much), at) * Transform2D(rest[0], Vector2(k, k), 0.0, Vector2.ZERO))
	deck.draw_texture_rect_region(Art.tex[type], Rect2(-r.size / 2, r.size), r)
	deck.draw_set_transform(Vector2.ZERO)


func _draw_deck() -> void:
	if s.slot >= 0:
		return
	var h: float = DECK[s.type]
	var flat := 1.0 - smoothstep(0.5, 1.0, solid) if model else 1.0      # How much of the parked ones is left to draw here.
	rolling.clear()
	if not model:
		_draw_husks(h)
	var park: Array = Data.PARK[s.type]
	var moving: Array = []
	for p in s.fleet.planes:
		if p.raid:
			continue
		var size: float = b.JET[p.type] * 0.62
		match p.st:
			Sim.P.CAT, Sim.P.TRAP:
				moving.append(p)
			Sim.P.READY, Sim.P.QUEUED, Sim.P.REARM:
				if p.spot < 0 or not p.alive or flat <= 0.0:    # In the hangar below, or part of the model.
					continue
				var a: Array = park[p.spot]
				var at := on_ship(a[0], a[1], h + 2)
				Art.draw(deck, "f14b_swept" if p.type == "f14b" else p.type, at, heading + a[2], size, tint(p) * Color(1, 1, 1, flat))
				if not model:
					burn(p, position + deck.position + at)
	for p: Sim.Jet in moving:
		var size: float = b.JET[p.type] * 0.75
		var t: float = clampf(1.0 - (p.timer - b.sim.tick - b.alpha) / float(Sim.CAT if p.st == Sim.P.CAT else Sim.TRAP), 0.0, 1.0)
		if p.st == Sim.P.CAT:
			# Held on the catapult with the burners lit, then away.
			var cats: Array = CATS[s.type]
			var c: Array = cats[p.id % cats.size()]
			var hold: float = HOLD[s.type]
			var go := pow(maxf(0.0, t - hold) / (1.0 - hold), 1.8)
			var up := h + 2.0 + (pow(maxf(0.0, go - 0.7) / 0.3, 1.6) * 10.0 if s.type == "kuznetsov" else 0.0)
			var q := on_ship(lerpf(c[0], c[2], go), lerpf(c[1], c[3], go), up)
			var dir := heading + Vector2(c[2] - c[0], c[3] - c[1]).angle()
			b.deck_spots[p.id] = [position + deck.position + q, dir, size]    # The flying jet carries on from here.
			if p.type in b.HELOS:      # Straight up.
				q = on_ship(c[0], c[1], h + 2.0) - Vector2(0, 30.0 * go * m1 * Art.RISE)
				dir = heading
				b.deck_spots[p.id] = [position + deck.position + q, dir, size]
			elif t > 0.12 and not Data.PLANES[p.type].get("aew", false):
				var back := -Vector2.from_angle(dir) * Vector2(1, Art.TILT)
				deck.draw_line(q + back * size * 0.45, q + back * size * (0.75 + 0.5 * go + randf() * 0.12), Color(1, 0.62, 0.25, 0.9), 4.0)
				deck.draw_line(q + back * size * 0.45, q + back * size * 0.65, Color(1, 0.95, 0.8), 2.5)
				if go > 0.0 and randf() < 0.5:
					b.smoke.add(position + q + back * size * 0.5, 34, 0.9, Puffs.SMOKE, Color(0.9, 0.92, 0.93, 0.4))
			_draw_jet(p.type, q, dir, size, 1.0 - go if p.type in b.HELOS else 1.0 - smoothstep(0.8, 1.0, go))
			if go < 0.8: rolling[p.id] = [p.type, lerpf(c[0], c[2], go), lerpf(c[1], c[3], go), dir - heading]
			if p.type in b.HELOS: b.rotor(deck, p.type, q, size, 1.0)
		else:
			var w: Array = WIRE[s.type]
			var e := 1.0 - pow(1.0 - t, 2.0)
			var q := on_ship(lerpf(w[0][0], w[1][0], e), lerpf(w[0][1], w[1][1], e), h + 2 + 12 * pow(maxf(0.0, 1.0 - t * 3.0), 2.0))
			var dir: float = heading + w[2]
			var from: Array = b.deck_spots.get(p.id, [])
			if from:    # Down the last bit of the approach.
				var k := smoothstep(0.0, 0.5, t)
				q = (from[0] - position).lerp(q, k)
				dir = lerp_angle(from[1], dir, k)
				size = lerpf(from[2], size, k)
			_draw_jet(p.type, q, dir, size, smoothstep(0.1, 0.5, t))
			if t > 0.5: rolling[p.id] = [p.type, lerpf(w[0][0], w[1][0], e), lerpf(w[0][1], w[1][1], e), w[2]]
			if p.type in b.HELOS: b.rotor(deck, p.type, q, size, 1.0)


## Something happened to a jet on deck: "fire", "hurt", "lost" or "boom".
func on_deck(p: Sim.Jet, what: String) -> void:
	if p.spot < 0:
		return
	var a: Array = Data.PARK[s.type][p.spot]
	var q := position + deck.position + on_ship(a[0], a[1], DECK[s.type] + 2)
	if what == "lost" or what == "boom":
		husks.append([p.type, p.spot, b.sim.tick, randf() < 0.6 or what == "boom", p.id])
	if shown < 0.5:
		return
	match what:
		"fire":
			b.explode(q, 0.22, false)
		"hurt":
			for i in 4:
				b._sparks.append(["scrap", q, Vector2.from_angle(randf() * TAU) * randf_range(20, 80) - Vector2(0, 30), 0.0, randf_range(0.3, 0.7), 0.6])
		"lost":
			b.explode(q, 0.35, false)
		"boom":
			b.explode(q, 0.75, false)
			b.light.add(q, 260, 0.3, Puffs.GLOW, Color(1, 0.8, 0.45, 0.9))
			b.sound("fireball", q, -4.0)
			white = minf(1.0, white + 0.1)
			for i in 9:
				b._sparks.append(["scrap", q, Vector2.from_angle(randf() * TAU) * randf_range(50, 190) - Vector2(0, 70), 0.0, randf_range(0.6, 1.5), randf_range(0.7, 1.3)])
			b.wrecks.toss(p.type, s.team, q, ["wing", "tail"].pick_random(), DECK[s.type] * m1 * Art.RISE)


## The deck crew pushes what is left over the side.
func _draw_husks(h: float) -> void:
	var gone := false
	for k: Array in husks:
		var t: float = (b.sim.tick - k[2] + b.alpha) / Sim.TPS
		var a: Array = Data.PARK[s.type][k[1]]
		var out := smoothstep(Data.CLEAR - 5.0, Data.CLEAR - 0.6, t)
		var rim := 41.0 if s.type == "nimitz" else 37.0
		var way := signf(a[1]) if a[1] != 0 else 1.0
		var at := spot(a[0], lerpf(a[1], rim * way, out), h + 1.5)
		if t > Data.CLEAR:
			gone = true
			if shown > 0.5:
				b._splash(position + spot(a[0], (rim + 3.0) * way, 0.0), 0.45)
			continue
		var size: float = b.JET[k[0]] * 0.62
		husk(deck, k[0], at, heading + a[2] + out * 0.5, size, k[3])
		if t < 14.0:
			smoulder(position + deck.position + at, t)
	if gone:
		husks = husks.filter(func(k: Array) -> bool: return (b.sim.tick - k[2] + b.alpha) / Sim.TPS <= Data.CLEAR)


## A jet that burnt out, in one piece or broken behind the cockpit.
func husk(ci: CanvasItem, type: String, at: Vector2, dir: float, size: float, broken: bool, tint := Color(0.16, 0.14, 0.13)) -> void:
	if not broken or not Wrecks.meta.has(type) or not Wrecks.meta[type].has("front"):
		Art.draw(ci, type, at, dir, size, tint)
		return
	var f := Vector2.from_angle(dir) * Vector2(1, Art.TILT)
	b.wrecks.part(ci, type, "back", at - f * size * 0.1, dir, 0.0, size, tint)
	b.wrecks.part(ci, type, "front", at + f * size * 0.34, dir + 0.5, 0.25, size, tint)


## as_ picks one of Sinking.How, otherwise what happened to her and chance decide.
func sink(how: int, as_ := -1) -> void:
	dying = 0.0
	fate = how
	deck.visible = false
	hull.material.set_shader_parameter("white", 0.0)
	_lie()
	if not model:
		_build()
	model.begin(how, as_)
	_drift = Vector2.from_angle(s.dir * TAU / 1024.0) * s.speed * b.K * Sim.TPS


func _sink(delta: float) -> void:
	dying += delta
	hull.modulate.a = (1.0 - smoothstep(0.5, 1.0, solid)) * (1.0 - smoothstep(0.1, 0.9, dying))      # The 3D hull lies on top, only the sprite's shadow is left to fade.
	hull.visible = hull.modulate.a > 0.0
	_drift *= exp(-1.6 * delta)      # She does not stop at once.
	position += _drift * delta
	model.step(delta)
	if model.over:
		queue_free()
		b.ship_views.erase(s.id)
