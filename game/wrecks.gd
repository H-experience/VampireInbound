class_name Wrecks
## Aircraft that were hit: they burn, come apart and fall into the sea piece by piece. Only for the eye.

enum How { WING, BACK, BURST }            ## One wing snaps off, broken behind the cockpit, nothing holds together.
const MOST := 110                         ## More pieces than this and new wrecks stay simple.
## part: how fast it slows down, how heavy it falls, how much it burns, size of the splash.
const PARTS := {
	"": [0.3, 0.5, 1.0, 1.1], "hull": [0.4, 1.0, 1.0, 1.1], "front": [0.8, 1.05, 0.22, 0.7], "back": [0.85, 0.95, 1.0, 1.0], "core": [0.9, 1.0, 1.0, 0.9],
	"wing": [1.5, 0.5, 0.45, 0.45], "tail": [1.2, 0.75, 0.3, 0.5], "dome": [0.5, 0.42, 0.0, 0.5], "engine": [0.12, 1.25, 0.5, 0.45], "pod": [0.2, 1.2, 0.7, 0.6],
}

static var meta := {}
static var tex := {}

var b: Battle
var all: Array[Piece] = []


class Piece:
	var type: String
	var pic: String           ## The sprite while it is still in one piece.
	var part := ""
	var team: int
	var p: Vector2            ## Over the sea; h pixels higher on the screen.
	var h: float
	var v: Vector2
	var vh := 0.0
	var dir: float
	var yaw := 0.0
	var turn := 0.0           ## Rolling or tumbling.
	var spin := 0.0
	var to_spin := 0.0        ## It gets there slowly.
	var flip := false         ## Right instead of left.
	var big := false
	var t := 0.0
	var breaks := INF         ## When it comes apart, or the fuel goes up.
	var how := How.WING
	var crew: Array = []      ## Who still sits in it, see Pilots.CREW.
	var wait := 0.0           ## Until the next one leaves.
	var roll := INF           ## How far it was turned over when the first one left. The others go right after.
	var key := 0              ## Of its smoke.
	var smoked := Vector2.INF     ## Where its last puff of smoke is.
	var late := 0.0           ## How long they have waited for it to turn upright.

	func at() -> Vector2:
		return p - Vector2(0, h)


func _init(battle: Battle) -> void:
	b = battle
	if meta.is_empty():
		meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/units/wrecks.json"))
		for n: String in meta:
			tex[n] = load("res://assets/units/wreck_%s.png" % n)


## out: the chance that the crew gets out, if chance should not decide.
func down(j: Sim.Jet, how := -1, out := -1.0) -> void:
	var v: Array = b.jet_looks.get(j.id, [])
	var w := Piece.new()
	w.type = j.type
	w.pic = b._jet_pic(j)
	w.team = j.team
	w.h = v[3] if v else 90.0
	w.p = b.over_sea(j) + Vector2(0, w.h)
	w.dir = Art.true_dir(v[0] if v else j.dir * TAU / 1024.0)
	w.v = Vector2.from_angle(j.dir * TAU / 1024.0) * j.speed * Battle.K * Sim.TPS
	w.big = Battle.JET[j.type] > 80.0
	w.vh = randf_range(0, 10) if w.big else randf_range(8, 30)
	w.turn = deg_to_rad(v[1]) if v else 0.0
	w.spin = randf_range(-0.5, 0.5)
	w.yaw = randf_range(-0.25, 0.25)
	var x := randf()
	w.how = how as How if how >= 0 else (How.WING if x < 0.48 else (How.BACK if x < 0.76 else How.BURST))
	if j.type in Battle.HELOS:
		w.how = How.BACK
	# A fighter is torn apart at once or a moment later. A bomber burns first, until the metal gives way.
	w.breaks = randf_range(0.7, 1.4) if w.big else maxf(0.0, randf_range(-0.2, 0.3))
	var chance := out if out >= 0.0 else (0.4 if w.how == How.BURST else 0.75)
	if randf() < chance and all.size() < MOST:
		w.crew = Pilots.CREW[j.type].duplicate()
		w.wait = randf_range(0.12, 0.7)
	b.blasts.air(w.at(), 0.95 if w.big else 0.6, w.h)
	if w.breaks > 0.0:
		all.append(w)
	else:
		_break(w)


