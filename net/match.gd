class_name Match
extends RefCounted
## One battle on several computers. Every computer plays the whole battle itself, and the same orders in the same tick give the same battle.
## The host puts all orders into one long row of turns. Guests send their orders to the host and play the turns as they come in.
##
## Nothing needs a reliable network: every packet repeats what the other side has not confirmed yet. Whoever was away
## simply gets all turns from the beginning and plays them quickly, so coming back needs nothing of its own either.
##
## This class knows neither pictures nor scenes. Somebody has to call poll() all the time, and while there is a battle
## the host calls turn() before each step and the guest next().

signal told(from: String, text: String)      ## A message for the people at this computer. from is "" for the game itself.

const PROTO := 1
const QUICK := 50                ## Milliseconds between packets in a battle,
const CALM := 200                ## and before.
const GONE := 5000               ## Nothing heard for so long: the battle waits for this player.
const PATIENCE := 45000          ## After that the computer takes over.
const LOST := 8000               ## A guest says that the host can't be reached.
const ROOM := 1100               ## Bytes of turns in a packet, so that it fits through everywhere.
const CHECK := 5 * Sim.TPS       ## Ticks between two comparisons of the battles.
const SEATS := 8
const EMPTY := [true, []]        ## A step without orders.
const LEVELS := ["easy", "normal", "hard"]

enum Who {OPEN, HUMAN, CPU}

var line: Line
var hosting := false
var name := ""
var now := 0                     ## Milliseconds, whatever poll() was called with.
var you := 0                     ## My seat.
var seats: Array = []            ## [{team, nation, who, level, name, set: ready in the lobby, here: in the battle, away: not heard of, ping}]
var game := 0                    ## Which battle it is. A new number when the host starts one.
var on := false                  ## A battle is under way.
var seed_ := 0
var speed := 0                   ## See Battle.SPEEDS. The slowest wish counts.
var halt := ""                   ## Why the battle stands still, or "".
var paused_by := ""
var over := false                ## The battle is decided. Nobody has to wait for anybody now.
var error := ""                  ## It is over, and this is why.
var stream: Array = []           ## All turns: [a step (or only orders), [[fleet, order], ...]]
var total := 0                   ## A guest: how many the host has.
var played := 0                  ## A guest: how many were taken with next().
var here := false                ## This computer stands in the battle and can go on.
var ready := false               ## This guest wants to start.
var lost_at := 0                 ## A guest: since when nothing was heard from the host, or 0.
var ping := 0
var dropped := 0                 ## The battles of both sides were not the same. How often.
var reload := false              ## A guest: start this battle again from the first turn.
var wait := {}                   ## A guest: own orders by kind that the battle has not carried out yet.
var log: Array = []              ## What was said: [number, from, text]
var cushion := 1.5               ## Turns to keep in store, more when they come in unevenly.

var _token := Crypto.new().generate_random_bytes(8).hex_encode()
var old_token := ""              ## The one from before the game was restarted, to get the seat back.
var _build := build()
var _next := 0
var _peers := {}                 ## The host: {address: Peer}
var _inbox: Array = []           ## The host: orders for the next turn.
var _out: Array = []             ## A guest: [[number, what], ...] not confirmed yet.
var _sent := 0
var _heard := 0
var _clock := 0                  ## The clock of the host, sent back so that it can measure the way.
var _clock_at := 0
var _prints := {}                ## tick: fingerprint
var _print := [0, 0]             ## A guest: the last one.
var _speak := 0
var _wait_at := 0
var _last := 0
var _lines := 0
var _gives_up := {}              ## A guest has given up this battle: {game: true}
var _since := 0                  ## Since when the host waits for players to load.
var _bye := false


class Peer:
	var at: String               ## Address.
	var token: String
	var seat: int
	var heard := 0
	var got := 0                 ## Its last order that has arrived.
	var acked := 0               ## Turns it has.
	var sent := 0                ## Turns on their way.
	var sent_at := 0
	var game := -1
	var said := 0                ## Chat lines it has.
	var clock := 0
	var clock_at := 0
	var lobby := 0               ## Packets until it gets the whole lobby again.
	var checked := 0
	var speed := 0
	var drops := 0
	var waiting := 0             ## Since when the battle waits for it.
	var done := false            ## Has gone back to the lobby.


## Both computers have to play with the same numbers.
static func build() -> int:
	return hash([PROTO, str(ProjectSettings.get_setting("application/config/version")), IMath.COS, IMath.SIN, IMath.ATAN, var_to_str([Data.WEAPONS, Data.SHIPS, Data.PLANES, Data.NATIONS])])


