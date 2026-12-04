class_name Art
## The sprite sheets: every unit in 32 directions, seen from above and a little from the south.

const TILT := 0.809          ## How much shorter things look when they point up or down the screen.
const RISE := 0.588          ## How far one unit of height moves something up the screen.
const TEAM := [Color(0.25, 0.55, 1.0), Color(0.95, 0.22, 0.16)]
static var swap := false     ## Team 0 is red: it plays Russia.
static var meta := {}
static var tex := {}
static var _shader: Shader
static var _icons := {}


static func _load() -> void:
	meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/units/units.json"))
	_shader = load("res://shaders/unit.gdshader")
	for n: String in meta:
		tex[n] = load("res://assets/units/%s.png" % ("missiles" if meta[n].has("row") else n))


## The colours belong to the nations: USA blue, Russia red. Menus ask with the number of the nation, battles with the team.
static func nations(players: Array) -> void:
	swap = players[0].nation == "russia"


static func side(team: int) -> int:
	return 1 - team if swap else team


static func paint(team: int) -> Color:
	return TEAM[side(team)]


static func material(team: int) -> ShaderMaterial:
	if meta.is_empty():
		_load()
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("team", paint(team))
	return m


## Something seen flying in this direction on screen really points a little more up or down.
static func true_dir(a: float) -> float:
	return atan2(sin(a) / TILT, cos(a))


static func seen_dir(a: float) -> float:
	return atan2(sin(a) * TILT, cos(a))


## Which part of the sheet shows this true heading, rolled by bank and with the nose up by pitch, in degrees.
## What is left of the angle goes into rest[0].
static func frame(n: String, dir: float, bank := 0.0, rest: Array = [0.0], pitch := 0.0) -> Rect2:
	if meta.is_empty():
		_load()
	var m: Dictionary = meta[n]
	var i := posmod(roundi(dir / TAU * 32.0), 32)
	rest[0] = angle_difference(seen_dir(i * TAU / 32.0), seen_dir(dir))
	if m.has("row"):
		return Rect2(i * 64, m.row * 64, 64, 64)
	if m.has("poses") and m.poses.size() > 1:
		i += _pose(m.poses, bank, pitch) * 32
	var c: float = m.cell
	return Rect2(i % int(m.cols) * c, i / int(m.cols) * c, c, c)


## Every row of poses is [pitch, how many rolls]: 5 rolls go from -48 to 48 degrees, 15 all the way round.
static func _pose(poses: Array, bank: float, pitch: float) -> int:
	var round_ := absf(wrapf(bank, -180.0, 180.0)) > 60.0
	var best := 0
	var off := INF
	var first := 0
	var at := 0
	for p: Array in poses:
		var d := absf(p[0] - pitch) + (1000.0 if round_ and p[1] < 15 else 0.0)
		if d < off:
			off = d
			best = first
			at = p[1]
		first += int(p[1])
	if at == 15:
		return best + posmod(roundi(bank / 24.0), 15)
	return best + clampi(roundi(wrapf(bank, -180.0, 180.0) / 24.0) + 2, 0, 4)


## Where a point of an aircraft ends up on screen: along it, to its right and above it, in the same unit as the result.
static func point(dir: float, bank: float, pitch: float, p: Vector3) -> Vector2:
	var b := deg_to_rad(bank)
	var a := deg_to_rad(pitch)
	var side := p.y * cos(b) + p.z * sin(b)
	var up := p.z * cos(b) - p.y * sin(b)
	var on := p.x * cos(a) - up * sin(a)
	up = up * cos(a) + p.x * sin(a)
	return Vector2(on * cos(dir) - side * sin(dir), (on * sin(dir) + side * cos(dir)) * TILT - up * RISE)


## l is the length in pixels the unit has when it points right.
static func draw(ci: CanvasItem, n: String, p: Vector2, dir: float, l: float, tint := Color.WHITE, bank := 0.0, pitch := 0.0) -> void:
	var rest := [0.0]
	var r := frame(n, dir, bank, rest, pitch)
	var k: float = l / meta[n].px
	ci.draw_set_transform(p, rest[0], Vector2(k, k))
	ci.draw_texture_rect_region(tex[n], Rect2(-r.size / 2, r.size), r, tint)
	ci.draw_set_transform(Vector2.ZERO)


static func icon(n: String, team: int) -> Texture2D:
	var k := "%s_%d" % ["mk46" if n == "umgt" else n, side(team)]
	if not _icons.has(k):
		_icons[k] = load("res://assets/icons/%s.png" % k)
	return _icons[k]


## A picture that fills the given area without being stretched.
static func draw_icon(ci: CanvasItem, n: String, team: int, r: Rect2, tint := Color.WHITE) -> void:
	var t := icon(n, team)
	var s := t.get_size() * minf(r.size.x / t.get_width(), r.size.y / t.get_height())
	ci.draw_texture_rect(t, Rect2(r.get_center() - s / 2, s), false, tint)
