class_name Sinking
extends Node2D
## One damaged ship in 3D. Her model takes over from the sprite, seen by the same camera.
## As long as she is afloat she lies in the water as ShipView.pose says: she leans, hangs down at one end and lies deep, and the jets on deck lean with her.
## When she is lost, begin() carries on from exactly there: now she can rear up, break and stand on end.
## How she moves then is a script of keys; fires, foam, splashes and the jets on deck follow wherever the hull is.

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
const FOAM := preload("res://shaders/sinking_foam.gdshader")
const SPOT := preload("res://shaders/sinking_spot.gdshader")
const JET := preload("res://shaders/sinking_jet.gdshader")
const BACK := Vector3(0, Art.TILT, Art.RISE)      ## Towards the camera.
const SPAN := 1.9                                 ## Side of the picture in ship lengths,
const CLOSE := 1.24                               ## and as long as she is afloat.
const SIZES := [160, 240, 360, 540, 800, 1150, 1600, 2048]      ## Sides of the picture in pixels.
const SUN := Vector3(-0.583, 0.720, -0.377)
const BELLY := {"f14b": 2.3, "fa18c": 2.1, "su33": 2.4, "e2c": 2.4, "ka31": 2.3, "ka27": 2.3, "sh60": 2.1}      ## Metres from the wheels to the middle of its picture, see art/jets.py.
const HELD := 99.0                                ## Grip of a jet that stays where it is.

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
	How.GRAND_BLAST: {"snap": 5.0, "cut": 0.05, "whole": [[0.35, -2, 0.014, -4, 0.6], [1.3, 2, -0.014, 4, 1.7], [2.4, 1, -0.004, 2], [4, 4, -0.006, 6], [5.1, 7, -0.01, 7]],
		"low": [[0.8, 16, 0.28, 0.03, -4, 0.6], [1.8, 7, 0.3, -0.018, 0, 1.8], [3.4, 11, 0.3, -0.006, 5], [8, 40, 0.28, -0.004, 9], [11.5, 66, 0.25, 0.012, 12], [13.5, 72, 0.24, 0.0, 14], [18, 83, 0.24, -0.4, 28, 1.9]],
		"high": [[0.9, 20, 0.28, 0.045, 10, 0.6], [2.1, 5, 0.31, -0.02, 4, 1.8], [3.8, 9, 0.31, -0.006, -2], [8.5, 30, 0.29, -0.002, -6], [13, 60, 0.27, 0.014, -9], [16, 78, 0.26, 0.025, -10], [18.5, 82, 0.26, 0.005, -12], [23.5, 89, 0.26, -0.42, -42, 2.0]],
		"crash": [[1.8, 0], [2.1, 1]], "end": 24.0},
}

static var next := -1       ## The lab asks for a certain one.
static var _last := -1
static var _afloat: Array[Sinking] = []      ## They take turns: only one of them is drawn anew in a frame.
static var _meshes := {}
static var _jets := {}

var v                     ## The ship view.
var b                     ## The battle.
var how := How.CLASSIC
var afloat := true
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
var _cam := Camera3D.new()
var _span := SPAN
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
var _soak := 0.0
var _was := Vector2.ZERO
var _extra := 0.0         ## How much more she leaned than the script knows.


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


func setup(view) -> Sinking:
	v = view
	b = v.b
	long = v.l / v.m1
	var box := mesh(v.s.type).get_aabb()
	wide = box.size.z * 0.5
	high = ShipView.DECK.get(v.s.type, 8.0)
	_draft = -box.position.y
	_was = v.position
	_span = CLOSE
	_view(SIZES[0])
	_pic.modulate = Color(0, 0, 0, 0)
	_hull(0)
	_top.draw.connect(_draw_chains)
	_fit()
	_apply(0.0)
	if v.s.slot < 0:
		_crew(0.0)
		_place()
	_afloat.append(self)
	return self


func _exit_tree() -> void:
	_afloat.erase(self)


