class_name Journal
extends RefCounted
## Writes down everything that happens in a battle. It only reads the simulation and copies plain values at once, because
## ships and missiles change or disappear later. After each tick, before the events are cleared: take().
##
## rows holds one Dictionary for every event, in order. Short keys, because there are thousands:
##   t tick, k kind, s side that did it, by who, at whom (numbers in units, or the number of a shot), w weapon,
##   x y place in tenths of a map unit, m the shot it is about, st the strike it belongs to.
## Every shot is a row of kind "fire" with its own number in id. How it ended is written into the same row later:
##   fate is one of FATES, end the tick; for what was stopped also sw and sb: with what, by whom.
## Tally adds it all up and puts it into words, Debrief shows it.

const VERSION := 1
const HOME := "user://battles"
const KEEP := 20                 ## Files. The oldest go first.
const SHORT := 30 * Sim.TPS      ## Who leaves sooner than this leaves nothing behind.
const EVERY := 5 * Sim.TPS       ## Ticks between two samples of the strength of both sides.
const FATES := ["hit", "stop", "fooled", "miss", "spent", "air"]
static var keep := true          ## Off: nothing is written to disk. Sfx.keep = false has the same effect, unless folder is another one.
static var folder := HOME

var sim: Sim
var head := {}                   ## Who, where, when and how it ended. The first line of the file.
var rows: Array = []
var units := {}                  ## id: {id, side, f: fleet, type, kind: ship, sub or jet, name, t, end, fate, state when it was over}
var samples: Array = []          ## [tick, then for both sides: points' worth afloat and flying, ships, aircraft, anti-ship missiles in the air]
var strikes: Array = []          ## {n, s, t, plan: missiles, ships, jets, escorts}
var path := ""                   ## The file, once it is written.
var _saved := false
var _shots := {}                 ## id: its row
var _live := {}                  ## id: [Missile or Torpedo, its row]
var _jets := {}                  ## id: Jet
var _hulls := {}                 ## id: what was known of the damage.
var _busy := {}                  ## Ship or Jet: the strike it is part of.
var _hurt := {}                  ## id: [[who, its name, weapon, strike], ...] for everything that hit it.
var _count := {}
var _counted := -1
var _orders := 0
var _top := 0                    ## The newest torpedo.
var _falling: Array = []         ## Torpedoes on their way by rocket: [row of the rocket, x, y]
var _bursts := {}                ## "who at": the row that counts them.
var _burst_row := {}             ## The last one.
var _cat := {}
var _dead: Array = []            ## What ended this tick.
var _dead_at := -1


func _init(sim_: Sim = null, side := 0, level := "", seed_ := 0) -> void:
	sim = sim_
	if not sim:
		return
	var players: Array = sim.fleets.map(func(f: Sim.Fleet) -> Dictionary: return {"team": f.team, "nation": f.nation, "small": true} if f.small else {"team": f.team, "nation": f.nation})
	head = {"k": "battle", "v": VERSION, "date": Time.get_datetime_string_from_system(false, true), "side": side, "level": level, "seed": seed_, "players": players, "game": Reel.version(), "tick": 0, "winner": -1, "end": ""}
	for s: Sim.Ship in sim.ships + sim.subs:
		_unit(s)
	for p in sim.planes:
		_unit(p)
	_sample()


# ---------------------------------------------------------------- every tick

## Reads the events of the tick that was just played.
func take() -> void:
	if not sim or head.end:
		return
	while _orders < sim.log.size():
		var o: Array = sim.log[_orders]
		_orders += 1
		rows.append({"t": o[0], "k": "order", "s": sim.fleets[o[1]].team, "f": o[1], "o": o[2].duplicate(true)})
	_torpedoes()
	for e: Array in sim.events:
		_event(e)
	for o: Variant in _busy.keys():
		if not o.alive or (not o.on_strike if o is Sim.Jet else o.asm_queue.is_empty()):
			_busy.erase(o)
	if sim.tick % Sim.TPS == 0 and sim.tick > _counted:      # Orders during a pause come in the same tick again.
		_counted = sim.tick
		_second()
	if sim.winner >= 0:
		finish("won" if sim.winner == int(head.side) else "lost")


