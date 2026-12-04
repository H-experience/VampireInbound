class_name Blasts
## Everything that blows up, in layers: the flash, the fireball (filmed from real gas, see art/blasts.py), glowing pieces that fall into the sea,
## spray that runs over the water, light on whatever is near, smoke that stays, and what goes off on board later.
## Only for the eye. Three draw calls, however much there is: each thing only says when it begins, the shaders do the rest.

const WRAP := 64.0
const DRAG := 0.9              ## Both as in shaders/blast_bits.gdshader.
const PULL := 190.0
const MANY := 260              ## So many films at once, and small ones do without their extras.
enum { SHOCK, SHINE, FOAM, PLOP, JUNK }

static var _films := {}        ## Name: number in the list, from 1.
static var _meta: Dictionary
static var _list: Texture2D

var b: Battle
var films: Pool                ## Fire, smoke and water in the air.
var bits: Pool                 ## Sparks and pieces.
var sea: Pool                  ## On the water, below the ships.
var night := 0.0
var oil: Array = []            ## [place, when it catches fire, for how many seconds, number]
var _flashes: Array = []       ## [place, when], of the last second.
var _later: Array = []         ## [when, what to do]


## Things in one draw call. They are drawn as long as they say and then make room.
class Pool extends MultiMeshInstance2D:
	var cap: int
	var now := 0.0
	var _head := 0
	var _tail := 0
	var used := 0
	var _ends := PackedFloat64Array()

	func setup(capacity: int, mesh: Mesh, shader: Shader) -> Pool:
		cap = capacity
		_ends.resize(cap)
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_2D
		multimesh.use_colors = true
		multimesh.use_custom_data = true
		multimesh.mesh = mesh
		multimesh.instance_count = cap
		for i in cap: multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))
		for i in cap: multimesh.set_instance_color(i, Color(0, 0, 0, 0))
		material = ShaderMaterial.new()
		material.shader = shader
		RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, Rect2(-1e5, -1e5, 2e5, 2e5))
		return self

	func add(wait: float, secs: float, t: Transform2D, c: Color, y: float, z: float, w: float, x := NAN) -> void:
		if used == cap:
			_tail = (_tail + 1) % cap
			used -= 1
		var i := _head
		_head = (_head + 1) % cap
		used += 1
		_ends[i] = now + wait + secs
		multimesh.set_instance_transform_2d(i, t)
		multimesh.set_instance_color(i, c)
		multimesh.set_instance_custom_data(i, Color(fmod(now + wait, WRAP) if is_nan(x) else x, y, z, w))

	func advance(t: float) -> void:
		now = t
		material.set_shader_parameter("now", fmod(now, WRAP))
		while used > 0 and now > _ends[_tail]:
			multimesh.set_instance_color(_tail, Color(0, 0, 0, 0))
			multimesh.set_instance_custom_data(_tail, Color(0, 0, 0, 0))
			_tail = (_tail + 1) % cap
			used -= 1


func _init(battle: Battle) -> void:
	b = battle
	_load()
	var one := QuadMesh.new()
	one.size = Vector2.ONE
	films = Pool.new().setup(768, one, preload("res://shaders/blast.gdshader"))
	films.material.set_shader_parameter("films", load("res://assets/fx/blasts.png"))
	films.material.set_shader_parameter("moves", load("res://assets/fx/blast_moves.png"))
	films.material.set_shader_parameter("list", _list)
	bits = Pool.new().setup(2048, _ribbon(7), preload("res://shaders/blast_bits.gdshader"))
	sea = Pool.new().setup(1536, one, preload("res://shaders/blast_sea.gdshader"))


