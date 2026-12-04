class_name Helm
extends RefCounted
## Who sails where: the formation, and keeping clear of wrecks and of each other. Works on the battle it is given and keeps nothing itself.
## Everything in the way is a circle as wide as it is long. It covers some of the courses a ship could take; she takes the free one closest to the way to her goal.
## Submarines that are under water pass below everybody. One that had to come up keeps clear like a ship.

const U := Sim.U
const ROOM := U * 2 / 5          ## Water left between two hulls.
const EVERY := 4                 ## Ticks between two looks around.
const AHEAD := 25 * Sim.TPS      ## How far ahead the courses of others are followed,
const APART := U * 6 / 10      ## Closer than this they push each other away.
const SOON := 8 * Sim.TPS        ## also of those who should keep clear of her,
const SIGHT := 9 * U             ## and how close something that lies still has to be.
const FAR := 16 * U              ## Others further away than this don't matter.
const FLOATS := [29 * Sim.TPS, 41 * Sim.TPS]      ## How long a wreck can be seen, escorts and carriers. See Sinking.SCRIPT.
const RISE := U * 4 / 10         ## Water a submarine wants around it to come up.
const RISES := 4 * Sim.TPS       ## A submarine that is lost at the surface takes a little longer.


## What is left of a ship, until the sea has closed over it.
static func wreck(sim: Sim, s: Sim.Ship) -> void:
	sim.wrecks.append([s.x, s.y, s.half * 11 / 10, sim.tick + int(FLOATS[int(s.slot < 0)]) + (RISES if s is Sim.Sub else 0), s.dir, s.beam])


static func look(sim: Sim) -> void:
	if sim.tick % EVERY != 0:
		return
	if not sim.wrecks.is_empty():
		sim.wrecks = sim.wrecks.filter(func(w: Array) -> bool: return w[3] > sim.tick)
	for s in sim.ships:
		if s.alive:
			_goal(sim, s)
			_pace(s, maxi(s.want, s.speed))
	for s: Sim.Sub in sim.subs:
		if s.up and s.alive:
			_pace(s, maxi(s.want, s.speed))
	for s in sim.ships:
		if s.alive:
			_around(sim, s)
	for s: Sim.Sub in sim.subs:
		if s.up and s.alive:
			_around(sim, s)
		elif s.rise and s.alive:
			s.push_x = 0
			s.push_y = 0
			_beside(sim, s)


## A boat that wants to come up first moves out from below whatever floats there. Is there room above it now?
static func room(sim: Sim, s: Sim.Sub) -> bool:
	for w: Array in sim.wrecks:
		if _gap(s, int(w[0]) - s.x, int(w[1]) - s.y, w[4], w[2], w[5]).z < RISE:
			return false
	for o in sim.ships:
		if o.alive and _gap(s, o.x - s.x, o.y - s.y, o.dir, o.half, o.beam).z < RISE:
			return false
	for o: Sim.Sub in sim.subs:
		if o.up and o != s and o.alive and _gap(s, o.x - s.x, o.y - s.y, o.dir, o.half, o.beam).z < RISE:
			return false
	return true


static func _beside(sim: Sim, s: Sim.Sub) -> void:
	for w: Array in sim.wrecks:
		_nudge(s, int(w[0]) - s.x, int(w[1]) - s.y, w[4], w[2], w[5])
	for o in sim.ships:
		if o.alive:
			_nudge(s, o.x - s.x, o.y - s.y, o.dir, o.half, o.beam)
	for o: Sim.Sub in sim.subs:
		if o.up and o != s and o.alive:
			_nudge(s, o.x - s.x, o.y - s.y, o.dir, o.half, o.beam)


static func _pace(s: Sim.Ship, v: int) -> void:
	var dir := (s.course if s.hull.works("rudder") > 0 else s.dir) & 1023
	s.vx = IMath.COS[dir] * v / IMath.ONE
	s.vy = IMath.SIN[dir] * v / IMath.ONE


## Her place in the formation, or next to it if something lies there.
static func _goal(sim: Sim, s: Sim.Ship) -> void:
	var f := s.fleet
	var gx := f.mx
	var gy := f.my
	if f.stance == Sim.Stance.BACK:
		gx = f.hx
		gy = f.hy
	if s.slot >= 0:
		gx += Sim.SLOTS[s.slot][0] * U * f.face
		gy += Sim.SLOTS[s.slot][1] * U
	berth(sim, s, clampi(gx, 2 * U, Sim.W - 2 * U), clampi(gy, 2 * U, Sim.H - 2 * U))