func _row(k: String, s: int, o: Dictionary = {}) -> Dictionary:
	var r := {"t": sim.tick, "k": k, "s": s}
	r.merge(o)
	rows.append(r)
	return r


## The same with the place of something.
func _place(k: String, s: int, p: Variant, o: Dictionary = {}) -> Dictionary:
	var r := _row(k, s, o)
	r.x = p.x * 10 / Sim.U
	r.y = p.y * 10 / Sim.U
	return r


## The number of a ship or aircraft. Whoever is new gets a name that nobody had before.
func _unit(o: Variant) -> int:
	if units.has(o.id):
		return o.id
	var u := {"id": o.id, "side": o.team, "f": o.fleet.id, "type": o.type, "kind": "jet" if o is Sim.Jet else ("sub" if o is Sim.Sub else "ship"), "t": sim.tick, "end": -1, "fate": ""}
	var name: String = Data.PLANES[o.type].name.get_slice(" ", 0) if o is Sim.Jet else o.name
	_count[name] = _count.get(name, 0) + 1
	if o is Sim.Jet:
		u.name = "%s #%d" % [name, _count[name]]
		_jets[o.id] = o
	else:
		u.name = name if _count[name] == 1 else "%s (%d)" % [name, _count[name]]
		_hulls[o.id] = {"ship": o, "parts": o.hull.parts.map(func(_p: Hull.Part) -> int: return 0), "fire": 0, "water": 0, "mags": 0, "doubt": -99999}
	units[o.id] = u
	return o.id


