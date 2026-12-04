class_name ShipView
extends Node2D
## One ship on screen: hull, jets parked on deck, hit flashes and how it goes down.

const DECK := {"nimitz": 20.0, "kuznetsov": 18.0}
const CATS := {"nimitz": [[72, 10, 162, 8], [72, -10, 162, -9], [-18, -18, 60, -30]], "kuznetsov": [[-20, 1, 152, 0], [28, 13, 152, 3], [28, -11, 152, -3]]}
const HOLD := {"nimitz": 0.5, "kuznetsov": 0.22}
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
var lean := Vector3.ZERO    ## What the shader shows: list, trim and how deep it lies. Follows the battle slowly.
var fate := 0
var down := {}             ## Systems that were out when we last looked.
var end: Sinking           ## Takes over when she goes down.
var _raw := 0.0
var parked: Array = []     ## What stood on deck when we last looked: [type, spot]. The sim forgets them when she sinks.
var husks: Array = []      ## Burnt-out jets: [type, spot, tick, part it broke behind]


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
	return spot(t * l / m1, side * l / m1, DECK.get(s.type, 9.0))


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
	hull.material.set_shader_parameter("white", white)
	hull.material.set_shader_parameter("heading", heading)
	var h := s.hull
	lean = lean.lerp(Vector3(h.list / 260.0, h.trim / 170.0, h.flooded() / 190.0), 1.0 - exp(-0.8 * delta))
	hull.position += Vector2(0, lean.z * l * 0.02)
	show_damage(hull.material)
	var see: bool = s.team == b.me.team or b.reveal or b.sim.visible(s)
	shown = move_toward(shown, 1.0 if see else 0.0, delta * 3.0)
	modulate.a = shown
	visible = shown > 0.01
	if s.slot < 0 and s.alive:
		parked.clear()
		for p in s.fleet.planes:
			if p.alive and p.spot >= 0:
				parked.append([p.type, p.spot])
	if s.slot < 0 and visible:
		deck.visible = b.cam.zoom.x > 0.3
		if deck.visible:
			deck.queue_redraw()


func show_damage(m: ShaderMaterial) -> void:
	var char_ := PackedFloat32Array()
	for x in s.hull.burnt:
		char_.append(clampf(x / 700.0, 0.0, 1.0))
	char_.resize(16)
	m.set_shader_parameter("burnt", char_)
	m.set_shader_parameter("float_", lean)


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


func _draw_deck() -> void:
	if s.slot >= 0:
		return
	var h: float = DECK[s.type]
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
				if p.spot < 0 or not p.alive:    # In the hangar below.
					continue
				var a: Array = park[p.spot]
				var at := spot(a[0], a[1], h + 2)
				Art.draw(deck, "f14b_swept" if p.type == "f14b" else p.type, at, heading + a[2], size, Color(0.55, 0.5, 0.47) if p.burns > 0 else (Color(0.78, 0.74, 0.7) if p.mend else Color.WHITE))
				if b.paused or s.team != b.me.team and shown < 0.9:
					continue
				var q := position + deck.position + at
				if p.burns > 0:
					if randf() < 0.5:
						b.smoke.add(q + Vector2.from_angle(randf() * TAU) * 7.0, randf_range(16, 32), randf_range(0.35, 0.6), Puffs.FIRE, Color.WHITE)
					if randf() < 0.22:
						b.smoke.add(q - Vector2(0, 12), randf_range(26, 46), randf_range(1.6, 3.0), Puffs.SMOKE, Color(0.07, 0.065, 0.06, 0.6))
					if randf() < 0.1:
						b.light.add(q, 90, 0.2, Puffs.GLOW, Color(1, 0.55, 0.2, 0.5))
				elif p.mend and randf() < 0.02:
					b.smoke.add(q - Vector2(0, 6), randf_range(12, 20), 1.6, Puffs.SMOKE, Color(0.3, 0.3, 0.3, 0.4))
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
			var q := spot(lerpf(c[0], c[2], go), lerpf(c[1], c[3], go), up)
			var dir := heading + Vector2(c[2] - c[0], c[3] - c[1]).angle()
			b.deck_spots[p.id] = [position + deck.position + q, dir, size]    # The flying jet carries on from here.
			if p.type in b.HELOS:      # Straight up.
				q = spot(c[0], c[1], h + 2.0 + 30.0 * go)
				dir = heading
				b.deck_spots[p.id] = [position + deck.position + q, dir, size]
			elif t > 0.12 and not Data.PLANES[p.type].get("aew", false):
				var back := -Vector2.from_angle(dir) * Vector2(1, Art.TILT)
				deck.draw_line(q + back * size * 0.45, q + back * size * (0.75 + 0.5 * go + randf() * 0.12), Color(1, 0.62, 0.25, 0.9), 4.0)
				deck.draw_line(q + back * size * 0.45, q + back * size * 0.65, Color(1, 0.95, 0.8), 2.5)
				if go > 0.0 and randf() < 0.5:
					b.smoke.add(position + q + back * size * 0.5, 34, 0.9, Puffs.SMOKE, Color(0.9, 0.92, 0.93, 0.4))
			Art.draw(deck, p.type, q, dir, size)
			if p.type in b.HELOS: b.rotor(deck, p.type, q, size, 1.0)
		else:
			var w: Array = WIRE[s.type]
			var e := 1.0 - pow(1.0 - t, 2.0)
			var q := spot(lerpf(w[0][0], w[1][0], e), lerpf(w[0][1], w[1][1], e), h + 2 + 12 * pow(maxf(0.0, 1.0 - t * 3.0), 2.0))
			var dir: float = heading + w[2]
			var from: Array = b.deck_spots.get(p.id, [])
			if from:    # Down the last bit of the approach.
				var k := smoothstep(0.0, 0.5, t)
				q = (from[0] - position).lerp(q, k)
				dir = lerp_angle(from[1], dir, k)
				size = lerpf(from[2], size, k)
			Art.draw(deck, p.type, q, dir, size)
			if p.type in b.HELOS: b.rotor(deck, p.type, q, size, 1.0)


## Something happened to a jet on deck: "fire", "hurt", "lost" or "boom".
func on_deck(p: Sim.Jet, what: String) -> void:
	if p.spot < 0:
		return
	var a: Array = Data.PARK[s.type][p.spot]
	var q := position + deck.position + spot(a[0], a[1], DECK[s.type] + 2)
	if what == "lost" or what == "boom":
		husks.append([p.type, p.spot, b.sim.tick, randf() < 0.6 or what == "boom"])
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
		if t < 14.0 and randf() < 0.16 * (1.0 - t / 14.0) and not b.paused and shown > 0.5:
			var q := position + deck.position + at
			b.smoke.add(q - Vector2(0, 8), randf_range(22, 40), randf_range(1.6, 3.2), Puffs.SMOKE, Color(0.07, 0.065, 0.06, 0.5))
			if t < 7.0:
				b.smoke.add(q, randf_range(12, 22), 0.5, Puffs.FIRE, Color.WHITE)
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
	end = Sinking.new().setup(self, how, as_)
	add_child(end)


func _sink(delta: float) -> void:
	dying += delta
	hull.modulate.a = 1.0 - smoothstep(0.1, 0.9, dying)      # The 3D hull lies on top, only the sprite's shadow is left to fade.
	hull.visible = dying < 0.9
	end.step(delta)
	if end.over:
		queue_free()
		b.ship_views.erase(s.id)
