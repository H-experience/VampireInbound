class_name Pilots
## Crews that get out of a falling aircraft: on a rocket seat, or through the door where there are no seats. Only for the eye.

## One entry for everybody on board: 1 the seat fires up, -1 it fires down, 0 there is no seat.
## The two navigators of a B-52H sit on the lower deck and leave through the floor. The E-2C only has a hatch on its left side.
const CREW := {"f14b": [1, 1], "fa18c": [1], "su33": [1], "tu22m3": [1, 1, 1, 1], "b52h": [1, 1, -1, 1, -1], "e2c": [0, 0, 0, 0, 0], "ka31": [0, 0], "ka27": [0, 0, 0], "sh60": [0, 0, 0, 0]}
const DROP := 78.0                ## How fast somebody without a parachute falls faster and faster.

var b: Battle
var all: Array[Man] = []


class Man:
	var p: Vector2                ## Over the sea; h pixels higher on the screen.
	var h: float
	var v: Vector2
	var vh: float
	var t := 0.0
	var seat := true
	var burn := 0.0               ## Seconds the rocket still pushes.
	var push := Vector3.ZERO
	var opens := 1.0              ## When the parachute opens, if at all.
	var open := 0.0
	var spin := 0.0
	var stripe := Color.WHITE
	var key := 1000000 + randi() % 1000000000

	func at() -> Vector2:
		return p - Vector2(0, h)


func _init(battle: Battle) -> void:
	b = battle


## kind as in CREW. apart: seats leave at an angle, so that they do not hit each other. roll: how far the aircraft is turned over, dir: where its nose points.
func out(p: Vector2, h: float, v: Vector2, vh: float, dir: float, roll: float, kind: int, apart := 0.0) -> void:
	var m := Man.new()
	m.p = p
	m.h = h
	m.v = v * 0.85
	m.vh = vh
	m.spin = randf_range(-9, 9)
	m.seat = kind != 0
	m.stripe = [Color(1, 0.5, 0.15), Color(0.95, 0.95, 0.92), Color(0.45, 0.6, 0.35)].pick_random()
	var side := Vector2(-sin(dir), cos(dir) * Art.TILT)
	if m.seat:
		var up := cos(roll) * kind
		m.burn = 0.42
		m.push = Vector3(side.x * sin(roll) * 330.0 * kind, side.y * sin(roll) * 330.0 * kind, 370.0 * up)
		m.push += Vector3(side.x, side.y, 0) * apart * 100.0
		m.v += Vector2(m.push.x, m.push.y) * 0.15 + Vector2.from_angle(randf() * TAU) * 5.0
		m.vh = minf(m.vh, 40.0) + 50.0 * up      # A steep fall uses up the rocket.
		m.opens = randf_range(0.95, 1.25)
		# The canopy or hatch goes first.
		b._sparks.append(["scrap", m.at(), v * 0.5 + side * randf_range(-40, 40) - Vector2(0, 90 * up), 0.0, 0.9, 0.7])
		for k in 3: b.pyro.puff(m.at(), randf_range(14, 26), randf_range(0.5, 1.0), Color(0.95, 0.95, 0.95, 0.5), v * 0.5 + Vector2.from_angle(randf() * TAU) * 24.0, 0.25, 1.2)
		b.light.add(m.at(), 90, 0.2, Puffs.GLOW, Color(1, 0.85, 0.6, 0.9))
	else:
		m.v -= side * randf_range(16, 40)
		m.vh += 6.0
		# Few get clear of the tail and have the height for it.
		m.opens = randf_range(1.2, 1.9) if h > 45.0 and randf() < 0.3 else INF
	all.append(m)