static func open(line_: Line, name_: String, nation := "usa") -> Match:
	var m := Match.new()
	m.line = line_
	m.hosting = true
	m.name = name_
	m.resize(1)
	m.seats[0].merge({"who": Who.HUMAN, "name": name_, "nation": nation, "set": true}, true)
	m.seats[1].nation = other(nation)
	return m


static func join(line_: Line, name_: String) -> Match:
	var m := Match.new()
	m.line = line_
	m.name = name_
	m.you = -1
	return m


static func other(nation: String) -> String:
	return "russia" if nation == "usa" else "usa"


## So many fleets on each side. Seats go 0, 1, 0, 1 through the teams.
func resize(each: int) -> void:
	while seats.size() > each * 2:
		var p := peer_of(seats.size() - 1)
		if p: _kick(p, "The host closed your place")
		seats.pop_back()
	while seats.size() < each * 2:
		var i := seats.size()
		seats.append({"team": i % 2, "nation": seats[i - 2].nation if i > 1 else "usa", "who": Who.OPEN if i == 1 else Who.CPU,
			"level": "normal", "name": "", "set": false, "here": false, "away": false, "ping": 0})


func peer_of(seat: int) -> Peer:
	for p: Peer in _peers.values():
		if p.seat == seat: return p
	return null


## The players as Sim wants them.
func players() -> Array:
	return seats.map(func(s: Dictionary) -> Dictionary: return {"team": s.team, "nation": s.nation})


## Who leads this fleet, for people.
func called(seat: int) -> String:
	var s: Dictionary = seats[seat]
	return s.name if s.who == Who.HUMAN else ("Computer" if s.who == Who.CPU else "Open")


## Fleets the computer leads right now. Only the host asks.
func bots() -> Array:
	var out := []
	for i in seats.size():
		if seats[i].who != Who.HUMAN: out.append(i)
	return out


## Other people who are still there.
func company() -> int:
	var n := 0
	for i in seats.size():
		n += int(i != you and seats[i].who == Who.HUMAN and not seats[i].away)
	return n


# ---------------------------------------------------------------- what the people do

## Wishes of this player: {"t": ...} of seat, nation, set, pause, speed, say. The host does them at once, guests send them.
func ask(o: Dictionary) -> void:
	if hosting:
		_wish(you, o)
	else:
		_sent += 1
		_out.append([_sent, o])


## An order for the battle. The host calls Sim.order() itself.
func order(o: Dictionary) -> void:
	wait[o.t] = wait.get(o.t, 0) + 1
	_wait_at = now
	ask(o)
	_hurry()


## Has the battle not yet carried out an order of this kind?
func waits(kind: String) -> bool:
	return wait.get(kind, 0) > 0 and now - _wait_at < 3000


func _hurry() -> void:
	_next = mini(_next, _last + 30)


func _wish(seat: int, o: Dictionary) -> void:
	var s: Dictionary = seats[seat]
	match o.get("t"):
		"say":
			var t := Orders.text(o.get("text"), 120)
			if t: _tell(s.name, t)
		"nation":
			if not on and seat == you and o.get("v") in Data.NATIONS:      # One side is American, the other Russian.
				for x: Dictionary in seats: x.nation = o.v if x.team == s.team else other(o.v)
		"set":
			if not on: s.set = Orders.yes(o, "on") or seat == you
		"seat":
			var to := Orders.num(o, "v", 0, seats.size() - 1)
			if not on and seats[to].who != Who.HUMAN: _swap(seat, to)
		"speed":
			s.speed = Orders.num(o, "v", 0, 2)
		"done":
			var p := peer_of(seat)
			if on and p:
				p.done = true
				if not over: _take_over(p)
		"pause":
			if on and not over:
				var was := paused_by
				paused_by = s.name if Orders.yes(o, "on") else ""
				if not paused_by:        # Go on, also without those who are not there.
					for i in seats.size():
						var p := peer_of(i)
						if p and p.waiting and not _present(p): _take_over(p)
				if (was == "") != (paused_by == ""): _tell("", "%s %s" % [s.name, "pauses the battle" if paused_by else "goes on"])
		_:
			if on and s.who == Who.HUMAN:
				var c := Orders.clean(o)
				if c: _inbox.append([seat, c])