func _event(e: Array) -> void:
	match e[0]:
		"asm", "sam", "aam":
			_fire(e[1], e[2])
		"stopped":
			_stopped(e[1], e[2], e[3])
		"missed":
			_place("miss", e[1].team, e[1], {"m": e[1].id, "at": e[2].id})
			_ends(e[1], "miss")
		"notched":
			_place("notch", e[2].team, e[2], {"by": _unit(e[2]), "m": e[1].id})
		"fooled":
			_place("fooled", 1 - e[1].team, e[1], {"m": e[1].id, "at": e[1].target.id, "how": _trick(e[1])})
			_ends(e[1], "fooled")
		"lost":
			_place("lost", e[1].team, e[1], {"m": e[1].id, "by": _unit(e[1].led)})
		"splash":
			if e[1].fooled:
				_place("fooled", 1 - e[1].team, e[1], {"m": e[1].id, "at": e[1].target.id, "how": _trick(e[1])})
			elif rows.is_empty() or rows[-1].k != "lost" or rows[-1].m != e[1].id:      # Else that has been said already.
				_place("spent", e[1].team, e[1], {"m": e[1].id, "at": e[1].target.id})
			_ends(e[1], "fooled" if e[1].fooled else "spent")
		"ciws":
			_burst(e[1], "close-in guns", e[2].id, 0)
		"gun":
			_burst(e[1], "guns", _unit(e[2]), int(e[5]))
			if e[5]:
				_struck(e[2], _unit(e[1]), e[1].name, "guns", 0)
		"guns":
			_place("burst", e[1].team, e[1], {"by": _unit(e[1]), "at": _unit(e[2]), "w": "gun", "n": 1, "h": 0})
		"flares", "chaff":
			_place("decoy", e[1].team, e[1], {"by": _unit(e[1]), "what": e[0]})
		"ship_chaff":
			_place("decoy", e[1].team, e[1], {"by": _unit(e[1]), "what": "ship_chaff", "m": e[2].id})
		"hit":
			_hit(e[1], e[2], e[3], e[4], e[5], false)
		"torp_hit":
			_hit(e[1], e[2], e[3], e[4], e[5], e[6])
		"sub_hurt":
			_hit(e[1], e[4], e[5], e[3], e[2], false)
		"burning", "down":
			_jet_hit(e[1], e[0] == "down", e[2], e[3])
		"deck":
			_on_deck(e[1], e[2], e[3], e[4], e[5])
		"hangar":
			_place("hangar", 1 - e[1].team, e[1], {"at": _unit(e[2]), "on": _unit(e[1])})
			_gone(e[2], "hangar")
		"sunk":
			_sunk(e[1], e[3], e[4], false)
		"sub_lost":
			_sunk(e[1], e[2], e[3], e[4])
		"cat":
			_cat[e[1].id] = sim.tick
		"launched":
			_place("launch", e[1].team, e[1], {"by": _unit(e[1]), "cat": _cat.get(e[1].id, sim.tick), "role": e[1].role, "st": _busy.get(e[1], 0)})
		"trap":
			_place("land", e[1].team, e[1], {"by": _unit(e[1]), "hurt": e[1].wound})
		"spares":
			_place("spares", e[1].team, e[1], {"by": _unit(e[1])})
			_parts(e[1])
		"bought":
			var f := sim.fleets[e[1]]
			var got := []
			for o: Variant in f.ships + f.subs + f.planes:
				if not units.has(o.id):
					got.append(_unit(o))
			_row("bought", f.team, {"f": f.id, "what": e[2], "got": got})
		"strike":
			_strike(sim.fleets[e[1]], e)
		"now", "recall":
			_row(e[0], sim.fleets[e[1]].team, {"f": e[1]})
		"spotted":
			_place("spotted", e[1], e[2], {"at": _unit(e[2])})
		"found":
			_place("found", 1 - sim.fleets[e[1]].team, e[2], {"at": _unit(e[2])})
		"joined":
			_row("joined", sim.fleets[e[1]].team, {"f": e[1], "to": e[2], "n": e[3]})
		"vampire":
			_place("vampire", e[1], e[2], {"m": e[2].id, "f": e[2].target.fleet.id})
		"sub_found":
			_place("heard", e[1], e[2], {"at": _unit(e[2]), "how": e[3]})
		"torpedo":
			_place("torpedo", e[1], e[2], {"m": e[2].id, "at": _unit(e[2].target)})
		"sub_up", "sub_down", "sub_home", "sub_fixed":
			_place(e[0], e[1].team, e[1], {"by": _unit(e[1])})
		"torp_end":
			if e[1].fooled:
				_place("fooled", 1 - e[1].team, e[1], {"m": e[1].id, "at": _unit(e[1].target), "how": "decoy"})
			else:
				_place("spent", e[1].team, e[1], {"m": e[1].id, "at": _unit(e[1].target)})
			_ends(e[1], "fooled" if e[1].fooled else "spent")
		"torp_fooled":
			_place("turned", 1 - e[1].team, e[1], {"m": e[1].id, "at": _unit(e[1].target)})
		"rbu":
			_burst_row = _place("burst", e[1].team, e[1], {"by": _unit(e[1]), "w": e[4], "n": 1, "h": 0})
		"torp_stopped":
			_burst_row.h = 1
			_place("stop", 1 - e[1].team, e[1], {"by": _burst_row.by, "w": e[3], "m": e[1].id})
			_ends(e[1], "stop", e[3], _burst_row.by)
		"asroc":
			var r := _place("fire", e[1].team, e[1], {"id": -rows.size() - 1, "by": _unit(e[1]), "at": 0, "w": e[2], "fate": "", "end": -1, "st": 0})
			for d: Array in sim.drops:
				if d[2] == e[3] and d[3] == e[4]: r.at = _unit(d[4])
			_shots[r.id] = r
			_falling.append([r, e[3], e[4]])
		"torps", "drop":
			pass                 # _torpedoes() has seen them already.
		"zone":
			_row("zone", e[2], {"x": e[1].x * 10 / Sim.U, "y": e[1].y * 10 / Sim.U})
		"defcon":
			_row("defcon", -1, {"n": e[1]})
		"over":
			_row("over", e[1])
		_:                       # Something new that this file does not know yet: at least its name.
			_row("other", -1, {"what": e[0]})


# ---------------------------------------------------------------- shots

func _fire(m: Sim.Missile, from: Variant) -> void:
	var r := _place("fire", m.team, m, {"id": m.id, "by": _unit(from), "w": m.type, "at": m.target.id, "fate": "", "end": -1, "st": _busy.get(from, 0)})
	if r.st == 0 and m.kind == 0:            # It fired everything in the very tick the strike was ordered.
		for s: Dictionary in strikes:
			if s.get("f", -1) == m.fleet.id:
				r.st = s.n
	_shots[m.id] = r
	_live[m.id] = [m, r]


