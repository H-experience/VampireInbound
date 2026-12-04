class_name Sinking
extends Node2D
## The end of one ship. Her 3D model takes over from the sprite, seen by the same camera, so she can rear up, break and stand on end.
## How she moves is a script of keys; fires, foam, splashes and the jets on deck follow wherever the hull is.

enum How { CLASSIC, EARLY, LATE, PLUNGE, TURTLE, TURTLE_STERN, BLAST, GRAND, GRAND_ROLL, GRAND_BLAST }

const HULLS := {
	"nimitz": preload("res://assets/hulls/nimitz.glb"), "kuznetsov": preload("res://assets/hulls/kuznetsov.glb"), "burke": preload("res://assets/hulls/burke.glb"),
	"ticonderoga": preload("res://assets/hulls/ticonderoga.glb"), "kirov": preload("res://assets/hulls/kirov.glb"), "slava": preload("res://assets/hulls/slava.glb"),
	"sovremenny": preload("res://assets/hulls/sovremenny.glb"), "losangeles": preload("res://assets/hulls/losangeles.glb"), "oscar": preload("res://assets/hulls/oscar.glb"),
}
const PAINT := preload("res://shaders/sinking.gdshader")
const DEPTH := preload("res://shaders/sinking_depth.gdshader")
const SOLID := preload("res://shaders/sinking_solid.gdshader")
const SHADE := preload("res://shaders/sinking_shade.gdshader")
const JET := preload("res://shaders/sinking_jet.gdshader")
const BACK := Vector3(0, Art.TILT, Art.RISE)      ## Towards the camera.
const SPAN := 1.9                                 ## Side of the picture in ship lengths.

## Keys of the whole ship: [second, degrees the low end hangs down, height of her middle in lengths, roll].
## Then the halves, from the moment she breaks: [second, degrees the broken end hangs down, distance from the middle, height, roll].
## A last number shapes the way to that key: above 1 it starts slowly and ends hard, below 1 the other way round.
## crash and gone are [second after the break, half], half 0 is the low end and 1 the high one.
const SCRIPT := {
	How.CLASSIC: {"snap": 12.0, "cut": 0.03, "whole": [[5, 6, -0.012, 2], [9, 17, -0.03, 3], [12.1, 35, -0.045, 2]],
		"low": [[1.5, -42, 0.2, -0.24, 4], [5, -72, 0.19, -0.55, 8], [8, -82, 0.18, -0.85, 8]],
		"high": [[1.15, -4, 0.26, 0.004, 0, 2.3], [1.9, 3, 0.27, -0.014, -2], [3.4, 5, 0.27, -0.008, 1], [6.2, 24, 0.26, -0.012, 3], [8.8, 63, 0.25, 0.0, 5], [10.6, 79, 0.24, 0.012, 6], [12.2, 82, 0.24, -0.01, 8], [16, 87, 0.24, -0.4, 16, 1.9]],
		"crash": [[1.1, 1]], "end": 16.2},
	How.EARLY: {"snap": 5.5, "cut": 0.0, "whole": [[3, 4, -0.008, 2], [5.6, 9, -0.016, 4]],
		"low": [[1.2, 10, 0.25, -0.02, 5], [4, 30, 0.23, -0.012, 8], [6.5, 54, 0.2, -0.01, 10], [8.5, 70, 0.19, -0.04, 12], [12, 82, 0.18, -0.4, 22, 1.8]],
		"high": [[1.2, 13, 0.25, -0.02, 2], [4, 27, 0.24, -0.01, -3], [8, 42, 0.23, 0.0, -6], [11.5, 68, 0.22, 0.016, -8], [13.5, 76, 0.22, 0.0, -10], [17.5, 85, 0.22, -0.4, -24, 1.9]],
		"crash": [], "end": 17.7},
	How.LATE: {"snap": 14.5, "cut": 0.07, "whole": [[5, 12, -0.015, 1], [9, 40, -0.035, 2], [12.5, 69, -0.045, 3], [14.6, 75, -0.05, 3]],
		"low": [[2, -80, 0.06, -0.5, 6, 1.4], [4.5, -86, 0.05, -0.9, 10]],
		"high": [[2.0, -6, 0.3, 0.004, 26, 2.7], [2.8, 4, 0.31, -0.012, 44], [4.5, 2, 0.31, -0.004, 62], [8, 12, 0.31, -0.014, 84], [11, 34, 0.31, -0.07, 98], [14, 52, 0.3, -0.36, 108, 1.5]],
		"crash": [[2.0, 1]], "end": 14.2},
	How.PLUNGE: {"snap": 99.0, "cut": 0.0, "whole": [[5, 9, -0.012, 3], [9, 33, -0.025, 6], [12.5, 66, -0.02, 9], [15, 80, -0.005, 12], [17, 83, -0.02, 18], [23, 88, -0.64, 60, 2.0]], "crash": [], "end": 23.2},
	How.TURTLE: {"snap": 99.0, "cut": 0.0, "whole": [[2.5, 2, -0.004, 22], [5.5, 3, -0.008, 48], [8.0, 4, -0.012, 105], [9.6, 4, -0.006, 176, 0.8], [11, 4, -0.002, 190], [12.6, 5, -0.004, 178], [16, 8, -0.012, 180], [20, 19, -0.05, 184], [25, 38, -0.42, 192, 1.6]],
		"slap": 8.9, "crash": [], "end": 25.2},
	How.TURTLE_STERN: {"snap": 99.0, "cut": 0.0, "whole": [[2.5, 3, -0.004, 24], [5.0, 5, -0.01, 52], [7.2, 8, -0.014, 110], [8.8, 9, -0.008, 172, 0.8], [10.2, 10, -0.006, 186], [12, 16, -0.012, 180], [15.5, 46, -0.03, 182], [18, 68, -0.01, 186], [19.5, 73, -0.02, 190], [25, 84, -0.62, 215, 1.9]],
		"slap": 8.1, "crash": [], "end": 25.2},
	How.BLAST: {"snap": 0.35, "cut": 0.04, "whole": [[0.4, 1, 0.004, 0]],
		"low": [[0.55, 15, 0.27, 0.03, -6, 0.6], [1.35, 6, 0.28, -0.016, -2, 1.8], [2.4, 14, 0.27, -0.006, 4], [5, 42, 0.25, -0.01, 8], [7, 64, 0.24, -0.03, 12], [10, 80, 0.23, -0.4, 22, 1.8]],
		"high": [[0.6, 17, 0.27, 0.045, 8, 0.6], [1.5, 5, 0.29, -0.018, 3, 1.8], [2.7, 12, 0.29, -0.006, -3], [6, 38, 0.27, 0.0, -8], [8.5, 66, 0.25, 0.012, -12], [10, 73, 0.25, 0.0, -14], [13.5, 84, 0.25, -0.4, -30, 1.9]],
		"crash": [[1.35, 0], [1.5, 1]], "end": 13.7},
	How.GRAND: {"snap": 16.0, "cut": 0.02, "whole": [[4, 3, -0.004, 5], [9, 9, -0.012, 9], [13, 20, -0.024, 10], [16.1, 34, -0.038, 7]],
		"low": [[2.5, -8, 0.24, -0.09, 8], [5, 20, 0.25, -0.02, 2], [9, 52, 0.22, 0.0, -5], [11.5, 68, 0.21, 0.012, -8], [13, 72, 0.2, 0.0, -10], [17, 83, 0.2, -0.4, -24, 1.9]],
		"high": [[1.4, -5, 0.26, 0.004, 4, 2.4], [2.3, 4, 0.27, -0.015, 1], [3.8, 2, 0.275, -0.006, 2], [7, 18, 0.27, -0.008, 4], [11, 52, 0.25, 0.006, 6], [14, 75, 0.24, 0.025, 8], [17, 80, 0.24, 0.018, 10], [18.5, 82, 0.24, 0.0, 12], [23.5, 89, 0.24, -0.42, 40, 2.0]],
		"crash": [[1.4, 1]], "end": 24.0},
	How.GRAND_ROLL: {"snap": 17.0, "cut": -0.03, "whole": [[4, 3, -0.004, 12], [8, 6, -0.01, 26], [12, 13, -0.018, 44], [15, 24, -0.026, 60], [17.1, 33, -0.036, 68]],
		"low": [[2.5, -6, 0.24, -0.08, 84], [5, 14, 0.25, -0.02, 104], [9, 46, 0.22, 0.0, 128], [12, 68, 0.21, 0.01, 140], [13.5, 72, 0.2, 0.0, 144], [17.5, 83, 0.2, -0.4, 160, 1.9]],
		"high": [[1.4, -4, 0.26, 0.004, 78, 2.4], [2.4, 4, 0.27, -0.014, 88], [4, 3, 0.275, -0.006, 82], [7, 18, 0.27, -0.008, 76], [11, 50, 0.25, 0.006, 64], [14, 74, 0.24, 0.022, 58], [17, 80, 0.24, 0.012, 54], [22.5, 88, 0.24, -0.42, 30, 2.0]],
		"crash": [[1.4, 1]], "end": 23.0},
	How.GRAND_BLAST: {"snap": 5.0, "cut": 0.05, "whole": [[2, 1, 0.0, 3], [4, 4, -0.006, 6], [5.1, 7, -0.01, 7]],
		"low": [[0.8, 16, 0.28, 0.03, -4, 0.6], [1.8, 7, 0.3, -0.018, 0, 1.8], [3.4, 11, 0.3, -0.006, 5], [8, 40, 0.28, -0.004, 9], [11.5, 66, 0.25, 0.012, 12], [13.5, 72, 0.24, 0.0, 14], [18, 83, 0.24, -0.4, 28, 1.9]],
		"high": [[0.9, 20, 0.28, 0.045, 10, 0.6], [2.1, 5, 0.31, -0.02, 4, 1.8], [3.8, 9, 0.31, -0.006, -2], [8.5, 30, 0.29, -0.002, -6], [13, 60, 0.27, 0.014, -9], [16, 78, 0.26, 0.025, -10], [18.5, 82, 0.26, 0.005, -12], [23.5, 89, 0.26, -0.42, -42, 2.0]],
		"crash": [[1.8, 0], [2.1, 1]], "end": 24.0},
}