## The list of all frames as a picture, so that the shader can look up where they are.
static func _load() -> void:
	if _list: return
	_meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/fx/blasts.json"))
	var n := 0
	for k: String in _meta: n += _meta[k].f.size()
	var i := Image.create(256, 4 + 2 * ceili(n / 256.0), false, Image.FORMAT_RGBAF)
	n = 0
	for k: String in _meta:
		var m: Dictionary = _meta[k]
		var at := _films.size()
		_films[k] = at + 1
		i.set_pixel(at, 0, Color(m.cell[0], m.cell[1], n, m.f.size()))
		i.set_pixel(at, 1, Color(m.mid[0], m.mid[1], m.unit, m.end))
		i.set_pixel(at, 2, Color(m.bend, m.air[0], m.air[1], m.air[2]))
		i.set_pixel(at, 3, Color(m.air[3], m.air[4], 0, 0))
		for f: Array in m.f:
			i.set_pixel(n & 255, 4 + (n >> 8) * 2, Color(f[0], f[1], f[2], f[3]))
			i.set_pixel(n & 255, 5 + (n >> 8) * 2, Color(f[4], f[5], 0, 0))
			n += 1
	_list = ImageTexture.create_from_image(i)


## A band of n pieces. x goes from the head to the tail.
static func _ribbon(n: int) -> ArrayMesh:
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in n + 1:
		for s in 2:
			uv.append(Vector2(pow(i / float(n), 1.4), s))
			v.append(Vector2(i, s))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, a)
	return m


func mood(m: Mood) -> void:
	var l: Color = m.now.light
	var g: Color = m.now.glint
	night = clampf(1.35 * (1.0 - l.get_luminance()) + 0.35 * float(m.now.lamps), 0.0, 1.0)
	films.material.set_shader_parameter("sun", (l + g * 0.5) * (1.0 if m.kind != "storm" else 0.75))
	films.material.set_shader_parameter("sky", Color(0.50, 0.57, 0.64) * l)
	bits.material.set_shader_parameter("light", l)
	sea.material.set_shader_parameter("light", l)
	films.material.set_shader_parameter("wind", Pyro.WIND * (1.0 + 0.8 * float(m.now.rough)))


func step() -> void:
	films.advance(b.now)
	bits.advance(b.now)
	sea.advance(b.now)
	bits.material.set_shader_parameter("far", 1.0 / maxf(0.2, b.cam.zoom.x))
	while not _later.is_empty() and _later[0][0] <= b.now:
		_later.pop_front()[1].call()


## Does something in a while, in the time of the battle.
func later(secs: float, what: Callable) -> void:
	var t := b.now + secs
	var i := _later.size()
	while i > 0 and _later[i - 1][0] > t: i -= 1
	_later.insert(i, [t, what])


# ---------------------------------------------------------------- the pieces everything is made of

## A film. px: pixels for one unit of it; most fireballs are 0.7 units wide, the one of a magazine 1.2. turn: in radians, small ones look right.
func film(name: String, p: Vector2, px: float, wait := 0.0, flip := 1.0, turn := 0.0, tint := Color(0.2, 0.185, 0.17), speed := 1.0) -> void:
	films.add(wait, _meta[name].end / speed, Transform2D(turn, Vector2(px, px), 0.0, p), tint, _films[name] * flip, speed, randf())


## Light on the water and on everything above it. The colder the sky, the more there is to see of it.
func shine(p: Vector2, r: float, secs: float, c := Color(1.0, 0.47, 0.14), wait := 0.0) -> void:
	sea.add(wait, secs, Transform2D(0.0, Vector2(r * 2.0, r * 2.0 * Art.TILT), 0.0, p), Color(c, (0.24 + 0.7 * night) / (1.0 + 0.7 * maxf(0.0, _dazzled(p) - 1.0))), secs, SHINE, randf())
	if wait <= 0.0: b.light.add(p, r * 1.5, secs * 0.6, Puffs.GLOW, Color(c, (0.12 + 0.24 * night) / (1.0 + 0.5 * _dazzled(p))))


func flash(p: Vector2, r: float, secs := 0.1, wait := 0.0) -> void:
	if wait > 0.0:
		later(wait, flash.bind(p, r, secs))
		return
	var much := 1.0 / (1.0 + _dazzled(p))
	_flashes.append([p, b.now])
	b.light.add(p, r, secs, Puffs.GLOW, Color(1.0, 0.93, 0.78, much))
	b.light.add(p, r * 0.5, secs * 0.7, Puffs.GLOW, Color(1.0, 1.0, 1.0, much))