func _ends(m: Variant, fate: String, with := "", by := 0) -> void:
	if not _live.has(m.id):
		return
	var r: Dictionary = _live[m.id][1]
	r.fate = fate
	r.end = sim.tick
	r.at = m.target.id                       # It may have looked for another one on the way.
	if with:
		r.sw = with
		r.sb = by
	if r.has("rocket"):
		_shots[r.rocket].fate = fate
		_shots[r.rocket].end = sim.tick
	_live.erase(m.id)


## What hit this target in this tick, as [Missile or Torpedo, row]. Missiles that hit have no event of their own,
## but they move in the order of their numbers, and so do the events.
func _who(target: Variant, weapon: String) -> Array:
	if _dead_at != sim.tick:
		_dead_at = sim.tick
		_dead = _live.values().filter(func(l: Array) -> bool: return not l[0].alive)
	for l: Array in _dead:
		if l[0].target == target and l[0].type == weapon and l[1].fate == "":
			return l
	return []


func _trick(m: Sim.Missile) -> String:
	if m.kind == 0:
		return "ship_chaff"
	return "notch" if m.notched else ("flares" if m.ir else "chaff")


func _stopped(m: Sim.Missile, _src: String, with: String) -> void:
	var l := _who(m, with)
	var by: int = l[1].by if l else _burst_row.get("by", 0)
	if l:
		_ends(l[0], "hit")
	else:
		_burst_row.h = 1
	_place("stop", 1 - m.team, m, {"by": by, "w": with, "m": m.id, "i": l[1].id if l else 0})
	_ends(m, "stop", with, by)


## Bursts from close-in guns and shells from deck guns: one row for each pair, as long as there is no long pause.
func _burst(s: Sim.Ship, w: String, at: int, hit: int) -> void:
	var key := "%d %d" % [s.id, at]
	var r: Dictionary = _bursts.get(key, {})
	if r.is_empty() or sim.tick - int(r.t1) > 15 * Sim.TPS:
		r = _place("burst", s.team, s, {"by": _unit(s), "at": at, "w": w, "n": 0, "h": 0, "t1": sim.tick})
		_bursts[key] = r
	r.n += 1
	r.h += hit
	r.t1 = sim.tick
	_burst_row = r


## New torpedoes have no common event, so look at the list itself. They are in order of their numbers.
func _torpedoes() -> void:
	var fresh: Array = []
	for i in range(sim.torps.size() - 1, -1, -1):
		if sim.torps[i].id <= _top:
			break
		fresh.push_front(sim.torps[i])
	for e: Array in sim.events:              # One dropped right on top of its target is gone from the list already.
		var t: Variant = e[2] if e[0] in ["drop", "torpedo"] else (e[1] if e[0] in ["torp_end", "torp_fooled", "torp_stopped"] else null)
		if t and t.id > _top and not t in fresh:
			fresh.append(t)
	fresh.sort_custom(func(a: Sim.Torpedo, c: Sim.Torpedo) -> bool: return a.id < c.id)
	for t: Sim.Torpedo in fresh:
		_top = t.id
		var r := _row("fire", t.team, {"id": t.id, "by": 0, "w": t.type, "at": _unit(t.target), "x": t.px * 10 / Sim.U, "y": t.py * 10 / Sim.U, "fate": "", "end": -1, "st": 0})
		for f: Array in _falling:
			if f[1] == t.px and f[2] == t.py:
				r.by = f[0].by
				r.rocket = f[0].id
				f[0].at = r.at
				_falling.erase(f)
				break
		if r.by == 0:
			for e: Array in sim.events:
				if (e[0] == "drop" and e[2] == t) or (e[0] == "torps" and e[2] == t.target and e[1].name == t.src and e[1].team == t.team):
					r.by = _unit(e[1])
		_shots[t.id] = r
		_live[t.id] = [t, r]


# ---------------------------------------------------------------- hits and losses

## Remembers who hit it, so that a ship that goes down minutes later still knows why.
func _struck(o: Variant, by: int, name: String, w: String, st: int) -> void:
	if not _hurt.has(o.id):
		_hurt[o.id] = []
	_hurt[o.id].append([by, name, w, st])


## Who it was, if all that is known is a name and a weapon: [number, strike]
func _blame(o: Variant, name: String, w: String) -> Array:
	var a: Array = _hurt.get(o.id, [])
	for i in range(a.size() - 1, -1, -1):
		if a[i][1] == name and (a[i][2] == w or w == "fire"):
			return [a[i][0], a[i][3]]
	return [0, 0]