## She is lost.
func begin(fate: int, as_ := -1) -> Sinking:
	_afloat.erase(self)
	afloat = false
	t = 0.0
	var l0: Vector3 = v.lean
	how = as_ if as_ >= 0 else choose(fate, v.s.slot < 0)
	low_end = 1.0 if l0.y > 0.1 or (l0.y > -0.1 and randf() < 0.5) else -1.0
	side = 1.0 if l0.x > 0.3 or (l0.x > -0.3 and randf() < 0.5) else -1.0
	cut = (SCRIPT[how].cut + randf_range(-0.03, 0.03)) * long * -low_end
	_script()
	_hull(1)
	_hull(2)
	_span = SPAN
	_cam.size = SPAN * long
	_pic.modulate = Color.WHITE
	_top.modulate.a = 1.0
	_fit()
	if v.s.slot < 0:
		_park()
	_apply(0.0)
	_place()
	return self


## In the water as the battle has her.
func float_on(delta: float) -> void:
	t += delta
	var shift: Vector2 = (v.position - _was) / v.m1
	_was = v.position
	for j: Dictionary in jets:
		if j.fall:          # It stays behind.
			j.at -= Vector3(shift.x, 0, shift.y / Art.TILT)
	_move()
	if v.s.slot < 0:
		_crew(delta)
		_slide(delta)
	var a: float = v.solid * v.shown
	_pic.modulate = Color(a, a, a, v.solid)
	_top.modulate.a = v.solid
	if not v.visible or not _seen():
		return
	if _fit() or posmod(Engine.get_frames_drawn(), _afloat.size()) == _afloat.find(self):
		_white = v.white
		_apply(delta)
		_place()
		_top.queue_redraw()
		_port.render_target_update_mode = SubViewport.UPDATE_ONCE


## The picture needs as many pixels as it has on screen. Says whether that has changed.
func _fit() -> bool:
	var need: float = _span * v.l * b.cam.zoom.x * b.get_viewport().get_final_transform().get_scale().x
	var now := _port.size.x
	var want: int = SIZES[-1]
	for s: int in SIZES:
		if s >= need:
			want = s
			break
	if not afloat:
		want = maxi(want, 1400 if v.s.slot < 0 else 960)
	var other: bool = want > now or (afloat and want < now and need < now * 0.55)
	if other:
		_port.size = Vector2i.ONE * want
	_pic.scale = Vector2.ONE * _span * long * v.m1 / _port.size.x
	return other


# ---------------------------------------------------------------- the script

## The first key is how she lies now. She does not come up or straighten again on her way to the others.
func _script() -> void:
	var l0: Vector3 = v.lean
	var first := [0.0, l0.y * low_end, -l0.z / long, rad_to_deg(v.roll) * side]
	_keys[0] = [first]
	for k: Array in SCRIPT[how].whole:
		var q := k.duplicate()
		if k[1] < 20.0 and not (how == How.GRAND_BLAST and k[0] < 1.0):      # Only a magazine lifts her.
			q[2] = minf(k[2], first[2])
		q[1] = maxf(k[1], first[1])
		q[3] = maxf(k[3], first[3])
		_keys[0].append(q)
	_extra = _keys[0][-1][3] - SCRIPT[how].whole[-1][3]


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
	if afloat:
		for i in 3: _pose[i] = v.pose
		return
	var ship: Transform3D = v.level()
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
			q = q.duplicate()
			q[4] += _extra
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
	var all := [[mesh("burke"), [PAINT, DEPTH, SOLID, SHADE, FOAM]]]
	for type: String in types:
		all.append([jet(type).whole[0], [JET, SOLID, SPOT]])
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
	var cam := _cam
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = _span * long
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