static var next := -1       ## The lab asks for a certain one.
static var _last := -1
static var _meshes := {}
static var _jets := {}

var v                     ## The ship view.
var b                     ## The battle.
var how := How.CLASSIC
var t := 0.0
var long := 150.0          ## Her length in metres.
var wide := 20.0          ## Half of her beam.
var high := 9.0           ## The deck above the water.
var low_end := 1.0        ## 1 goes down by the bow, -1 by the stern.
var side := 1.0           ## Which way she leans, 1 is starboard.
var cut := 0.0
var snapped := false
var over := false
var jets: Array = []      ## On a carrier's deck, see _stand. at is on the ship, or in the world once it falls.
var _port := SubViewport.new()
var _pic := Sprite2D.new()
var _top := Node2D.new()
var _ship := Node3D.new()
var _half: Array[Node3D] = []       ## The whole ship, then the low and the high half.
var _mats: Array = []
var _pose: Array[Transform3D] = [Transform3D(), Transform3D(), Transform3D()]
var _keys: Array = [[], [], []]
var _done := {}
var _glow := 0.0
var _white := 0.0
var _draft := 8.0
var _old: Array[Transform3D] = []


static func mesh(type: String) -> Mesh:
	if not _meshes.has(type):
		var n: Node = HULLS[type].instantiate()
		_meshes[type] = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		n.free()
	return _meshes[type]


## Which ending fits what happened to her, never the same one twice in a row.
static func choose(fate: int, carrier: bool) -> int:
	if next >= 0:
		_last = next
		next = -1
		return _last
	if carrier:
		return How.GRAND_BLAST if fate == Hull.Fate.EXPLODED else (How.GRAND_ROLL if fate == Hull.Fate.ROLLED else How.GRAND)
	if fate == Hull.Fate.EXPLODED:
		return How.BLAST
	var from := [How.TURTLE, How.TURTLE_STERN] if fate == Hull.Fate.ROLLED else [How.CLASSIC, How.CLASSIC, How.EARLY, How.LATE, How.PLUNGE]
	from.erase(_last)
	from.erase(_last)
	_last = from.pick_random()
	return _last


## Seconds until the last of her is gone, however she goes.
static func longest(carrier: bool) -> float:
	var most := 0.0
	for h: int in SCRIPT:
		if (h in [How.GRAND, How.GRAND_ROLL, How.GRAND_BLAST]) == carrier:
			most = maxf(most, SCRIPT[h].end + (SCRIPT[h].snap if SCRIPT[h].snap < 90.0 else 0.0))
	return most


