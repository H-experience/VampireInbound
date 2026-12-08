extends Node
## godot --headless res://tests/run_tests.tscn                  quick checks
## godot --headless res://tests/run_tests.tscn -- --bots=20     AI battles for balance
## godot --headless res://tests/run_tests.tscn -- --load        how many missiles it can handle
## godot --headless res://tests/run_tests.tscn -- --sail        only how ships keep clear of each other
## godot --headless res://tests/run_tests.tscn -- --stack       only how a strike with aircraft goes in as one wave

var _fails := 0


func _ready() -> void:
	Career.reset("user://test_career.json")      # Never the player's career.
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("bots"):
		_bots(int(args.bots), args.get("a", "normal"), args.get("b", "normal"), int(args.get("from", 0)), int(args.get("size", 1)))
	elif args.has("load"):
		_load()
	elif args.has("stack"):
		_stack()
	elif args.has("sail"):
		preload("res://tests/sailing.gd").new().run(self)
	else:
		_checks()
	get_tree().quit(1 if _fails else 0)


func check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_fails += 1


static func duel(seed_: int, each := 1) -> Sim:
	var players := []
	for i in each: players.append_array([{"team": 0, "nation": "usa"}, {"team": 1, "nation": "russia"}])
	return Sim.new(players, seed_)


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

	_sounds()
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

	print("Strike plan")
	var v := duel(4)
	var rus := v.fleets[1]
	for p in v.fleets[0].planes: p.alive = false      # Nobody shoots the bombers down.
	for o: Sim.Sub in v.subs: o.alive = false          # And nobody sinks the targets.
	var foes: Array = v.fleets[0].ships.slice(0, 2)
	for k in 4:
		v._add_plane(rus, "tu22m3")
	for k in 600:
		v.step(); v.events.clear()
	var back := rus.planes.filter(func(p: Sim.Jet) -> bool: return p.raid)
	var spot := func() -> bool: return back.all(func(p: Sim.Jet) -> bool: return absi(p.x - rus.carrier.x) < 18 * Sim.U and absi(p.y - rus.carrier.y) < 14 * Sim.U)
	check(spot.call(), "new bombers come to the carrier")
	rus.carrier.x -= 25 * Sim.U; rus.carrier.y = 45 * Sim.U
	rus.ships[1].x -= 25 * Sim.U
	for k in 3000:
		rus.mx = rus.carrier.x; rus.my = rus.carrier.y
		v.step(); v.events.clear()
	check(spot.call(), "they still wait behind it minutes later")
	check(back.all(func(p: Sim.Jet) -> bool: return p.x > rus.carrier.x), "on the side away from the enemy")
	var see := func() -> void:
		for o: Sim.Ship in foes: o.seen = v.tick; o.lx = o.x; o.ly = o.y
	see.call()
	var aim := [[foes[0], 3], [foes[1], 1]]
	var all := v.plan_salvo(rus, aim, {}, true, true)
	var some := v.plan_salvo(rus, aim, {"granit": 8, "tu22m3": 4, "oscar": 0}, true, true)
	check(some.n == 12 and all.n > 12, "as many missiles as ordered (%d, %d at most)" % [some.n, all.n])
	check(some.given[foes[0].id] == 9 and some.given[foes[1].id] == 3, "shared out 3 to 1 (%s)" % some.given)
	v.order(1, {"t": "salvo", "aim": [[foes[0].id, 3], [foes[1].id, 1]], "fire": {"granit": 8, "tu22m3": 4, "oscar": 0}, "together": true, "escort": false})
	v.step(); v.events.clear()
	v.order(1, {"t": "recall"})
	for k in 400:
		see.call(); v.step(); v.events.clear()
	check(rus.stat.asm <= 2 and not back.any(func(p: Sim.Jet) -> bool: return p.alive and p.on_strike), "a strike can be called off (%d had already left)" % rus.stat.asm)
	rus.stat.asm = 0
	v.order(1, {"t": "salvo", "aim": [[foes[0].id, 3], [foes[1].id, 1]], "fire": {"granit": 8, "tu22m3": 4, "oscar": 0}, "together": true, "escort": false})
	var fired := {}
	var ends := {"granit": [], "kh22": []}
	var alive := {}
	for k in 3000:
		see.call(); v.step(); v.events.clear()
		for m in v.missiles:
			if m.kind == 0 and m.team == 1:
				fired[m.id] = m.type
				alive[m.id] = IMath.dist(m.x - m.target.x, m.y - m.target.y)
				if alive[m.id] < 10 * Sim.U and not ends[m.type].has(m.id): ends[m.type].append_array([m.id, v.tick])
	var when := func(a: Array) -> Array:
		var o := range(1, a.size(), 2).map(func(i: int) -> int: return a[i])
		return [o.min(), o.max()] if o else [0, 99999]
	check(fired.size() == 12, "ships and bombers fire what was ordered (%s)" % fired.size())
	var g: Array = when.call(ends.granit)
	var k22: Array = when.call(ends.kh22)
	check(absi(g[0] - k22[0]) < 8 * Sim.TPS, "both kinds arrive together (%.1f s and %.1f s)" % [g[0] / 20.0, k22[0] / 20.0])

	print("Fire now")
	var late := [0, 0]
	for k in 2:
		var n := duel(6)
		var us := n.fleets[0]
		for p in n.fleets[1].planes: p.alive = false
		var them := n.fleets[1].ships[0]
		for o in n.ships:
			o.x = (30 if o.team == 0 else 44) * Sim.U + o.slot * 20000
			o.y = 30 * Sim.U + o.slot * 25000
		for step in 900:
			if step == 100:
				n.order(0, {"t": "salvo", "aim": [[them.id, 1]], "fire": {}, "together": true, "escort": false})
			if k == 1 and step == 140: n.order(0, {"t": "now"})
			them.seen = n.tick; them.lx = them.x; them.ly = them.y
			n.step(); n.events.clear()
			if us.stat.asm > 0 and late[k] == 0: late[k] = step
		check(n.strike_state(us).fired == us.stat.asm, "the count of fired missiles is right (%d)" % us.stat.asm)
	check(late[1] > 0 and late[1] < 160 and (late[0] == 0 or late[0] > late[1]), "FIRE NOW does not wait (%.1f s, else %.1f s)" % [late[1] / 20.0, late[0] / 20.0])
	var high := duel(7)
	check(high.reach_of(high._add_plane(high.fleets[0], "b52h")) > high._weapon.harpoon.range, "a B-52 fires from further away than a ship")

	_stack()

	print("Aircraft")
	var air := duel(9)
	var left := [0, 0, 0]
	for k in 200:
		for c3 in 3:
			var p: Sim.Jet = air._add_plane(air.fleets[0], ["f14b", "f14b", "b52h"][c3])
			p.st = Sim.P.AIR
			air._hit_plane(p, air.fleets[1], c3 == 1)
			if p.alive: left[c3] += 1
	check(left[0] == 0, "no fighter survives a missile hit")
	check(left[1] > 60 and left[1] < 120, "but some survive cannon hits (%d of 200)" % left[1])
	check(left[2] > 30 and left[2] < 90, "a big bomber sometimes flies on (%d of 200)" % left[2])

	print("Jets on deck")
	var dk := duel(12)
	var own := dk.fleets[0]
	dk.order(0, {"t": "air", "scout": 0, "defend": 0})
	for k in 1200:
		dk.step(); dk.events.clear()
	var stand := own.planes.filter(func(p: Sim.Jet) -> bool: return p.spot >= 0)
	var spots := {}
	for p: Sim.Jet in stand: spots[p.spot] = true
	check(stand.size() >= 12 and spots.size() == stand.size(), "every parked jet has its own place (%d)" % stand.size())
	var count := own.planes.size()
	var fires := 0
	var mending := 0
	for k in 3:
		dk._deck_blast(own.carrier, int(Data.PARK.nimitz[stand[k * 3].spot][0]), int(Data.PARK.nimitz[stand[k * 3].spot][1]), 18, ["tu22m3", "kh22"])
	for p in own.planes:
		fires += int(p.burns > 0)
		mending += int(p.mend)
	check(fires > 0 and mending > 0, "hits next to them burn some and damage others (%d, %d)" % [fires, mending])
	check(not own.planes.any(func(p: Sim.Jet) -> bool: return (p.burns > 0 or p.mend) and (p.st == Sim.P.READY or p.on_strike)), "none of those can fly")
	for k in 400:
		dk.step(); dk.events.clear()
	check(own.planes.size() < count and own.planes.size() > count - 16, "some are lost, not all (%d of %d left)" % [own.planes.size(), count])
	for k in 4000:
		dk.step(); dk.events.clear()
	check(not own.planes.any(func(p: Sim.Jet) -> bool: return p.burns > 0 or p.mend), "the rest is repaired in the end")

	print("Submarines")
	var u := duel(21)
	var la: Sim.Sub = u.fleets[0].subs[0]
	var osc: Sim.Sub = u.fleets[1].subs[0]
	check(u.ships.find(la) < 0 and u.plan_strike(u.fleets[1], la, 100).n == 0, "no anti-ship missile can be aimed at one")
	var tgt := u.fleets[0].carrier
	tgt.seen = 0; tgt.lx = tgt.x; tgt.ly = tgt.y
	osc.x -= 30 * Sim.U
	osc.asm_n = 24
	var rows := u.shooters(u.fleets[1], [[tgt, 1]]).filter(func(e: Dictionary) -> bool: return e.key == "oscar")
	check(rows.size() == 1 and rows[0].n == 24, "an Oscar has its own 24 Granits in the plan")
	var only := {"oscar": 10}
	for e: Dictionary in u.shooters(u.fleets[1], [[tgt, 1]]):
		if e.key != "oscar": only[e.key] = 0
	u.order(1, {"t": "salvo", "aim": [[tgt.id, 1]], "fire": only, "together": false, "escort": false})
	var from_sub := 0
	for k in 100:
		u.step()
		for e: Array in u.events: from_sub += int(e[0] == "asm" and e[2] == osc)
		u.events.clear()
	check(from_sub == 10 and osc.asm_n == 14, "and fires 10 when told to (%d)" % from_sub)
	check(osc.seen > 0 and u.tick - osc.seen <= 100, "which shows everybody where it is")
	# Each small torpedo in a battle of its own, only the damage runs on.
	var fate := {"losangeles": [0, 0, 0], "oscar": [0, 0, 0]}
	for k in 40:
		for side in 2:
			var w := duel(100 + k)
			var z: Sim.Sub = w.fleets[side].subs[0]
			Deep._hurt_sub(w, z, w.fleets[1 - side], "test", "mk46", 480, 256)
			for j in 200:
				if z.alive: Deep._care(w, z, false)
			fate[z.type][0 if not z.alive else (1 if z.wound else 2)] += 1
			w.dispose()
	for id: String in fate:
		print("        %s after one small torpedo: %d lost, %d on the way home, %d fine" % [id, fate[id][0], fate[id][1], fate[id][2]])
	check(fate.losangeles[0] > fate.oscar[0] and fate.oscar[0] < 20 and fate.losangeles[0] > 10, "two hulls help")
	var dock := duel(30)
	var y: Sim.Sub = dock.fleets[0].subs[0]
	y.x = dock.fleets[0].hx; y.px = y.x
	y.hull.crush(dock, 4, 220, 10, 1)
	y.hull._break(y.hull.parts[0], 1000)
	var went := false
	for k in 9000:
		dock.step(); dock.events.clear()
		went = went or y.wound
		if went and not y.wound: break
	check(went and y.alive and not y.wound and y.hull.sound(), "a damaged boat is repaired at home and leaves again")
	var hit := duel(31)
	var dd := hit.fleets[1].ships[2]
	for k in 2:
		Deep._torpedo(hit, "mk48", dd.x - 4 * Sim.U, dd.y, dd, hit.fleets[0], "test")
	dd.towed = 0; dd.rbu = ""
	for k in 200:
		hit.step(); hit.events.clear()
	check(not dd.alive or dd.hull.trouble() > 20, "two Mk 48 are bad for a destroyer")

	preload("res://tests/sailing.gd").new().run(self)

	print("Damage")
	var sim := duel(3)
	var lost := [0, 0, 0]
	for k in 60:
		for c2 in 3:
			var h := Hull.new(Data.SHIPS.burke)
			for n in [1, 6, 2][c2]:
				h.hit(sim, 2 + sim.rnd(6), 96, true, 1)
			for n in 400:
				if h.fate == Hull.Fate.AFLOAT: h.step(sim, 300, -1, false)
			if h.fate != Hull.Fate.AFLOAT: lost[c2] += 1
	check(lost[0] <= 6, "a destroyer survives one hit (%d of 60 lost)" % lost[0])
	check(lost[1] >= 48, "but hardly six (%d of 60 lost)" % lost[1])
	var slow := [0, 0]
	for k in 2:
		var h := Hull.new(Data.SHIPS.burke)
		h.parts[0].broken = 1000
		while h.parts[0].broken > 0 and slow[k] < 5000:
			h.step(sim, [100, 300][k], -1, false)
			slow[k] += 1
	check(slow[1] * 2 < slow[0], "attention makes repairs faster (%d s, %d s alone)" % [slow[1], slow[0]])
	var w := Hull.new(Data.SHIPS.burke)
	w.parts[0].broken = 1000; w.parts[0].wreck = true
	for k in 300: w.step(sim, 300, -1, false)
	check(w.parts[0].broken == 1000, "what is destroyed needs new parts")

	_journal()
	_career()
	_orphans()
	_teams()
	_opening()
	_surrender()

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