## The whole ship (0), or one half of it.
func _hull(i: int) -> void:
	var n := Node3D.new()
	var mats: Array = []
	for sh: Shader in [PAINT, DEPTH, SOLID, SHADE, FOAM]:
		var x := MeshInstance3D.new()
		var q := ShaderMaterial.new()
		q.shader = sh
		q.set_shader_parameter("seed", fmod(v.s.id * 7.31, 50.0))
		q.set_shader_parameter("cut", cut)
		q.set_shader_parameter("keep", 0.0 if i == 0 else (low_end if i == 1 else -low_end))
		q.render_priority = {PAINT: 2, DEPTH: 1, SOLID: 0, SHADE: 0, FOAM: 3}[sh]
		x.mesh = mesh(v.s.type)
		x.material_override = q
		x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if sh == SOLID else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		x.extra_cull_margin = long
		n.add_child(x)
		mats.append(q)
	var p: ShaderMaterial = mats[0]
	_dress(p, v.s.type, v.heading)
	p.set_shader_parameter("team", Art.paint(v.s.team))
	p.set_shader_parameter("burnt", v.hull.material.get_shader_parameter("burnt"))
	p.set_shader_parameter("sections", float(v.s.hull.n))
	p.set_shader_parameter("len", long)
	p.set_shader_parameter("murk", maxf(13.0, long * 0.07))
	_ship.add_child(n)
	n.visible = i == 0
	_half.append(n)
	_mats.append(mats)


## Which of its sprites a model wears: the one for this heading.
static func _dress(p: ShaderMaterial, type: String, dir: float) -> void:
	p.set_shader_parameter("head", Vector2(cos(dir), sin(dir)))
	var facing: float = roundi(dir / TAU * 32.0) * TAU / 32.0
	var turn := Vector2(cos(facing), sin(facing))
	if p.get_shader_parameter("sheet") and p.get_shader_parameter("turn") == turn:
		return
	var size: Vector2 = Art.tex[type].get_size()
	var per: float = Art.meta[type].px / Art.meta[type].length
	var c := Art.frame(type, dir).get_center() / size
	p.set_shader_parameter("sheet", Art.tex[type])
	p.set_shader_parameter("frame", Vector4(c.x, c.y, per / size.x, per / size.y))
	p.set_shader_parameter("turn", turn)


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
	if afloat:
		_soak = v.soak
		_dress(_mats[0][0], v.s.type, v.heading)
		_mats[0][0].set_shader_parameter("burnt", v.hull.material.get_shader_parameter("burnt"))
	else:
		_white = move_toward(_white, 0.0, delta * 2.5)
		_soak = move_toward(_soak, 0.0, delta * 0.2)
	_glow = move_toward(_glow, 0.22, delta * 0.11) if snapped else 0.0
	for i in _half.size():
		var n := _half[i]
		if not n.visible:
			continue
		n.transform = _pose[i]
		var p: ShaderMaterial = _mats[i][0]
		p.set_shader_parameter("look", _look())
		p.set_shader_parameter("soak", _soak)
		_mats[i][4].set_shader_parameter("soak", _soak)
		p.set_shader_parameter("ray", _pose[i].basis.inverse() * BACK)
		p.set_shader_parameter("glow", _glow)
		p.set_shader_parameter("white", _white)


## 1 as long as she wears her sprite.
func _look() -> float:
	return 1.0 if afloat else 1.0 - smoothstep(0.5, 5.0, t)


# ---------------------------------------------------------------- where things are

