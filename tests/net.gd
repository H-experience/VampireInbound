extends Node
## Plays battles over bad networks in memory and checks that all computers see the same.
## godot --headless res://tests/net.tscn

var _fails := 0


## Leads a human fleet, with orders over the network like everybody else.
class Mate extends Admiral:
	var m: Match

	func _say(o: Dictionary) -> void:
		m.order(o)


## One computer.
class Desk:
	var m: Match
	var sim: Sim
	var game := 0
	var bots := {}
	var acc := 0.0
	var asleep := 0           ## Until then it does nothing: it loads, or hangs.
	var rng := RandomNumberGenerator.new()
	var prints := {}
	var held := 0             ## Milliseconds without a turn to play.
	var late: Array = []      ## How long own orders took, in ms.
	var sent := {}
	var spoil := 0            ## At this tick something goes wrong here.
	var able := 1e9           ## Ticks a second this computer can play.
	var left := 0.0
	var mate: Admiral         ## Plays instead of the random clicks.
	var serious := false
	var frame := 0            ## Milliseconds between two of its frames, if not as in _run().
	var last := 0

	func step(ms: int, dt: int) -> void:
		if ms < asleep or ms - last < frame: return
		if frame: dt = ms - last
		last = ms
		m.poll(ms)
		if m.reload:
			sim.dispose()
			sim = null
			game = 0
			m.reload = false
		if m.on and game != m.game and (m.hosting or m.called_up()):
			game = m.game
			sim = Sim.new(m.players(), m.seed_)
			m.played = 0
			m.here = m.hosting
			bots = {}
			mate = null
			acc = 0.0
			asleep = ms + rng.randi_range(200, 2500)
			return
		if not sim or not m.on and (m.hosting or m.store() == 0): return
		if not m.hosting and not m.here and m.total > 0 and m.store() == 0 and m.stream.size() == m.total: m.here = true
		if serious and not mate:
			mate = Admiral.new(sim, m.fleet(m.you), "hard", m.you) if m.hosting else Mate.new(sim, m.fleet(m.you), "hard", m.you)
			if not m.hosting: mate.m = m
		if sim.winner < 0 and not serious and rng.randf() < 0.0002 * dt: _click(ms)
		left = minf(left + able * dt / 1000.0, maxf(1.0, able / 20.0))
		var k: float = Battle.SPEEDS[m.speed]
		if m.hosting:
			m.over = sim.winner >= 0
			if m.over and serious: return
			if m.halt:
				if m.idle(sim):
					m.turn(sim, false)
					sim.order_now()
					sim.events.clear()
				return
			acc += dt / 1000.0 * Sim.TPS * k
			while acc >= 1.0 and not (serious and sim.winner >= 0):
				acc -= 1.0
				for i: int in m.bots().map(m.fleet):
					if not bots.has(i): bots[i] = Admiral.new(sim, i, "hard", i + 1)
					bots[i].step()
				if mate: mate.step()
				m.turn(sim)
				_go()
		else:
			acc += dt / 1000.0 * Sim.TPS * k * m.pace(k)
			var n := 0
			while acc >= 1.0 and not (serious and sim.winner >= 0):
				if m.store() == 0:
					if m.here and not m.halt:
						held += dt
						m.starved()
					acc = 1.0
					break
				var was := sim.log.size()
				if left < 1.0 and able < 1e9: break
				if m.next(sim):
					acc -= 1.0
					left -= 1.0
					_go()
				else:
					sim.order_now()
					sim.events.clear()
				for i in range(was, sim.log.size()):
					var o := str(sim.log[i][2])
					if sim.log[i][1] == m.fleet(m.you) and sent.has(o):
						late.append(ms - sent[o])
						sent.erase(o)
				n += 1
				if n > 400: break

	func _go() -> void:
		if mate and not m.hosting: mate.step()
		sim.step()
		sim.events.clear()
		if sim.tick == spoil: sim._rng += 1
		m.stepped(sim)
		if sim.tick % 50 == 0: prints[sim.tick] = sim.fingerprint()

	func _click(ms: int) -> void:
		var f := sim.fleets[m.fleet(m.you)]
		var o: Dictionary
		match rng.randi() % 6:
			0: o = {"t": "marker", "x": rng.randi() % Sim.W, "y": rng.randi() % Sim.H}
			1: o = {"t": "air", "scout": rng.randi() % 50, "defend": rng.randi() % 50}
			2: o = {"t": "buy", "item": Data.NATIONS[f.nation].shop[rng.randi() % 8].id}
			3: o = {"t": "strike", "target": sim.ships[rng.randi() % sim.ships.size()].id, "pct": 100}
			4: o = {"t": "stance", "v": rng.randi() % 2}
			5:
				var foes := sim.ships.filter(func(s: Sim.Ship) -> bool: return s.team != f.team and sim.known(s)).slice(0, 3)
				o = {"t": "salvo", "aim": foes.map(func(s: Sim.Ship) -> Array: return [s.id, 1]), "fire": {}, "together": true, "escort": true}
		if m.hosting: sim.order(m.fleet(m.you), o)
		else:
			sent[str(o)] = ms
			m.order(o)