## Everything the debrief says has to agree with the battle itself.
## ALL AT ONCE with aircraft: the ships keep their missiles until the aircraft have flown past them, and it all arrives
## as one wave. FIRE NOW lets them go at once. IN TWO WAVES the ships fire right away, as before.
## Russian bombers with a planned salvo, and American Hornets off the deck with R (a strike order with together).
func _stack() -> void:
	print("Strike stacks")
	for mode in ["together", "now", "waves", "hornets"]:
		var v := duel(4)
		var side := 0 if mode == "hornets" else 1
		var us := v.fleets[side]
		var them := v.fleets[1 - side]
		for p in them.planes: p.alive = false               # Nobody shoots the aircraft down.
		for o: Sim.Sub in v.subs: o.alive = false          # And nobody sinks anybody from below.
		for o in them.ships:
			for g: Array in o.sams: g[1] = 0               # Nor from the target's ships.
		var gap := 18 if mode == "hornets" else 42           # Harpoons reach 15 from the escorts ahead, Granits 60.
		for f in v.fleets:
			f.mx = (30 if f.team == 0 else 30 + gap) * Sim.U
			f.my = 30 * Sim.U
			for s in f.ships:
				s.x = f.mx + (Sim.SLOTS[s.slot][0] * Sim.U * f.face if s.slot >= 0 else 0)
				s.y = f.my + (Sim.SLOTS[s.slot][1] * Sim.U if s.slot >= 0 else 0)
				s.px = s.x; s.py = s.y
		if mode == "hornets":
			us.air = [0, 0, 100]
		else:
			for k in 4: v._add_plane(us, "tu22m3")
		for k in 600:
			v.step(); v.events.clear()
		var flyers := us.planes.filter(func(p: Sim.Jet) -> bool: return p.asm != "")
		var tgt := them.carrier
		var see := func() -> void:
			for o: Sim.Ship in them.ships: o.seen = v.tick; o.lx = o.x; o.ly = o.y
		see.call()
		var plan := v.plan_strike(us, tgt, 100, true) if mode == "hornets" else v.plan_salvo(us, [[tgt, 1]], {}, mode != "waves", false)
		var air_n: int = plan.n - plan.ships_n
		check(plan.ships_n > 0 and air_n > 0 and plan.hold == (mode != "waves"), "%s: ships and aircraft in the plan (%d + %d)" % [mode, plan.ships_n, air_n])
		if mode == "hornets":
			v.order(side, {"t": "strike", "target": tgt.id, "pct": 100, "together": true})
		else:
			v.order(side, {"t": "salvo", "aim": [[tgt.id, 1]], "fire": {}, "together": mode != "waves", "escort": false})
		var from := v.tick + 1
		var seen := {}
		var ship := []          # Ticks the ships' missiles left.
		var air := []
		var early := 0          # Ship missiles that left before an aircraft had flown past.
		var ends := {"ship": [], "air": []}
		var now_at := 0
		var planned := 1 << 40  # When the first ship missile would have left without waiting.
		for k in 3000:
			see.call()
			if mode == "now" and v.tick - from == 3 * Sim.TPS:
				check(ship.is_empty() and v.strike_state(us).held == plan.ships_n, "now: the ships still hold everything (%d)" % v.strike_state(us).held)
				v.order(side, {"t": "now"})
				now_at = v.tick + 1
			v.step(); v.events.clear()
			if k == 0:
				for o in us.ships + us.subs:
					for q: Array in o.asm_queue: planned = mini(planned, q[4])
			if v.tick == now_at:
				check(flyers.all(func(p: Sim.Jet) -> bool: return p.fire_at <= now_at), "now: the aircraft fire as soon as they are in reach")
			for m in v.missiles:
				if m.kind != 0 or m.team != side: continue
				var by_air := Data.PLANES.has(m.src)
				if not seen.has(m.id):
					seen[m.id] = true
					(air if by_air else ship).append(v.tick)
					if not by_air:
						var d := IMath.dist(m.x - tgt.x, m.y - tgt.y)
						var lead := 1 << 40
						for p: Sim.Jet in flyers:
							if p.alive and p.on_strike and p.st == Sim.P.AIR: lead = mini(lead, IMath.dist(p.x - tgt.x, p.y - tgt.y))
						if air.is_empty() and lead > maxi(d, v.reach_of(flyers[0])) + 2 * Sim.U: early += 1
				var e: Array = ends.air if by_air else ends.ship
				if IMath.dist(m.x - m.target.x, m.y - m.target.y) < 6 * Sim.U and not e.has(m.id):
					e.append_array([m.id, v.tick])
		# Sixteen Hornets fly close to the enemy escorts, and a gun may get one of them.
		check(ship.size() == plan.ships_n and air.size() >= air_n * 9 / 10, "%s: all fired (%d from ships, %d from aircraft)" % [mode, ship.size(), air.size()])
		if ship.is_empty() or air.is_empty(): continue
		var at := func(a: Array) -> Array: return range(1, a.size(), 2).map(func(i: int) -> int: return a[i])
		var g: Array = at.call(ends.ship)
		var a: Array = at.call(ends.air)
		match mode:
			"together", "hornets":
				check(early == 0, "%s: no ship fires before the aircraft have flown past (%d did)" % [mode, early])
				check(ship.min() >= planned and ship.min() - from > 5 * Sim.TPS, "%s: the ships hold their fire while the aircraft come (%.1f s, planned %.1f s)" % [mode, (ship.min() - from) / 20.0, (planned - from) / 20.0])
				# The ships' missiles arrive with the aircraft's, a big launcher needs five seconds to empty. Bombers come in as one, Hornets one after the other.
				var all: Array = g + a
				check(not g.is_empty() and not a.is_empty() and g.max() - g.min() < 5 * Sim.TPS and g.min() >= a.min() - Sim.TPS and g.max() <= a.max() + 5 * Sim.TPS
						and (mode == "hornets" or all.max() - all.min() < 7 * Sim.TPS and absi(g.min() - a.min()) < 3 * Sim.TPS),
					"%s: one wave, from ships %.1f to %.1f s, from aircraft %.1f to %.1f s" % [mode, (g.min() - from) / 20.0, (g.max() - from) / 20.0, (a.min() - from) / 20.0, (a.max() - from) / 20.0])
			"now":
				check(ship.min() - now_at <= 2, "now: the ships fire at once (after %d ticks)" % (ship.min() - now_at))
				check(ship.max() - now_at < 20 * 5 + 5, "now: and empty their launchers (%.1f s)" % ((ship.max() - now_at) / 20.0))
			"waves":
				check(ship.min() - from < 3 * Sim.TPS, "waves: the ships fire right away (%.1f s)" % ((ship.min() - from) / 20.0))