func _hit(t: Sim.Ship, cell: int, side: int, w: String, src: String, snaps: bool) -> void:
	var l := _who(t, w)
	var r := _place("hit", 1 - t.team, t, {"at": _unit(t), "w": w, "cell": cell, "side": side, "by": 0, "m": 0, "st": 0})
	if l:
		r.by = l[1].by
		r.m = l[1].id
		r.st = l[1].st
		_ends(l[0], "hit")
	elif _burst_row.get("w") == w:           # A rocket launcher.
		r.by = _burst_row.by
		_burst_row.h = 1
	if snaps:
		r.snaps = true
	r.out = _parts(t, true)
	_struck(t, r.by, src, w, r.st)


func _jet_hit(p: Sim.Jet, down: bool, src: String, w: String) -> void:
	var late := down and p.limp > 0 and sim.tick >= p.limp
	var l: Array = [] if late else _who(p, w)
	var before: Dictionary = rows[-1] if rows else {"k": ""}
	var r := _place("down" if down else "wound", 1 - p.team, p, {"at": _unit(p), "w": w, "by": 0, "m": 0, "st": 0})
	if l:
		r.by = l[1].by
		r.m = l[1].id
		r.st = l[1].st
		_ends(l[0], "hit")
	elif late:                   # Hit a while ago.
		r.by = _blame(p, src, w)[0]
		r.late = true
	elif before.k == "burst":
		r.by = before.by
		before.h = 1
	elif before.k == "fooled":   # Splinters of one that went for the decoy.
		r.near = true
		r.m = before.m
		r.by = _shots[r.m].by if _shots.has(r.m) else 0
	if _busy.has(p):
		r.on = _busy[p]
	if down:
		r.left = p.asm_n
		_gone(p, "down")
	else:
		r.what = p.wound
		_struck(p, r.by, src, w, 0)


func _gone(p: Sim.Jet, how: String) -> void:
	var u: Dictionary = units[_unit(p)]
	u.end = sim.tick
	u.fate = how
	_jets.erase(p.id)


func _on_deck(c: Sim.Ship, p: Sim.Jet, how: String, src: String, w: String) -> void:
	var b := _blame(c, src, w)
	_place("deck", 1 - c.team, c, {"at": _unit(p), "on": _unit(c), "how": how, "w": w, "by": b[0], "st": b[1]})
	if how in ["lost", "boom"]:
		_gone(p, "deck")


func _sunk(s: Sim.Ship, src: String, w: String, up: bool) -> void:
	_parts(s)
	var b := _blame(s, src, w)
	var r := _place("sunk", 1 - s.team, s, {"at": _unit(s), "how": s.hull.fate, "by": b[0], "w": w, "st": b[1], "why": s.hull.reason})
	if s is Sim.Sub:
		r.up = up
	units[s.id].end = sim.tick
	units[s.id].fate = "sunk"
	_hulls.erase(s.id)
	if s.slot < 0:
		var got := []
		for p: Sim.Jet in _jets.values():
			if p.fleet == s.fleet and not p.alive:
				got.append(p.id)
				_gone(p, "ship")
		if got:
			_row("aboard", 1 - s.team, {"at": s.id, "got": got})


## Compares the systems of a ship with what was known. quiet: give back what is newly broken instead of writing rows.
func _parts(s: Sim.Ship, quiet := false) -> Array:
	var out := []
	if not _hulls.has(s.id):
		return out
	var was: Array = _hulls[s.id].parts
	var fixed := []
	var fire := false
	for i in was.size():
		var p: Hull.Part = s.hull.parts[i]
		var now := 2 if p.wreck else int(p.broken > 0)
		if now == was[i] or (quiet and now < was[i]):
			continue
		if now > was[i]:
			out.append([p.name, now])
			fire = fire or s.hull.fire[p.cell] > 0
		elif now == 0:
			fixed.append(p.name)
		was[i] = now
	if fixed:
		_place("fixed", s.team, s, {"by": s.id, "out": fixed})
	if out and not quiet:
		_place("broken", 1 - s.team, s, {"at": s.id, "out": out, "fire": fire})
	return out


# ---------------------------------------------------------------- every second