## Pixels for a metre, nearer to the eye when it is high up.
func _scale(w: Piece) -> float:
	return Battle.JET[w.type] / Art.meta[w.type].length * (0.9 + w.h * 0.0019)


func _piece(w: Piece, part: String, flip := false) -> Piece:
	var o := Piece.new()
	o.type = w.type
	o.team = w.team
	o.part = part
	o.flip = flip
	o.big = w.big
	o.dir = w.dir
	var m := Vector3.ZERO
	if meta[w.type].has(part):
		var a: Array = meta[w.type][part].mid
		m = Vector3(a[0], -a[1] if flip else a[1], a[2])
	elif part == "pod":
		m = Vector3(2, -10.0 if flip else 10.0, 0)
	else:
		m = Vector3(-4, -1.5 if flip else 1.5, 0)
	var f := Vector2.from_angle(w.dir)
	var s := _scale(w)
	var off := (f * m.x + Vector2(f.y, -f.x) * m.y * cos(w.turn)) * Vector2(1, Art.TILT) * s
	o.p = w.p + off
	o.h = maxf(2.0, w.h + m.z * Art.RISE * s)
	# Everything keeps flying the way the aircraft went and is pushed away from the middle.
	var k := 0.6 if w.big else 1.0
	o.v = w.v * randf_range(0.85, 1.05) + off.normalized() * randf_range(14, 38) * k + Vector2.from_angle(randf() * TAU) * randf() * 16.0
	o.vh = w.vh + randf_range(-6, 26) * k
	var way := 1.0 if randf() < 0.5 else -1.0
	match part:
		"hull":       # The other wing still lifts, so it whips around towards the missing one.
			o.turn = w.turn
			o.spin = -1.5 * k
			o.to_spin = -randf_range(10.0, 15.0) if not w.big else -randf_range(2.4, 3.4)
			o.yaw = (-0.35 if not flip else 0.35) * k
		"front", "back":
			o.spin = way * randf_range(0.8, 1.6)
			o.to_spin = o.spin * (3.6 if not w.big else 1.3)
			o.yaw = randf_range(-1.8, 1.8) * k * k
		"dome":
			o.to_spin = way * randf_range(2.0, 4.0)
			o.spin = o.to_spin
			o.yaw = way * 5.0
			o.vh += 34.0
		_:
			o.spin = way * randf_range(6.0, 12.0) * k
			o.to_spin = o.spin
			o.yaw = randf_range(-4.0, 4.0) * k
	all.append(o)
	return o


func _break(w: Piece) -> void:
	var few := all.size() > MOST
	var q := w.at()
	var k := 1.6 if w.big else 1.0
	# The fuel sprays out as a white cloud and catches fire.
	for i in 5:
		b.smoke.add(q + Vector2.from_angle(randf() * TAU) * 16 * k, randf_range(50, 90) * k, randf_range(0.5, 1.1), Puffs.SMOKE, Color(0.95, 0.96, 0.97, 0.5))
	b.light.add(q, 150 * k, 0.12, Puffs.GLOW, Color(1.0, 0.85, 0.6, 0.7))
	for i in 5 if few else (12 if w.big else 8):
		b._sparks.append(["scrap", q, w.v * 0.6 + Vector2.from_angle(randf() * TAU) * randf_range(30, 130), -randf() * 0.08, randf_range(0.7, 1.7), randf_range(0.4, 1.0)])
	if w.t > 0.0:
		b.blasts.fuel(q, 0.8 if w.big else 0.5, w.h)
	b.sound("snap", q, -5.0 if w.big else -8.0)
	if w.part == "hull":          # What was left of it blows up as well.
		for n: String in ["front", "core", "tail"]:
			_seat(w, _piece(w, n))
		_piece(w, "wing", not w.flip)
		return
	match w.how:
		How.WING:
			var right := randf() < 0.5
			var o := _piece(w, "hull", right)
			_seat(w, o)
			if not few and randf() < 0.3:
				o.breaks = randf_range(1.2, 2.0) if w.big else randf_range(0.6, 1.1)
			_piece(w, "wing", right)
		How.BACK:
			_seat(w, _piece(w, "front"))
			_piece(w, "back")
		How.BURST:
			for n: String in ["front", "core", "tail", "wing"]:
				_seat(w, _piece(w, n))
			_piece(w, "wing", true)
	if few:
		return
	if w.type == "e2c":
		_piece(w, "dome")
	if w.type == "b52h":
		for i in 1 + randi() % 3:
			_piece(w, "pod", i % 2 == 0)
	elif not w.type in Battle.HELOS:
		for i in 2 if w.how == How.BURST else int(randf() < 0.7):
			_piece(w, "engine", i % 2 == 0)