func setup(view, fate: int, as_ := -1) -> Sinking:
	v = view
	b = v.b
	var h: Hull = v.s.hull
	how = as_ if as_ >= 0 else choose(fate, v.s.slot < 0)
	low_end = 1.0 if h.trim > 0 or (h.trim == 0 and randf() < 0.5) else -1.0
	side = 1.0 if h.list > 0 or (h.list == 0 and randf() < 0.5) else -1.0
	long = v.l / v.m1
	var box := mesh(v.s.type).get_aabb()
	wide = box.size.z * 0.5
	high = ShipView.DECK.get(v.s.type, 8.0)
	_draft = -box.position.y
	cut = (SCRIPT[how].cut + randf_range(-0.03, 0.03)) * long * -low_end
	_script()
	_stage()
	if v.s.slot < 0:
		_park()
	_apply(0.0)
	return self


# ---------------------------------------------------------------- the script

func _script() -> void:
	var l0: Vector3 = v.lean
	_keys[0] = [[0.0, l0.y * 1.5 * low_end, -0.006 - 0.012 * l0.z, l0.x * 6.0 * side]]
	for k: Array in SCRIPT[how].whole:
		_keys[0].append(k)


## At this moment: [degrees, height, roll] of the whole ship or [degrees, distance, height, roll] of a half.
func _at(keys: Array, time: float, n: int) -> Array:
	var i := 0
	while i < keys.size() - 2 and time > keys[i + 1][0]:
		i += 1
	var p: Array = keys[i]
	var q: Array = keys[i + 1]
	var u := clampf((time - p[0]) / (q[0] - p[0]), 0.0, 1.0)
	var out := []
	for c in range(1, n + 1):
		if q.size() > n + 1:
			out.append(lerpf(p[c], q[c], pow(u, q[n + 1])))
			continue
		# A smooth way through the keys, which stops where the next stretch has a shape of its own.
		var dt: float = q[0] - p[0]
		var s: float = (float(q[c]) - p[c]) / dt
		var a: float = s
		var z: float = s
		if i > 0:
			a = 0.0 if p.size() > n + 1 else _slope((float(p[c]) - keys[i - 1][c]) / (p[0] - keys[i - 1][0]), s)
		else:
			a = 0.0
		if i + 2 < keys.size() and keys[i + 2].size() <= n + 1:
			z = _slope(s, (float(keys[i + 2][c]) - q[c]) / (keys[i + 2][0] - q[0]))
		elif i + 2 < keys.size():
			z = 0.0
		out.append(_hermite(p[c], q[c], a * dt, z * dt, u))
	return out


static func _slope(a: float, z: float) -> float:
	return 0.0 if a * z <= 0.0 else 2.0 * a * z / (a + z)


static func _hermite(p: float, q: float, a: float, z: float, u: float) -> float:
	var u2 := u * u
	var u3 := u2 * u
	return (2 * u3 - 3 * u2 + 1) * p + (u3 - 2 * u2 + u) * a + (3 * u2 - 2 * u3) * q + (u3 - u2) * z


static func _turned(pitch: float, roll: float) -> Basis:
	return Basis(Vector3(0, 0, 1), pitch) * Basis(Vector3(1, 0, 0), roll)


func _move() -> void:
	var ship := Transform3D(Basis(Vector3(cos(v.heading), 0, sin(v.heading)), Vector3.UP, Vector3(-sin(v.heading), 0, cos(v.heading))), Vector3.ZERO)
	var k := _at(_keys[0], t, 3)
	var whole := Transform3D(_turned(deg_to_rad(-k[0] * low_end), deg_to_rad(k[2] * side)), Vector3(0, k[1] * long, 0))
	_old = _pose.duplicate()
	_pose[0] = ship * whole
	if not snapped and t >= SCRIPT[how].snap:
		_snap(k)
	if snapped:
		for i: int in [1, 2]:
			var end := low_end if i == 1 else -low_end      # Where this half points, 1 is the bow.
			var q := _at(_keys[i], t - SCRIPT[how].snap, 4)
			var o := Transform3D(_turned(deg_to_rad(q[0] * end), deg_to_rad(q[3] * side)), Vector3(q[1] * long * end, q[2] * long, 0))
			_pose[i] = ship * o * Transform3D(Basis(), Vector3(-_middle(i), 0, 0))
	else:
		_pose[1] = _pose[0]
		_pose[2] = _pose[0]


func _middle(i: int) -> float:
	var end := low_end if i == 1 else -low_end
	return (cut + end * long * 0.5) / 2.0


## The halves carry on from exactly where the whole ship is.
func _snap(k: Array) -> void:
	snapped = true
	for i: int in [1, 2]:
		var end := low_end if i == 1 else -low_end
		var a := deg_to_rad(-k[0] * low_end)
		var mid := _middle(i)
		_keys[i] = [[0.0, -k[0] if i == 1 else k[0], cos(a) * mid / long * end, k[1] + sin(a) * mid / long, k[2]]]
		for q: Array in SCRIPT[how]["low" if i == 1 else "high"]:
			_keys[i].append(q)
	_half[0].visible = false
	_half[1].visible = true
	_half[2].visible = true
	_glow = 1.0


# ---------------------------------------------------------------- the stage

## A small ship that nobody sees, with aircraft. The first time something is drawn the driver has to get ready for it,
## and that should happen at the start and not when the first ship goes down.
static func warm(at: Node, p: Vector2, types: Array) -> void:
	var o := Sinking.new()
	o.position = p
	o._view(64)
	o._pic.scale = Vector2.ONE / 64.0
	o._pic.modulate = Color(0, 0, 0, 0)
	var all := [[mesh("burke"), [PAINT, DEPTH, SOLID, SHADE]]]
	for type: String in types:
		all.append([jet(type).whole[0], [JET, SOLID]])
	for a: Array in all:
		for sh: Shader in a[1]:
			var x := MeshInstance3D.new()
			x.mesh = a[0]
			x.material_override = ShaderMaterial.new()
			x.material_override.shader = sh
			x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if sh == SOLID else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			o._ship.add_child(x)
	at.add_child(o)
	for i in 3:
		await at.get_tree().process_frame
		if not is_instance_valid(o):
			return
	o.queue_free()


