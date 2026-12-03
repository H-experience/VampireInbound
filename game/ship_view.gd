class_name ShipView
extends Node2D
## One ship on screen: hull, jets parked on deck, hit flashes and how it goes down.

## Places for jets on deck: metres forward, metres to starboard, which way they face.
const PARK := {
	"nimitz": [[152, 13, 2.5], [139, 14, 2.5], [126, 15, 2.5], [113, 16, 2.5], [100, 18, 2.5], [84, 20, 2.5], [24, 26, 2.2], [-62, 25, 2.4], [-76, 24, 2.4], [-108, 25, 2.4],
		[-121, 22, 2.4], [-134, 18, 2.4], [66, 16, 2.6], [52, 14, 2.6], [10, 12, 2.8], [-4, 12, 2.8], [-18, 13, 2.8], [80, 2, 3.1], [-146, 14, 2.4], [38, 12, 2.6]],
	"kuznetsov": [[86, 18, 2.5], [72, 22, 2.5], [38, 27, 2.3], [-34, 27, 2.4], [-70, 27, 2.4], [-84, 25, 2.4], [-98, 24, 2.4], [-112, 21, 2.4], [-126, 17, 2.4], [88, -16, -2.5],
		[74, -18, -2.5], [60, -22, -2.5], [46, -25, -2.5], [60, 12, 2.6], [-44, 13, 2.7], [-58, 13, 2.7]],
}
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
	var n := 0
	var h: float = DECK[s.type]
	var park: Array = PARK[s.type]
	var moving: Array = []
	for p in s.fleet.planes:
		if p.raid:
			continue
		var size: float = b.JET[p.type] * 0.62
		match p.st:
			Sim.P.CAT, Sim.P.TRAP:
				moving.append(p)
			Sim.P.READY, Sim.P.QUEUED, Sim.P.REARM:
				if n < park.size():    # The rest is in the hangar below.
					Art.draw(deck, "f14b_swept" if p.type == "f14b" else p.type, spot(park[n][0], park[n][1], h + 2), heading + park[n][2], size)
					n += 1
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
			if t > 0.12 and not Data.PLANES[p.type].get("aew", false):
				var back := -Vector2.from_angle(dir) * Vector2(1, Art.TILT)
				deck.draw_line(q + back * size * 0.45, q + back * size * (0.75 + 0.5 * go + randf() * 0.12), Color(1, 0.62, 0.25, 0.9), 4.0)
				deck.draw_line(q + back * size * 0.45, q + back * size * 0.65, Color(1, 0.95, 0.8), 2.5)
				if go > 0.0 and randf() < 0.5:
					b.smoke.add(position + q + back * size * 0.5, 34, 0.9, Puffs.SMOKE, Color(0.9, 0.92, 0.93, 0.4))
			Art.draw(deck, p.type, q, dir, size)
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