## How many flashes there were here a moment ago. The eye is used to the light then, and a salvo does not become one white spot.
func _dazzled(p: Vector2) -> float:
	while not _flashes.is_empty() and b.now - _flashes[0][1] > 0.9: _flashes.pop_front()
	var n := 0.0
	for f: Array in _flashes:
		if p.distance_squared_to(f[0]) < 90000.0: n += 1.0 - (b.now - f[1]) / 0.9
	return n


func shock(p: Vector2, r: float, secs: float, wait := 0.0, much := 0.9) -> void:
	sea.add(wait, secs, Transform2D(0.0, Vector2(r * 2.0, r * 2.0 * Art.TILT), 0.0, p), Color(0.9, 0.97, 1.0, much), secs, SHOCK, randf())


func foam(p: Vector2, r: float, secs: float, wait := 0.0, much := 0.7) -> void:
	sea.add(wait, secs, Transform2D(0.0, Vector2(r * 2.0, r * 2.0 * Art.TILT), 0.0, p), Color(0.84, 0.95, 0.97, much), secs, FOAM, randf())


## One piece: the place on the sea below it, speed over the sea and upwards, height, size. smoke: 0 for a spark, 1 for a burning piece with a trail. It says itself when it falls into the water.
func bit(p: Vector2, v: Vector2, up: float, high: float, size: float, smoke: float, hang: float, hot := 1.0, wait := 0.0, most := 9.0) -> void:
	var t := 0.2
	for i in 5:      # When it comes down.
		var e := exp(-DRAG * t)
		var z := high + (up + PULL / DRAG) * (1.0 - e) / DRAG - PULL / DRAG * t
		t = maxf(0.05, t - z / minf(-1.0, (up + PULL / DRAG) * e - PULL / DRAG)) if (up + PULL / DRAG) * e < PULL / DRAG else t + up / PULL + 0.3
	var falls := t <= most
	t = minf(t, most)
	bits.add(wait, t + hang, Transform2D(v, Vector2(up, high), p), Color(smoke, hot, 0.85, hang), t, size, randf())
	if falls and smoke > 0.0 and size > 1.2:
		var q := p + v * (1.0 - exp(-DRAG * t)) / DRAG
		var s := size * randf_range(7.0, 11.0)
		sea.add(wait + t, 0.75, Transform2D(0.0, Vector2(s, s), 0.0, q), Color(0.92, 0.98, 1.0, 0.95), 0.75, PLOP, randf())
		if randf() < 0.25:
			s = size * randf_range(1.6, 2.6)
			sea.add(wait + t + 0.5, randf_range(9.0, 20.0), Transform2D(0.0, Vector2(s, s), 0.0, q), Color(0.06, 0.06, 0.06, 1.0), randf_range(9.0, 20.0), JUNK, randf())


## Sparks and pieces thrown out of a blast. out: where most of them go, on the sea.
func spray(p: Vector2, size: float, sparks: int, pieces: int, out := Vector2.ZERO, high := 14.0, wait := 0.0) -> void:
	if films.used > MANY:
		sparks /= 3
		pieces /= 3
	for i in sparks:
		var v := (Vector2.from_angle(randf() * TAU) * randf_range(0.3, 1.0) + out * 0.7) * Vector2(1, Art.TILT) * randf_range(140, 420) * size
		bit(p, v, randf_range(20, 260) * size, high, randf_range(0.8, 1.5) * sqrt(size), 0.0, randf_range(0.05, 0.12), 1.0, wait, randf_range(0.2, 0.85))
	for i in pieces:
		var v := (Vector2.from_angle(randf() * TAU) * randf_range(0.2, 1.0) + out * 0.6) * Vector2(1, Art.TILT) * randf_range(40, 190) * size
		bit(p, v, randf_range(60, 230) * sqrt(size), high, randf_range(1.0, 2.6) * sqrt(size), 1.0, randf_range(0.7, 1.5), 1.0, wait)