## Sends her there, or next to it.
static func berth(sim: Sim, s: Sim.Ship, gx: int, gy: int) -> void:
	var same := gx == s.post_x and gy == s.post_y
	s.post_x = gx
	s.post_y = gy
	if _clear(sim, s, gx, gy, 0 if not same or s.gx != gx or s.gy != gy else U / 2):
		s.gx = gx
		s.gy = gy
		return
	if same and (s.gx != gx or s.gy != gy) and _clear(sim, s, s.gx, s.gy, U / 2):
		return
	# As close to it as possible, on her side if there is a choice.
	var a := IMath.angle(s.x - gx, s.y - gy)
	for r in range(1, 13):
		for k in 16:
			var c := (a + (k + 1) / 2 * (64 if k % 2 else -64)) & 1023
			var x := gx + IMath.COS[c] * (r * U) / IMath.ONE
			var y := gy + IMath.SIN[c] * (r * U) / IMath.ONE
			if x >= 2 * U and x <= Sim.W - 2 * U and y >= 2 * U and y <= Sim.H - 2 * U and _clear(sim, s, x, y, 0):
				s.gx = x
				s.gy = y
				return
	s.gx = gx
	s.gy = gy


## Could she lie there, whichever way she points? Ships on their way somewhere don't count. less: for who lies there already.
static func _clear(sim: Sim, s: Sim.Ship, x: int, y: int, less: int) -> bool:
	var own := s.half + s.beam + ROOM - less
	for w: Array in sim.wrecks:
		if _near(int(w[0]) - x, int(w[1]) - y, int(w[2]) + own):
			return false
	for o in sim.ships:
		if o.want < 40 and absi(o.x - x) < o.half + own and o != s and o.alive and _near(o.x - x, o.y - y, o.half + own) and not _yields(o, s):
			return false
	for o: Sim.Sub in sim.subs:
		if o.up and o.want < 40 and o != s and o.alive and _near(o.x - x, o.y - y, o.half + own) and not _yields(o, s):
			return false
	return true


static func _near(dx: int, dy: int, r: int) -> bool:
	return absi(dx) < r and absi(dy) < r and dx * dx + dy * dy < r * r


## In a fleet the ones further back in the list keep clear: escorts of the carrier, new ships of old ones, and submarines of everybody. Whoever can't, doesn't.
static func _yields(o: Sim.Ship, to: Sim.Ship) -> bool:
	return o.fleet == to.fleet and o.slot > to.slot and o.hull.works("rudder") > 0 and o.hull.works("engine") > 0


## Finds the free course closest to the one she wants.
static func _around(sim: Sim, s: Sim.Ship) -> void:
	var dx := s.gx - s.x
	var dy := s.gy - s.y
	var d := IMath.dist(dx, dy)
	var a := IMath.angle(dx, dy)
	var mid := PackedInt64Array()        ## Courses that are taken: the middle, seen from hers, and how far to both sides.
	var wide := PackedInt64Array()
	s.brake = false
	s.push_x = 0
	s.push_y = 0
	s.tight = false
	for w: Array in sim.wrecks:
		_nudge(s, int(w[0]) - s.x, int(w[1]) - s.y, w[4], w[2], w[5])
		_still(s, w[0], w[1], int(w[2]) + s.half / 3 + ROOM, a, d, mid, wide)
	var x := s.x
	var y := s.y
	var mine := maxi(s.want, 30)
	var ux := IMath.COS[a] * mine / IMath.ONE
	var uy := IMath.SIN[a] * mine / IMath.ONE
	var c := (a + s.veer) & 1023         ## The course she is on.
	var cx := IMath.COS[c] * mine / IMath.ONE
	var cy := IMath.SIN[c] * mine / IMath.ONE
	for o in sim.ships:
		var px := o.x - x
		var py := o.y - y
		if absi(px) > FAR or absi(py) > FAR or o == s or not o.alive:
			continue
		var near := s.half + o.half + APART
		if absi(px) <= near and absi(py) <= near:
			_nudge(s, px, py, o.dir, o.half, o.beam)
		elif px * (o.vx - ux) + py * (o.vy - uy) >= 0 and px * (o.vx - cx) + py * (o.vy - cy) >= 0 and (o.want >= 20 or o.speed >= 40):
			continue                       # They move apart.
		_moving(s, o, SOON if o.want >= 40 and _yields(o, s) else AHEAD, a, d, mid, wide)
	for o: Sim.Sub in sim.subs:
		if o.up and o.alive and o != s and absi(o.x - x) <= FAR and absi(o.y - y) <= FAR:
			_nudge(s, o.x - x, o.y - y, o.dir, o.half, o.beam)
			_moving(s, o, SOON if o.want >= 40 and _yields(o, s) else AHEAD, a, d, mid, wide)
	s.late = maxi(0, s.late + (EVERY if s.veer and s.want else -2 * EVERY))
	if mid.is_empty():
		s.veer = 0
		return
	var right := _free(mid, wide, 1)
	var left := _free(mid, wide, -1)
	# Once she has chosen a side she stays with it, or she would go back and forth in front of a long row. Not off the map, though.
	var r := right - (300 if s.veer > 0 else 0) + (600 if _outside(s, a + right) else 0)
	var l := -left - (300 if s.veer < 0 else 0) + (600 if _outside(s, a + left) else 0)
	s.veer = right if r <= l else left
	if absi(s.veer) > 480:       # Nowhere to go, so wait until there is.
		s.veer = 0
		s.brake = true