## What the models are seen with: a picture of their own world.
func _view(side_: int) -> void:
	_port.size = Vector2i.ONE * side_
	_port.transparent_bg = true
	_port.own_world_3d = true
	_port.msaa_3d = Viewport.MSAA_4X
	_port.positional_shadow_atlas_size = 0
	_port.mesh_lod_threshold = 0.0
	_port.handle_input_locally = false
	_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_port)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = SPAN * long
	cam.transform = Transform3D(Basis(Vector3.RIGHT, Vector3(0, Art.RISE, -Art.TILT), BACK), BACK * long * 3.0)
	cam.near = 1.0
	cam.far = long * 6.0
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.83, 0.95)
	env.ambient_light_energy = 0.5
	cam.environment = env
	_port.add_child(cam)
	_light(Vector3(-0.85, 1.05, -0.55), Color(1.0, 0.95, 0.85), 1.5, true)
	_light(Vector3(0.9, 0.5, 0.8), Color(0.75, 0.86, 1.0), 0.22, false)
	_port.add_child(_ship)
	_pic.texture = _port.get_texture()
	_pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_pic.material = blend
	add_child(_pic)
	add_child(_top)


func _stage() -> void:
	_view(1400 if v.s.slot < 0 else 960)
	var m := mesh(v.s.type)
	var meta: Dictionary = Art.meta[v.s.type]
	var rest := [0.0]
	var r := Art.frame(v.s.type, v.heading, 0.0, rest)
	var size: Vector2 = Art.tex[v.s.type].get_size()
	var facing: float = roundi(v.heading / TAU * 32.0) * TAU / 32.0
	var burnt: Variant = v.hull.material.get_shader_parameter("burnt")
	for i in 3:
		var n := Node3D.new()
		var mats: Array = []
		for sh: Shader in [PAINT, DEPTH, SOLID, SHADE]:
			var x := MeshInstance3D.new()
			var q := ShaderMaterial.new()
			q.shader = sh
			q.set_shader_parameter("seed", fmod(v.s.id * 7.31, 50.0))
			q.set_shader_parameter("cut", cut)
			q.set_shader_parameter("keep", 0.0 if i == 0 else (low_end if i == 1 else -low_end))
			q.render_priority = {PAINT: 2, DEPTH: 1, SOLID: 0, SHADE: 0}[sh]
			x.mesh = m
			x.material_override = q
			x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if sh == SOLID else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			x.extra_cull_margin = long
			n.add_child(x)
			mats.append(q)
		var p: ShaderMaterial = mats[0]
		p.set_shader_parameter("sheet", Art.tex[v.s.type])
		var per: float = meta.px / meta.length
		var c := r.get_center() / size
		p.set_shader_parameter("frame", Vector4(c.x, c.y, per / size.x, per / size.y))
		p.set_shader_parameter("turn", Vector2(cos(facing), sin(facing)))
		p.set_shader_parameter("team", Art.paint(v.s.team))
		p.set_shader_parameter("burnt", burnt)
		p.set_shader_parameter("sections", float(v.s.hull.n))
		p.set_shader_parameter("len", long)
		p.set_shader_parameter("murk", maxf(13.0, long * 0.07))
		_ship.add_child(n)
		n.visible = i == 0
		_half.append(n)
		_mats.append(mats)
	_pic.scale = Vector2.ONE * SPAN * long * v.m1 / _port.size.x
	_top.material = Art.material(v.s.team)
	_top.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_top.draw.connect(_draw_jets)


func _light(from: Vector3, c: Color, energy: float, shadow: bool) -> void:
	var l := DirectionalLight3D.new()
	l.basis = Basis.looking_at(-from)
	l.light_color = c
	l.light_energy = energy
	l.shadow_enabled = shadow
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	l.directional_shadow_max_distance = long * 6.0
	l.shadow_bias = 0.6
	_port.add_child(l)


func _apply(delta: float) -> void:
	_move()
	_white = move_toward(_white, 0.0, delta * 2.5)
	_glow = move_toward(_glow, 0.22, delta * 0.11) if snapped else 0.0
	for i in 3:
		var n := _half[i]
		if not n.visible:
			continue
		n.transform = _pose[i]
		var p: ShaderMaterial = _mats[i][0]
		p.set_shader_parameter("look", 1.0 - smoothstep(0.5, 5.0, t))
		p.set_shader_parameter("ray", _pose[i].basis.inverse() * BACK)
		p.set_shader_parameter("glow", _glow)
		p.set_shader_parameter("white", _white)


# ---------------------------------------------------------------- where things are

## From the 3D world around her to the battle's map.
func on_map(p: Vector3) -> Vector2:
	return v.position + Vector2(p.x, p.z * Art.TILT - p.y * Art.RISE) * v.m1


func _part(x: float) -> int:
	return 0 if not snapped else (1 if (x - cut) * low_end > 0.0 else 2)


## A spot of the ship: metres to the bow, up from the waterline she had, to starboard.
func where(x: float, y: float, z: float) -> Vector3:
	return _pose[_part(x)] * Vector3(x, y, z)


func _some_x(i := 0) -> float:
	var x := randf_range(-0.47, 0.47) * long
	if i > 0:
		while _part(x) != i and snapped:
			x = randf_range(-0.47, 0.47) * long
	return x


func _px() -> float:      ## Effects are drawn for a destroyer of this size.
	return clampf(v.l / 190.0, 0.8, 2.1)


# ---------------------------------------------------------------- every frame

func step(delta: float) -> void:
	if over:
		return
	t += delta
	_apply(delta)
	var on: bool = v.shown > 0.0 and _seen()
	_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if not jets.is_empty():
		_slide(delta)
		_place()
		_top.queue_redraw()
	if delta > 0.0 and v.shown > 0.0:
		_effects(delta)
	_moments()
	var all: float = SCRIPT[how].end + (SCRIPT[how].snap if SCRIPT[how].snap < 90.0 else 0.0)
	if t > all:
		_last_breath()
		over = true


func _seen() -> bool:
	var c: Vector2 = b.cam.get_screen_center_position()
	var half: Vector2 = b.get_viewport_rect().size / b.cam.zoom / 2.0 + Vector2.ONE * v.l
	return absf(c.x - v.position.x) < half.x and absf(c.y - v.position.y) < half.y


func _once(key: String, time: float) -> bool:
	if t < time or _done.has(key):
		return false
	_done[key] = true
	return true


