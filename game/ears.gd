class_name Ears
extends RefCounted
## What there is to hear in a battle besides single events: the sea and the wind, fire on a ship one looks at, hulls that groan,
## alarm bells, rotors, and whatever flies past the camera. Only listens, and only close by: nobody hears a fire from high above.

const CLOSE := 430.0       ## Pixels. What passes the middle of the view closer than this is heard.
const PEAK := 1.15         ## Seconds until a jet is loudest in its sound.
var b: Battle
var _past := {}            ## Who has just flown past: {id: when it may be heard again}
var _bell: Sim.Ship        ## The crew runs to its stations, in a moment.
var _bell_in := 0.0
var _groan := 4.0          ## Seconds to the next groan
var _cook := 3.0           ## and to the next thing that bursts in a fire.
var _look := 0.0
var _fire := [-99.0, 0.0]      ## Volume and side of the loudest fire,
var _rotor := [-99.0, 0.0]     ## and the same for helicopters.


func _init(battle: Battle) -> void:
	b = battle


## game: how many seconds the battle went on.
func step(game: float, delta: float) -> void:
	if delta <= 0.0: return
	var zoom: float = b.cam.zoom.x
	Sfx.hear(b.cam.get_screen_center_position(), zoom, b.get_viewport_rect().size, game / delta)
	if game <= 0.0: return
	var low := smoothstep(0.3, 1.5, zoom)      # How close the camera is to the water.
	var rough: float = b.mood.now.rough
	Sfx.drone("sea", lerpf(-30.0, -17.0, low) + 5.0 * rough - (2.5 if b.mood.kind == "night" else 0.0))
	Sfx.drone("wind", lerpf(-18.0, -27.0, low) - 8.0 * rough)
	if rough > 0.5:
		Sfx.drone("gale", -15.0)
		Sfx.drone("rain", lerpf(-25.0, -17.0, low))
	_look -= delta
	if _look < 0.0:
		_look = 0.2
		_ships()
		_rotors()
	if _fire[0] > -40.0: Sfx.drone("fire", _fire[0], _fire[1])
	if _rotor[0] > -40.0: Sfx.drone("rotor", _rotor[0], _rotor[1])
	if _bell:
		_bell_in -= delta
		if _bell_in < 0.0:
			if _bell.alive and zoom > 0.4: b.sound("bell_usa" if _bell.fleet.nation == "usa" else "bell_rus", b.pos(_bell.x, _bell.y), -6.0)
			_bell = null
	if b.ticked and zoom > 0.42: _passing(game / delta)


func event(e: Array) -> void:
	match e[0]:
		"hit", "torp_hit":
			if e[1].team == b.me.team and not e[1] is Sim.Sub and not _bell and b.pos(e[1].x, e[1].y).distance_to(b.cam.get_screen_center_position()) < 1200.0:
				_bell = e[1]
				_bell_in = randf_range(1.3, 1.9)
		"cat", "trap":
			var p: Sim.Jet = e[1]
			if p.type in b.HELOS or not (p.team == b.me.team or b.reveal or b.sim.visible(p.fleet.carrier)): return
			var what: String = "trap" if e[0] == "trap" else ("cat" if p.fleet.carrier.type == "nimitz" else "ski")
			b.sound(what, b.pos(p.x, p.y) if what == "trap" else b.pos(p.fleet.carrier.x, p.fleet.carrier.y), -11.0)


func _side(p: Vector2) -> float:
	return (p.x - b.cam.get_screen_center_position().x) * b.cam.zoom.x / (b.get_viewport_rect().size.x * 0.5)


## Fires, and hulls that are full of water.
func _ships() -> void:
	_fire[0] = -99.0
	_groan -= _look
	_cook -= _look
	var hurt: ShipView
	var most := -24.0
	for v: ShipView in b.ship_views.values():
		if v.shown < 0.5 or not v.s.hull.burning() and v.s.hull.total_water() == 0 and v.dying < 0.0: continue
		var quiet := Sfx.fade(v.position) - 5.0 * maxf(0.0, 1.0 - b.cam.zoom.x)
		var hot := mini(v.s.hull.burning(), 5)
		if hot:
			var db := -21.0 + 2.0 * hot + quiet
			if db > _fire[0]: _fire = [db, _side(v.position)]
			if hot > 2 and _cook < 0.0 and quiet > -10.0:
				_cook = randf_range(5.0, 13.0)
				b.sound("cook" if randf() < 0.75 else "second", v.position + v.along(randf_range(-0.35, 0.35)), -13.0)
		var bad := quiet + (6.0 if v.dying >= 0.0 else minf(0.0, (v.s.hull.flooded() - 45.0) * 0.4))
		if bad > most:
			most = bad
			hurt = v
	if hurt and _groan < 0.0:
		_groan = randf_range(3.5, 6.0) if hurt.dying >= 0.0 else randf_range(8.0, 18.0)
		b.sound("groan", hurt.position, -9.0 if hurt.dying >= 0.0 else -12.0)


func _rotors() -> void:
	_rotor[0] = -99.0
	if b.cam.zoom.x < 0.6: return
	for p in b.sim.planes:
		if not p.type in b.HELOS or not p.alive or p.st < Sim.P.AIR or p.st > Sim.P.TRAP or not (p.team == b.me.team or b.reveal or b.sim.visible(p)): continue
		var q := b.pos(p.x, p.y)
		var db := -9.0 + 2.5 * Sfx.fade(q) - 9.0 * maxf(0.0, 1.4 - b.cam.zoom.x) - q.distance_to(b.cam.get_screen_center_position()) * 0.012
		if db > _rotor[0]: _rotor = [db, _side(q)]


## A jet is heard before it is there, a missile faster than sound only afterwards. rate: how fast the battle runs.
func _passing(rate: float) -> void:
	var eye: Vector2 = b.cam.get_screen_center_position()
	if _past.size() > 300:
		for k: int in _past.keys():
			if _past[k] < b.now: _past.erase(k)
	for l: Battle.Shot in b.shots:
		var m := l.m
		if m.kind != 0 or not l.seen or _past.has(m.id): continue
		var r := b.pos(m.x, m.y) - eye
		if absf(r.x) > CLOSE or absf(r.y) > CLOSE: continue
		var v := b.pos(m.x - m.px, m.y - m.py) * Sim.TPS
		var on := r.dot(v) / maxf(1.0, v.length_squared())      # Seconds since it was closest.
		if m.type == "harpoon":
			if on > -0.85 * rate and on < 0.0:
				_past[m.id] = b.now + 99.0
				b.sound("whistle", eye + r, -10.0)
		elif on > 0.0:
			_past[m.id] = b.now + 99.0
			if on < 0.5: b.sound("scream", eye + r, -5.0)
	for p in b.sim.planes:
		if p.st != Sim.P.AIR and p.st != Sim.P.HOME or not p.alive or p.type in b.HELOS or _past.get(-p.id - 1, -1.0) > b.now: continue
		var look: Array = b.jet_looks.get(p.id, [])
		if look.is_empty() or look[2] < 0.4: continue
		var r := b.over_sea(p) - eye
		if absf(r.x) > 900.0 or absf(r.y) > 900.0: continue
		var v := b.pos(p.x - p.px, p.y - p.py) * Sim.TPS
		var ahead := -r.dot(v) / maxf(1.0, v.length_squared())
		if ahead > 0.0 and ahead < PEAK * rate and (r + v * ahead).length() < CLOSE:
			_past[-p.id - 1] = b.now + 12.0 * rate
			b.sound("jet", eye + r + v * ahead, -13.0)