## Two players, or a player and an empty place, change over.
func _swap(a: int, b: int) -> void:
	var x: Dictionary = seats[a]
	var y: Dictionary = seats[b]
	for k: String in ["who", "name", "set", "here", "away", "ping", "level"]:
		var v: Variant = x[k]
		x[k] = y[k]
		y[k] = v
	var p := peer_of(a)
	var q := peer_of(b)
	if p: p.seat = b
	if q: q.seat = a
	if you == a: you = b
	elif you == b: you = a


## The host: an open place, a computer of some level, or somebody has to go.
func set_seat(i: int, who: Who, level := "normal") -> void:
	if i == you: return
	var p := peer_of(i)
	if p: _kick(p, "The host closed your place")
	seats[i].merge({"who": who, "level": level, "name": "", "set": false, "here": false, "away": false, "ping": 0}, true)


func can_start() -> bool:
	return not on and seats.all(func(s: Dictionary) -> bool: return s.who == Who.CPU or s.who == Who.HUMAN and s.set and not s.away)


func start(seed__ := 0) -> void:
	game += 1
	on = true
	seed_ = seed__ if seed__ else randi() % 1000000 + 1
	_fresh()
	_since = now
	for s: Dictionary in seats:
		s.here = false
		s.speed = 0
	for p: Peer in _peers.values():
		p.acked = 0
		p.sent = 0
		p.waiting = 0
		p.checked = 0
		p.lobby = 0
		p.done = false
		p.drops = 0


func _fresh() -> void:
	stream = []
	total = 0
	played = 0
	here = false
	halt = ""
	paused_by = ""
	speed = 0
	wait = {}
	reload = false
	over = false
	_inbox = []
	_prints = {}
	_print = [0, 0]


## The battle is over or the host has had enough: everybody back to the lobby.
func stop() -> void:
	on = false
	here = false
	halt = ""
	for s: Dictionary in seats:
		s.set = s == seats[you]
		s.here = false
	for p: Peer in _peers.values():
		var s: Dictionary = seats[p.seat]
		if now - p.heard > GONE:
			s.merge({"who": Who.OPEN, "name": "", "away": false}, true)
			_peers.erase(p.at)
		else: s.merge({"who": Who.HUMAN, "away": false}, true)


## A guest goes back to the lobby, perhaps while the battle is still on elsewhere.
func give_up() -> void:
	if _gives_up.has(game): return
	_gives_up[game] = true
	here = false
	ask({"t": "done"})


## A guest should go into the battle now.
func called_up() -> bool:
	return not hosting and on and you >= 0 and not here and not _gives_up.has(game)


func close() -> void:
	if _bye or not line: return
	_bye = true
	for i in 3:
		if hosting:
			for p: Peer in _peers.values(): _put(p.at, ["bye", "%s closed the game" % name])
		elif you >= 0:
			_put("", ["gone", _token])
	line.close()


# ---------------------------------------------------------------- the battle

## The host, before every step. Without a step: only the orders given during a pause.
func turn(sim: Sim, step := true) -> void:
	for o: Array in sim._orders: o[1] = Orders.clean(o[1])
	for o: Array in _inbox: sim.order(o[0], o[1])
	_inbox.clear()
	sim._orders = sim._orders.filter(func(o: Array) -> bool: return not o[1].is_empty())
	if step and sim._orders.is_empty(): stream.append(EMPTY)
	elif step or not sim._orders.is_empty(): stream.append([step, sim._orders.duplicate()])
	total = stream.size()
	_hurry()


## The host: orders that can be carried out although the battle stands still.
func idle(sim: Sim) -> bool:
	return not (_inbox.is_empty() and sim._orders.is_empty())


## A guest: turns that can be played.
func store() -> int:
	return stream.size() - played


## A guest: gives the orders of the next turn to the battle. True if a step follows, otherwise Sim.order_now().
func next(sim: Sim) -> bool:
	var t: Array = stream[played]
	played += 1
	for o: Array in t[1]:
		sim.order(o[0], o[1])
		if o[0] == you and wait.get(o[1].t, 0) > 0: wait[o[1].t] -= 1
	return t[0]


## After every step, everywhere.
func stepped(sim: Sim) -> void:
	if sim.tick % CHECK: return
	var f := sim.fingerprint()
	if hosting: _prints[sim.tick] = f
	else: _print = [sim.tick, f]


## How fast a guest should play compared to the normal speed, so that its store stays small and never empty.
func pace(steps_a_tick: float) -> float:
	var more := store() - cushion * steps_a_tick
	return clampf(1.0 + more * 0.05 / steps_a_tick, 0.8, 1.6) if more < 60.0 * steps_a_tick else 8.0


