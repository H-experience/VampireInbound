extends RefCounted
## Part of run_tests: ships and submarines at the surface keep clear of wrecks and of each other, and still get where they should be.

const U := Sim.U
var t            ## The tests, for check() and duel().


## Water between two hulls in map units, each of them a line as long as the ship with her beam around it. Below zero they touch.
static func gap(ax: int, ay: int, adir: int, ahalf: int, abeam: int, bx: int, by: int, bdir: int, bhalf: int, bbeam: int) -> float:
	var a := Vector2(ax, ay)
	var b := Vector2(bx, by)
	var u := Vector2.from_angle(adir * TAU / 1024.0) * (ahalf - abeam)
	var v := Vector2.from_angle(bdir * TAU / 1024.0) * (bhalf - bbeam)
	var p := Geometry2D.get_closest_points_between_segments(a - u, a + u, b - v, b + v)
	return (p[0].distance_to(p[1]) - abeam - bbeam) / U


## Lets a battle run and looks at all ships all the time. hulks: what lies there, as [x, y, dir, half, beam, until]
func sail(s: Sim, ticks: int, hulks: Array, out: Dictionary) -> void:
	for k in ticks:
		s.step()
		s.events.clear()
		_boats(s, hulks, out)
		for i in s.ships.size():
			var o := s.ships[i]
			if not o.alive:
				continue
			for h: Array in hulks:
				if s.tick < h[5]:
					var g := gap(o.x, o.y, o.dir, o.half, o.beam, h[0], h[1], h[2], h[3], h[4])
					if g < out.get("hulk", 99.0):
						out.hulk = g
						out.hulk_at = "%s %d at %.1f s" % [o.name, o.slot, s.tick / 20.0]
			for j in range(i + 1, s.ships.size()):
				var q := s.ships[j]
				if q.alive and absi(q.x - o.x) < 5 * U and absi(q.y - o.y) < 5 * U:
					var g := gap(o.x, o.y, o.dir, o.half, o.beam, q.x, q.y, q.dir, q.half, q.beam)
					if g < out.get("ship", 99.0):
						out.ship = g
						out.ship_at = "%s %d and %s %d at %.1f s" % [o.name, o.slot, q.name, q.slot, s.tick / 20.0]


## Submarines that can be seen at the surface must not touch anything either. They come up slowly, see Depths.Boat.deep.
func _boats(s: Sim, hulks: Array, out: Dictionary) -> void:
	for b in s.subs:
		if not b.up or not b.alive:
			out[b.id] = s.tick
			continue
		var seen: bool = s.tick - int(out.get(b.id, 0)) > 2 * Sim.TPS
		var all := hulks.filter(func(h: Array) -> bool: return s.tick < h[5])
		for o: Sim.Ship in s.ships + s.subs:
			if o != b and o.alive and (not o is Sim.Sub or (o as Sim.Sub).up):
				all.append([o.x, o.y, o.dir, o.half, o.beam, 0, "%s and %s" % [b.name, o.name]])
		for h: Array in all:
			var g := gap(b.x, b.y, b.dir, b.half, b.beam, h[0], h[1], h[2], h[3], h[4])
			if g < out.get("boat" if seen else "rising", 99.0):
				out["boat" if seen else "rising"] = g
				out["boat_at" if seen else "rising_at"] = "%s at %.1f s" % [h[6] if h.size() > 6 else b.name + " and a wreck", s.tick / 20.0]


static func there(o: Sim.Ship) -> bool:
	return o.speed < 15 and absi(o.gx - o.x) + absi(o.gy - o.y) < U and absi(o.gx - o.post_x) + absi(o.gy - o.post_y) < 9 * U


static func arrived(f: Sim.Fleet) -> bool:
	return f.ships.all(there)


## A battle with nothing but ships that don't shoot.
func calm(seed_: int) -> Sim:
	var s: Sim = t.duel(seed_)
	for p in s.planes: p.alive = false
	for f in s.fleets:
		f.planes.clear()
		f.subs.clear()
	s.planes.clear()
	s.subs.clear()
	for o in s.ships: quiet(o)
	return s


static func quiet(o: Sim.Ship) -> void:
	o.sams.clear()
	o.gun = []
	o.ciws = 0


## Sinks a ship on the spot.
func hulk(s: Sim, o: Sim.Ship, x: int, y: int, dir: int) -> Array:
	o.x = x; o.y = y; o.dir = dir
	o.hull.fate = Hull.Fate.SUNK
	s._fate(o)
	return [x, y, dir, o.half, o.beam, s.wrecks[-1][3]]


func run(tests) -> void:
	t = tests
	print("Keeping clear")
	for n: int in [0, 1]:
		t.check(Helm.FLOATS[n] >= Sinking.longest(n == 1) * Sim.TPS, "a wreck is in the way as long as it can be seen (%.1f s)" % Sinking.longest(n == 1))
	_wrecks()
	_escort()
	_same_place()
	_corner()
	_traffic()
	_surfaced()