## The own fleet starts as the settings say: two scouts, nobody on strike, the rest defends, submarines guard.
func _opening() -> void:
	var was: Dictionary = Sfx.start.duplicate()
	for nation: String in Data.NATIONS:
		for want: Array in [[2, 0, false], [0, 3, true], [8, 12, false]]:
			Sfx.start = {"scouts": want[0], "strike": want[1], "hunt": want[2]}
			var sim := Sim.new([{"team": 0, "nation": nation}, {"team": 1, "nation": Match.other(nation)}], 3)
			var f: Sim.Fleet = sim.fleets[0]
			for o: Dictionary in Battle.opening(f): sim.order(0, o)
			sim.step()
			var free := f.planes.filter(func(p: Sim.Jet) -> bool: return not p.aew and not p.asw and not p.raid)
			var n := func(r: int) -> int: return free.filter(func(p: Sim.Jet) -> bool: return p.role == r).size()
			var sc := mini(want[0], free.size())
			var st := mini(want[1], free.size() - sc)
			check(n.call(Sim.Role.SCOUT) == sc and n.call(Sim.Role.STRIKE) == st and n.call(Sim.Role.DEFEND) == free.size() - sc - st and f.hunt == want[2],
				"%s starts with %d scouts, %d on strike, %d defend of %d, subs %s" % [nation, n.call(Sim.Role.SCOUT), n.call(Sim.Role.STRIKE), n.call(Sim.Role.DEFEND), free.size(), "hunt" if f.hunt else "guard"])
			sim.dispose()
	Sfx.start = was


