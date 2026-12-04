class_name Exhaust
## Motors and what they leave behind: flames and smoke of missiles, wakes of those low over the sea, vapour trails. Only for the eye.
## Everything is written once a tick and moves by itself, so a thousand missiles cost little.

enum { SMOKE, WAKE, VAPOUR, END }         ## END: smoke that fades towards its tip.
const BOOST := 1.7                        ## Seconds an anti-ship missile from a ship rides on its booster.
## How strong the flame is once it cruises, and how wide for its length. A turbojet hardly shows any.
const MOTOR := {
	"granit": [0.50, 0.12], "bazalt": [0.55, 0.11], "kh22": [1.05, 0.12], "moskit": [0.85, 0.12], "harpoon": [0.16, 0.08],
	"sm2": [1.0, 0.11], "sparrow": [0.9, 0.11], "s300f": [1.15, 0.12], "uragan": [1.0, 0.11], "kinzhal": [0.9, 0.12],
	"phoenix": [1.0, 0.13], "amraam": [0.75, 0.10], "aim7": [1.0, 0.11], "sidewinder": [0.95, 0.12], "r27": [1.0, 0.11], "r27t": [1.0, 0.11], "r73": [1.0, 0.13],
}
const FAST := ["moskit", "kh22", "granit", "bazalt"]      ## Faster than sound.

var b: Battle
var trails: Blasts.Pool                   ## In the air.
var wakes: Blasts.Pool                    ## On the water.
var motors: Flames                        ## Filled anew with every tick.
var when := 0.0                           ## In seconds of the battle: the start of this tick, where the pictures are now.
var span := 1                             ## Ticks for one piece of a trail. More when there are many,
var many := 0.0                           ## which are also thinner then, so that a salvo does not become a blanket. 0 to 1.
var _last := {}                           ## key: [place, time] for streaks of everything else.


func _init(battle: Battle) -> void:
	b = battle
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	trails = Blasts.Pool.new().setup(16384, q, preload("res://shaders/trail.gdshader"))
	wakes = Blasts.Pool.new().setup(4096, q, trails.material.shader)
	motors = Flames.new().setup(preload("res://shaders/exhaust.gdshader"), 256)
	for m: ShaderMaterial in [trails.material, wakes.material, motors.material]: m.set_shader_parameter("wisps", load("res://assets/fx/wisps.png"))


func mood(light: Color, night: float, wind: Vector2) -> void:
	for m: ShaderMaterial in [trails.material, wakes.material, motors.material]:
		m.set_shader_parameter("light", light)
		m.set_shader_parameter("night", night)
		m.set_shader_parameter("wind", wind)


func step() -> void:
	trails.advance(b.now)
	wakes.advance(b.now)
	trails.material.set_shader_parameter("clock", b.now)
	wakes.material.set_shader_parameter("clock", b.now)
	trails.material.set_shader_parameter("many", many)
	motors.material.set_shader_parameter("clock", b.now)
	motors.material.set_shader_parameter("part", b.alpha)
	motors.material.set_shader_parameter("far", maxf(1.0, 0.5 / b.cam.zoom.x))


## Before the missiles of a tick.
func tick() -> void:
	when += 1.0 / Sim.TPS
	if absf(when - b.now) > 0.12: when = b.now
	var n := b.sim.missiles.size()
	span = 1 if n < 110 else (2 if n < 300 else (3 if n < 600 else 5))
	many = lerpf(many, smoothstep(12.0, 110.0, n), 0.05)
	motors.clear()


## A piece of a streak, and when it was at both ends. before: the way the last piece went, so that they share an edge.
func add(pool: Blasts.Pool, what: int, from: Vector2, to: Vector2, t0: float, t1: float, width: float, secs: float, c: Color, seed_: float, before := INF) -> void:
	pool.add(0.0, secs + t1 - t0, Transform2D(from, to, Vector2(t0, t1)), c, secs, width, what + seed_, snappedf(before if before != INF else (to - from).angle(), 1.0 / 256.0))      # The card keeps 16 bits of it.


## The same for something that comes by again and again. key: any number of its own.
func streak(key: int, p: Vector2, width: float, secs: float, c: Color, what := SMOKE, every := 0.045, t := -1.0) -> void:
	if t < 0.0: t = b.now
	var o: Array = _last.get(key, [])
	if o.is_empty() or t - o[1] > 0.5 or t < o[1]:
		_last[key] = [p, t, INF]
	elif t - o[1] >= every and (p.distance_squared_to(o[0]) > width * width * 0.3 or t - o[1] > 0.4):
		add(wakes if what == WAKE else trails, what, o[0], p, o[1], t, width, secs, c, fposmod(key * 0.137, 0.97), o[2])
		o[2] = (p - o[0]).angle()
		o[0] = p
		o[1] = t
	if _last.size() > 500:
		for k: int in _last.keys():
			if b.now - _last[k][1] > 1.0: _last.erase(k)