func check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	_fails += int(not ok)


func _net(delay: int, jitter: int, loss: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	return {"lines": {}, "rng": rng, "delay": delay, "jitter": jitter, "loss": loss, "twice": 0.05}


func _side(m: Match, seed_: int) -> Desk:
	var s := Desk.new()
	s.m = m
	s.rng.seed = seed_
	return s


## Lets the time go by until f is true.
func _run(all: Array, t: Array, secs: float, f := Callable(), dt := 16) -> void:
	var end: int = t[0] + int(secs * 1000)
	while t[0] < end:
		t[0] += dt
		for s: Desk in all: s.step(t[0], dt)
		if f.is_valid() and f.call(): return


func _same(a: Desk, b: Desk) -> bool:
	var n := 0
	for k: int in a.prints:
		if b.prints.has(k):
			n += 1
			if a.prints[k] != b.prints[k]:
				print("        differs at tick ", k)
				return false
	return n > 5


func _ready() -> void:
	Career.reset("user://test_career.json")      # Never the player's career.
	for c: Array in [[5, 3, 0.0, "in the same house"], [45, 20, 0.02, "across the country"], [140, 90, 0.15, "across the world with bad wireless"]]:
		_duel(c[0], c[1], c[2], c[3])
	_trouble()
	_many()
	_closed()
	_lobby()
	_hiccups()
	for a: Array in [[50, 7, 0], [7, 50, 0], [50, 7, 2], [7, 50, 2]]: _frames(a[0], a[1], a[2])
	_slow()
	_dirt()
	_bad()
	_whole(1, 0)
	_whole(2, 40)
	_pauses()
	print("All good" if _fails == 0 else "%d failed" % _fails)
	get_tree().quit(_fails)


func _duel(delay: int, jitter: int, loss: float, what: String) -> void:
	print("1 against 1, ", what)
	var net := _net(delay, jitter, loss)
	var h := _side(Match.open(Wire.make(net, "h"), "Anna"), 1)
	var g := _side(Match.join(Wire.make(net, "g", "h"), "Ben"), 2)
	var t := [0]
	_run([h, g], t, 10, func() -> bool: return g.m.you == 1)
	check(g.m.you == 1 and h.m.seats[1].name == "Ben", "a guest joins")
	check(not h.m.can_start(), "nobody has to start unprepared")
	g.m.ask({"t": "set", "on": true})
	h.m.ask({"t": "nation", "v": "russia"})
	_run([h, g], t, 10, func() -> bool: return h.m.can_start() and g.m.seats[1].nation == "usa")
	check(h.m.can_start() and g.m.seats[0].nation == "russia" and g.m.seats[1].nation == "usa", "the host changes sides and the guest is ready")
	h.m.start(78)
	_run([h, g], t, 20, func() -> bool: return h.sim != null and h.sim.tick > 0 and g.m.here)
	var from: int = t[0]
	var bytes: int = net.lines.h.bytes
	_run([h, g], t, 120)
	var secs: float = (t[0] - from) / 1000.0
	check(_same(h, g), "the same battle, tick %d and %d" % [h.sim.tick, g.sim.tick])
	check(h.sim.tick > secs * 19.0, "the host is never held up (%d ticks in %d s)" % [h.sim.tick, secs])
	var late := 0
	for x: int in g.late: late += x
	var mean := late / maxi(1, g.late.size())
	print("        orders of the guest count after %d ms, stood still for %d ms, store %.1f turns, ping %d, %.1f KB/s, largest packet %d" % [mean, g.held, g.m.cushion, g.m.ping, (net.lines.h.bytes - bytes) / secs / 1024.0, net.lines.h.most])
	check(g.late.size() > 3 and mean < delay * 2 + jitter * 3 + 400, "orders arrive soon")
	check(g.held < secs * 1000 * 0.02, "the guest sees a smooth battle")
	check(net.lines.h.most < 1400 and net.lines.g.most < 1400, "packets fit through everywhere")
	h.m.ask({"t": "speed", "v": 2})
	_run([h, g], t, 2)
	check(h.m.speed == 0, "faster only if both want it")
	g.m.ask({"t": "speed", "v": 1})
	_run([h, g], t, 2)
	check(h.m.speed == 1 and g.m.speed == 1, "then the slower wish counts")
	g.m.ask({"t": "pause", "on": true})
	_run([h, g], t, 3)
	var at := h.sim.tick
	h.sim.order(0, {"t": "marker", "x": 30 * Sim.U, "y": 20 * Sim.U})
	g.m.order({"t": "marker", "x": 60 * Sim.U, "y": 40 * Sim.U})
	h.rng.seed = 0
	_run([h, g], t, 2)
	check(h.sim.tick == at and g.sim.tick == at and h.m.halt == "Paused by Ben", "the guest pauses (%d %d %d %s)" % [at, h.sim.tick, g.sim.tick, h.m.halt])
	check(h.sim.log.any(func(o: Array) -> bool: return o[1] == 1 and o[2].get("x") == 60 * Sim.U) and g.sim.log.size() == h.sim.log.size() and g.sim.fingerprint() == h.sim.fingerprint(), "orders during a pause count at once on both sides")
	h.m.ask({"t": "pause", "on": false})
	_run([h, g], t, 60)
	check(h.sim.tick > at and _same(h, g), "and it goes on")
	g.m.ask({"t": "say", "text": "good\nluck"})
	_run([h, g], t, 3)
	check(h.m.log[-1][1] == "Ben" and h.m.log[-1][2] == "goodluck" and g.m.log[-1][2] == "goodluck", "people can talk")
	g.m.close()
	_run([h, g], t, 6)
	check(h.m.seats[1].who == Match.Who.CPU or h.m.seats[1].away, "a guest who leaves is replaced")
	h.sim.dispose()
	g.sim.dispose()


func _trouble() -> void:
	print("Trouble")
	var net := _net(40, 15, 0.03)
	var h := _side(Match.open(Wire.make(net, "h"), "Anna"), 1)
	var g := _side(Match.join(Wire.make(net, "g", "h"), "Ben"), 2)
	var t := [0]
	g.m.ask({"t": "set", "on": true})
	_run([h, g], t, 10, func() -> bool: return h.m.can_start())
	h.m.start(5)
	_run([h, g], t, 60)
	net.lines.g.dead = true
	_run([h, g], t, 10)
	check(h.m.halt == "Waiting for Ben" and g.m.lost_at > 0, "both notice that the line is dead")
	var at := h.sim.tick
	net.lines.g.dead = false
	_run([h, g], t, 10)
	check(h.sim.tick > at + 100 and _same(h, g) and g.m.lost_at == 0, "it comes back and the battle goes on")
	net.lines.g.dead = true      # The game of the guest crashes and is started again.
	_run([h], t, 60)
	check(h.m.seats[1].who == Match.Who.CPU and h.m.halt == "", "later the computer takes over")
	var g2 := _side(Match.join(Wire.make(net, "g2", "h"), "Ben"), 3)
	g2.m.old_token = g.m._token
	_run([h, g2], t, 30)
	check(h.m.seats[1].who == Match.Who.HUMAN and g2.m.you == 1 and _same(h, g2) and g2.sim.tick > h.sim.tick - 30, "started again, the guest gets the fleet back (%d, %d)" % [h.sim.tick, g2.sim.tick if g2.sim else -1])
	g2.spoil = g2.sim.tick + 10
	_run([h, g2], t, 12)
	check(g2.m.dropped == 1, "a difference is found")
	g2.prints = {}
	g2.spoil = 0
	_run([h, g2], t, 20)
	check(_same(h, g2) and g2.m.dropped == 1 and g2.sim.tick > h.sim.tick - 30, "and repaired")
	var x := _side(Match.join(Wire.make(net, "x", "h"), "Carl"), 4)
	_run([h, g2, x], t, 3)
	check(x.m.error == "The battle has already begun", "a stranger is told why not: " + x.m.error)
	g2.m.give_up()
	_run([h, g2], t, 3)
	check(h.m.seats[1].who == Match.Who.CPU and not g2.m.called_up(), "the guest goes back to the lobby")
	h.m.stop()
	_run([h, g2], t, 3)
	check(not g2.m.on and h.m.seats[1].who == Match.Who.HUMAN, "the host too")
	g2.m.ask({"t": "set", "on": true})
	_run([h, g2], t, 3)
	h.m.start(6)
	h.prints = {}
	g2.prints = {}
	_run([h, g2], t, 60)
	check(h.sim.tick > 900 and _same(h, g2), "and they fight again")
	h.m.close()
	_run([h, g2], t, 3)
	check(g2.m.error == "Anna closed the game", "the host closes: " + g2.m.error)


func _many() -> void:
	print("3 against 3 with one computer")
	var net := _net(50, 30, 0.04)
	var h := _side(Match.open(Wire.make(net, "h"), "Anna"), 1)
	h.m.resize(3)
	for i in range(1, 6): h.m.set_seat(i, Match.Who.OPEN)
	var all := [h]
	for i in 4: all.append(_side(Match.join(Wire.make(net, "g%d" % i, "h"), "Ben"), 10 + i))
	var t := [0]
	_run(all, t, 4, func() -> bool: return all.all(func(s: Desk) -> bool: return s.m.you >= 0))
	for i in 4: all[i + 1].m.ask({"t": "set", "on": true})
	h.m.set_seat(h.m.seats.find_custom(func(s: Dictionary) -> bool: return s.who == Match.Who.OPEN), Match.Who.CPU)
	_run(all, t, 10, func() -> bool: return h.m.can_start())
	check(h.m.can_start() and h.m.seats.map(func(s: Dictionary) -> String: return s.name).filter(func(n: String) -> bool: return n == "Ben").size() == 1, "four join and all have different names")
	var cpu := h.m.seats.find_custom(func(s: Dictionary) -> bool: return s.who == Match.Who.CPU)
	all[1].m.ask({"t": "seat", "v": cpu})
	_run(all, t, 2)
	check(all[1].m.you == cpu and h.m.seats[cpu].who == Match.Who.HUMAN, "one changes the place")
	h.m.start(9)
	_run(all, t, 60)
	for i in 4: check(_same(h, all[i + 1]), "guest %d sees the same, tick %d of %d" % [i + 1, all[i + 1].sim.tick, h.sim.tick])


## Places can be closed: 2 against 1, and the guest sits behind a closed place, so places and fleets are counted apart.
func _closed() -> void:
	print("2 against 1, a place closed")
	var net := _net(40, 20, 0.02)
	var h := _side(Match.open(Wire.make(net, "h"), "Anna"), 1)
	h.m.resize(2)
	check(h.m.seats.slice(1).all(func(s: Dictionary) -> bool: return s.who == Match.Who.OPEN), "new places wait for players")
	h.m.set_seat(1, Match.Who.CLOSED)
	h.m.set_seat(2, Match.Who.CPU, "hard")
	var g := _side(Match.join(Wire.make(net, "g", "h"), "Ben"), 2)
	var t := [0]
	_run([h, g], t, 10, func() -> bool: return g.m.you >= 0)
	check(g.m.you == 3 and h.m.fleet(3) == 2 and g.m.fleet(1) == -1, "the guest gets the open place, not the closed one")
	g.m.ask({"t": "seat", "v": 1})
	_run([h, g], t, 2)
	check(g.m.you == 3, "and can't sit at the closed one")
	h.m.set_seat(3, Match.Who.CLOSED)
	g.m.ask({"t": "set", "on": true})
	_run([h, g], t, 2)
	check(not h.m.can_start() and not h.m.both_sides(), "each side needs a fleet")
	g = _side(Match.join(Wire.make(net, "g2", "h"), "Ben"), 3)
	h.m.set_seat(3, Match.Who.OPEN)
	h.m.set_seat(1, Match.Who.CLOSED)
	_run([h, g], t, 10, func() -> bool: return g.m.you >= 0)
	g.m.ask({"t": "set", "on": true})
	_run([h, g], t, 10, func() -> bool: return h.m.can_start())
	check(h.m.can_start() and h.m.players().size() == 3, "two against one can start")
	h.m.start(13)
	_run([h, g], t, 40)
	check(h.sim.fleets.size() == 3 and h.sim.fleets.filter(func(f: Sim.Fleet) -> bool: return f.team == 0).size() == 2, "the battle has two fleets against one")
	check(h.sim.log.any(func(o: Array) -> bool: return o[1] == 2) and h.sim.log.any(func(o: Array) -> bool: return o[1] == 1), "the guest and the computer both give orders to their own fleets")
	check(_same(h, g) and g.sim.tick > 600, "the guest sees the same battle, tick %d" % g.sim.tick)


## Garbage must not hurt anybody.
func _dirt() -> void:
	print("Garbage")
	var net := _net(5, 0, 0.0)
	net.twice = 0.0
	var h := _side(Match.open(Wire.make(net, "h"), "Anna"), 1)
	var g := _side(Match.join(Wire.make(net, "g", "h"), "Ben"), 2)
	var t := [0]
	g.m.ask({"t": "set", "on": true})
	_run([h, g], t, 5, func() -> bool: return h.m.can_start())
	h.m.start(5)
	_run([h, g], t, 10)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var bad: Array = [null, 1, -5, "x", [], {}, [1], {"t": 3}, {"t": "salvo", "aim": [[1], 2, ["a", 1]], "fire": {1: 2}}, {"t": "marker", "x": "a"}, 1.5, true,
		{"t": "buy", "item": "nimitz"}, {"t": "say", "text": 7}, {"t": "seat", "v": 99}, {"t": "nation", "v": []}, {"t": "speed", "v": "x"}, {"t": "done", "v": 1}]
	for i in 3000:
		var to_host := i % 2 == 0
		var v: Array
		if to_host:
			v = ["g", Match.PROTO, g.m._build, g.m._token, "", "Ben", 1, 5, true, [], [0, 0], 0, 0, 0, 5]
			if rng.randf() < 0.5: v[9] = [[h.m.peer_of(1).got + 1 if h.m.peer_of(1) else 1, bad[rng.randi() % bad.size()]]]
			else: v[rng.randi_range(0, v.size() - 1)] = bad[rng.randi() % bad.size()]
		else:
			v = ["h", 1, 0, 1, true, [], ["", "", 0, 0], 0, [], [], 1 << 40, 0, h.m._id]
			v[rng.randi_range(0, v.size() - 1)] = bad[rng.randi() % bad.size()]
			if rng.randf() < 0.3: v[8] = [bad[rng.randi() % bad.size()], [true, [[0, bad[rng.randi() % bad.size()]]]]]
			if rng.randf() < 0.3: v[5] = [[bad[rng.randi() % bad.size()], {"nation": []}], 5]
		var b := var_to_bytes(v)
		if rng.randf() < 0.2: b = b.slice(0, rng.randi() % b.size())
		var out := PackedByteArray([86, 73, int(rng.randf() < 0.1)])
		out.append_array(b)
		if to_host: net.lines.g.send("h", out)
		else: net.lines.h.send("g", out)
		if i % 100 == 99: _run([h], t, 0.1)
	g.m.poll(t[0] + 1000)
	var at := h.sim.tick
	_run([h], t, 70)
	check(h.sim.tick > at + 300, "the host sails on")


func _pair(net: Dictionary) -> Array:
	return [_side(Match.open(Wire.make(net, "h"), "Anna"), 1), _side(Match.join(Wire.make(net, "g", "h"), "Ben"), 2)]


## Puts both into a battle.
func _begin(all: Array, t: Array, seed_: int, secs := 10.0) -> void:
	for d: Desk in all.slice(1): d.m.ask({"t": "set", "on": true})
	_run(all, t, 20, func() -> bool: return all[0].m.can_start())
	all[0].m.start(seed_)
	_run(all, t, secs)


## Who comes, goes and comes back before and after a battle.
func _lobby() -> void:
	print("Lobby")
	var net := _net(40, 60, 0.05)
	var p := _pair(net)
	var h: Desk = p[0]
	var g: Desk = p[1]
	var t := [0]
	_run(p, t, 5, func() -> bool: return g.m.you == 1)
	h.m.seats[0].rank = 5
	g.m.ask({"t": "rank", "v": 7})
	_run(p, t, 3)
	check(h.m.seats[1].rank == 7 and g.m.seats[1].rank == 7 and g.m.seats[0].rank == 5, "both see each other's rank")
	g.m.ask({"t": "rank", "v": 99})
	_run(p, t, 3)
	check(h.m.seats[1].rank == Career.RANKS.size() - 1, "no rank above the top")
	g.m.ask({"t": "say", "text": "one"})
	_run(p, t, 2)
	g.asleep = t[0] + 7000       # Somebody holds the window for a while.
	_run(p, t, 6)
	check(h.m.seats[1].who == Match.Who.OPEN, "who does not answer loses the place")
	_run(p, t, 5)
	g.m.ask({"t": "set", "on": true})
	_run(p, t, 3)
	check(h.m.seats[1].who == Match.Who.HUMAN and h.m.can_start(), "and gets it back, and the button works")
	h.m.start(5)
	_run(p, t, 30)
	g.m.ask({"t": "pause", "on": true})
	_run(p, t, 2)
	check(h.m.halt == "Paused by Ben", "the guest pauses")
	g.m.close()
	_run([h], t, 3)
	check(h.m.halt == "", "and leaves, so the battle goes on")
	h.m.stop()
	check(h.m.seats[1].who == Match.Who.OPEN, "the place is free for the next battle")
	g = _side(Match.join(Wire.make(net, "g3", "h"), "Ben"), 3)
	_run([h, g], t, 3)
	check(g.m.you == 1 and h.m.seats[1].name == "Ben", "and the same guest may have it")
	h.m.set_seat(1, Match.Who.OPEN)
	_run([h, g], t, 4)
	check(g.m.error != "" and h.m.seats[1].who == Match.Who.OPEN, "who is removed stays away: " + g.m.error)
	# The host ends the battle while a guest is still behind.
	g = _side(Match.join(Wire.make(net, "g4", "h"), "Ben"), 4)
	_begin([h, g], t, 6, 30)
	g.prints = {}
	h.prints = {}
	_run([h, g], t, 30)
	net.lines.g4.dead = true
	_run([h, g], t, 3)
	h.m.stop()
	net.lines.g4.dead = false
	_run([h, g], t, 4)
	check(not g.m.on and g.sim.tick == h.sim.tick and _same(h, g), "the last turns arrive although the host has gone back (%d, %d)" % [h.sim.tick, g.sim.tick])
	# The game of the host crashes and is started again at the same address.
	g.m.ask({"t": "set", "on": true})
	g.m.give_up()
	_begin([h, g], t, 7)
	var h2 := _side(Match.open(Wire.make(net, "h"), "Anna"), 1)
	_run([h2, g], t, 3)
	check(g.m.error == "The game of the host was started again", "a guest notices that the host has crashed: " + g.m.error)


## One computer stands still for a moment.
func _hiccups() -> void:
	print("Hiccups")
	var p := _pair(_net(40, 15, 0.01))
	var h: Desk = p[0]
	var g: Desk = p[1]
	var t := [0]
	_begin(p, t, 78, 30)
	var was := g.m.cushion
	h.asleep = t[0] + 900
	_run(p, t, 5)
	check(g.m.cushion < was + 2.5, "orders are not slow afterwards (store %.1f, then %.1f)" % [was, g.m.cushion])
	for who: Desk in p:
		who.asleep = t[0] + 4000
		_run(p, t, 8)
		check(h.m.halt == "" and g.sim.tick > h.sim.tick - 15 and g.m.lost_at == 0, "four seconds do no harm (%d, %d)" % [h.sim.tick, g.sim.tick])
	g.asleep = t[0] + 9000
	_run(p, t, 7)
	var at := h.sim.tick
	check(h.m.halt.begins_with("Waiting for Ben"), "nine seconds: the battle waits")
	_run(p, t, 8)
	check(h.sim.tick > at + 60 and g.sim.tick > h.sim.tick - 15 and _same(h, g), "and goes on")


## A computer that is too weak for the speed.
func _slow() -> void:
	print("A slow computer")
	var p := _pair(_net(40, 15, 0.01))
	var h: Desk = p[0]
	var g: Desk = p[1]
	var t := [0]
	_begin(p, t, 78)
	h.m.ask({"t": "speed", "v": 2})
	g.m.ask({"t": "speed", "v": 2})
	g.able = 50.0
	var most := 0
	for i in 60:
		_run(p, t, 1)
		most = maxi(most, g.m.total - g.m.played)
	check(h.m.speed == 1 or h.m.speed == 0, "the battle gets slower")
	check(most < 600 and g.m.total - g.m.played < 60, "it is never far behind (%d turns at most, %d now)" % [most, g.m.total - g.m.played])
	g.able = 15.0
	_run(p, t, 60)
	check(g.m.total - g.m.played < 200 and h.m.seats[1].who == Match.Who.HUMAN, "far too slow: the battle waits for it (%d turns behind)" % (g.m.total - g.m.played))
	check(_same(h, g), "the same battle")


## A guest and a host who mean harm.
func _bad() -> void:
	print("Cheaters")
	var net := _net(20, 5, 0.0)
	var h := _side(Match.open(Wire.make(net, "h"), "Anna"), 1)
	h.m.resize(2)
	h.m.set_seat(1, Match.Who.OPEN)
	h.m.set_seat(2, Match.Who.OPEN)
	var g := _side(Match.join(Wire.make(net, "g", "h"), "Ben"), 2)
	var x := _side(Match.join(Wire.make(net, "x", "h"), "Eve"), 3)
	var t := [0]
	_run([h, g], t, 3)
	_begin([h, g, x], t, 5, 20)
	var fire := {}
	for k: String in Data.WEAPONS: fire[k] = 999
	for i in 400: fire["nonsense %d" % i] = 3
	for i in 3000: x.m._out.append([x.m._sent + i + 1, {"t": "salvo", "aim": range(60).map(func(k: int) -> Array: return [k * 7919, 3]), "fire": {"harpoon": i}, "together": true, "escort": true}])
	x.m._sent += 3000
	x.m.ask({"t": "salvo", "aim": [], "fire": fire})
	for i in 50: x.m.ask({"t": "say", "text": "spam %d" % i})
	var lines: int = h.m._lines
	_run([h, g, x], t, 30)
	check(net.lines.h.most < 1800 and g.sim.tick > h.sim.tick - 20 and _same(h, g), "a flood of orders hurts nobody (largest packet %d, %d, %d)" % [net.lines.h.most, h.sim.tick, g.sim.tick])
	for i in 50: x.m.ask({"t": "say", "text": "spam %d" % i})
	x.m._out = x.m._out.filter(func(o: Array) -> bool: return o[1].t == "say")
	if x.m._out: h.m.peer_of(x.m.you).got = x.m._out[0][0] - 1
	_run([h, g, x], t, 10)
	check(h.m._lines - lines < 60, "a flood of messages neither (%d lines)" % (h.m._lines - lines))
	# A fingerprint that is none, and a battle that is never the same.
	for i in 8:
		h.m._prints[1 << 30 | i] = 5
		var v := ["g", Match.PROTO, x.m._build, x.m._token, "", "Eve", 1, 5, true, [], [1 << 30 | i, "x" if i % 2 else 7], 0, 0, 0, 5]
		var b := PackedByteArray([86, 73, 0])
		b.append_array(var_to_bytes(v))
		net.lines.x.send("h", b)
		_run([h, g], t, 0.1)
	_run([h, g, x], t, 3)
	check(h.m.peer_of(2) == null and h.m.seats[2].who == Match.Who.CPU and x.m.error != "", "who never has the same battle has to go, the computer leads the fleet: " + x.m.error)
	_run([h, g], t, 5)
	check(h.m.halt == "" and _same(h, g), "the others sail on")
	# The host.
	var ms := Time.get_ticks_msec()
	var counts := []
	for i in 5000: counts.append(1 << 40)
	for v: Array in [["h", 1, 0, 1, true, [], ["".rpad(9000, "x"), "", 0, 1 << 60], g.m.stream.size(), counts, [], 1 << 40, 0, h.m._id],
			["h", 900, 0, 1, true, [], ["", "", 0, 0], 0, [], [[1 << 40, "".rpad(5000, "y"), "".rpad(5000, "z")]], 1 << 41, 0, h.m._id],
			["h", 1, 0, 1, true, [[{"nation": "usa", "level": "normal", "team": 0}, {"nation": "usa", "level": "normal", "team": 0}], 5], ["", "", 0, 0], 0, [], [], 1 << 42, 0, h.m._id]]:
		g.m._from_host(v)
		check(g.m.you < g.m.seats.size() and g.m.halt.length() < 300 and g.m.log[-1][2].length() <= 160 and g.m.seats[0].team != g.m.seats[1].team, "nonsense from the host")
	check(Time.get_ticks_msec() - ms < 1000, "takes no time (%d ms)" % (Time.get_ticks_msec() - ms))


## From the first to the last turn over a bad network, at all speeds. In the middle the guest is away for so long that the computer takes over.
func _whole(each: int, away: int) -> void:
	print("A whole battle, %d against %d" % [each, each])
	var net := _net(110, 80, 0.1)
	var h := _side(Match.open(Wire.make(net, "h"), "Anna"), 1)
	h.m.resize(each)
	for i in range(1, each * 2): h.m.set_seat(i, Match.Who.OPEN if i == 1 else Match.Who.CPU, "hard")
	var g := _side(Match.join(Wire.make(net, "g", "h"), "Ben"), 2)
	h.serious = true
	g.serious = true
	var t := [0]
	_begin([h, g], t, 5, 60)
	for d: Desk in [h, g]: d.m.ask({"t": "speed", "v": 1})
	_run([h, g], t, 30)
	for d: Desk in [h, g]: d.m.ask({"t": "speed", "v": 2})
	_run([h, g], t, 20)
	if away:
		net.lines.g.dead = true
		_run([h, g], t, 70)
		check(h.m.seats[1].who == Match.Who.CPU and h.m.halt == "", "the computer takes over")
		net.lines.g.dead = false
		_run([h, g], t, 15)
		check(h.m.seats[1].who == Match.Who.HUMAN, "and gives the fleet back")
	var bytes: int = net.lines.h.bytes
	var from: int = t[0]
	_run([h, g], t, 1800, func() -> bool: return h.sim.winner >= 0)
	var secs: float = (t[0] - from) / 1000.0
	if each == 1: h.m.stop()           # Whoever is quick goes back to the lobby at once.
	_run([h, g], t, 15, func() -> bool: return g.sim.winner >= 0)
	check(h.sim.winner >= 0 and g.sim.winner == h.sim.winner, "the same winner: %d and %d" % [h.sim.winner, g.sim.winner])
	check(g.sim.tick == h.sim.tick and g.sim.fingerprint() == h.sim.fingerprint() and _same(h, g) and g.m.dropped == 0, "the same end, tick %d and %d" % [h.sim.tick, g.sim.tick])
	print("        %d turns with %d orders, stood still for %d ms, store %.1f, ping %d, %.1f KB/s to the guest, largest packet %d" % [h.m.stream.size(), h.sim.log.size(), g.held, g.m.cushion, g.m.ping, (net.lines.h.bytes - bytes) / secs / 1024.0, net.lines.h.most])
	h.sim.dispose()
	g.sim.dispose()


## 20 frames a second on one side, 144 on the other.
func _frames(host: int, guest: int, speed: int) -> void:
	var p := _pair(_net(40, 15, 0.01))
	var h: Desk = p[0]
	var g: Desk = p[1]
	var t := [0]
	_begin(p, t, 78)
	for d: Desk in p: d.m.ask({"t": "speed", "v": speed})
	h.frame = host
	g.frame = guest
	_run(p, t, 5, Callable(), 1)
	g.held = 0
	var at := h.sim.tick
	_run(p, t, 20, Callable(), 1)
	var k: float = Battle.SPEEDS[speed]
	check(absf(h.sim.tick - at - 400 * k) < 8 * k and g.held < 800 and h.sim.tick - g.sim.tick < 8 * k and _same(h, g), "frames of %d and %d ms at %dx: stood still for %d ms, %d turns behind, store %.1f" % [host, guest, k, g.held, h.sim.tick - g.sim.tick, g.m.cushion])


## A quick match: three pauses each, a minute at most.
func _pauses() -> void:
	print("Pauses in a quick match")
	var p := _pair(_net(30, 10, 0.0))
	var h: Desk = p[0]
	var g: Desk = p[1]
	h.m.duel = true
	g.m.duel = true
	var t := [0]
	_run(p, t, 10, func() -> bool: return g.m.you == 1)
	_begin(p, t, 11, 5.0)
	var ok := 0
	for i in 3:
		g.m.ask({"t": "pause", "on": true})
		_run(p, t, 3, func() -> bool: return h.m.paused_by == "Ben" and g.m.paused_by == "Ben")
		ok += int(h.m.paused_by == "Ben" and g.m.paused_by == "Ben")
		g.m.ask({"t": "pause", "on": false})
		_run(p, t, 3, func() -> bool: return h.m.paused_by == "" and g.m.paused_by == "")
	check(ok == 3, "the guest pauses three times")
	g.m.ask({"t": "pause", "on": true})
	_run(p, t, 3)
	check(h.m.paused_by == "" and h.m.log.any(func(l: Array) -> bool: return "no pauses left" in str(l[2])), "the fourth time it says no")
	h.m.ask({"t": "pause", "on": true})
	_run(p, t, 2)
	check(g.m.paused_by == "Anna", "the host still has its own")
	_run(p, t, 58)
	check(h.m.paused_by == "Anna", "a pause lasts")
	_run(p, t, 5)
	check(h.m.paused_by == "" and g.m.paused_by == "", "but at most a minute")
	var tick := h.sim.tick
	_run(p, t, 20)
	check(h.sim.tick > tick and _same(h, g), "then the battle goes on, the same on both")
	g.m.order({"t": "surrender"})
	_run(p, t, 5, func() -> bool: return h.sim.winner >= 0 and g.sim.winner >= 0)
	check(h.sim.winner == 0 and g.sim.winner == 0 and h.sim.surrendered == 1, "the guest surrenders, both see the host win")