## From the 3D world around her to the battle's map.
func on_map(p: Vector3) -> Vector2:
	return v.position + position + Vector2(p.x, p.z * Art.TILT - p.y * Art.RISE) * v.m1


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
	position = position.lerp(Vector2.ZERO, 1.0 - exp(-2.0 * delta))
	_fit()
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
		if not hard: b.explode(p, 1.5 if big else 0.7, true)
		elif big: b.blasts.magazine(p, 1.1, v.along(1.0).normalized(), v.l * 0.3, true)      # The second one breaks her.
		for i in 16 if big else 8:
			b._sparks.append(["scrap", p, Vector2.from_angle(randf() * TAU) * randf_range(50, 210) * f - Vector2(0, 80), 0.0, randf_range(0.6, 1.5), randf_range(0.8, 1.5)])
		b._flash = maxf(b._flash, 0.14 if big else 0.04)
		b._kick += Vector2.from_angle(randf() * TAU) * (9.0 if big else 4.0)
		b.sound("granit" if big or hard else "second", p, 1.0 if hard else 2.0)
		_white = 0.6 if hard else 0.25
	if snapped and _once("snap", 0.0):
		var n := 9 if big else 5
		for i in n:      # Her skin tears from side to side.
			var q := on_map(where(cut + randf_range(-3, 3), high, lerpf(-0.9, 0.9, i / (n - 1.0)) * wide))
			b.light.add(q, randf_range(50, 90) * f, randf_range(0.2, 0.6), Puffs.GLOW, Color(1, 0.65, 0.3, 0.8))
			for k in 4:
				b._sparks.append(["scrap", q, Vector2.from_angle(randf() * TAU) * randf_range(30, 140) * f - Vector2(0, 60), 0.0, randf_range(0.5, 1.3), randf_range(0.6, 1.2)])
		b._kick += Vector2.from_angle(randf() * TAU) * (7.0 if big else 3.0)
		b.sound("rip", on_map(where(cut, high, 0)), 2.0 if big else -2.0)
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
	b.sound("slam", mid, 2.0 if v.s.slot < 0 else -4.0)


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
			b.sound("second", on_map(w), -1.0)
			for i in 3:
				b._sparks.append(["scrap", on_map(w), Vector2.from_angle(randf() * TAU) * randf_range(40, 150) - Vector2(0, 60), 0.0, randf_range(0.5, 1.1), 1.0])
			_white = maxf(_white, 0.12)
	# Fire and smoke, wherever that part of her is now.
	var burning := 0.0
	for i in h.n: burning += minf(h.fire[i] / 1000.0, 0.6) * 2.0
	var crowd := minf(1.0, 2.0 / maxf(0.1, burning))
	for i in h.n:
		var hot: float = minf(h.fire[i] / 1000.0, 0.6)
		var x := (0.46 - 0.92 * (i + 0.5) / h.n) * long
		if snapped and absf(x - cut) < long * 0.05:
			hot = maxf(hot, 0.3)
		if how in [How.GRAND, How.GRAND_ROLL, How.GRAND_BLAST, How.BLAST] and (i * 7 + v.s.id) % 3 == 0:
			hot = maxf(hot, 0.4)
		if hot < 0.06:
			continue
		for k in 2:
			var w := where(x + (k - 0.5) * 0.45 * long / h.n, high + 1.0, sin(i * 2.4 + k * 2.0) * 0.5 * wide)
			if w.y < 2.5:
				# The sea puts it out, and what is left of the oil burns on.
				if w.y > -14.0: b.pyro.slick(on_map(Vector3(w.x, 0, w.z)) + Vector2(cos(i * 5.0 + k) * 16.0, sin(i * 3.0) * 12.0), hot * (1.0 + w.y / 14.0) * 0.8, delta * 0.6, v.s.id * 31 + i + k * 400, minf(f, 1.2))
				if w.y > -1.0 and randf() < delta * 5.0: b.pyro.puff(on_map(w), randf_range(40, 80) * f, 3.0, Color(Pyro.STEAM, 0.7), Vector2(randf_range(-12, 18), -34), 0.2, 0.4)
				continue
			b.pyro.burn(on_map(w), minf(1.0, hot * 1.25), delta * 0.75, v.s.id * 31 + i + k * 400, minf(f, 1.25), Pyro.SOOT, crowd)
			if k == 0 and i % 2 == 0: b.pyro.shine(on_map(w), 130.0 * f, hot * 1.2, i * 0.3, w.y * v.m1 * Art.RISE)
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
	b.sound("blow", p, -8.0)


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

## From now on nobody holds them. Those with chains hold longer.
func _park() -> void:
	var have := {}
	for j: Dictionary in jets:
		have[j.id] = true
	for q: Array in v.parked:
		if not have.has(q[2]) and not v.rolling.has(q[2]) and not v.husks.any(func(k: Array) -> bool: return k[4] == q[2]):
			_stand(q[0], Data.PARK[v.s.type][q[1]])
	for q: Array in v.rolling.values():        # On their way to the catapult or out of the wires.
		_stand(q[0], [q[1], q[2], q[3]])
	for k: Array in v.husks:
		_husk(k)
	for j: Dictionary in jets:
		if j.burnt == 0.0 and not j.fall:
			j.grip = randf_range(3.6, 5.5) if j.chained else randf_range(1.3, 3.2)
			if j.fire:
				j.hot = 10.0
				j.fuse = randf_range(0.8, 4.0)


