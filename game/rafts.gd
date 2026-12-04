class_name Rafts
## The life rafts in Battle.rafts. They drift away from hulls, afloat or sinking, and are drawn below them. Only for the eye.

const LIFE := 70.0
const NEAR := 85.0            ## Pixels from a hull at which they begin to move away,
const FLEE := 46.0            ## and how fast next to it.

static var _pic: Texture2D


## All hulls around, seen straight from above: [stern, bow, half of the beam]. Where a ship will be in a moment is hers as well.
static func hulls(b: Battle) -> Array:
	var all := []
	var add := func(p: Vector2, heading: float, l: float, beam: float, ahead: float) -> void:
		var d := Vector2.from_angle(heading)
		p.y /= Art.TILT
		all.append([p - d * (l * 0.5 - beam), p + d * (l * 0.5 - beam + ahead), beam])
	for v: ShipView in b.ship_views.values():
		var wide := v.l * (0.115 if v.s.slot < 0 else 0.065)
		if v.dying >= 0.0:
			add.call(v.position, v.heading, v.l * 1.08, wide * 1.2, 0.0)
		else:
			add.call(v.position, v.heading, v.l, wide, v.s.speed * Battle.K * Sim.TPS * 2.5)
	for o: Depths.Boat in b.depths.boats.values():
		if o.deep < 0.5:
			add.call(o.position, o.heading, o.l, o.l * 0.05, 0.0)
	return all


static func step(b: Battle, delta: float) -> void:
	if b.rafts.is_empty():
		return
	var all := []
	if b.cam.zoom.x > 0.2:        # From further away nobody can tell.
		for h: Array in hulls(b):
			if b.on_screen.has_point(Vector2(h[0].x, h[0].y * Art.TILT)): all.append(h)
	for q: Array in b.rafts:
		q[2] += delta
		q[1] *= exp(-0.12 * delta)
		var p := Vector2(q[0].x, q[0].y / Art.TILT)
		var away := Vector2.ZERO
		for h: Array in all if b.on_screen.has_point(q[0]) else []:
			var stern: Vector2 = h[0]
			var bow: Vector2 = h[1]
			if absf(p.x - stern.x) > 700.0 or absf(p.y - stern.y) > 700.0:
				continue
			var on := Geometry2D.get_closest_point_to_segment(p, stern, bow)
			var off: float = (p - on).length() - h[2] - 7.0
			if off > NEAR:
				continue
			# To the side she is on already, so that nobody is pushed along in front of a bow.
			var side := (bow - stern).normalized().orthogonal()
			var lies := (p - on).dot(side)
			if absf(lies) < 0.5:
				lies = 1.0 if int(q[0].x * 7.0) % 2 else -1.0
			side *= signf(lies)
			var k := clampf(1.0 - off / NEAR, 0.0, 1.0)
			away += (side * 0.8 + (p - on).normalized() * 0.2) * FLEE * k * k
			if off < 0.0:
				p += side * minf(-off, 110.0 * delta)
		if away != Vector2.ZERO:
			away.y *= Art.TILT
			q[1] = (q[1] as Vector2).lerp(away, 1.0 - exp(-2.0 * delta)) if away.length() > (q[1] as Vector2).length() or away.dot(q[1]) < 0.0 else q[1]
		q[0] = Vector2(p.x, p.y * Art.TILT) + q[1] * delta
	b.rafts = b.rafts.filter(func(q: Array) -> bool: return q[2] < LIFE)


static func draw(b: Battle, ci: CanvasItem) -> void:
	if not _pic: _pic = _paint()
	for q: Array in b.rafts:
		if not b.on_screen.has_point(q[0]): continue
		var a: float = clampf((LIFE - q[2]) / 10.0, 0.0, 1.0) * minf(1.0, q[2])
		var p: Vector2 = q[0] + Vector2(0, sin(q[2] * 2.0 + q[0].x * 0.02) * 1.5)
		var rs: float = q[3] if q.size() > 3 else 1.0
		ci.draw_texture_rect(_pic, Rect2(p - Vector2(8, 8) * rs, Vector2(16, 16) * rs), false, Color(1, 1, 1, a))


## One picture for all of them. Hundreds of rafts are one draw call that way.
static func _paint() -> Texture2D:
	var i := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for x in 64:
		for y in 64:
			var p := Vector2(x - 31.5, y - 31.5) / 4.0
			var c := Color(0, 0.05, 0.08, 0.4 * clampf((5.5 - (p - Vector2(1, 2)).length()) * 4.0, 0.0, 1.0))
			c = c.blend(Color(1.0, 0.45, 0.1, clampf((5.0 - p.length()) * 4.0, 0.0, 1.0)))
			i.set_pixel(x, y, c.blend(Color(1.0, 0.72, 0.35, clampf((2.6 - (p + Vector2(0, 1)).length()) * 4.0, 0.0, 1.0))))
	i.generate_mipmaps()
	return ImageTexture.create_from_image(i)