## The store was empty when a step was due.
func starved() -> void:
	if not halt: cushion = minf(cushion + 0.5, 12.0)


# ---------------------------------------------------------------- the network

func poll(ms: int) -> void:
	now = ms
	if error or not line: return
	if line.error:
		error = line.error
		return
	for p: Array in line.poll(ms):
		var v: Variant = _read(p[1])
		if v is Array and v.size() > 0 and v[0] is String:
			if hosting: _from_guest(p[0], v)
			elif p[0] == line.host or line.host == "": _from_host(v)
		if error: return
	if hosting: _watch()
	elif _heard and now - _heard > LOST: lost_at = _heard
	if cushion > 1.5: cushion -= 0.0005
	if now >= _next:
		_last = now
		_next = now + (QUICK if on else CALM)
		if hosting:
			for p: Peer in _peers.values(): _send_guest(p)
		else: _send_host()


func _put(to: String, v: Array) -> void:
	var b := var_to_bytes(v)
	var small := b.compress(FileAccess.COMPRESSION_DEFLATE) if b.size() > 120 else b
	var out := PackedByteArray([86, 73, int(small.size() < b.size())])      # VI
	out.append_array(small if small.size() < b.size() else b)
	line.send(to, out)


static func _read(b: PackedByteArray) -> Variant:
	if b.size() < 8 or b[0] != 86 or b[1] != 73: return null
	var d := b.slice(3)
	if b[2]: d = d.decompress_dynamic(1 << 16, FileAccess.COMPRESSION_DEFLATE)
	return bytes_to_var(d) if d.size() >= 4 else null


## Is this what was agreed on? kinds: the types the fields must have.
static func _fits(v: Array, kinds: Array) -> bool:
	if v.size() != kinds.size(): return false
	for i in v.size():
		if typeof(v[i]) != kinds[i]: return false
	return true


func _tell(from: String, text: String) -> void:
	_lines += 1
	log.append([_lines, from, text])
	if log.size() > 30: log.pop_front()
	told.emit(from, text)


# ------------------------------------------- the host

const GUEST := [TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_STRING, TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_BOOL, TYPE_ARRAY, TYPE_ARRAY, TYPE_INT, TYPE_INT, TYPE_INT]


func _send_host() -> void:
	_put("", ["g", PROTO, _build, _token, old_token, name, game if on or here else -1, stream.size(), here, _out.slice(0, 40), _print, _speak, now, _clock + now - _clock_at if _clock else 0])


func _from_guest(at: String, v: Array) -> void:
	if v[0] == "find":
		_put(at, ["here", PROTO, name, seats.filter(func(s: Dictionary) -> bool: return s.who == Who.OPEN).size(), seats.size(), on])
		return
	if v[0] == "gone":
		var q: Peer = _peers.get(at)
		if q and v.size() > 1 and v[1] is String and v[1] == q.token: _leaves(q)
		return
	if v[0] != "g" or v.size() < 3: return
	if not v[1] is int or not v[2] is int or v[1] != PROTO or v[2] != _build:
		_put(at, ["no", "Your friend has another version of the game. Both need the same"])
		return
	if not _fits(v, GUEST) or v[3].length() != 16: return
	var p: Peer = _peers.get(at)
	if not p or p.token != v[3]:
		p = _welcome(at, v)
		if not p: return
	p.heard = now
	p.clock = v[12]
	p.clock_at = now
	if v[13] > 0: seats[p.seat].ping = clampi(roundi(lerpf(seats[p.seat].ping, now - v[13], 0.2 if seats[p.seat].ping else 1.0)), 0, 9999)
	if seats[p.seat].away and seats[p.seat].who == Who.HUMAN:
		seats[p.seat].away = false
		_tell("", "%s is back" % seats[p.seat].name)
	p.game = v[6]
	p.said = maxi(p.said, v[11])
	for o: Variant in v[9]:
		if o is Array and o.size() == 2 and o[0] is int and o[1] is Dictionary and o[0] == p.got + 1:
			p.got += 1
			_wish(p.seat, o[1])
	if not on or p.game != game: return
	p.acked = clampi(v[7], p.acked, stream.size())
	var s: Dictionary = seats[p.seat]
	if v[8] and p.acked >= stream.size() - 3 * Sim.TPS:
		if not s.here: s.here = true
		if s.who != Who.HUMAN and not p.done:
			s.who = Who.HUMAN
			s.away = false
			_tell("", "%s commands again" % s.name)
	elif not v[8]: s.here = false
	if v[10].size() == 2 and v[10][0] is int and v[10][0] > p.checked and _prints.has(v[10][0]):
		p.checked = v[10][0]
		if v[10][1] != _prints[v[10][0]]:
			dropped += 1
			p.drops += 1
			push_warning("Not the same battle at tick %d" % p.checked)
			if p.drops > 3: _kick(p, "The two computers do not calculate the same battle")
			else: _put(at, ["again", game])
			s.here = false