## A jet that burnt out, see ShipView.husks. If it is here already it stays where it has got to.
func _husk(k: Array) -> void:
	if k.size() > 5:
		return
	var j: Dictionary = {}
	for o: Dictionary in jets:
		if o.id == k[4]: j = o
	if j.is_empty():
		j = _stand(k[0], Data.PARK[v.s.type][k[1]])
	j.id = -1
	j.burnt = 1.0
	j.fire = false
	j.chained = false
	j.dead = true
	j.grip = randf_range(0.9, 2.4)
	j.born = k[2]
	if k[3]:
		_split(j, ["front", "back"])
	k.append(j)


## What stands on deck now, as long as she is afloat. Their places belong to the battle: they are held there.
## Only one that burns may slip a little on a deck that leans, and what has burnt out goes where it wants.
func _crew(delta: float) -> void:
	var there := {}
	var steep: bool = absf(v.lean.x) > 7.0
	for p: Sim.Jet in v.s.fleet.planes:
		if not p.raid and p.alive and p.spot >= 0 and p.st in ShipView.PARKED:
			there[p.id] = p
	for k: Array in v.husks:
		_husk(k)
		var age: float = (b.sim.tick - k[2] + b.alpha) / Sim.TPS
		if delta > 0.0 and not k[5].fall and age < 14.0:
			v.smoulder(on_map(_pose[0] * k[5].at), age)
	for j: Dictionary in jets:
		if j.id < 0:
			if j.born >= 0 and not j.fall and (b.sim.tick - j.born) / Sim.TPS > Data.CLEAR - 8.0:      # The deck crew pushes it over the low side.
				var way := signf(v.lean.x) if absf(v.lean.x) > 3.0 else (signf(j.at.z) if j.at.z != 0.0 else 1.0)
				j.grip = 0.0
				j.vel.z = move_toward(j.vel.z, way * 7.5, delta * 5.0)
			continue
		var p: Sim.Jet = there.get(j.id)
		if not p or p.spot != j.spot:
			j.gone = true
			continue
		there.erase(j.id)
		j.tint = ShipView.tint(p)
		j.chained = j.hold and absf(v.lean.x) > 7.0
		if p.burns > 0 and not j.fire:
			j.free = randf_range(3.0, 9.0)
		j.fire = p.burns > 0
		j.grip = 1.1 if j.fire and steep and j.free > 0.0 else HELD
		if j.grip == HELD:
			j.vel = Vector3.ZERO
		if delta > 0.0:
			v.burn(p, on_map(_pose[0] * j.at))
	for p: Sim.Jet in there.values():
		var j := _stand(p.type, Data.PARK[v.s.type][p.spot])
		j.id = p.id
		j.spot = p.spot
		j.grip = HELD
		j.tint = ShipView.tint(p)
		j.fire = p.burns > 0
	v.husks = v.husks.filter(func(k: Array) -> bool: return (b.sim.tick - k[2]) / Sim.TPS <= Data.CLEAR and not k[5].has("gone"))