## Giving up: alone the enemy wins at once, in a team only when every fleet with a carrier has given up.
func _surrender() -> void:
	var sim := Sim.new([{"team": 0, "nation": "usa"}, {"team": 1, "nation": "russia"}], 4)
	for i in 40: sim.step()
	sim.order(1, {"t": "surrender"})
	sim.step()
	check(sim.winner == 0 and sim.surrendered == 1 and sim.events.any(func(e: Array) -> bool: return e[0] == "over" and e.size() > 2), "1 against 1: Russia surrenders, the USA wins")
	sim.dispose()
	sim = Sim.new([{"team": 0, "nation": "usa"}, {"team": 1, "nation": "russia"}, {"team": 0, "nation": "usa"}, {"team": 1, "nation": "russia"}], 4)
	sim.step()
	sim.order(0, {"t": "surrender"})
	for i in 10: sim.step()
	check(sim.winner < 0, "2 against 2: one fleet gives up, its friend fights on")
	sim.order(2, {"t": "surrender"})
	sim.step()
	check(sim.winner == 1, "when the friend gives up too, the other side wins")
	sim.dispose()


func _teams() -> void:
	print("Several fleets on each side")
	var s := duel(3, 4)
	var all := {}
	for o in s.ships + s.subs: all[o.name] = true
	check(all.size() == s.ships.size() + s.subs.size(), "no two ships at sea have the same name")
	check(s.subs.all(func(o: Sim.Ship) -> bool: return o.x > 0 and o.x < Sim.W and o.y > 0 and o.y < Sim.H), "all submarines start on the map")
	var two := duel(3, 2)
	var ai := range(4).map(func(i: int) -> Admiral: return Admiral.new(two, i, "normal", i + 3))
	var told := {}
	for t in 2400:
		for a: Admiral in ai: a.step()
		two.step()
		for e: Array in two.events:
			if e[0] == "vampire": told[e[2].target.fleet.id] = true
		two.events.clear()
	check(told.size() > 1, "every fleet that is fired at has its own alarm")
	var f := two.fleets[0]
	var up := f.planes.filter(func(p: Sim.Jet) -> bool: return p.alive).size()
	var had := two.fleets[2].planes.size()
	f.carrier.hull.fate = Hull.Fate.SUNK
	two._fate(f.carrier)
	check(two.winner < 0 and not f.alive, "with one carrier of two lost the battle goes on")
	check(up > 0 and two.events.any(func(e: Array) -> bool: return e[0] == "joined" and e[2] == 2) and two.fleets[2].planes.size() > had, "what is in the air goes on with a friend")
	check(f.planes.all(func(p: Sim.Jet) -> bool: return not p.alive) and two.fleets[2].planes.all(func(p: Sim.Jet) -> bool: return p.fleet == two.fleets[2]), "every aircraft belongs to one fleet")
	var ship: Sim.Ship = f.ships.filter(func(o: Sim.Ship) -> bool: return o.alive)[0]
	var at := Vector2i(ship.x, ship.y)
	two.order(0, {"t": "marker", "x": 10 * Sim.U, "y": 50 * Sim.U})
	two.order(0, {"t": "buy", "item": "f14b"})
	for t in 1200:
		two.step()
		two.events.clear()
	check(f.earned == 0 and f.planes.all(func(p: Sim.Jet) -> bool: return not p.alive), "without a carrier there are no points and nothing can be bought")
	check(not ship.alive or IMath.dist(ship.x - at.x, ship.y - at.y) > Sim.U, "but the other ships still sail where they are sent")
	two.fleets[2].carrier.hull.fate = Hull.Fate.SUNK
	two._fate(two.fleets[2].carrier)
	check(two.winner == 1, "the side loses with its last carrier")
	for x: Sim in [s, two]: x.dispose()