## The crew stays with the part that has the cockpit.
func _seat(w: Piece, o: Piece) -> void:
	if o.part in ["front", "hull"]:
		o.crew = w.crew
		o.wait = w.wait


func _leave(w: Piece, delta: float) -> void:
	w.wait -= delta
	if w.wait > 0.0:
		return
	var all_: Array = Pilots.CREW[w.type]
	var n := all_.size() - w.crew.size()
	if w.roll == INF and w.crew[0] != 0:
		# It tumbles: most crews pull the handle when the sky is above them, if there is time for that.
		w.late += delta
		if cos(w.turn) < 0.45 and w.late < 0.9 and w.h > 45.0:
			return
		w.roll = w.turn
	var kind: int = w.crew.pop_front()
	# The back seat goes first, the pilot 0.4 seconds later.
	w.wait = 0.4 if all_.size() == 2 else randf_range(0.22, 0.34)
	if kind == 0 and randf() < 0.35:         # Never made it to the door.
		return
	var nose: float = 0.0 if w.part == "front" else Battle.JET[w.type] * 0.3
	var f := Vector2.from_angle(w.dir) * Vector2(1, Art.TILT)
	if b.cam.zoom.x > 0.35 and kind != 0 and b._tags.size() < 10 and Pilots.CREW[w.type].size() == w.crew.size() + 1:
		b._tags.append([w.at() - Vector2(0, 30), "EJECT EJECT", Color(1.0, 0.9, 0.55), 0.0])
	b.pilots.out(w.p + f * nose, w.h, w.v, w.vh, w.dir, w.roll if kind != 0 else w.turn, kind, (n - (all_.size() - 1) * 0.5) * (1.4 if all_.size() == 2 else 0.8))


func step(delta: float) -> void:
	if delta <= 0.0 or all.is_empty():
		return
	for w: Piece in all.duplicate():
		var d: Array = PARTS[w.part]
		w.t += delta
		w.v *= exp(-d[0] * delta)
		w.vh -= (34.0 if w.big else 46.0) * d[1] * delta
		if d[1] < 0.8 and w.part != "":          # Light things flutter down.
			w.vh *= exp(-0.9 * delta)
			w.p += Vector2.from_angle(w.dir) * sin(w.t * 5.0 + w.yaw) * 26.0 * delta
		w.p += w.v * delta
		w.h += w.vh * delta
		w.spin = move_toward(w.spin, w.to_spin, (2.0 if w.big else 13.0) * delta)
		w.turn += w.spin * delta
		w.dir += w.yaw * delta
		if w.part == "hull":          # A corkscrew.
			var r := 15.0 if w.big else 34.0
			w.p += Vector2.from_angle(w.dir).orthogonal() * sin(w.turn) * r * delta
			w.h += cos(w.turn) * r * delta
		if w.crew and w.h > 3.0:
			_leave(w, delta)
		_burn(w, d[2])
		if w.t > w.breaks and w.h > 12.0:
			w.breaks = INF
			all.erase(w)
			_break(w)
		elif w.h <= 0.0:
			all.erase(w)
			b._splash(w.p, d[3] * (1.6 if w.big else 1.05))
			if d[2] > 0.5 and b.in_sight(w.p):          # The fire goes out with a hiss.
				for i in 6: b.pyro.puff(w.p + Vector2(randf_range(-16, 16), randf_range(-8, 4)), randf_range(50, 90), randf_range(1.6, 3.4), Color(Pyro.STEAM if i % 2 else Color(0.2, 0.19, 0.18), 0.6), Vector2(randf_range(-22, 22), -randf_range(16, 48)), 0.22, 0.5, 0.9, i * 0.08)


