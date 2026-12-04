class_name Director
extends Control
## Looks for the action by itself, like a camera crew. K turns it on and off; the orders with keys work all the same.
## "Watch a battle" in the menu (Battle.config.watch) uses it too: two computers fight, and it also sets the speed.
## Only looks at the battle and only at what the player can see.

const LEAST := 4.5             ## Seconds a shot stays.
const LONG := 13.0             ## After that anything else is welcome.
const HANDS := 7.0             ## How long it keeps out of the way after somebody has moved the view.
const BAR := 76.0

var b: Battle
var on := false
var watch := false             ## Nobody commands.
var star := 0                  ## The number of a ship that something will happen to, see Reel.
var _marks: Array = []         ## What happened: [kind, what it happened to (Ship, Jet) or null, place, weight, seconds it counts, when]
var _now: Dictionary = {}      ## The shot: {key, p, zoom, score, text, at}
var _free := 0.0
var _look := 0.0
var _t := 0.0
var _bar := 0.0
var _dull := 0.0
var _slowed := -99.0
var _over := 0.0


func _init(battle: Battle) -> void:
	b = battle
	watch = Battle.config.get("watch", false)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func turn(to: bool) -> void:
	if on == to: return
	on = to
	_free = 0.0
	_now = {}
	b.hud.visible = not on
	if on:
		b.planning = false
		b.picked = null


## Something worth a look.
func mark(kind: String, o: Object, p: Vector2, weight: float, secs: float) -> void:
	_marks.append([kind, o, p, weight, secs, b.now])
	if _marks.size() > 300: _marks.pop_front()


func event(e: Array) -> void:
	match e[0]:
		"asm":
			if e[2] is Sim.Ship and b.sees(e[2]): mark("launch", e[2], Vector2.ZERO, 7.0, 4.0)
		"hit":
			if b.sees(e[1]):
				mark("hit", e[1], Vector2.ZERO, {"granit": 55.0, "kh22": 55.0, "bazalt": 50.0}.get(e[4], 38.0), 8.0)
				if e[4] in ["granit", "kh22", "bazalt"] or e[1].slot < 0: _slow(0.9)
		"sunk":
			if b.sees(e[1]):
				mark("sunk", e[1], Vector2.ZERO, 420.0 if e[1].slot < 0 else 190.0, 30.0 if e[1].slot < 0 else 17.0)
				if e[2] == Hull.Fate.EXPLODED: _slow(1.6)
		"sub_lost":
			if b.sees(e[1]): mark("down", null, b.pos(e[1].x, e[1].y), 40.0, 8.0)
		"down", "burning":
			if b.sees(e[1]): mark("down", null, b.over_sea(e[1]), 15.0, 5.0)
		"guns", "notched":
			var j: Sim.Jet = e[1] if e[0] == "guns" else e[2]
			if b.sees(j): mark("fight", null, b.over_sea(j), 9.0, 3.0)
		"aam":
			if b.sees(e[2]): mark("fight", null, b.over_sea(e[2]), 4.0, 4.0)


## The moment itself, a little longer. Not too often, and never with others.
func _slow(secs: float) -> void:
	if on and not b.link and b.now - _slowed > (5.0 if b.reel else 14.0) and b.speed == 0:
		_slowed = b.now
		b._slow = maxf(b._slow, secs)


## True if it was meant for the view. Orders with the mouse make no sense while the picture moves.
func input(e: InputEvent) -> bool:
	if not on: return false
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			b._drag = e.pressed
			return true
		_free = HANDS
	elif e is InputEventMouseMotion and b._drag: _free = HANDS
	return false


## Somebody moves the view with the keys.
func touched() -> void:
	if on: _free = HANDS


func step(delta: float) -> void:
	_marks = _marks.filter(func(m: Array) -> bool: return b.now - m[5] < m[4])
	b.zones.visible = not on
	b.water.material.set_shader_parameter("chart", float(not on))
	b.over.visible = not on or b._named()      # Nothing is written into the film, unless somebody holds Alt.
	_bar = move_toward(_bar, float(on), delta * 3.0)
	visible = _bar > 0.0
	if not on:
		if _bar > 0.0: queue_redraw()
		return
	if b.sim.winner >= 0:
		_over += delta
		if not watch and _over > 0.5:      # The end and the result as always.
			turn(false)
			return
		if watch and not b.reel and _over > 26.0:
			Battle.config = another(Battle.config.level)
			b.again()
			return
	_t += delta
	_free = maxf(0.0, _free - delta)
	_look -= delta
	if _look <= 0.0:
		_look = 0.2
		_choose()
	if not _now.is_empty() and _free <= 0.0: _move(delta)
	if watch and not b.paused and not b.link and not b.reel: _pace(delta)
	queue_redraw()