## Somebody new, or somebody who was here before.
func _welcome(at: String, v: Array) -> Peer:
	for q: Peer in _peers.values():
		if q.token == v[3] or v[4] and q.token == v[4] and now - q.heard > 2000:
			_peers.erase(q.at)
			q.at = at
			if q.token != v[3]:      # The game was restarted: its orders count from 1 again.
				q.token = v[3]
				q.got = 0
				q.said = 0
				q.acked = 0
				q.sent = 0
				seats[q.seat].here = false
			_peers[at] = q
			return q
	var seat := -1
	for i in seats.size():
		if seats[i].who == Who.OPEN and seat < 0: seat = i
	if on or seat < 0:
		_put(at, ["no", "The battle has already begun" if on else "There is no free place"])
		return null
	var p := Peer.new()
	p.at = at
	p.token = v[3]
	p.seat = seat
	var n := Orders.text(v[5], 20)
	if not n: n = "Admiral"
	var taken := seats.map(func(s: Dictionary) -> String: return s.name)
	var free := n
	var k := 2
	while free in taken:
		free = "%s %d" % [n, k]
		k += 1
	seats[seat].merge({"who": Who.HUMAN, "name": free, "set": false, "here": false, "away": false, "ping": 0, "speed": 0}, true)
	_peers[at] = p
	_tell("", "%s joins" % free)
	return p


func _kick(p: Peer, why: String) -> void:
	for i in 3: _put(p.at, ["no", why])
	_peers.erase(p.at)


func _leaves(p: Peer) -> void:
	_tell("", "%s leaves" % seats[p.seat].name)
	_peers.erase(p.at)
	if on: seats[p.seat].merge({"who": Who.CPU, "level": "normal", "away": false}, true)
	else: seats[p.seat].merge({"who": Who.OPEN, "name": "", "set": false, "away": false, "ping": 0}, true)


## Until it comes back.
func _take_over(p: Peer) -> void:
	var s: Dictionary = seats[p.seat]
	if s.who != Who.HUMAN: return
	p.waiting = 0
	s.who = Who.CPU
	s.level = "normal"
	_tell("", "The computer takes command for %s" % s.name)


func _present(p: Peer) -> bool:
	return seats[p.seat].here and now - p.heard <= GONE


## Who is missing? Does the battle have to wait?
func _watch() -> void:
	var missing := PackedStringArray()
	var slow := 2
	for p: Peer in _peers.values():
		var s: Dictionary = seats[p.seat]
		if not s.away and s.who == Who.HUMAN and now - p.heard > GONE:
			s.away = true
			s.here = false
			_tell("", "%s has lost the connection" % s.name)
			if not on:
				_leaves(p)
				continue
		if not on or s.who != Who.HUMAN: continue
		slow = mini(slow, s.get("speed", 0))
		if _present(p): p.waiting = 0
		elif not p.done:
			if not p.waiting: p.waiting = now
			if now - p.waiting > PATIENCE: _take_over(p)
			else: missing.append(s.name)
	speed = mini(slow, seats[you].get("speed", 0)) if on else 0
	if not on or over: halt = ""
	elif paused_by: halt = "Paused by %s" % paused_by
	elif missing: halt = "Waiting for %s" % " and ".join(missing)
	elif not here: halt = "Waiting for the host"
	else: halt = ""


## Turns from one to as many as fit. Steps without orders are only counted.
func _pack(from: int) -> Array:
	var out := []
	var size := 0
	var i := from
	while i < stream.size() and size < ROOM * 3:      # It is compressed to about a third.
		var t: Array = stream[i]
		if t[0] and t[1].is_empty():
			if out and out[-1] is int: out[-1] += 1
			else:
				out.append(1)
				size += 12
		else:
			out.append(t)
			size += 24 + var_to_bytes(t).size()
		i += 1
	return [out, i]