## Things that happen once, or at a beat.
func _moments() -> void:
	var sc: Dictionary = SCRIPT[how]
	var big: bool = v.s.slot < 0
	var f := _px()
	var hard: bool = how in [How.BLAST, How.GRAND_BLAST]
	# The blast comes first, and when it clears she is breaking.
	if sc.snap < 90.0 and _once("blast", maxf(0.0, sc.snap - (1.5 if big else 0.7)) if not hard else sc.snap):
		var p := on_map(where(cut, high * 0.5, 0))
		b.explode(p, 1.5 if big or hard else 0.55, true)
		for i in 16 if big else 8:
			b._sparks.append(["scrap", p, Vector2.from_angle(randf() * TAU) * randf_range(50, 210) * f - Vector2(0, 80), 0.0, randf_range(0.6, 1.5), randf_range(0.8, 1.5)])
		b._flash = maxf(b._flash, 0.14 if big else 0.04)
		b._kick += Vector2.from_angle(randf() * TAU) * (9.0 if big else 4.0)
		b.sound("sunk" if big else "hit", p, 2.0 if big else -2.0)
		_white = 0.6 if hard else 0.25
	if snapped and _once("snap", 0.0):
		var n := 9 if big else 5
		for i in n:      # Her skin tears from side to side.
			var q := on_map(where(cut + randf_range(-3, 3), high, lerpf(-0.9, 0.9, i / (n - 1.0)) * wide))
			b.light.add(q, randf_range(50, 90) * f, randf_range(0.2, 0.6), Puffs.GLOW, Color(1, 0.65, 0.3, 0.8))
			for k in 4:
				b._sparks.append(["scrap", q, Vector2.from_angle(randf() * TAU) * randf_range(30, 140) * f - Vector2(0, 60), 0.0, randf_range(0.5, 1.3), randf_range(0.6, 1.2)])
		b._kick += Vector2.from_angle(randf() * TAU) * (7.0 if big else 3.0)
		b.sound("snap", on_map(where(cut, high, 0)), 3.0)
	for c: Array in sc.crash:
		if snapped and _once("crash%d" % c[1], sc.snap + c[0]):
			_slam(c[1] + 1, 1.0 if big else 0.8)
	if sc.has("slap") and _once("slap", sc.slap):
		_slam(0, 0.6)


## A hull drops flat on the water: spray along its whole length, and a wave.
func _slam(i: int, power: float) -> void:
	var f := _px() * power
	var mid := Vector2.ZERO
	var n := 10
	for k in n:
		var x := lerpf(-0.48, 0.48, (k + 0.5) / n) * long
		if i > 0:
			x = lerpf(cut, (low_end if i == 1 else -low_end) * long * 0.5, (k + 0.5) / n)
		for q: float in [-1.0, 1.0]:
			var w := _pose[i] * Vector3(x, 0, 0)
			var out := Vector3(-sin(v.heading), 0, cos(v.heading)) * q * wide * 1.1
			var p := on_map(Vector3(w.x, 0, w.z) + out)
			mid += p / (n * 2.0)
			for j in 4:
				var up := randf()
				b.smoke.add(p + Vector2(randf_range(-14, 14), -46.0 * up) * f, randf_range(26, 54) * f * (1.25 - 0.5 * up), randf_range(0.8, 1.9), Puffs.SMOKE, Color(0.88, 0.96, 0.98, 0.8))
			b.foam.add(p, randf_range(70, 130) * f, randf_range(3.0, 5.5), Puffs.SMOKE, Color(0.85, 0.95, 0.97, 0.6))
	b.foam.add(mid, v.l * 1.1 * power, 1.8, Puffs.RING, Color(0.9, 0.97, 1, 0.85))
	b.foam.add(mid, v.l * 1.8 * power, 3.2, Puffs.RING, Color(0.9, 0.97, 1, 0.5))
	b.wave(mid, v.l * 1.4 * power, 1.1, 0.006 * power * _px())
	b._kick += Vector2(0, 5.0 * f)
	b.sound("sunk", mid, 0.0 if v.s.slot < 0 else -5.0)


