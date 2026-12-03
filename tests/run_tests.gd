extends Node
## godot --headless res://tests/run_tests.tscn                  quick checks
## godot --headless res://tests/run_tests.tscn -- --bots=20     AI battles for balance
## godot --headless res://tests/run_tests.tscn -- --load        how many missiles it can handle

var _fails := 0


func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("bots"):
		_bots(int(args.bots), args.get("a", "normal"), args.get("b", "normal"), int(args.get("from", 0)))
	elif args.has("load"):
		_load()
	else:
		_checks()
	get_tree().quit(1 if _fails else 0)


func check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_fails += 1


static func duel(seed_: int) -> Sim:
	return Sim.new([{"team": 0, "nation": "usa"}, {"team": 1, "nation": "russia"}], seed_)


func _run(seed_: int, ticks: int) -> Sim:
	var sim := duel(seed_)
	var ai := [Admiral.new(sim, 0, "hard", seed_), Admiral.new(sim, 1, "hard", seed_)]
	for i in ticks:
		for a: Admiral in ai:
			a.step()
		sim.step()
		sim.events.clear()
	return sim


func _checks() -> void:
	print("Same orders, same battle")
	var a := _run(5, 6000)
	var b := _run(5, 6000)
	check(a.fingerprint() == b.fingerprint(), "two runs match after five minutes")
	var c := duel(5)
	var i := 0
	while c.tick < 6000:
		while i < a.log.size() and a.log[i][0] == c.tick + 1:
			c.order(a.log[i][1], a.log[i][2])
			i += 1
		c.step()
		c.events.clear()
	check(c.fingerprint() == a.fingerprint(), "replaying only the recorded orders gives the same battle")
	check(_run(6, 6000).fingerprint() != a.fingerprint(), "another seed gives another battle")

	print("Deck")
	var d := duel(1)
	d.order(0, {"t": "air", "scout": 20, "defend": 80})
	var longest := {}
	var stuck := ""
	for t in 8000:
		d.step()
		d.events.clear()
		for p in d.planes:
			var k := [p.id, p.st]
			if longest.get(p.id, [0, -1])[1] != p.st:
				longest[p.id] = [t, p.st]
			elif p.st in [Sim.P.QUEUED, Sim.P.CAT, Sim.P.HOME, Sim.P.TRAP, Sim.P.REARM] and t - longest[p.id][0] > 2400:
				stuck = "%s in state %d" % [p.type, p.st]
	check(stuck == "", "no jet gets stuck " + stuck)

	print("Strike")
	var s := duel(2)
	var kirov := s.fleets[1].ships[1]
	var tico := s.fleets[0].ships[1]
	check(s.plan_strike(s.fleets[1], tico, 100).n == 0, "an unseen ship can't be attacked")
	tico.seen = 0; tico.lx = tico.x; tico.ly = tico.y
	s.fleets[1].carrier.x -= 20 * Sim.U
	kirov.x -= 20 * Sim.U
	var plan := s.plan_strike(s.fleets[1], tico, 100)
	check(plan.n == 32, "all 32 Granits are in the plan (%d)" % plan.n)
	s.order(1, {"t": "strike", "target": tico.id, "pct": 100})
	var most := 0
	var hits := []
	var stopped := 0
	var shots := 0
	for t in 1600:
		tico.seen = s.tick
		s.step()
		for e: Array in s.events:
			if e[0] == "hit": hits.append(s.tick)
			if e[0] == "stopped": stopped += 1
			if e[0] == "sam": shots += 1
		s.events.clear()
		most = maxi(most, s.missiles.filter(func(m: Sim.Missile) -> bool: return m.type == "granit").size())
	check(most >= 24, "they are in the air together (%d)" % most)
	check(hits.is_empty() or hits[-1] - hits[0] < 12 * Sim.TPS, "they arrive together")
	check(hits.size() + stopped > 0, "32 Granits: %d hits, %d stopped with %d SAMs" % [hits.size(), stopped, shots])

	print("Teams")
	var players := []
	for n in 16:
		players.append({"team": n % 2, "nation": ["usa", "russia"][(n / 2 + n) % 2]})
	var big := Sim.new(players, 3)
	for t in 200:
		big.step()
		big.events.clear()
	check(big.fleets.size() == 16, "8 against 8 starts")
	print("All good" if _fails == 0 else "%d failed" % _fails)


func _bots(n: int, la: String, lb: String, from: int) -> void:
	var wins := [0, 0, 0]
	var mins := 0.0
	var sums := [{}, {}]
	var slow := 0.0
	for g in range(from, from + n):
		var sim := duel(100 + g)
		var ai := []
		if la != "passive": ai.append(Admiral.new(sim, 0, la, g))
		if lb != "passive": ai.append(Admiral.new(sim, 1, lb, g))
		while sim.winner < 0 and sim.tick < 40 * 60 * Sim.TPS:
			for a: Admiral in ai:
				a.step()
			var t0 := Time.get_ticks_usec()
			sim.step()
			slow = maxf(slow, (Time.get_ticks_usec() - t0) / 1000.0)
			sim.events.clear()
		wins[sim.winner] += 1  # A draw is -1, the last entry.
		mins += sim.tick / 1200.0
		for t in 2:
			for k: String in sim.fleets[t].stat:
				sums[t][k] = sums[t].get(k, 0) + sim.fleets[t].stat[k]
		if n <= 8: print("  %2d  %s  %.1f min  USA %s  Russia %s" % [g, ["USA", "Russia", "draw"][sim.winner], sim.tick / 1200.0, sim.fleets[0].stat, sim.fleets[1].stat])
		sim.dispose()
	for t in 2:
		for k: String in sums[t]:
			sums[t][k] /= n
	print("  average USA %s  Russia %s" % sums)
	print("USA %s %d, Russia %s %d, draws %d, %.1f min on average, slowest tick %.1f ms" % [la, wins[0], lb, wins[1], wins[2], mins / n, slow])


func _load() -> void:
	for size: int in [200, 1000, 2000]:
		var sim := duel(1)
		for f in sim.fleets:
			for s in f.ships:
				s.hull.hands = 1 << 20
			for i in 85:
				var p := sim._add_plane(f, "su33" if f.team else "f14b")
				p.st = Sim.P.AIR
				p.out_until = 1 << 30
				p.x = (30 + sim.rnd(40)) * Sim.U
				p.y = sim.rnd(60) * Sim.U
			sim._assign_roles(f)
		var most := 0.0
		var sum := 0.0
		var ticks := 100
		for t in ticks:
			while sim.missiles.size() < size:
				var from: Sim.Ship = sim.fleets[sim.rnd(2)].ships[0]
				var to: Sim.Ship = sim.fleets[1 - from.team].ships[sim.rnd(4)]
				to.seen = sim.tick; to.lx = to.x; to.ly = to.y
				sim._launch_asm(from, "granit", to, sim._fan(), from.dir)
				sim.missiles[-1].x = sim.rnd(100) * Sim.U
				sim.missiles[-1].evade = 100
			var t0 := Time.get_ticks_usec()
			sim.step()
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			sum += ms
			most = maxf(most, ms)
			sim.events.clear()
		print("%d missiles, %d aircraft: %.1f ms a tick, worst %.1f (a tick may take 50 ms at normal speed)" % [size, sim.planes.size(), sum / ticks, most])
