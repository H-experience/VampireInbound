extends Node
## Two players through tools/relay.py on this computer. Start it first:  python3 tools/relay.py 41399 127.0.0.1
## godot --headless res://tests/relay.tscn

const URL := "ws://127.0.0.1:41399"
var _fails := 0
var _all: Array[Match] = []


func _process(_d: float) -> void:
	for m in _all: m.poll(Time.get_ticks_msec())


func check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	_fails += int(not ok)


func _until(f: Callable, secs := 6.0) -> bool:
	var end := Time.get_ticks_msec() + secs * 1000.0
	while not f.call() and Time.get_ticks_msec() < end: await get_tree().process_frame
	return f.call()


## The game with this code on the public list, which Seek fetches while somebody looks at it.
func _listed(code: String) -> Array:
	Seek.look_at_games()
	for g: Array in Seek.games:
		if g[0] == code: return g
	return []


func _ready() -> void:
	var r := Relay.hosting(null, URL)
	var h := Match.open(r, "Anna")
	_all.append(h)
	check(await _until(func() -> bool: return r.code != ""), "the host gets a code: " + r.code)
	check(Relay.is_code(r.code) and not Relay.is_code("10.0.0.1") and not Relay.is_code("hosts"), "codes are told from addresses")
	h.public = true
	Seek.url = URL
	check(await _until(func() -> bool: return _listed(r.code) == [r.code, 1, 2, false, "Anna"]), "a public game is on the list: %s" % [_listed(r.code)])
	check(await _until(func() -> bool: return Seek.open_games == 1, 8.0), "and counts as an open game")
	var wrong := Match.join(Relay.joining("AAAAA", URL), "Carl")
	_all.append(wrong)
	check(await _until(func() -> bool: return wrong.error != ""), "a wrong code: " + wrong.error)
	var g := Match.join(Relay.joining(r.code.to_lower(), URL), "Ben")
	_all.append(g)
	check(await _until(func() -> bool: return g.you == 1), "a guest joins with the code")
	check(await _until(func() -> bool: return _listed(r.code).size() == 5 and _listed(r.code)[1] == 0), "the list shows the place as taken")
	g.ask({"t": "set", "on": true})
	check(await _until(h.can_start), "and is ready")
	h.start(5)
	h.here = true
	check(await _until(func() -> bool: return g.on), "the battle starts")
	var sim := Sim.new(h.players(), 5)
	g.here = true
	for i in 100:
		if i == 30: r._ws.close()      # The line of the host breaks.
		h.turn(sim)
		sim.step()
		await get_tree().process_frame
	check(await _until(func() -> bool: return g.stream.size() == 100, 10.0), "all turns arrive, also after the line of the host broke (%d)" % g.stream.size())
	check(await _until(func() -> bool: return h.seats[1].ping > 0), "the way takes %d ms" % h.seats[1].ping)
	check(await _until(func() -> bool: return _listed(r.code).size() == 5 and _listed(r.code)[3], 8.0), "after the broken line the game is listed again, under way")
	h.public = false
	check(await _until(func() -> bool: return _listed(r.code).is_empty() and Seek.games_at > 0), "made private it leaves the list")
	h.close()
	check(await _until(func() -> bool: return g.error != ""), "the host leaves: " + g.error)
	print("All good" if _fails == 0 else "%d failed" % _fails)
	get_tree().quit(_fails)