## A torpedo or an air defence missile whose target is destroyed by something else no longer vanishes on the spot.
func _orphans() -> void:
	print("Weapons whose target is gone")
	var sim := duel(3)
	var us := sim.fleets[0]
	var foe: Sim.Ship = sim.fleets[1].ships[0]
	var t := Deep._torpedo(sim, "mk48", foe.x - 20 * Sim.U, foe.y, foe, us, "test")
	foe.alive = false
	var at := sim.tick
	Deep._step_torp(sim, t)
	check(t.alive and t.lost, "the torpedo runs on after its target went down")
	var x0 := t.x
	for i in Deep.LOST_RUN + 2:
		sim.tick += 1
		Deep._step_torp(sim, t)
	check(not t.alive and t.x != x0 and sim.tick - at <= Deep.LOST_RUN + 2, "and ends after its run, %d ticks later" % (sim.tick - at))
	var other: Sim.Ship = sim.fleets[1].ships[1]
	var t2 := Deep._torpedo(sim, "mk48", other.x - Sim.U, other.y, foe, us, "test")
	Deep._step_torp(sim, t2)
	check(t2.alive and not t2.lost and t2.target == other, "or finds another enemy close ahead")
	var behind: Sim.Ship = sim.fleets[1].ships[2]
	var t3 := Deep._torpedo(sim, "mk48", behind.x + Sim.U, behind.y, foe, us, "test")
	t3.dir = 0      # Heading east, away from her.
	Deep._step_torp(sim, t3)
	check(t3.lost and t3.target == foe, "but never one behind it")
	sim.step()
	# An air defence missile heading east at a target that is shot down by something else; another enemy aircraft
	# close ahead in the cone, one close behind.
	var fly := func(type: String, ahead: bool) -> Sim.Missile:
		var jets: Array = sim.fleets[1].planes.slice(0, 2)
		for p: Sim.Jet in jets:
			p.alive = true
			p.st = Sim.P.AIR
		sim._launch_interceptor(us.ships[0], type, jets[0])
		var m: Sim.Missile = sim.missiles[-1]
		m.lit = sim.tick
		m.x = 50 * Sim.U
		m.y = 50 * Sim.U
		m.dir = 0
		jets[1].x = m.x + (Sim.U if ahead else -Sim.U)
		jets[1].y = m.y + Sim.U / 4
		jets[0].alive = false
		sim._step_missile(m)
		return m
	for type: String in ["sm2", "s300f", "aim7", "r27"]:
		var m: Sim.Missile = fly.call(type, true)
		check(m.alive and m.adrift and m.target == sim.fleets[1].planes[0], "%s, guided from outside, takes no new target and flies on" % type)
	var granit := sim._missile("granit", sim.fleets[1], 52 * Sim.U, 51 * Sim.U, 512, sim._weapon["granit"])
	granit.want = 2
	sim._threats[0].append(granit)
	var sent: Sim.Missile = fly.call("sm2", false)
	check(sent.alive and not sent.adrift and sent.target == granit, "a ship's missile is sent to the next incoming missile by the ship's fire control")
	var fox1: Sim.Missile = fly.call("aim7", false)
	check(fox1.adrift, "a Fox 1 is not")
	granit.alive = false
	sim._threats[0].clear()
	var drift: Sim.Missile = fly.call("sm2", true)
	var x1 := drift.x
	sim._step_missile(drift)
	check(drift.x > x1, "straight on")
	for i in Sim.ADRIFT + 2:
		sim.tick += 1
		sim._step_missile(drift)
	check(not drift.alive, "and blows itself up after %d ticks" % Sim.ADRIFT)
	for type: String in ["amraam", "phoenix", "sidewinder", "r73"]:
		var m: Sim.Missile = fly.call(type, true)
		check(m.alive and not m.adrift and m.target == sim.fleets[1].planes[1], "%s, homing by itself, locks on to the aircraft ahead" % type)
		m = fly.call(type, false)
		check(m.alive and m.adrift, "%s never turns back for one behind" % type)
	sim.dispose()