func _burn(w: Piece, fire: float) -> void:
	if fire <= 0.0:
		return
	var k := (1.55 if w.big else 0.9) * (0.45 + 0.55 * fire)
	var q: Vector2 = w.at() - w.v.normalized() * (14.0 if w.part in ["engine", "pod"] else Battle.JET[w.type] * (0.3 if w.part != "wing" else 0.1))
	if w.part == "hull":          # Out of the stump.
		var f := Vector2.from_angle(w.dir)
		q += Vector2(f.y, -f.x) * (-1.0 if w.flip else 1.0) * cos(w.turn) * Battle.JET[w.type] * 0.1
	var hot := fire * clampf(1.5 - w.t * (0.25 if fire > 0.6 else 0.8), 0.0, 1.0)
	if not w.key: w.key = 1000000 + randi() % 1000000000
	if hot > 0.05: b.pyro.comet(q, w.v - Vector2(0, w.vh), 0.95 * k, hot, w.key % 991)
	if fire < 0.5:
		b.pyro.exhaust.streak(w.key, q, 24.0 * k, 2.0 + 2.0 * fire, Color(0.12, 0.115, 0.11, 0.5 + 0.4 * fire))
	elif w.smoked == Vector2.INF or q.distance_to(w.smoked) > 11.0 * k:      # Thick black smoke that rolls.
		w.smoked = q
		if b.in_sight(q): b.pyro.puff(q, randf_range(52, 84) * k, randf_range(2.2, 4.2), Color(Pyro.SOOT, 0.85), w.v * 0.22 + Vector2.from_angle(randf() * TAU) * 9.0, 0.34, 1.2 * hot, 0.8)


## One piece of an aircraft, wherever somebody wants to have it.
func part(ci: CanvasItem, type: String, name: String, at: Vector2, dir: float, turn: float, l: float, tint := Color.WHITE, flip := false) -> void:
	var w := Piece.new()
	w.type = type
	w.part = name
	w.dir = dir
	w.turn = turn
	w.flip = flip
	_draw(ci, w, at, tint, l)


## Thrown up from a deck by an explosion, at this spot on screen and this high.
func toss(type: String, team: int, q: Vector2, name: String, h: float) -> void:
	if all.size() > MOST or not meta[type].has(name):
		return
	var w := Piece.new()
	w.type = type
	w.team = team
	w.part = name
	w.h = h
	w.p = q + Vector2(0, h)
	w.dir = randf() * TAU
	w.v = Vector2.from_angle(randf() * TAU) * randf_range(70, 130)
	w.vh = randf_range(50, 80)
	w.spin = randf_range(-9, 9)
	w.to_spin = w.spin
	w.yaw = randf_range(-4, 4)
	all.append(w)


func shades(ci: CanvasItem) -> void:
	for w in all:
		_draw(ci, w, w.p + Vector2(w.h, w.h * 0.8) * 0.62, Color(0, 0, 0, 0.36), Battle.JET[w.type] * 0.92)


func draw(ci: CanvasItem, team: int) -> void:
	for w in all:
		if w.team == team:
			_draw(ci, w, w.at(), Color.WHITE.lerp(Color(0.62, 0.56, 0.52), minf(1.0, w.t * 0.8)), Battle.JET[w.type] * (0.9 + w.h * 0.0019) * maxf(1.0, 0.42 / b.cam.zoom.x))


func _draw(ci: CanvasItem, w: Piece, at: Vector2, tint: Color, l: float) -> void:
	if w.part == "":
		Art.draw(ci, w.pic, at, w.dir, l, tint, rad_to_deg(w.turn))
		return
	var u: Dictionary = Art.meta[w.type]
	var k: float = l / u.px
	var sheet := w.type
	if w.part == "engine" or w.part == "pod":
		sheet = "junk"
		k = l / u.length * 0.31 * 1.25
	var m: Dictionary = meta[sheet][w.part]
	var heads := int(m.heads)
	var dir := PI - w.dir if w.flip else w.dir
	var i := 0
	var rest := dir
	if heads > 1:
		i = posmod(roundi(dir / TAU * heads), heads)
		rest = angle_difference(Art.seen_dir(i * TAU / heads), Art.seen_dir(dir))
	var f: Array = m.f[posmod(roundi(w.turn / TAU * m.turns), int(m.turns)) * heads + i]
	ci.draw_set_transform_matrix(Transform2D(0.0, Vector2(-k if w.flip else k, k), 0.0, at) * Transform2D(rest, Vector2.ZERO))
	ci.draw_texture_rect_region(tex[sheet], Rect2(f[4], f[5], f[2], f[3]), Rect2(f[0], f[1], f[2], f[3]), tint)
	ci.draw_set_transform(Vector2.ZERO)