static func _outside(s: Sim.Ship, dir: int) -> bool:
	var x := s.x + IMath.COS[dir & 1023] * (3 * U) / IMath.ONE
	var y := s.y + IMath.SIN[dir & 1023] * (3 * U) / IMath.ONE
	return x < U or y < U or x > Sim.W - U or y > Sim.H - U


static func _free(mid: PackedInt64Array, wide: PackedInt64Array, way: int) -> int:
	var c := 0
	var again := true
	while again and absi(c) < 480:
		again = false
		for i in mid.size():
			var off := ((c - mid[i] + 512) & 1023) - 512
			if absi(off) < wide[i]:
				c += way * (wide[i] - way * off)
				again = true
	return c


## The last resort: hulls that come too close drift apart sideways. p is where the other one is, seen from her.
static func _nudge(s: Sim.Ship, px: int, py: int, dir: int, half: int, beam: int) -> void:
	var g := _gap(s, px, py, dir, half, beam)
	if g.z >= APART:
		return
	var d := maxi(1, IMath.dist(g.x, g.y))
	s.tight = true
	var f := clampi((APART - g.z) / 20, 0, 200)
	s.push_x -= g.x * f / d
	s.push_y -= g.y * f / d


## The water between her and another hull (z), and the way to the other one where they are closest (x, y).
static func _gap(s: Sim.Ship, px: int, py: int, dir: int, half: int, beam: int) -> Vector3i:
	var near := s.half + half + APART
	if absi(px) > near or absi(py) > near:
		return Vector3i(px, py, APART)
	var c := IMath.COS[s.dir]
	var n := IMath.SIN[s.dir]
	var h := s.half - s.beam
	var oc := IMath.COS[dir]
	var on := IMath.SIN[dir]
	var oh := half - beam
	var off := (on * px - oc * py) / IMath.ONE         ## How far she is from the keel line of the other one, and on which side.
	var turned := (c * on - n * oc) / IMath.ONE
	var best := 1 << 40
	var bx := 0
	var by := 0
	for e: int in [-1, 1]:
		# From her bow and stern to the other hull, and the other way round.
		var x := px - c * h / IMath.ONE * e
		var y := py - n * h / IMath.ONE * e
		var on_it := clampi(-(x * oc + y * on) / IMath.ONE, -oh, oh)
		x += oc * on_it / IMath.ONE
		y += on * on_it / IMath.ONE
		if x * x + y * y < best:
			best = x * x + y * y
			bx = x
			by = y
		x = px + oc * oh / IMath.ONE * e
		y = py + on * oh / IMath.ONE * e
		on_it = clampi((x * c + y * n) / IMath.ONE, -h, h)
		x -= c * on_it / IMath.ONE
		y -= n * on_it / IMath.ONE
		if x * x + y * y < best:
			best = x * x + y * y
			bx = x
			by = y
	var d := IMath.dist(bx, by)
	if d < U / 10 or absi(off) < absi(turned * h / IMath.ONE) and absi((c * py - n * px) / IMath.ONE) < absi(turned * oh / IMath.ONE):
		# One on top of the other. The way out is straight away from the other keel.
		var out := -1 if off >= 0 else 1
		return Vector3i(-on * out, oc * out, -s.beam - beam)
	return Vector3i(bx, by, d - s.beam - beam)