## A made-up battle: fleet 0 (us) and fleet 2 (a friend) against fleet 1.
static func _fake_battle(winner: int, level := "hard") -> Journal:
	var j := Journal.new()
	j.head = {"side": 0, "level": level, "winner": winner, "end": "won", "players": [{"team": 0, "nation": "usa"}, {"team": 1, "nation": "russia"}, {"team": 0, "nation": "usa"}]}
	j.units = {1: {"f": 0, "side": 0, "kind": "sub", "type": "losangeles", "fate": ""}, 2: {"f": 1, "side": 1, "kind": "ship", "type": "kuznetsov", "fate": "sunk"},
		3: {"f": 0, "side": 0, "kind": "jet", "type": "f14b", "fate": ""}, 4: {"f": 0, "side": 0, "kind": "ship", "type": "ticonderoga", "fate": ""},
		5: {"f": 2, "side": 0, "kind": "ship", "type": "burke", "fate": "sunk"}, 6: {"f": 1, "side": 1, "kind": "ship", "type": "slava", "fate": "sunk"}}
	j.rows = [{"k": "sunk", "at": 2, "by": 1}, {"k": "sunk", "at": 6, "by": 5}, {"k": "sunk", "at": 5, "by": 6}]
	for i in Career.ACE: j.rows.append({"k": "down", "at": 99, "by": 3})
	for i in Career.SHIELD: j.rows.append({"k": "stop", "by": 4})
	j.rows.append({"k": "stop", "by": 0})      # Nobody knows who.
	return j


func _career() -> void:
	print("Career")
	check(Career.rank_of(0) == 0 and Career.rank_of(999) == 0 and Career.rank_of(1000) == 1 and Career.rank_of(43000) == Career.RANKS.size() - 1 and Career.rank_of(9999999) == Career.RANKS.size() - 1, "ranks by experience")
	check(Career.title(4, "usa") == "Commander" and Career.title(4, "russia") == "Captain 3rd Rank" and Career.short(99) == "FADM", "rank names of both navies")
	var s := Career.score(_fake_battle(0), 0, "hard")
	check(s.stats.sunk == 1 and s.stats.down == Career.ACE and s.stats.stopped == Career.SHIELD, "only what this fleet did counts, not the friend's kill: %s" % s.stats)
	var raw := Career.FOUGHT + Career.SHIP + Career.CARRIER + Career.ACE * Career.PLANE + Career.SHIELD * Career.STOP
	check(s.xp == roundi((raw + Career.WON) * 1.5), "experience against Hard: %d" % s.xp)
	for id: String in ["first_win", "first_blood", "carrier", "sea_wolf", "ace", "shield", "untouchable", "hard"]:
		check(id in s.medals, "medal " + id)
	check(not "human" in s.medals and not "underdog" in s.medals, "no medals that were not earned")
	var lost := Career.score(_fake_battle(1), 0, "easy")
	check(not lost.won and lost.xp == roundi(raw * 0.5) and not "first_win" in lost.medals, "a lost battle on Easy: %d" % lost.xp)
	check(Career.score(_fake_battle(0), 2, "normal").stats.sunk == 1 and "untouchable" not in Career.score(_fake_battle(0), 2, "normal").medals, "the friend's own score")
	check(Career.score(_fake_battle(0), 0, "tutorial", {"graduate": "x"}).xp == 0, "the tutorial pays once")
	check(Career.file != Career.FILE, "tests never write the player's career")
	Career.reset("user://test_career.json")
	var a := Career.award(_fake_battle(0), 0, "hard")
	check(a.before == 0 and a.after == a.xp and a.promoted == (a.xp >= Career.RANKS[1][0]), "the first award counts")
	var again := Career.award(_fake_battle(0), 0, "hard")
	check(again.medals.is_empty() and Career.data.battles == 2 and Career.data.wins == 2 and (again.promoted or a.promoted), "medals only once, and a promotion")
	check(Career.award(_fake_battle(-1), 0, "hard").is_empty(), "nothing for a battle that did not end")
	Career._loaded = false
	Career.load_()
	check(Career.data.xp == a.xp + again.xp and Career.data.medals.size() == a.medals.size(), "kept in its file")
	Career.reset("user://test_career.json")
	var m := Match.open(Line.new(), "Tester", "russia")
	m.seats[0].rank = 4
	m.public = true
	check(m.listing().ends_with("Cpt3 Tester"), "the public list shows the host's rank: " + m.listing())