## A fleet on its way has three wrecks in front of it.
func _wrecks() -> void:
	for side in 2:
		var s := calm(40)
		var f := s.fleets[side]
		var foe := s.fleets[1 - side]
		for i in 3: s._add_ship(foe, "kirov", 0, 0, 4 + i)
		for o in foe.ships:
			o.x = s.fleets[1 - side].hx
			o.y = (4 + 8 * o.slot) * U
		var to := Sim.W / 2 - 12 * U * f.face
		s.order(side, {"t": "marker", "x": to, "y": 30 * U})
		sail(s, 40, [], {})
		var hulks := []
		for i in 3:
			hulks.append(hulk(s, foe.ships[-1 - i], f.carrier.x + (9 + 4 * i) * U * f.face, (30 + [0, 5, -4][i]) * U, 256 * i + 200))
		for w: Array in s.wrecks: w[3] += 9000     # For good, so that they have to get around them.
		for h: Array in hulks: h[5] += 9000
		var out := {}
		sail(s, 110 * Sim.TPS, hulks, out)
		t.check(out.hulk > 0.2 and out.ship > 0.2, "%s passes three wrecks (%.2f from them, %.2f from each other, %s)" % [f.nation, out.hulk, out.ship, out.ship_at])
		t.check(arrived(f) and absi(f.carrier.x - to) < U, "and everybody arrives")
		s.dispose()


## One goes down in the middle of the formation, and the carrier has to pass her.
func _escort() -> void:
	var s := calm(41)
	var f := s.fleets[0]
	s.order(0, {"t": "marker", "x": 40 * U, "y": 30 * U})
	sail(s, 600, [], {})
	var lead := f.ships[1]
	var h := hulk(s, lead, lead.x, lead.y, lead.dir)
	var out := {}
	sail(s, 600, [h], out)
	s.order(0, {"t": "marker", "x": 16 * U, "y": 33 * U})
	sail(s, 900, [h], out)
	t.check(out.hulk > 0.1 and out.ship > 0.1, "an escort sinks ahead of the carrier (%.2f, %.2f, %s)" % [out.hulk, out.ship, out.ship_at])
	sail(s, 1000, [], out)
	t.check(arrived(f), "and the rest sails on")
	s.dispose()


func _same_place() -> void:
	var s := calm(42)
	s.order(0, {"t": "marker", "x": 50 * U, "y": 30 * U})
	s.order(1, {"t": "marker", "x": 51 * U, "y": 30 * U})
	var out := {}
	sail(s, 4600, [], out)
	t.check(out.ship > 0.0, "two fleets meet in the same place (%.2f, %s)" % [out.ship, out.ship_at])
	t.check(arrived(s.fleets[0]) and arrived(s.fleets[1]), "and come to rest")
	s.dispose()


## Where the formation does not fit.
func _corner() -> void:
	var s := calm(43)
	s.order(0, {"t": "marker", "x": 4 * U, "y": 4 * U})
	var out := {}
	sail(s, 4000, [], out)
	t.check(out.ship > 0.0 and arrived(s.fleets[0]), "a fleet in a corner of the map (%.2f, %s)" % [out.ship, out.ship_at])
	s.dispose()


## Two big fleets.
func traffic(n: int) -> Sim:
	var s := calm(60 + n)
	for f in s.fleets:
		for i in 4:
			quiet(s._add_ship(f, Data.NATIONS[f.nation].escorts[i % 2], f.hx - (6 + i) * U * f.face, (10 + 13 * i) * U, 3 + i))
	return s


## New orders, and somebody sinks, stops or can't steer.
func stir(s: Sim, k: int, hulks: Array) -> void:
	for f in s.fleets:
		s.order(f.id, {"t": "marker", "x": (30 + s.rnd(40)) * U, "y": (8 + s.rnd(44)) * U})
	var o := s.ships[s.rnd(s.ships.size())]
	if o.slot >= 0 and o.alive and k % 3 == 2:
		hulks.append(hulk(s, o, o.x, o.y, o.dir))
	elif o.alive and k % 3 == 0:
		for p in o.hull.parts:
			if p.kind == ("rudder" if k % 2 else "engine"): p.broken = 1000


func _traffic() -> void:
	var out := {}
	var jam := ""
	var prints := []
	for n: int in [0, 1, 2, 3, 4, 4]:       # The last battle twice.
		var s := traffic(n)
		var hulks := []
		for k in 14:
			stir(s, k, hulks)
			sail(s, 400, hulks, out)
		for o in s.ships:
			for p in o.hull.parts: p.broken = 0; p.wreck = false
		sail(s, 4000, [], out)      # It can be 130 seconds from one end to the other.
		for o in s.ships:
			if not there(o): jam += " %d/%s %d" % [n, o.name, o.slot]
		prints.append(s.fingerprint())
		s.dispose()
	t.check(out.hulk > 0.0, "a lot of traffic: nobody touches a wreck (%.2f, %s)" % [out.hulk, out.hulk_at])
	t.check(out.ship > 0.0, "nor each other (%.2f, %s)" % [out.ship, out.ship_at])
	t.check(jam == "", "and in the end everybody is where she should be" + jam)
	t.check(prints[4] == prints[5] and prints[3] != prints[4], "twice the same when it starts the same")