## Quickly through what is dull.
func _pace(delta: float) -> void:
	var score: float = 99.0 if b.sim.winner >= 0 else _now.get("score", 0.0)
	_dull = 0.0 if score > 15.0 else _dull + delta
	b.speed = 0 if score > 22.0 else (1 if score > 15.0 else (2 if _dull > 1.5 else b.speed))


func _move(delta: float) -> void:
	var p: Vector2 = _now.p + Vector2(sin(_t * 0.23), cos(_t * 0.17)) * 26.0
	var far := p.distance_to(b.cam.position) * b.cam.zoom.x / size.x
	if _now.fresh:
		_now.fresh = false
		if far > 0.9:      # A cut. The new picture starts a little wider and off to the side, so that it moves at once.
			b.cam.position = p + Vector2.from_angle(_t * 7.0) * 110.0
			b.cam.zoom = Vector2.ONE * _now.zoom * 0.86
	b.cam.position = b.cam.position.lerp(p, 1.0 - exp(-delta * 1.7))
	b.cam.zoom = b.cam.zoom.lerp(Vector2.ONE * _now.zoom, 1.0 - exp(-delta * 0.9))
	b._clamp_cam()


func _choose() -> void:
	var all := shots()
	if all.is_empty(): return
	all.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.score > y.score)
	var best: Dictionary = all[0]
	for s in all:
		if not _now.is_empty() and s.key == _now.key:
			s.at = _now.at
			s.fresh = _now.fresh
			var age: float = _t - _now.at
			if best.key != s.key and not (best.score > s.score * (3.0 if age < LEAST else (1.45 if age < LONG else 0.8)) + (8.0 if age < LONG else 0.0)):
				best = s
			break
	if not best.has("at"):
		best.at = _t
		best.fresh = true
	_now = best


## Everything one could look at, with how good it is.
func shots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	# Missiles on their way to a ship.
	var by := {}
	for l in b.shots:
		var m := l.m
		if m.kind != 0 or not m.alive or not (m.target is Sim.Ship) or not (l.seen or b.reveal) or b.sim.tick < m.lit: continue
		var s: Sim.Ship = m.target
		var d := Vector2(m.x - s.x, m.y - s.y).length()
		var eta := d / maxf(1.0, m.speed * Sim.TPS)
		if not by.has(s): by[s] = [0, eta, Vector2.ZERO, 0.0]
		var o: Array = by[s]
		o[0] += 1
		o[1] = minf(o[1], eta)
		var w := 1.0 / (1.0 + eta * eta)
		o[2] += b.pos(m.x, m.y) * w
		o[3] += w
	for v: ShipView in b.ship_views.values():      # Also those that go down.
		var s := v.s
		if not (b.sees(s) or by.has(s) and b.sim.known(s)): continue
		if not s.alive and v.dying < 0.0: continue
		var p := v.position
		var big := 1.5 if s.slot < 0 else 1.0
		var score := 4.0 * big if s.alive else 0.0
		var zoom := 0.85
		var text := ""
		var launch := 0.0
		var hit := 0.0
		for m in _marks:
			if m[1] != s: continue
			var w: float = m[3] * (1.0 - (b.now - m[5]) / m[4])
			if m[0] == "launch": launch += w
			else: hit += w
		if s.alive: hit += minf(14.0, s.hull.burning() * 1.2)
		score += hit * big + minf(launch, 70.0)
		if hit > 10.0:
			zoom = 1.25 if s.slot < 0 else 1.7
			text = s.name if not s.alive else "%s is hit" % s.name
			if not s.alive: text = "%s is lost" % s.name
		elif launch > 6.0:
			zoom = 1.0
			p += v.along(0.5) * 1.2
			text = "%s fires" % s.name
		if by.has(s):
			var o: Array = by[s]
			var near: float = clampf(1.2 - (o[1] - 3.0) / 14.0, 0.12, 1.0)
			score += (26.0 + 5.0 * minf(o[0], 18.0)) * big * near
			if hit <= 10.0 and o[3] > 0.0:
				var to: Vector2 = o[2] / o[3]
				p = p.lerp(to, clampf((o[1] - 1.5) / 6.0, 0.0, 0.62))      # First the missiles, then what they hit.
				zoom = clampf(size.y * 0.62 / maxf(60.0, p.distance_to(v.position) + 200.0), 0.5, 1.35)
			text = "%s: %d missile%s, %s" % [s.name, o[0], "" if o[0] == 1 else "s", "impact in %d s" % o[1] if o[1] >= 1.0 else "impact"]
		if s.id == star: score = score * 2.0 + 60.0
		out.append({"key": "ship%d" % s.id, "p": p, "zoom": zoom, "score": score, "text": text})
	for s: Sim.Sub in b.sim.subs if star else []:
		if s.id == star: out.append({"key": "ship%d" % s.id, "p": b.pos(s.x, s.y), "zoom": 1.5, "score": 150.0, "text": s.name})
	# Dogfights: where most of it happens close together.
	var air := _marks.filter(func(m: Array) -> bool: return m[1] == null)
	var best := {}
	for m in air:
		var sum := 0.0
		var mid := Vector2.ZERO
		for o in air:
			if m[2].distance_to(o[2]) > 620.0: continue
			var w: float = o[3] * (1.0 - (b.now - o[5]) / o[4])
			sum += w
			mid += o[2] * w
		if sum > best.get("score", 0.0): best = {"key": "air", "p": mid / sum, "zoom": 1.15, "score": sum, "text": "Air combat"}
	if best: out.append(best)
	# Those on their way to fire.
	for f in b.sim.fleets:
		var n := 0
		var mid := Vector2.ZERO
		for j in f.planes:
			if j.alive and j.on_strike and j.st == Sim.P.AIR and b.sees(j) and b.jet_looks.has(j.id):
				n += 1
				mid += b.over_sea(j)
				if n >= 6: break
		if n >= 2 and Rect2(Vector2.ZERO, Battle.SIZE).grow(-300).has_point(mid / n): out.append({"key": "strike%d" % f.id, "p": mid / n, "zoom": 1.0, "score": 11.0, "text": "Strike aircraft, %s" % Data.NATIONS[f.nation].name})
	return out