func _stand(type: String, a: Array) -> Dictionary:
	var j := {"type": type, "size": b.JET[type] * 0.62, "at": Vector3(a[0], high + 2.0, a[1]), "dir": float(a[2]), "vel": Vector3.ZERO, "r": 7.0,
		"fall": false, "wet": 0.0, "grip": randf_range(1.3, 3.2), "spin": randf_range(-0.6, 0.6), "turn": Basis(), "whirl": Vector3.ZERO,
		"part": "", "lift": 0.0, "low": 0.0, "lean": 0.0, "dead": false, "burnt": 0.0, "fuse": INF, "hot": 0.0,
		"id": -1, "spot": -1, "tint": Color.WHITE, "fire": false, "free": 0.0, "chained": false, "hold": randf() < 0.45, "born": -1}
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
	for sh: Shader in [JET, SOLID, SPOT]:
		var x := MeshInstance3D.new()
		var q := ShaderMaterial.new()
		q.shader = sh
		if sh == JET:
			q.render_priority = 3
			q.set_shader_parameter("seed", randf() * 50.0)
			q.set_shader_parameter("team", Art.paint(v.s.team))
			q.set_shader_parameter("belly", BELLY[j.type])
			j.mat = q
		elif sh == SPOT:
			q.render_priority = 2
			j.shade = x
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
			j.free -= v2.length() * delta
			if randf() < delta * 5.0:
				b._sparks.append(["scrap", on_map(_pose[i] * j.at), Vector2.from_angle(randf() * TAU) * 30.0, 0.0, 0.35, 0.6])
		var w: Vector3 = _pose[i] * j.at
		if j.hot > 0.0 and v.shown > 0.0 and w.y > 1.0:      # Burning.
			j.hot -= delta
			b.pyro.burn(on_map(w), minf(0.45, j.hot * 0.2), delta, int(j.spin * 1000.0) % 977 + 900, 0.75)
		var off: bool = absf(j.at.z) > wide * 0.93 or absf(j.at.x) > long * 0.5 or (snapped and _part(j.at.x) != i) or g.y > -1.0
		if afloat and j.id >= 0:
			continue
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
			if afloat and (j.id >= 0 or o.id >= 0):      # The other one is held and stops it.
				var loose := j if j.id < 0 else o
				var out := way if loose == j else -way
				var v3 := Vector2(loose.vel.x, loose.vel.z)
				v3 -= out * maxf(0.0, v3.dot(out)) * 1.1
				loose.vel = Vector3(v3.x, 0, v3.y)
				_bump(loose, hard, booms)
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
	var look := _look()
	var decks := []
	for i in 3:          # Which way the deck faces, how far away it is, and the light. It falls further down the slope than in nature.
		var up := _pose[i].basis.y
		decks.append([Vector4(up.x, up.y, up.z, up.dot(_pose[i] * Vector3(0, high + 0.2, 0))), (SUN - Vector3(up.x, 0, up.z) * 1.5).normalized()])
	for j in jets:
		_place_one(j)
		var m: ShaderMaterial = j.mat
		m.set_shader_parameter("burnt", j.burnt)
		m.set_shader_parameter("white", _white * 0.5)
		var own: float = look if j.part == "" and not j.fall else 0.0
		m.set_shader_parameter("look", own)
		if own > 0.0:
			_dress(m, "f14b_swept" if j.type == "f14b" else j.type, v.heading + j.dir)
			m.set_shader_parameter("tint", Vector3(j.tint.r, j.tint.g, j.tint.b))
		var x: MeshInstance3D = j.shade
		x.visible = look > 0.0 and not j.fall
		if x.visible:
			var i := _part(j.at.x)
			x.material_override.set_shader_parameter("deck", decks[i][0])
			x.material_override.set_shader_parameter("sun", decks[i][1])
			x.material_override.set_shader_parameter("strength", 0.42 * look)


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


## Some are lashed down on a deck that leans.
func _draw_chains() -> void:
	if b.cam.zoom.x < 0.8:
		return
	for j in jets:
		if not j.chained or j.fall or j.part != "" or (j.vel as Vector3).length() > 0.3:
			continue
		var at: Transform3D = _pose[_part(j.at.x)]
		for q: Vector2 in [Vector2(0.3, 0.16), Vector2(0.3, -0.16), Vector2(-0.28, 0.2), Vector2(-0.28, -0.2)]:
			var out: Vector2 = q.rotated(j.dir) * j.size / v.m1
			var from: Vector3 = at * Vector3(j.at.x + out.x * 0.5, high + 2.4, j.at.z + out.y * 0.5)
			var to: Vector3 = at * Vector3(j.at.x + out.x * 1.2, high, j.at.z + out.y * 1.2)
			_top.draw_line(on_map(from) - v.position - position, on_map(to) - v.position - position, Color(0.06, 0.06, 0.05, 0.7), 0.6)