## What goes on smoking where something blew up. The wind takes it along.
func smoulder(p: Vector2, size: float, secs: float, from := 0.8, on: Node2D = null) -> void:
	var off := p - on.position if on else p
	for i in int(secs * 2.5):
		later(from + i * 0.4, func() -> void:
			if on and not is_instance_valid(on): return
			b.pyro.puff((on.position if on else Vector2.ZERO) + off + Vector2.from_angle(randf() * TAU) * 8.0 * size - Vector2(0, 12), randf_range(60, 100) * size, randf_range(3.0, 5.0), Color(Pyro.SOOT, 0.55 * (1.0 - i * 0.4 / secs)), Vector2(randf_range(0, 12), -randf_range(20, 36)), 0.22, 0.4))


# ---------------------------------------------------------------- what blows up

## Any blast on board or near it. side: the way it comes out, on the screen; none: upwards.
func bang(p: Vector2, size: float, side := Vector2.ZERO, wait := 0.0) -> void:
	var name: String = "hit_far" if side.y < -0.1 else ["hit_up", "hit_up", "hit_far", "hit_near"][randi() % 4]
	var flip := 1.0 if randf() < 0.5 else -1.0
	var turn := randf_range(-0.12, 0.12)
	if side != Vector2.ZERO:
		if absf(side.x) > 0.5:
			name = "hit_side"
			flip = signf(side.x)
			turn = clampf(atan2(side.y, absf(side.x)) * 0.45, -0.4, 0.4) * flip
		elif side.y > 0.1: name = "hit_near"
	film(name, p, 225.0 * size, wait, flip, turn, Color(0.2, 0.185, 0.17), 1.0 / lerpf(1.0, sqrt(size), 0.6))
	flash(p - Vector2(0, 14 * size), 330 * size, 0.1, wait)
	shine(p, 350 * size, 1.3 * sqrt(size), Color(1.0, 0.47, 0.14), wait)


## A missile through the side of a ship. out: the way back, where most of it comes out. more: how much there is on board that burns, 0 to 1.
func hit(p: Vector2, out: Vector2, size: float, view: ShipView, cell: int, side: int, more: float) -> void:
	if out != Vector2.ZERO:      # Through the other side as well. First, so that it lies below the rest.
		film("shot_" + "abcd"[randi() % 4], p - out * 26 * size, 150 * size, 0.0, 1.0, randf_range(-1.3, 1.3))
	bang(p, size, out)
	var sea_at := p + Vector2(0, 10)
	shock(sea_at, 300 * size, 0.9 * sqrt(size), 0.02)
	spray(p, size, int(26 * size), int(11 * size), out)
	if out != Vector2.ZERO:
		film("column_b" if randf() < 0.5 else "column_a", p + out * 46 * size + Vector2(0, 14), 85 * size, 0.0, 1.0 if randf() < 0.5 else -1.0, 0.0, Color(0.66, 0.7, 0.71))
		foam(p + out * 56 * size, 62 * size, 5.0, 0.15)
	smoulder(p, size, 3.0 + 3.0 * more, 0.8, view)
	# What it has set on fire goes off a moment later.
	var n := int(more * 3.0 + randf() * 1.3)
	for i in n:
		later(randf_range(0.45, 0.9) + i * randf_range(0.5, 1.1), func() -> void:
			if not is_instance_valid(view) or view.dying >= 0.0: return
			var q := view.position + view.section(clampi(cell + randi_range(-1, 1), 0, view.s.hull.n - 1), side * randf_range(-0.02, 0.04))
			bang(q, size * randf_range(0.3, 0.55))
			spray(q, size * 0.6, 10, 4)
			b.sound("pop", q, -5.0))


## A small warhead in the air: a hard flash, dirty smoke, splinters. high: above the sea, in pixels.
func shot(p: Vector2, size: float, high: float, way := Vector2.ZERO) -> void:
	var grey := randf()
	film("shot_" + "abcd"[randi() % 4], p, randf_range(200, 260) * size, 0.0, 1.0 if randf() < 0.5 else -1.0, randf_range(-1.3, 1.3), Color(0.2, 0.19, 0.175).lerp(Color(0.46, 0.45, 0.44), grey * grey), randf_range(0.85, 1.2) / sqrt(maxf(size, 0.3)))
	flash(p, randf_range(120, 170) * size, 0.07)
	var below := p + Vector2(0, high)
	shine(below, 130 * size + high * 0.3, 0.25, Color(1.0, 0.72, 0.42))
	if films.used > MANY: return
	spray(below, size, int(16 * size) + 3, int(4 * size) + 1, way, high)
	if high < 60.0: shock(below, 110 * size, 0.6, 0.0, 0.45)