static func _moving(s: Sim.Ship, o: Sim.Ship, ahead: int, a: int, d: int, mid: PackedInt64Array, wide: PackedInt64Array) -> void:
	var px := o.x - s.x
	var py := o.y - s.y
	var r := (o.half + s.half / 2 + ROOM) * (100 - clampi((s.late - 30 * Sim.TPS) / 12, 0, 45)) / 100
	if o.want < 20 and o.speed < 40:
		_still(s, o.x, o.y, r, a, d, mid, wide)
		return
	var vx := o.vx
	var vy := o.vy
	var mine := maxi(s.want, 30)
	for k in (2 if s.veer else 1):
		var c := a + s.veer * k
		var wx := vx - IMath.COS[c & 1023] * mine / IMath.ONE
		var wy := vy - IMath.SIN[c & 1023] * mine / IMath.ONE
		var closing := -(px * wx + py * wy)
		var ww := wx * wx + wy * wy
		if closing <= 0 or ww < 100:
			continue
		if px * px + py * py <= r * r:
			mid.append(((IMath.angle(px, py) - a + 512) & 1023) - 512)
			wide.append(150 + (r - IMath.dist(px, py)) * 250 / r)
			return
		var t := closing / ww
		if t > ahead or t * mine > d + U:
			continue
		var mx := px + wx * t
		var my := py + wy * t
		if mx * mx + my * my > r * r:
			continue
		var qx := px + vx * t
		var qy := py + vy * t
		var dd := IMath.dist(qx, qy)
		mid.append(((IMath.angle(qx, qy) - a + 512) & 1023) - 512)
		wide.append(220 if dd <= r else IMath.angle(int(sqrt(float(dd * dd - r * r))), r) + 4)
		return


static func _still(s: Sim.Ship, x: int, y: int, r: int, a: int, d: int, mid: PackedInt64Array, wide: PackedInt64Array) -> void:
	var dx := x - s.x
	var dy := y - s.y
	if absi(dx) > SIGHT or absi(dy) > SIGHT:
		return
	var dd := IMath.dist(dx, dy)
	var to := IMath.angle(dx, dy)
	var way := 0                          ## How far she can go past it before she is next to it.
	var w := 256 + (r - dd) * 100 / r     ## Too close already: away from here.
	if dd > r:
		way = int(sqrt(float(dd * dd - r * r)))
		w = IMath.angle(way, r) + 4
	if absi(((s.dir - to + 512) & 1023) - 512) < w - 8 and dd < r + 3 * U / 2 and (d > way or s.hull.works("rudder") == 0):
		s.brake = true
	if d > way:
		mid.append(((to - a + 512) & 1023) - 512)
		wide.append(w)


## One tick of sailing.
static func sail(sim: Sim, s: Sim.Ship) -> void:
	var f := s.fleet
	var dx := s.gx - s.x
	var dy := s.gy - s.y
	var want := 0
	if absi(dx) + absi(dy) > 6000:
		var d := IMath.dist(dx, dy)
		want = Sim.SHIP_SPEED if d > 2 * U else Sim.SHIP_SPEED * d / (2 * U) + 10
		# Escorts that are far from the carrier hurry up.
		if s.slot >= 0 and IMath.dist(s.x - f.carrier.x, s.y - f.carrier.y) > 13 * U:
			want = want * 5 / 2
		want = want * s.hull.works("engine") / 100
		if s.hull.flooded() > 40:
			want = want * 2 / 3
		s.want = want
		s.course = (IMath.angle(dx, dy) + s.veer) & 1023
		if s.hull.works("rudder") > 0:
			s.dir = IMath.turn(s.dir, s.course, 1 if s.tight else 3)      # Her stern swings out when she turns.
			if s.brake:
				want = want / 3
		else:                   # Circles until the steering gear is repaired, and stops when something is in the way.
			s.dir = (s.dir + int(sim.tick % 3 == 0)) & 1023
			want = 0 if s.brake else want / 2
			s.want = want
		if absi(((s.course - s.dir + 512) & 1023) - 512) > 128:
			want = want / 3
	else:
		s.want = 0
	s.speed += clampi(want - s.speed, -4, 4)
	s.x += IMath.COS[s.dir] * s.speed / IMath.ONE + s.push_x
	s.y += IMath.SIN[s.dir] * s.speed / IMath.ONE + s.push_y