func step(delta: float) -> void:
	for m: Man in all.duplicate():
		m.t += delta
		if m.burn > 0.0:
			m.burn -= delta
			m.v += Vector2(m.push.x, m.push.y) * delta
			m.vh += m.push.z * delta
			var back := Vector2(-m.push.x, m.push.z).normalized()
			b.pyro.exhaust.streak(m.key, m.at() + back * 8.0, 9.0, 1.7, Color(0.95, 0.95, 0.94, 0.9), Exhaust.SMOKE, 0.03)
			b.pyro.burner(m.at() + back * 4.0, -back, 26.0, minf(1.0, m.burn * 8.0), m.key % 97)
			b.pyro.air.glow(m.at() + back * 8.0, 26.0, Color(1.0, 0.7, 0.35, 0.45 + 0.4 * b.pyro.night), 0.3, m.key % 89)
		elif m.t > m.opens and m.h > 10.0:
			m.open = move_toward(m.open, 1.0, delta * 2.2)
		if m.open > 0.0:
			m.v = m.v.lerp(Vector2(7.0, 0.0), 1.0 - exp(-2.6 * delta))
			m.vh = lerpf(m.vh, -27.0, 1.0 - exp(-3.2 * m.open * delta))
		else:
			m.vh -= DROP * delta
			m.v *= exp(-0.5 * delta)
		m.p += m.v * delta
		m.h += m.vh * delta
		if m.h > 0.0:
			continue
		all.erase(m)
		b.foam.add(m.p, 44, 1.3, Puffs.RING, Color(0.9, 0.95, 1, 0.8))
		if m.open > 0.3:          # Down safely: a small raft and green dye, so somebody finds it.
			b.rafts.append([m.p, Vector2(randf_range(-3, 3), randf_range(-2, 2)), 0.0, 0.6])
			for i in 3:
				b.foam.add(m.p + Vector2(randf_range(-14, 14), randf_range(-9, 9)), randf_range(34, 60), 12.0, Puffs.SMOKE, Color(0.45, 0.95, 0.35, 0.3))
		else:
			for i in 4:
				b.smoke.add(m.p - Vector2(randf_range(-5, 5), randf() * 22.0), randf_range(12, 22), 0.8, Puffs.SMOKE, Color(0.9, 0.96, 0.98, 0.8))


func draw(ci: CanvasItem) -> void:
	var tp := PackedVector2Array()      # The cloth of all parachutes.
	var tc := PackedColorArray()
	for m in all:
		var q := m.at()
		if not b.in_sight(q): continue
		ci.draw_circle(m.p + Vector2(m.h, m.h * 0.8) * 0.62, 2.0 + 6.0 * m.open, Color(0, 0.04, 0.06, 0.28))
		if m.open <= 0.0:
			ci.draw_set_transform(q, m.t * m.spin)
			if m.seat:
				ci.draw_rect(Rect2(-2.2, -4.5, 4.4, 9), Color(0.13, 0.14, 0.14))
				ci.draw_rect(Rect2(-1.2, -3.5, 3.4, 5), Color(0.42, 0.45, 0.36))
			else:                 # Arms and legs.
				var k := sin(m.t * 17.0) * 2.0
				ci.draw_line(Vector2(-4, -3 + k), Vector2(4, 3 + k), Color(0.36, 0.4, 0.3), 1.6)
				ci.draw_line(Vector2(-4, 3 - k), Vector2(4, -3 - k), Color(0.36, 0.4, 0.3), 1.6)
			ci.draw_circle(Vector2(0, -4.5 if m.seat else 0.0), 1.9, Color(0.95, 0.95, 0.92))
			ci.draw_set_transform(Vector2.ZERO)
			continue
		# A parachute that fills, with somebody swinging below it.
		var r := lerpf(2.5, 10.5, m.open)
		var swing := sin(m.t * 1.9 + m.spin) * 5.0 * m.open
		var top := q - Vector2(swing, 17.0)
		for x: float in [-1.0, -0.4, 0.4, 1.0] if b.cam.zoom.x > 0.35 else [0.0]:
			ci.draw_line(top + Vector2(r * x, 0), q, Color(0.92, 0.92, 0.88, 0.45), 0.8)
		ci.draw_rect(Rect2(q - Vector2(1.4, 1), Vector2(2.8, 5)), Color(0.3, 0.34, 0.26))
		ci.draw_circle(q - Vector2(0, 1.5), 1.7, Color(0.95, 0.95, 0.92))
		for i in 6:
			var a0 := PI + i * PI / 6.0
			var a1 := a0 + PI / 6.0
			var c := (m.stripe if i % 2 else Color(0.97, 0.97, 0.94)).darkened(0.05 * i)
			var low := top + Vector2(0, r * 0.12)
			var mid := top + Vector2(cos((a0 + a1) / 2), sin((a0 + a1) / 2)) * Vector2(r, r * 0.92)
			tp.append_array([low, top + Vector2(cos(a0) * r, sin(a0) * r * 0.85), mid, low, mid, top + Vector2(cos(a1) * r, sin(a1) * r * 0.85)])
			for k in 6: tc.append(c)
	if tp: RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), PackedInt32Array(), tp, tc)