func _second() -> void:
	for h: Dictionary in _hulls.values():
		_damage(h)
	for p: Sim.Jet in _jets.values():
		if p.st == Sim.P.GONE:
			_place("left", p.team, p, {"by": p.id})
			_gone(p, "left")
	if sim.tick % EVERY == 0:
		_sample()


func _damage(h: Dictionary) -> void:
	var s: Sim.Ship = h.ship
	var hull := s.hull
	_parts(s)
	var n := hull.burning()
	if n > h.fire:
		_place("fire_on", 1 - s.team, s, {"at": s.id, "n": n})
		h.fire = n
	elif n == 0 and h.fire > 0:
		_place("fire_out", s.team, s, {"by": s.id})
		h.fire = 0
	var w := hull.flooded()
	var step := 0
	for k: int in [10, 25, 50, 75]:
		step += int(w >= k)
	if step > h.water:
		_place("water", 1 - s.team, s, {"at": s.id, "n": w, "list": hull.list / 10})
		h.water = step
	elif w == 0 and h.water > 0:
		_place("dry", s.team, s, {"by": s.id})
		h.water = 0
	if hull.wet.size() > h.mags:
		_place("mags", s.team, s, {"by": s.id})
	h.mags = hull.wet.size()
	if hull.reason and sim.tick - int(h.doubt) > 60 * Sim.TPS:
		h.doubt = sim.tick
		_place("doubt", 1 - s.team, s, {"at": s.id, "why": hull.reason})


func _sample() -> void:
	var a := [[0, 0, 0, 0], [0, 0, 0, 0]]
	for s: Sim.Ship in sim.ships + sim.subs:
		if s.alive:
			a[s.team][0] += Data.worth(s.type)
			a[s.team][1] += 1
	for p in sim.planes:
		if p.alive:
			a[p.team][0] += int(Data.PLANES[p.type].cost)
			a[p.team][2] += 1
	for l: Array in _live.values():
		if l[0] is Sim.Missile and l[0].kind == 0 and l[0].alive:
			a[l[0].team][3] += 1
	samples.append([sim.tick] + a[0] + a[1])


func _strike(f: Sim.Fleet, e: Array) -> void:
	var s := {"n": strikes.size() + 1, "s": f.team, "f": f.id, "t": sim.tick, "plan": e[2], "ships": 0, "jets": 0, "escorts": 0}
	for o: Sim.Ship in f.ships + f.subs:
		if not o.asm_queue.is_empty() and not _busy.has(o):
			_busy[o] = s.n
			s.ships += 1
	for p in f.planes:
		if p.on_strike and not _busy.has(p) and (p.asm_n > 0 or not p.raid):
			_busy[p] = s.n
			s["jets" if p.asm_n > 0 else "escorts"] += 1
	strikes.append(s)
	_row("strike", f.team, {"f": f.id, "st": s.n, "n": e[2], "first": e[3], "eta": e[4], "ships_n": e[5]})


# ---------------------------------------------------------------- the end, and the file

## Closes the book. end: won, lost, or left if the player had enough. Later calls do nothing.
func finish(end := "left") -> void:
	if not sim or head.end:
		return
	head.end = end
	head.tick = sim.tick
	head.winner = sim.winner
	if sim.surrendered >= 0: head.surrender = sim.surrendered
	head.print = str(sim.fingerprint())      # As text: too long for a number in JSON.
	for l: Array in _live.values():
		l[1].fate = "air"
		if l[1].has("rocket"):
			_shots[l[1].rocket].fate = "air"
	for f: Array in _falling:
		f[0].fate = "air"
	if samples[-1][0] != sim.tick:
		_sample()
	for h: Dictionary in _hulls.values():
		var s: Sim.Ship = h.ship
		units[s.id].state = {"water": s.hull.flooded(), "fire": s.hull.burning(), "crew": s.hull.crew / 10,
			"out": s.hull.parts.filter(func(p: Hull.Part) -> bool: return p.broken > 0).map(func(p: Hull.Part) -> String: return p.name)}
	for p: Sim.Jet in _jets.values():
		units[p.id].state = "air" if p.st == Sim.P.AIR or p.st == Sim.P.HOME else "deck"
	var lost := [[0, 0], [0, 0]]             # For both sides: ships, aircraft.
	for u: Dictionary in units.values():
		if u.end >= 0 and u.fate != "left":
			lost[u.side][int(u.kind == "jet")] += 1
	head.lost = lost
	# Nothing here may keep the battle alive.
	for d: Dictionary in [_live, _jets, _hulls, _busy, _hurt, _bursts, _shots]:
		d.clear()
	_dead.clear()
	_falling.clear()
	sim = null


