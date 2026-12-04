extends Node
## Plays battles over bad networks in memory and checks that all computers see the same.
## godot --headless res://tests/net.tscn

var _fails := 0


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

	func step(ms: int, dt: int) -> void:
		if ms < asleep: return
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
			acc = 0.0
			asleep = ms + rng.randi_range(200, 2500)
			return
		if not sim or not m.on: return
		if not m.hosting and not m.here and m.total > 0 and m.store() == 0 and m.stream.size() == m.total: m.here = true
		if sim.winner < 0 and rng.randf() < 0.0002 * dt: _click(ms)
		var k: float = Battle.SPEEDS[m.speed]
		if m.hosting:
			m.over = sim.winner >= 0
			if m.halt:
				if m.idle(sim):
					m.turn(sim, false)
					sim.order_now()
					sim.events.clear()
				return
			acc += dt / 1000.0 * Sim.TPS * k
			while acc >= 1.0:
				acc -= 1.0
				for i: int in m.bots():
					if not bots.has(i): bots[i] = Admiral.new(sim, i, "hard", i + 1)
					bots[i].step()
				m.turn(sim)
				_go()
		else:
			acc += dt / 1000.0 * Sim.TPS * k * m.pace(k)
			var n := 0
			while acc >= 1.0:
				if m.store() == 0:
					if m.here and not m.halt:
						held += dt
						m.starved()
					acc = 1.0
					break
				var was := sim.log.size()
				if m.next(sim):
					acc -= 1.0
					_go()
				else:
					sim.order_now()
					sim.events.clear()
				for i in range(was, sim.log.size()):
					var o := str(sim.log[i][2])
					if sim.log[i][1] == m.you and sent.has(o):
						late.append(ms - sent[o])
						sent.erase(o)
				n += 1
				if n > 400: break

	func _go() -> void:
		sim.step()
		sim.events.clear()
		if sim.tick == spoil: sim._rng += 1
		m.stepped(sim)
		if sim.tick % 50 == 0: prints[sim.tick] = sim.fingerprint()

	func _click(ms: int) -> void:
		var f := sim.fleets[m.you]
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
		if m.hosting: sim.order(m.you, o)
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
func _run(all: Array, t: Array, secs: float, f := Callable()) -> void:
	var end: int = t[0] + int(secs * 1000)
	while t[0] < end:
		t[0] += 16
		for s: Desk in all: s.step(t[0], 16)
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
	for c: Array in [[5, 3, 0.0, "in the same house"], [45, 20, 0.02, "across the country"], [140, 90, 0.15, "across the world with bad wireless"]]:
		_duel(c[0], c[1], c[2], c[3])
	_trouble()
	_many()
	_dirt()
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
	h.m.start(77)
	_run([h, g], t, 20, func() -> bool: return h.sim != null and h.sim.tick > 0 and g.m.here)
	var from: int = t[0]
	var bytes: int = net.lines.h.bytes
	_run([h, g], t, 180)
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
			v = ["g", Match.PROTO, g.m._build, g.m._token, "", "Ben", 1, 5, true, [], [0, 0], 0, 0, 0]
			if rng.randf() < 0.5: v[9] = [[h.m.peer_of(1).got + 1 if h.m.peer_of(1) else 1, bad[rng.randi() % bad.size()]]]
			else: v[rng.randi_range(0, v.size() - 1)] = bad[rng.randi() % bad.size()]
		else:
			v = ["h", 1, 0, 1, true, [], ["", "", 0, 0], 0, [], [], 1 << 40, 0]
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