## Something large in the air with its fuel: a missile as big as an aircraft, or an aircraft. The fire goes on the way it flew.
func air(p: Vector2, size: float, high: float, way := Vector2.ZERO) -> void:
	var flip := 1.0 if way.x > 0.0 or (way.x == 0.0 and randf() < 0.5) else -1.0
	var turn := (way * flip).angle() if way != Vector2.ZERO else randf_range(-0.5, 0.5)
	film("air_a" if randf() < 0.5 else "air_b", p, 215 * size, 0.0, flip, turn, Color(0.2, 0.185, 0.17), 1.0 / sqrt(maxf(size, 0.3)))
	flash(p, 220 * size, 0.08)
	var below := p + Vector2(0, high)
	shine(below, 210 * size + high * 0.3, 0.7)
	if films.used > MANY: return
	spray(below, size, int(10 * size) + 3, int(7 * size) + 2, way * 1.4, high)
	if high < 60.0: shock(below, 130 * size, 0.6, 0.0, 0.55)


## Fuel: an aircraft that burns, a tank on deck. It rolls and rises, and the smoke is black.
func fuel(p: Vector2, size: float, high := 14.0, wait := 0.0) -> void:
	film("fuel_a" if randf() < 0.5 else "fuel_b", p, 170 * size, wait, 1.0 if randf() < 0.5 else -1.0, randf_range(-0.1, 0.1), Color(0.17, 0.155, 0.14), 1.0 / lerpf(1.0, sqrt(size), 0.6))
	flash(p, 240 * size, 0.1, wait)
	shine(p + Vector2(0, high), 290 * size, 1.5 * sqrt(size), Color(1.0, 0.5, 0.16), wait)
	spray(p + Vector2(0, high), size, int(14 * size), int(7 * size), Vector2.ZERO, high, wait)