func _effects(delta: float) -> void:
	var h: Hull = v.s.hull
	var big: bool = v.s.slot < 0
	var f := _px()
	var sc: Dictionary = SCRIPT[how]
	var all: float = sc.end + (sc.snap if sc.snap < 90.0 else 0.0)
	# Explosions run along a carrier until she breaks.
	var beat := 0.0
	if how in [How.GRAND, How.GRAND_ROLL, How.GRAND_BLAST]:
		beat = 0.95 if how != How.GRAND_BLAST else 0.3
		if snapped:
			beat = 1.5 if t < sc.snap + 9.0 else 0.0
	elif how == How.BLAST and t < 4.0:
		beat = 0.45
	if beat > 0.0 and int(t / beat) != int((t - delta) / beat):
		var run := fposmod(t * 0.11, 1.0)
		var x := (0.47 - 0.94 * (run if not snapped else randf())) * long
		var w := where(x, high, randf_range(-0.7, 0.7) * wide)
		if w.y > 2.0:
			b.explode(on_map(w), randf_range(0.35, 0.8), false)
			b.light.add(on_map(w), 200, 0.25, Puffs.GLOW, Color(1, 0.7, 0.35, 0.8))
			b.sound("hit", on_map(w), -7.0)
			for i in 3:
				b._sparks.append(["scrap", on_map(w), Vector2.from_angle(randf() * TAU) * randf_range(40, 150) - Vector2(0, 60), 0.0, randf_range(0.5, 1.1), 1.0])
			_white = maxf(_white, 0.12)
	# Fire and smoke, wherever that part of her is now.
	for i in h.n:
		var hot: float = minf(h.fire[i] / 1000.0, 0.6)
		var x := (0.46 - 0.92 * (i + 0.5) / h.n) * long
		if snapped and absf(x - cut) < long * 0.05:
			hot = maxf(hot, 0.3)
		if how in [How.GRAND, How.GRAND_ROLL, How.GRAND_BLAST, How.BLAST] and (i * 7 + v.s.id) % 3 == 0:
			hot = maxf(hot, 0.4)
		if hot < 0.06 or randf() > delta * (1.5 + 5.0 * hot):
			continue
		x += randf_range(-0.5, 0.5) * long / h.n
		var w := where(x, high + 1.0, randf_range(-0.6, 0.6) * wide)
		if w.y < 2.5:
			continue
		var p := on_map(w)
		var g := minf(f, 1.15)
		b.smoke.add(p - Vector2(0, 18 * g), randf_range(34, 72) * g, randf_range(2.0, 4.2), Puffs.SMOKE, Color(0.09, 0.085, 0.08, 0.45))
		if randf() < 0.6:
			b.smoke.add(p, randf_range(15, 30) * g, 0.6, Puffs.FIRE, Color.WHITE)
	# Foam and air wherever the hull goes through the surface.
	var parts: Array = [0] if not snapped else [1, 2]
	for i: int in parts:
		var x0 := -long * 0.5
		var x1 := long * 0.5
		if i > 0:
			var end := low_end if i == 1 else -low_end
			x0 = minf(cut, end * long * 0.5)
			x1 = maxf(cut, end * long * 0.5)
		var speed := 0.0
		if _old.size() == 3 and delta > 0.0:
			var mid := Vector3((x0 + x1) / 2.0, 0, 0)
			speed = (_pose[i] * mid - _old[i] * mid).length() / delta + (_pose[i] * Vector3(x0, 0, 0) - _old[i] * Vector3(x0, 0, 0)).length() / delta * 0.5
		var tries := int(clampf(6.0 + speed * 1.5, 6.0, 26.0) * delta * 60.0 + randf())
		for k in tries:
			var y := randf_range(-_draft, high)
			var w := _pose[i] * Vector3(randf_range(x0, x1), y, (1.0 if randf() < 0.5 else -1.0) * wide * randf_range(0.7, 1.0))
			if absf(w.y) > 3.0 or randf() > 0.22 + speed * 0.02:
				continue
			var p := on_map(Vector3(w.x, 0, w.z))
			b.foam.add(p + Vector2.from_angle(randf() * TAU) * 6.0 * f, randf_range(16, 42) * f, randf_range(1.5, 3.4), Puffs.SMOKE, Color(0.82, 0.93, 0.95, 0.4))
			if randf() < 0.05 + speed * 0.012:
				b.smoke.add(p - Vector2(0, 5 * f), randf_range(14, 34) * f, randf_range(0.5, 1.1), Puffs.SMOKE, Color(0.9, 0.96, 0.98, 0.55))
		# What is below gives off air.
		if randf() < delta * 7.0:
			var w := _pose[i] * Vector3(randf_range(x0, x1), 0, 0)
			if w.y < -4.0 and w.y > -long * 0.4:
				var p := on_map(Vector3(w.x, 0, w.z))
				b.foam.add(p, randf_range(24, 70) * f, randf_range(1.5, 3.0), Puffs.SMOKE, Color(0.75, 0.9, 0.93, 0.45))
				if randf() < 0.4:
					b.smoke.add(p, randf_range(14, 30) * f, 0.7, Puffs.SMOKE, Color(0.9, 0.96, 0.98, 0.5))
	# A half that has gone lets out its air.
	if snapped:
		for i: int in [1, 2]:
			var last: float = _keys[i][-1][0] + sc.snap
			if last < all - 0.5 and _once("air%d" % i, last - 0.6):
				var w := _pose[i] * Vector3(_middle(i), 0, 0)
				_air(on_map(Vector3(w.x, 0, w.z)), 0.8)
	# Life rafts, as long as there is a deck to jump from.
	if how != How.BLAST and int(t * 0.9) != int((t - delta) * 0.9) and t < (11.0 if big else 7.0):
		var out := 1.0 if randf() < 0.5 else -1.0
		var w := where(_some_x(), 0, 0)
		var off := Vector3(-sin(v.heading), 0, cos(v.heading)) * out
		b.rafts.append([on_map(Vector3(w.x, 0, w.z) + off * wide * randf_range(1.6, 2.2)), Vector2(off.x, off.z * Art.TILT) * randf_range(14, 26) + Vector2.from_angle(randf() * TAU) * 5.0, 0.0])


## A boil of air and water.
func _air(p: Vector2, power: float) -> void:
	var f := _px() * power
	for i in 16:
		var up := randf()
		b.smoke.add(p + Vector2(randf_range(-24, 24) * (1.3 - up), -70 * up) * f, randf_range(24, 56) * f * (1.2 - 0.5 * up), randf_range(0.7, 1.7), Puffs.SMOKE, Color(0.9, 0.97, 0.98, 0.75))
		b.foam.add(p + Vector2.from_angle(randf() * TAU) * randf() * 70 * f, randf_range(40, 100) * f, randf_range(3, 7), Puffs.SMOKE, Color(0.85, 0.95, 0.97, 0.5))
	b.foam.add(p, 210 * f, 1.4, Puffs.RING, Color(0.9, 0.97, 1, 0.8))
	b.foam.add(p, 330 * f, 2.4, Puffs.RING, Color(0.9, 0.97, 1, 0.5))
	b.wave(p, 300 * f, 0.9, 0.004)
	b.sound("splash", p, -3.0)


func _last_breath() -> void:
	var i := 2 if snapped else 0
	var w := _pose[i] * Vector3(_middle(2) if snapped else 0.0, 0, 0)
	var p := on_map(Vector3(w.x, 0, w.z))
	var big: bool = v.s.slot < 0
	if v.shown > 0.0:
		_air(p, 1.5 if big else 1.0)
	b.foam.add(p, v.l * 0.95, 16.0 if big else 10.0, Puffs.SMOKE, Color(0.02, 0.03, 0.04, 0.5))       # Oil.
	b.foam.add(v.position, v.l * 0.7, 14.0 if big else 9.0, Puffs.SMOKE, Color(0.02, 0.03, 0.04, 0.45))
	for k in 12 if big else 5:       # And what floats.
		b.foam.add(p + Vector2.from_angle(randf() * TAU) * randf() * v.l * 0.3, randf_range(30, 80) * _px(), randf_range(7, 14), Puffs.SMOKE, Color(0.8, 0.9, 0.9, 0.3))


# ---------------------------------------------------------------- the jets on deck

func _park() -> void:
	var park: Array = Data.PARK[v.s.type]
	for q: Array in v.parked:
		_stand(q[0], park[q[1]])
	for k: Array in v.husks:
		var j := _stand(k[0], park[k[1]])
		j.burnt = 1.0
		if k[3]:
			_split(j, ["front", "back"])
		j.dead = true


func _stand(type: String, a: Array) -> Dictionary:
	var j := {"type": type, "size": b.JET[type] * 0.62, "at": Vector3(a[0], high + 2.0, a[1]), "dir": float(a[2]), "vel": Vector3.ZERO, "r": 7.0,
		"fall": false, "wet": 0.0, "grip": randf_range(1.3, 3.2), "spin": randf_range(-0.6, 0.6), "turn": Basis(), "whirl": Vector3.ZERO,
		"part": "", "lift": 0.0, "low": 0.0, "lean": 0.0, "dead": false, "burnt": 0.0, "fuse": INF, "hot": 0.0}
	jets.append(j)
	_model(j)
	return j


## The 3D model of an aircraft and its pieces: name: [mesh, where its middle is]
static func jet(type: String) -> Dictionary:
	if not _jets.has(type):
		var all := {}
		var n: Node = load("res://assets/jets/%s.glb" % type).instantiate()
		for x: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			all[str(x.name)] = [x.mesh, x.position]
		n.free()
		_jets[type] = all
	return _jets[type]