func _journal() -> void:
	print("Journal")
	var end := [0, 0]
	var j: Journal
	var stat := []
	var left := []
	for k in 2:      # The same battle with and without.
		var s := duel(503)
		var ai := [Admiral.new(s, 0, "hard", 3), Admiral.new(s, 1, "hard", 4)]
		if k == 0:
			j = Journal.new(s, 0, "hard", 503)
		while s.winner < 0 and s.tick < 30 * 1200:
			for a: Admiral in ai: a.step()
			s.step()
			if k == 0: j.take()
			s.events.clear()
		end[k] = s.fingerprint()
		if k == 0:
			stat = s.fleets.map(func(f: Sim.Fleet) -> Dictionary: return f.stat.duplicate())
			left = [0, 1].map(func(t: int) -> int: return s.ships.filter(func(o: Sim.Ship) -> bool: return o.alive and o.team == t).size() + s.subs.filter(func(o: Sim.Ship) -> bool: return o.alive and o.team == t).size())
		s.dispose()
	check(end[0] == end[1], "writing everything down does not change the battle")
	var y := Tally.new(j)
	check(y.side[0] == stat[0] and y.side[1] == stat[1], "its numbers are those of the battle %s" % y.side[0])
	check(y.left(0)[0] == left[0] and y.left(1)[0] == left[1], "and so are the ships that are left (%d and %d)" % left)
	var odd := 0
	var nobody := 0
	for q: Dictionary in j.rows:
		if q.k == "fire" and not q.fate in Journal.FATES: odd += 1
		if q.k in ["fire", "stop", "hit", "down", "wound", "sunk"] and not j.units.has(q.by): nobody += 1
	for t in 2:
		for w: String in y.weapons[t]:
			var d: Dictionary = y.weapons[t][w]
			var sum := 0
			for f: String in Journal.FATES: sum += d[f]
			odd += int(sum != d.fired)
	check(odd == 0, "every shot has exactly one end (%d shots)" % y.shots.size())
	check(nobody == 0, "and somebody who fired it (%d without)" % nobody)
	var sums := [0, 0, 0]
	for q: Dictionary in y.strikes:
		sums[0] += q.shots.size()
		sums[1] += y.sum(q.layers)
		sums[2] += int(q.layers.hit != q.hits.size())
	check(sums[0] == stat[0].asm + stat[1].asm and sums[1] == sums[0] and sums[2] == 0, "every anti-ship missile belongs to one strike (%d)" % sums[0])
	check(j.rows.all(func(q: Dictionary) -> bool: return y.say(q).length() > 8 and not y.say(q).contains("%") or q.k in ["water", "order"]), "every event can be said in words (%d)" % j.rows.size())
	# The file. Never in the folder of the player.
	Journal.folder = "user://test_battles_%d" % OS.get_process_id()
	for f: String in Journal.files(): DirAccess.remove_absolute(f)
	j.save()
	var back := Journal.read(j.path)
	check(back != null and back.rows.size() == j.rows.size() and back.units.size() == j.units.size() and Tally.new(back).side == y.side, "it can be written and read again")
	if back:
		check(back.rows == j.rows and back.head == j.head and back.samples == j.samples, "without losing anything")
		check(str(back.replay().fingerprint()) == back.head.print, "and the battle can be played again from it")
	var whole := FileAccess.get_file_as_string(j.path)
	var cut := FileAccess.open(Journal.folder + "/cut.jsonl", FileAccess.WRITE)
	cut.store_string(whole.get_slice("\n", 0) + "\n")
	cut.close()
	check(Journal.read(Journal.folder + "/cut.jsonl") == null, "a file that was cut off is left alone")
	DirAccess.remove_absolute(Journal.folder + "/cut.jsonl")
	check(not Array(DirAccess.get_files_at(Journal.folder)).any(func(f: String) -> bool: return f.ends_with(".part")), "and nothing half written stays")
	check(Tally.some(1, "kh22") == "1 Kh-22" and Tally.some(2, "kh22") == "2 Kh-22s", "weapons have a plural")
	check(not j.rows.any(func(q: Dictionary) -> bool: return y.say(q).contains("nobody") or y.say(q).contains("  ")), "no sentence has a hole")
	for k in Journal.KEEP + 3:
		var c := Journal.new(duel(k), 0, "easy", k)
		c.sim.tick = 5000
		c.head.date = "2000-01-01 00:00:%02d" % k
		c.finish()
		c.save()
	check(Journal.files().size() == Journal.KEEP and Journal.files()[0] == j.path, "only the newest %d stay" % Journal.KEEP)
	for f: String in Journal.files(): DirAccess.remove_absolute(f)
	DirAccess.remove_absolute(Journal.folder)
	Journal.folder = Journal.HOME