## Everything on board at once. way: along the hull, long: how far she reaches to both sides. again: what is left goes off as well.
## The hatches are blown off along the hull, a moment later there is only light; a ball of fire that becomes a mushroom; pieces rain down for seconds;
## one thing after the other goes off below, and the oil burns on the sea with a column of smoke that stays.
func magazine(p: Vector2, size: float, way := Vector2.RIGHT, long := 100.0, again := false) -> void:
	for i in 5:
		var q := p + way * long * (i - 2) * 0.42
		film("hit_up" if i % 2 else "hit_far", q, 95 * size, 0.02 * absi(i - 2), 1.0 if i % 2 else -1.0, 0.0, Color(0.2, 0.185, 0.17), 1.25)
	film("magazine", p, 250 * size, 0.03, 1.0 if randf() < 0.5 else -1.0, 0.0, Color(0.185, 0.17, 0.155), 1.0 / lerpf(1.0, size, 0.45))
	flash(p - Vector2(0, 40 * size), 900 * size, 0.1)
	flash(p - Vector2(0, 20 * size), 420 * size, 0.2)
	shine(p, 900 * size, 2.2)
	shine(p, 420 * size, 4.5, Color(1.0, 0.42, 0.13))
	shock(p, 760 * size, 1.5)
	shock(p, 480 * size, 2.0, 0.12, 0.6)
	foam(p, 210 * size, 11.0, 0.3)
	spray(p, 1.5 * size, 60, 22)
	spray(p, 1.0 * size, 20, 10, Vector2.ZERO, 30.0, 0.25)
	for i in int(34 * size):      # High up, and down again seconds later.
		var v := Vector2.from_angle(randf() * TAU) * Vector2(1, Art.TILT) * randf_range(20, 150) * size
		bit(p + way * randf_range(-0.5, 0.5) * long, v, randf_range(260, 620) * sqrt(size), 20.0, randf_range(1.2, 3.4) * sqrt(size), 1.0, randf_range(0.9, 2.0), 1.0, randf_range(0.0, 0.3))
	for i in 5:      # Along the hull, one after the other.
		var q := p + way * randf_range(-0.9, 0.9) * long
		later(0.9 + i * randf_range(0.45, 0.75), func() -> void:
			bang(q, randf_range(0.35, 0.7) * size)
			spray(q, 0.9 * size, 14, 7)
			b.sound("second", q, -4.0))
	if again: return
	var side := Vector2(-way.y, way.x * Art.TILT)
	var pools := [p + way * randf_range(0.1, 0.8) * long + side * 70 * size, p - way * randf_range(0.1, 0.8) * long + side * 95 * size * (1.0 if randf() < 0.5 else -1.0), p + way * randf_range(-0.5, 0.5) * long - side * 80 * size]
	for i in int(8 * size):      # Oil: it spreads next to her in pools, burns and goes out from the edges. She herself stays to be seen.
		var out := randf()
		var q: Vector2 = pools[mini(i % 4, 2)] + Vector2.from_angle(randf() * TAU) * Vector2(1.25, Art.TILT) * 52 * size * out
		oil.append([q, b.now + randf_range(0.6, 1.0) + out * 1.8, randf_range(15, 24) * (1.25 - 0.5 * out) * sqrt(size), randi() % 9000])
	for i in 90:      # The column stands until the last of her is gone.
		later(1.8 + i * 0.2, func() -> void:
			var u := 1.0 - i / 90.0
			b.pyro.puff(p + way * randf_range(-0.35, 0.35) * long - Vector2(0, randf_range(20, 80) * size), randf_range(220, 360) * size * (0.55 + 0.45 * u), randf_range(8.0, 12.0), Color(Pyro.SOOT, 0.5 + 0.45 * u), Vector2(randf_range(-6, 10), -randf_range(50, 85) * size), 0.25, 0.9 * u))


## Burning oil on the sea. Pyro asks for it in every frame.
func burn(delta: float) -> void:
	for i in range(oil.size() - 1, -1, -1):
		var o: Array = oil[i]
		var t: float = b.now - o[1]
		if t > o[2]: oil.remove_at(i)
		elif t > 0.0: b.pyro.slick(o[0] + Vector2(4.0, -1.8) * sqrt(t), minf(t * 0.7, 1.0) * smoothstep(1.0, 0.55, t / o[2]), delta * 0.7, o[3], 0.8)


## Something heavy falls into the sea, or a shell does: a tall white column.
func column(p: Vector2, size: float, wait := 0.0) -> void:
	film("column_a" if randf() < 0.5 else "column_b", p, 115 * size, wait, 1.0 if randf() < 0.5 else -1.0, 0.0, Color(0.66, 0.7, 0.71), 1.0 / sqrt(clampf(size, 0.35, 2.0)))
	shock(p, 125 * size, 1.0, wait + 0.03, 0.7)
	foam(p, 48 * size, 3.0 + 2.5 * size, wait + 0.2)


## Below the surface: the sea rises in a dome, then the gas breaks through.
func deep(p: Vector2, size: float) -> void:
	film("deep", p, 150 * size, 0.0, 1.0 if randf() < 0.5 else -1.0, 0.0, Color(0.66, 0.7, 0.71), 1.0 / sqrt(clampf(size, 0.5, 2.0)))
	b.light.add(p, 240 * size, 0.2, Puffs.GLOW, Color(0.5, 0.9, 1.0, 0.55))
	shock(p, 330 * size, 1.3, 0.0, 0.9)
	shock(p, 250 * size, 1.8, 0.3, 0.6)
	foam(p, 105 * size, 10.0, 0.1, 0.8)
	for i in 4: foam(p + Vector2.from_angle(randf() * TAU) * randf_range(40, 90) * size, randf_range(35, 65) * size, randf_range(5.0, 9.0), randf_range(0.4, 1.1), 0.6)