func _model(j: Dictionary) -> void:
	var m: Mesh = jet(j.type)["whole" if j.part == "" else j.part][0]
	var n := Node3D.new()
	for sh: Shader in [JET, SOLID]:
		var x := MeshInstance3D.new()
		var q := ShaderMaterial.new()
		q.shader = sh
		if sh == JET:
			q.render_priority = 3
			q.set_shader_parameter("seed", randf() * 50.0)
			q.set_shader_parameter("team", Art.paint(v.s.team))
			j.mat = q
		x.mesh = m
		x.material_override = q
		x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if sh == SOLID else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(x)
	_ship.add_child(n)
	j.node = n


## Aircraft are drawn larger than they are.
func _scale(j: Dictionary) -> float:
	return j.size / Art.meta[j.type].length / v.m1


## They hold until the deck is too steep, then slide, run into each other and into the island, break, burn and drop into the sea.
func _slide(delta: float) -> void:
	if delta > 0.0:
		_crash(delta)
	for j: Dictionary in jets:
		if j.fall:
			var w2: Vector3 = j.whirl
			if w2.length() > 0.01:
				j.turn = (Basis(w2.normalized(), w2.length() * delta) * (j.turn as Basis)).orthonormalized()
			j.at += j.vel * delta
			if j.wet > 0.0:       # It settles and goes under, nose or tail first.
				j.wet += delta
				j.vel = (j.vel as Vector3).lerp(Vector3(0, -0.6 - j.wet * j.wet * 0.9, 0), 1.0 - exp(-2.5 * delta))
				j.whirl = w2.lerp((j.turn as Basis).z * j.spin * 0.6, 1.0 - exp(-2.0 * delta))
				if j.at.y < -16.0:
					j.gone = true
				elif v.shown > 0.0 and randf() < delta * 5.0:
					b.foam.add(on_map(Vector3(j.at.x, 0, j.at.z)) + Vector2.from_angle(randf() * TAU) * 12.0, randf_range(14, 30), randf_range(1.0, 2.2), Puffs.SMOKE, Color(0.86, 0.95, 0.97, 0.45))
				continue
			j.vel.y -= 9.8 * 2.2 * delta
			if j.at.y < 0.0:
				_drop(j, randf_range(0.45, 0.7) * (1.0 if j.part == "" else 0.6))
			continue
		j.lift = move_toward(j.lift, j.low, delta * 6.0)
		var i := _part(j.at.x)
		var g: Vector3 = _pose[i].basis.inverse() * Vector3(0, -9.8, 0)
		var pull := Vector2(g.x, g.z)
		var v2 := Vector2(j.vel.x, j.vel.z)
		if pull.length() > j.grip or v2.length() > 0.5:
			v2 += pull * 1.3 * delta
			v2 = v2.move_toward(Vector2.ZERO, 0.9 * delta)
			# Wheels want to roll: nose or tail turns downhill.
			j.dir += (j.spin + wrapf(v2.angle() - j.dir, -PI / 2.0, PI / 2.0) * 0.7) * delta * minf(1.0, v2.length() / 8.0)
			j.vel = Vector3(v2.x, 0, v2.y)
			j.at += j.vel * delta
			if randf() < delta * 5.0:
				b._sparks.append(["scrap", on_map(_pose[i] * j.at), Vector2.from_angle(randf() * TAU) * 30.0, 0.0, 0.35, 0.6])
		var w: Vector3 = _pose[i] * j.at
		if j.hot > 0.0 and v.shown > 0.0 and w.y > 1.0:      # Burning.
			j.hot -= delta
			if randf() < delta * 22.0:
				b.smoke.add(on_map(w), randf_range(14, 30), randf_range(0.35, 0.6), Puffs.FIRE, Color.WHITE)
			if randf() < delta * 9.0:
				b.smoke.add(on_map(w) - Vector2(0, 10), randf_range(26, 48), randf_range(1.5, 2.8), Puffs.SMOKE, Color(0.07, 0.065, 0.06, 0.55))
		var off: bool = absf(j.at.z) > wide * 0.93 or absf(j.at.x) > long * 0.5 or (snapped and _part(j.at.x) != i) or g.y > -1.0
		if off and w.y > 1.0:
			_let_go(j)
			# Over the edge: the side that has no deck under it goes first.
			var flat := Vector3(j.vel.x, 0, j.vel.z)
			j.whirl = Vector3.UP.cross(flat.normalized()) * randf_range(0.9, 1.9) + Vector3.UP * j.spin
		elif w.y < 0.5:           # The sea takes it off the deck.
			_let_go(j)
			_drop(j, randf_range(0.3, 0.45))
	for j: Dictionary in jets:
		if j.has("gone"):
			j.node.queue_free()
	jets = jets.filter(func(j: Dictionary) -> bool: return not j.has("gone"))


func _let_go(j: Dictionary) -> void:
	_place_one(j)
	j.vel = _pose[_part(j.at.x)].basis * j.vel
	j.fall = true
	j.turn = (j.node as Node3D).transform.basis.orthonormalized()
	j.at = (j.node as Node3D).transform.origin


func _drop(j: Dictionary, power: float) -> void:
	j.wet = 0.001
	j.vel *= 0.3
	if v.shown > 0.0:
		b._splash(on_map(Vector3(j.at.x, 0, j.at.z)), power)


## Metres forward, to starboard, half its length, half its width.
const ISLAND := {"nimitz": [-38.0, 29.0, 19.0, 5.0], "kuznetsov": [2.0, 28.0, 29.0, 6.5]}