func _bots(n: int, la: String, lb: String, from: int, each := 1) -> void:
	var wins := [0, 0, 0]
	var mins := 0.0
	var sums := [{}, {}]
	var slow := 0.0
	var took := 0
	var ticks := 0
	for g in range(from, from + n):
		var ends := []             # When every carrier was lost.
		var sim := duel(100 + g, each)
		var ai := []
		for f in sim.fleets:
			if [la, lb][f.team] != "passive": ai.append(Admiral.new(sim, f.id, [la, lb][f.team], g))
		while sim.winner < 0 and sim.tick < 40 * 60 * Sim.TPS:
			for a: Admiral in ai:
				a.step()
			var t0 := Time.get_ticks_usec()
			sim.step()
			slow = maxf(slow, (Time.get_ticks_usec() - t0) / 1000.0)
			took += Time.get_ticks_usec() - t0
			ticks += 1
			for e: Array in sim.events:
				if e[0] == "sunk" and e[1].slot < 0: ends.append("%s %.1f" % [e[1].fleet.nation, sim.tick / 1200.0])
			sim.events.clear()
		wins[sim.winner] += 1  # A draw is -1, the last entry.
		mins += sim.tick / 1200.0
		var stat := [{}, {}]
		for f in sim.fleets:
			for k: String in f.stat:
				stat[f.team][k] = stat[f.team].get(k, 0) + f.stat[k]
				sums[f.team][k] = sums[f.team].get(k, 0) + f.stat[k]
		if n <= 8: print("  %2d  %s  %.1f min  USA %s  Russia %s%s" % [g, ["USA", "Russia", "draw"][sim.winner], sim.tick / 1200.0, stat[0], stat[1], "  carriers lost: " + ", ".join(ends) if each > 1 else ""])
		sim.dispose()
	for t in 2:
		for k: String in sums[t]:
			sums[t][k] /= n
	print("  average USA %s  Russia %s" % sums)
	print("USA %s %d, Russia %s %d, draws %d, %.1f min on average, %.2f ms a tick, the slowest %.1f" % [la, wins[0], lb, wins[1], wins[2], mins / n, took / 1000.0 / maxi(1, ticks), slow])


## Nobody hears anything here, but who plays and who has to be quiet can be counted.
func _sounds() -> void:
	print("Sounds")
	var missing: Array = []
	var find := RegEx.create_from_string("(?:sound|Sfx\\.play|Sfx\\.at)\\(\"(\\w+)\"")
	for f in DirAccess.get_files_at("res://game"):
		if f.get_extension() == "gd":
			for m in find.search_all(FileAccess.get_file_as_string("res://game/" + f)):
				if not Sfx.KINDS.has(m.get_string(1)): missing.append(m.get_string(1))
	for w: String in Data.WEAPONS:
		if Data.WEAPONS[w].kind in ["asm", "sam", "rocket"] and not Sfx.KINDS.has(Sfx.LAUNCH.get(w, "")): missing.append(w)
	for a: Array in Sfx._sounds.values():
		if a.any(func(x: AudioStream) -> bool: return x == null): missing.append("a file")
	check(missing.is_empty(), "every sound that is asked for exists %s" % [missing])
	var count := func(key: String) -> int: return Sfx.voices.filter(func(v: Sfx.Voice) -> bool: return v.busy and (v.key == key or not key)).size()
	var mid := Vector2(1000, 1000)
	var run := func(time: float, rate: float) -> void:
		for i in int(time * 60.0):
			Sfx.hear(mid, 1.0, Vector2(1920, 1080), rate)
			Sfx._process(1.0 / 60.0)
	run.call(0.1, 1.0)
	for i in 100:
		for k: String in ["pop", "gun", "sam", "ciws", "fox", "flare", "rail", "cold", "snap", "splash"]: Sfx.at(k, mid + Vector2(i, 0), -8.0)
		run.call(0.02, 1.0)
	check(count.call("pop") <= 4 and count.call("") <= Sfx.voices.size(), "of a thousand small ones only a few play (%d)" % count.call(""))
	Sfx.at("magazine", mid, 4.0)
	check(count.call("magazine") == 1, "a magazine always finds a place")
	run.call(0.15, 1.0)
	check(Sfx._low[0] > 12.0 and Sfx._low[Sfx.TOP] == 0.0, "and everything else becomes quiet (-%d dB)" % Sfx._low[0])
	run.call(0.5, 0.0)
	var age: float = Sfx.voices.filter(func(v: Sfx.Voice) -> bool: return v.key == "magazine")[0].age
	run.call(2.0, 0.0)
	check(count.call("magazine") == 1 and is_equal_approx(age, Sfx.voices.filter(func(v: Sfx.Voice) -> bool: return v.key == "magazine")[0].age), "a paused battle keeps its sounds where they are")
	run.call(0.5, 0.3)
	check(Sfx._bend < 0.7, "slow motion is lower")
	for i in 120: Sfx._process(1.0 / 60.0)
	check(count.call("") == 0, "without a battle there is silence")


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
				var to: Sim.Ship = sim.fleets[1 - from.team].ships[sim.rnd(sim.fleets[1 - from.team].ships.size())]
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