func forget(key: int) -> void:
	_last.erase(key)


## One missile in one tick. was, at: where it is drawn at both ends of it. tail: where the smoke comes out at the first.
func missile(l: Battle.Shot, was: Vector2, at: Vector2) -> void:
	var m := l.m
	var t := b.sim.tick - m.lit
	if t < 0: return
	var look := l.look
	var motor: Array = MOTOR[m.type]
	var burns: bool = t < look[3] * Sim.TPS
	var boost: bool = m.kind == 0 and l.from < 0.0 and b.sim.tick - m.born < BOOST * Sim.TPS
	var power: float = motor[0] if burns else 0.0
	if boost: power = 1.5 if m.type != "harpoon" else 1.1
	elif m.kind == 1 and t < 8 and l.from < 0.0: power = 1.4
	var low := m.kind == 0 and l.h < 30.0 and not boost
	var fast: bool = m.kind == 0 and m.type in FAST
	var near := b.in_sight(at)
	if near:
		# Not a matrix here, see shaders/exhaust.gdshader.
		motors.put(motor[1] * (1.25 if boost else 1.0), Vector2(l.way, l.long), was, at, Color(look[5], power), 1.9 if fast and low else (1.5 if m.kind == 1 and l.from < 0.0 and t < 24 else 0.0), m.id * 0.37 - floorf(m.id * 0.37))
	if (m.id + b.sim.tick) % (span if near else maxi(6, span * 2)) and l.smoke != Vector2.INF: return      # Out of sight a few long pieces will do, for when somebody looks there.
	var tail := was - Vector2.from_angle(l.way) * l.long * 0.36
	var old := l.smoke
	var t0 := l.puffed
	l.smoke = tail
	l.puffed = when
	if old == Vector2.INF or when - t0 > 0.5:
		l.smoked = INF
		return
	var before := l.smoked
	l.smoked = (tail - old).angle()
	var seed_ := m.id * 0.137 - floorf(m.id * 0.137)
	var c: Color = look[0]
	var wide: float = look[1]
	var secs: float = look[2]
	if boost:
		wide *= 1.7
		secs += 1.6
		c = Color(0.95, 0.94, 0.92, 1.2)
	elif not burns: c.a *= 0.14
	elif m.kind == 1:
		c.a = minf(1.0, c.a * 1.35)
		secs = secs * 1.35 + 0.5
	else:
		c.a = minf(1.0, c.a * 1.3)
		secs *= 1.5
	if c.a > 0.04:
		add(trails, SMOKE, old, tail, t0, when, wide, secs, c, seed_, before)
		l.last = [wide, secs, c, seed_, (tail - old) / maxf(when - t0, 0.01)]
	if low and l.h < 20.0 and near:
		var sea := Vector2(0, l.was + 3.0)
		if l.wet < 0.0: l.wet = l.was
		add(wakes, WAKE, old + Vector2(0, l.wet + 3.0), tail + sea, t0, when, 46.0 if fast else 26.0, 1.9 if fast else 1.3, Color(0.88, 0.96, 1.0, (0.8 if fast else 0.5) * (1.0 - l.h / 20.0)), seed_, before)
		l.wet = l.was
		if b.pyro.z > 0.4 and span < 3: _spray(tail + sea, at - was, 1.0 if fast else 0.6)
	else: l.wet = -1.0


## It is gone, and its smoke ends softly.
func ended(l: Battle.Shot) -> void:
	if l.last.is_empty() or l.smoke == Vector2.INF or when - l.puffed > 1.0: return
	var v: Vector2 = l.last[4]
	var secs: float = clampf(l.last[0] * 1.8 / maxf(v.length(), 1.0), 0.02, 0.3)
	add(trails, END, l.smoke, l.smoke + v * secs, l.puffed, l.puffed + secs, l.last[0], l.last[1], l.last[2], l.last[3], l.smoked)


## What it tears out of the sea.
func _spray(p: Vector2, v: Vector2, much: float) -> void:
	var side := v.normalized().orthogonal() * (1.0 if randf() < 0.5 else -1.0)
	if randf() < much: b.pyro.puff(p + side * 5.0, randf_range(15, 30) * much, randf_range(0.5, 0.9), Color(0.90, 0.97, 1.0, 0.5), v * 2.5 + side * randf_range(8, 34) - Vector2(0, randf_range(12, 42)), 0.25, 0.0, 0.3)
	if b.pyro.z > 0.7:
		for k in 2: b.pyro.water(p + side * randf() * 6.0, v * 5.0 + side * randf_range(5, 50) - Vector2(0, randf_range(20, 80)) * much)