## The next battle to watch.
static func another(level: String) -> Dictionary:
	return {"nation": "usa", "level": level, "seed": 0, "watch": true, "size": [1, 1, 2, 2, 3].pick_random()}      # Always the blue side, red is for Russia.


func _draw() -> void:
	var h := BAR * smoothstep(0.0, 1.0, _bar)
	draw_rect(Rect2(0, 0, size.x, h), Color.BLACK)
	draw_rect(Rect2(0, size.y - h, size.x, h), Color.BLACK)
	if _bar < 1.0: return
	var f := Hud.FONT
	var dim := Color(0.62, 0.72, 0.74)
	var up := 47.0
	var low := size.y - 30.0
	var x := 34.0
	for i in 2:      # What is left of both sides.
		var left := 0
		var lost := 0
		for s in b.sim.ships:
			if s.team == i: left += int(s.alive); lost += int(not s.alive)
		var nation: String = b.sim.fleets.filter(func(o: Sim.Fleet) -> bool: return o.team == i)[0].nation
		var t := "%s  %s" % [Data.NATIONS[nation].name.to_upper(), "%d ship%s" % [left, "" if left == 1 else "s"] if watch or b.me.team == i else "%d sunk" % lost]
		var c: Color = Art.TEAM[i].lightened(0.35)
		draw_string(Hud.BOLD, Vector2(x, up), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c)
		x += Hud.BOLD.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 44.0
	var clock := "%02d:%02d" % [b.sim.tick / 1200, b.sim.tick / Sim.TPS % 60]
	if b.paused: clock += "   PAUSED"
	elif b._slow > 0.0: clock += "   slow motion"
	elif b.speed: clock += "   %dx" % Battle.SPEEDS[b.speed]
	draw_string(Hud.BOLD, Vector2(0, up), clock, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Color.WHITE)
	var keys := "Space: pause    Right: next    Esc: back" if b.reel else "Drag: look yourself    Space: pause    Esc: menu" if watch else "Drag: look yourself    K: back to command"
	draw_string(f, Vector2(0, up), keys, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 34.0, 18, dim)
	var text: String = _now.get("text", "")
	if b.sim.winner >= 0:
		text = "%s wins" % Data.NATIONS[b.sim.fleets.filter(func(o: Sim.Fleet) -> bool: return o.team == b.sim.winner)[0].nation].name
	draw_string(Hud.BOLD, Vector2(34, low), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
	if b.inbound > 0 and not watch:
		draw_string(Hud.BOLD, Vector2(0, low), "%d missiles inbound" % b.inbound, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 34.0, 22, Hud.ALARM)