## Two computers fought, so it does not belong to the battles of the player.
func watched() -> void:
	_saved = true


## Writes the file once and throws away the oldest ones. JSON lines: the head, every unit, the samples, the strikes, every row.
func save() -> void:
	if _saved or not head.end or (head.end == "left" and head.tick < SHORT) or not keep or (folder == HOME and not Sfx.keep):
		return
	_saved = true
	DirAccess.make_dir_recursive_absolute(folder)
	var file := "%s/%s_%s_%s_%d.jsonl" % [folder, str(head.date).replace(":", "").replace(" ", "_"), head.players[int(head.side)].nation, head.level, head.seed]
	var half := file + ".part"               # If the game ends while it writes, no half battle stays in the list.
	var f := FileAccess.open(half, FileAccess.WRITE)
	if not f:
		return
	f.store_line(JSON.stringify(head, "", false))
	for u: Dictionary in units.values():
		f.store_line(JSON.stringify({"unit": u}, "", false))
	f.store_line(JSON.stringify({"samples": samples}, "", false))
	f.store_line(JSON.stringify({"strikes": strikes}, "", false))
	for r: Dictionary in rows:
		f.store_line(JSON.stringify(r, "", false))
	f.close()
	if f.get_error() != OK or DirAccess.rename_absolute(half, file) != OK:
		DirAccess.remove_absolute(half)
		return
	path = file
	var all := files()
	for i in range(KEEP, all.size()):
		DirAccess.remove_absolute(all[i])


## Paths of the saved battles, the newest first.
static func files() -> Array:
	if not DirAccess.dir_exists_absolute(folder):
		return []
	var a: Array = Array(DirAccess.get_files_at(folder)).filter(func(n: String) -> bool: return n.ends_with(".jsonl"))
	a.sort()
	a.reverse()
	return a.map(func(n: String) -> String: return folder + "/" + n)


## Only the first line of a file, for a list. Empty if it is not a battle of this version.
static func peek(file: String) -> Dictionary:
	var f := FileAccess.open(file, FileAccess.READ)
	var d: Variant = _parse(f.get_line()) if f else null
	return d if d is Dictionary and d.get("k") == "battle" and d.get("v") == VERSION else {}


## A battle from a file, or null if it is none or if the file ends too early.
static func read(file: String) -> Journal:
	var first := peek(file)
	if first.is_empty():
		return null
	var j := Journal.new()
	j.head = first
	j.path = file
	j._saved = true
	var f := FileAccess.open(file, FileAccess.READ)
	f.get_line()
	while not f.eof_reached():
		var d: Variant = _parse(f.get_line())
		if not d is Dictionary:
			continue
		if d.has("unit"):
			j.units[d.unit.id] = d.unit
		elif d.has("samples"):
			j.samples = d.samples
		elif d.has("strikes"):
			j.strikes = d.strikes
		elif d.has("k"):
			j.rows.append(d)
	return j if j.units and j.samples else null


static func _parse(line: String) -> Variant:
	return _whole(JSON.parse_string(line.replace("b52g", "b52h"))) if line.begins_with("{") else null      # Battles from before round 9 know the B-52G.


## JSON only knows numbers with a point. Everything here is whole.
static func _whole(v: Variant) -> Variant:
	if v is float:
		return int(v)
	if v is Array:
		for i in v.size():
			v[i] = _whole(v[i])
	elif v is Dictionary:
		for k: String in v:
			v[k] = _whole(v[k])
	return v


## Plays the battle again, from the seed and the orders alone.
func replay() -> Sim:
	var s := Sim.new(head.players, head.seed)
	var todo := rows.filter(func(r: Dictionary) -> bool: return r.k == "order")
	var i := 0
	while s.tick < int(head.tick):
		while i < todo.size() and int(todo[i].t) == s.tick + 1:
			s.order(todo[i].f, todo[i].o)
			i += 1
		s.step()
		s.events.clear()
	return s