## Puts a submarine there, so badly damaged that it has to come up, and with a crew that gets nowhere.
func hurt_boat(s: Sim, side: int, x: int, y: int, dir: int) -> Sim.Sub:
	var b := s._add_sub(s.fleets[side], "losangeles" if side == 0 else "oscar", x, y)
	b.dir = dir
	keep_up(b)
	return b


func keep_up(b: Sim.Sub) -> void:
	for i in b.hull.n: b.hull.water[i] = Hull.FULL * b.hull.sinks / 100 * 45 / 100
	b.hull.hands = 0
	b.hull.crew = 1000
	for p in b.hull.parts: p.broken = 0; p.wreck = false


func _surfaced() -> void:
	# In the way of everybody: in front of a fleet under way, under its ships, across the bow of the carrier.
	var out := {}
	var slow := ""
	var most := 0
	for k in 12:
		var s := calm(70 + k)
		var f := s.fleets[k % 2]
		for o in f.ships: o.x += 18 * U * f.face      # Home is far away.
		s.order(f.id, {"t": "marker", "x": f.carrier.x + 34 * U * f.face, "y": (22 + 2 * k) * U})
		sail(s, 200 + 30 * k, [], {})
		var over: Sim.Ship = f.ships[k % f.ships.size()]
		var on: int = [0, 3, 6][k % 3]
		var b := hurt_boat(s, (k / 2) % 2, over.x + on * U / 2 * f.face, over.y + (k % 5 - 2) * U / 3, over.dir + 85 * k & 1023)
		var t0 := s.tick
		while s.tick - t0 < 100 * Sim.TPS:
			keep_up(b)
			sail(s, Sim.TPS, [], out)
			if not b.up and s.tick - t0 > 10 * Sim.TPS: slow += " %d" % k
			most = maxi(most, b.rise)
		s.dispose()
	t.check(out.boat > 0.0 and out.rising > -0.25, "a submarine comes up in a formation and touches nobody (%.2f, %s; %.2f when it is just coming up, %s)" % [out.boat, out.boat_at, out.rising, out.rising_at])
	t.check(slow == "" and most <= Deep.WAIT, "it finds a place for that in time (%d s)%s" % [most, slow])
	t.check(out.ship > 0.0, "and the ships around it keep clear of each other (%.2f, %s)" % [out.ship, out.ship_at])
	# Home past wrecks and a fleet that lies still.
	for side in 2:
		var s := calm(90)
		var f := s.fleets[side]
		var hulks := []
		for i in 3: s._add_ship(s.fleets[1 - side], "slava", 0, 0, 4 + i)
		sail(s, 40, [], {})
		var b := hurt_boat(s, side, f.hx + 40 * U * f.face, f.hy, 0)
		for i in 3: hulks.append(hulk(s, s.fleets[1 - side].ships[-1 - i], f.hx + (34 - 4 * i) * U * f.face, f.hy + (i - 1) * U, 300 * i))
		for w: Array in s.wrecks: w[3] += 9000
		for h: Array in hulks: h[5] += 9000
		var way := {}
		for k in 190:
			keep_up(b)
			sail(s, Sim.TPS, hulks, way)
		t.check(way.boat > 0.1 and absi(b.gx - b.x) + absi(b.gy - b.y) < U and absi(b.x - f.hx) < 9 * U, "%s gets home around wrecks (%.2f, %s)" % [b.name, way.boat, way.boat_at])
		s.dispose()
	# Under water it still passes below everybody.
	var s := calm(95)
	var f := s.fleets[0]
	sail(s, 400, [], {})
	var b := s._add_sub(f, "losangeles", f.hx + 12 * U, 0)
	b.y = f.hy + (b.id % 5 - 2) * 4 * U
	f.carrier.x = f.hx + 6 * U
	f.carrier.y = b.y
	s.order(0, {"t": "marker", "x": f.carrier.x, "y": f.carrier.y})
	b.wound = true
	b.hull.parts[0].broken = 900
	b.hull.hands = 0
	var off := 0
	var under := false
	for k in 900:
		s.step()
		s.events.clear()
		if b.up: off = 99 * U
		off = maxi(off, absi(b.push_x) + absi(b.push_y) + absi(b.veer))
		under = under or gap(b.x, b.y, b.dir, b.half, b.beam, f.carrier.x, f.carrier.y, f.carrier.dir, f.carrier.half, f.carrier.beam) < 0.0
	t.check(under and off == 0, "a submerged one passes below (%d)" % off)
	s.dispose()