func _crash(delta: float) -> void:
	var isle: Array = ISLAND[v.s.type]
	var booms: Array = []
	for n in jets.size():
		var j: Dictionary = jets[n]
		if j.fall:
			continue
		j.fuse -= delta
		if j.fuse <= 0.0:
			booms.append(j)
			continue
		# Against the island.
		var near := Vector2(clampf(j.at.x, isle[0] - isle[2], isle[0] + isle[2]), clampf(j.at.z, isle[1] - isle[3], isle[1] + isle[3]))
		var off := Vector2(j.at.x, j.at.z) - near
		if off.length() < j.r * 0.8:
			var out := off.normalized() if off.length() > 0.01 else Vector2(0, -1)
			var v2 := Vector2(j.vel.x, j.vel.z)
			var hard := -v2.dot(out)
			var to: Vector2 = near + out * j.r * 0.8
			j.at.x = to.x
			j.at.z = to.y
			if hard > 0.0:
				v2 += out * hard * 1.15
				j.vel = Vector3(v2.x, 0, v2.y)
				_bump(j, hard, booms)
		for k in range(n + 1, jets.size()):
			var o: Dictionary = jets[k]
			if o.fall or _part(o.at.x) != _part(j.at.x):
				continue
			var d := Vector2(o.at.x - j.at.x, o.at.z - j.at.z)
			var room: float = (j.r + o.r) * 0.82
			if d.length_squared() > room * room or d.length_squared() < 0.001:
				continue
			var way := d.normalized()
			var hard: float = Vector2(j.vel.x - o.vel.x, j.vel.z - o.vel.z).dot(way)
			if hard <= 0.05:
				continue
			# The one that stood still is dragged along.
			var push := way * hard * 0.6
			j.vel -= Vector3(push.x, 0, push.y)
			o.vel += Vector3(push.x, 0, push.y)
			j.spin += randf_range(-1.2, 1.2)
			o.spin += randf_range(-1.2, 1.2)
			_bump(j, hard, booms)
			_bump(o, hard, booms)
	for j: Dictionary in booms:
		_blow(j)


## It ran into something at this speed.
func _bump(j: Dictionary, hard: float, booms: Array) -> void:
	if hard < 1.2:
		return
	var p := on_map(_pose[_part(j.at.x)] * j.at)
	if v.shown > 0.0:
		for i in 3:
			b._sparks.append(["scrap", p, Vector2.from_angle(randf() * TAU) * randf_range(20, 90) - Vector2(0, 30), 0.0, randf_range(0.3, 0.7), 0.6])
		if hard > 3.0:
			b.sound("snap", p, -9.0)
	if j.part != "" or j.dead:
		return
	if randf() < clampf((hard - 0.9) * 0.13, 0.0, 0.6):
		_tear(j)
	if j.fuse == INF and randf() < clampf((hard - 1.3) * 0.09, 0.0, 0.4):
		j.hot = 12.0
		j.fuse = randf_range(0.3, 2.5)


## A wing comes off, or it breaks behind the cockpit.
func _tear(j: Dictionary) -> void:
	j.dead = true
	if jets.size() < 60:
		_split(j, ["front", "back"] if randf() < 0.55 or not jet(j.type).has("wing") else ["hull", "wing"])


## Each piece starts where it was on the aircraft.
func _split(j: Dictionary, parts: Array) -> void:
	j.node.queue_free()
	var mid: Vector3 = j.at
	for i in 2:
		var o := j.duplicate() if i == 1 else j
		o.part = parts[i]
		o.r = 5.0 if parts[i] != "wing" else 3.0
		o.spin = randf_range(-1.6, 1.6)
		o.grip = randf_range(0.6, 2.0)
		var off: Vector3 = jet(j.type)[parts[i]][1] * _scale(j)
		o.lift = off.y
		o.low = off.y * (0.15 if parts[i] == "wing" else 0.62)      # Without its wheels it lies on its belly.
		o.lean = 0.0 if parts[i] == "wing" else randf_range(-0.35, 0.35)
		o.at = mid + Basis(Vector3.UP, -j.dir) * Vector3(off.x, 0, off.z)
		if i == 1:
			o.vel += Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
			o.fuse = INF
			jets.append(o)
		_model(o)


## Fuel and weapons go up, and everything around it is thrown about.
func _blow(j: Dictionary) -> void:
	var i := _part(j.at.x)
	var w: Vector3 = _pose[i] * j.at
	j.fuse = INF
	if w.y > 1.0 and v.shown > 0.0:
		var p := on_map(w)
		b.explode(p, randf_range(0.55, 0.85), false)
		b.light.add(p, 230, 0.3, Puffs.GLOW, Color(1, 0.75, 0.4, 0.9))
		b.sound("fireball", p, -5.0)
		b.wrecks.toss(j.type, v.s.team, p, "wing", maxf(4.0, w.y * v.m1 * Art.RISE))
		for k in 7:
			b._sparks.append(["scrap", p, Vector2.from_angle(randf() * TAU) * randf_range(50, 170) - Vector2(0, 60), 0.0, randf_range(0.5, 1.3), 1.0])
	if j.part == "":
		_tear(j)
	j.burnt = 1.0
	j.hot = maxf(j.hot, 10.0)
	for o: Dictionary in jets:
		if o.fall or o == j or _part(o.at.x) != i:
			continue
		var d := Vector2(o.at.x - j.at.x, o.at.z - j.at.z)
		if d.length() > 24.0 or d.length() < 0.01:
			continue
		var f := d.normalized() * (24.0 - d.length()) * 0.45
		o.vel += Vector3(f.x, 0, f.y)
		o.spin += randf_range(-1.5, 1.5)
		if o.part == "" and not o.dead and o.fuse == INF and randf() < 0.28:
			o.hot = 10.0
			o.fuse = randf_range(0.4, 2.2)


func _place() -> void:
	for j in jets:
		_place_one(j)
		j.mat.set_shader_parameter("burnt", j.burnt)
		j.mat.set_shader_parameter("white", _white * 0.5)


func _place_one(j: Dictionary) -> void:
	var k := _scale(j)
	var n: Node3D = j.node
	if j.fall:
		n.transform = Transform3D((j.turn as Basis).scaled(Vector3.ONE * k), j.at)
		return
	# Wheels on the deck. It rocks while it slides.
	var rock: float = minf((j.vel as Vector3).length() / 8.0, 1.0) * 0.05
	var own := Basis(Vector3.UP, -j.dir) * Basis(Vector3.RIGHT, j.lean + sin(t * 11.0 + j.grip * 9.0) * rock) * Basis(Vector3.BACK, sin(t * 8.0 + j.grip * 5.0) * rock)
	n.transform = _pose[_part(j.at.x)] * Transform3D(own.scaled(Vector3.ONE * k), Vector3(j.at.x, high + 0.1 + j.lift, j.at.z))


## The sprites, until the models have taken over.
func _draw_jets() -> void:
	if t > 0.9:
		return
	for j in jets:
		if j.part == "" and not j.fall and j.burnt == 0.0:
			Art.draw(_top, "f14b_swept" if j.type == "f14b" else j.type, on_map(_pose[_part(j.at.x)] * j.at) - v.position, v.heading + j.dir, j.size, Color(1, 1, 1, 1.0 - smoothstep(0.1, 0.9, t)))