func _send_guest(p: Peer) -> void:
	var talk := log.filter(func(l: Array) -> bool: return l[0] > p.said).slice(-8)
	var all := p.lobby <= 0 or not on
	p.lobby = 10 if all else p.lobby - 1
	var lobby: Array = [seats, seed_] if all else []
	var from := 0
	var turns := []
	var most := 1
	if on and p.game == game:
		if p.sent < p.acked or now - p.sent_at > 250 + seats[p.seat].ping * 2:
			p.sent = p.acked
			p.sent_at = now
		if stream.size() - p.acked < 200: p.sent = p.acked      # Normally everything that is not confirmed goes out again every time.
		else: most = 8
	for k in most:
		from = p.sent
		if on and p.game == game:
			var r := _pack(from)
			turns = r[0]
			p.sent = r[1]
		_put(p.at, ["h", p.seat, p.got, game, on, lobby, [halt, paused_by, speed, stream.size()], from, turns, talk if k == 0 else [], now, p.clock + now - p.clock_at])
		lobby = []
		if p.sent >= stream.size(): break


# ------------------------------------------- a guest

const HOST := [TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_BOOL, TYPE_ARRAY, TYPE_ARRAY, TYPE_INT, TYPE_ARRAY, TYPE_ARRAY, TYPE_INT, TYPE_INT]


func _from_host(v: Array) -> void:
	match v[0]:
		"no", "bye":
			if v.size() > 1 and (v[0] == "bye" or not on or you < 0): error = Orders.text(v[1], 120)
			return
		"again":
			if v.size() > 1 and v[1] is int and v[1] == game and here:
				dropped += 1
				here = false
				_print = [0, 0]
				reload = true
			return
	if v[0] != "h" or not _fits(v, HOST): return
	var fresh := _heard == 0 or lost_at > 0
	_heard = now
	lost_at = 0
	if v[10] < _clock and not fresh and v[3] == game and v[7] > stream.size(): return
	if v[10] >= _clock:              # Not an old one that was overtaken.
		_clock = v[10]
		_clock_at = now
		ping = clampi(roundi(lerpf(ping, now - v[11], 0.2 if ping else 1.0)), 0, 9999) if v[11] else 0
		if v[3] > game:
			if not _seats(v[5]): return      # The next packet with the whole lobby has it.
			game = v[3]
			_fresh()
		on = v[4]
		you = v[1]
		_seats(v[5])
		if v[6].size() == 4 and v[6][0] is String and v[6][1] is String and v[6][2] is int and v[6][3] is int:
			halt = v[6][0]
			paused_by = v[6][1]
			speed = clampi(v[6][2], 0, 2)
			total = maxi(v[6][3], stream.size())
	_out = _out.filter(func(o: Array) -> bool: return o[0] > v[2])
	for l: Variant in v[9]:
		if l is Array and l.size() == 3 and l[0] is int and l[0] > _speak and l[1] is String and l[2] is String:
			_speak = l[0]
			log.append(l)
			if log.size() > 30: log.pop_front()
			told.emit(Orders.text(l[1], 20), Orders.text(l[2], 160))
	if v[3] != game or v[7] > stream.size(): return
	var i: int = v[7]
	for t: Variant in v[8]:
		if t is int:
			for k in mini(t, 100000):
				if i == stream.size(): stream.append(EMPTY)
				i += 1
		elif t is Array and t.size() == 2 and t[0] is bool and t[1] is Array:
			if i == stream.size():
				var os := []
				for o: Variant in t[1]:
					if o is Array and o.size() == 2 and o[0] is int and o[0] >= 0 and o[0] < seats.size():
						var c := Orders.clean(o[1])
						if c: os.append([o[0], c])
				stream.append([t[0], os])
			i += 1
		else: return
	total = maxi(total, stream.size())


func _seats(v: Array) -> bool:
	if v.size() != 2 or not v[0] is Array or not v[1] is int or v[0].size() < 2 or v[0].size() > 16: return false
	var all := []
	for s: Variant in v[0]:
		if not s is Dictionary or not s.get("nation") in Data.NATIONS or not s.get("level") in LEVELS: return false
		all.append({"team": Orders.num(s, "team", 0, 1), "nation": s.nation, "who": Orders.num(s, "who", 0, 2), "level": s.level, "name": Orders.text(s.get("name"), 24),
			"set": Orders.yes(s, "set"), "here": Orders.yes(s, "here"), "away": Orders.yes(s, "away"), "ping": Orders.num(s, "ping", 0, 9999), "speed": Orders.num(s, "speed", 0, 2)})
	seats = all
	seed_ = v[1]
	if you >= seats.size(): you = -1
	return true
