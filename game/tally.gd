class_name Tally
extends RefCounted
## Adds up a finished Journal and puts it into words. No drawing here.

## What can become of an anti-ship missile, in the order in which it meets them.
const LAYERS := [["fighters", "Fighters"], ["long", "Long-range missiles"], ["short", "Short-range missiles"], ["guns", "Close-in guns"], ["chaff", "Chaff"], ["hit", "Hit"], ["spent", "Found no target"], ["air", "Still flying at the end"]]
const GROUPS := [["attack", "Attacks"], ["defence", "Missile defence"], ["air", "Air combat"], ["deck", "Flight deck"], ["damage", "Hits and damage"], ["subs", "Submarines"], ["contact", "Contacts"], ["order", "Orders"]]
const BIG := ["joined", "strike", "now", "recall", "hit", "sunk", "down", "zone", "over", "bought", "defcon", "spotted", "heard", "aboard"]
const GUNS := {"guns": "Deck guns", "close-in guns": "Close-in guns", "gun": "Aircraft cannon", "fire": "Fire"}
const FATE := ["", "was abandoned by her crew", "filled with water and sank", "rolled over", "blew up"]
## Why a crew left, told afterwards.
const WHY := {"the flooding can't be stopped": "the flooding could not be stopped", "she is rolling over": "she was rolling over", "she is burnt out": "she was burnt out",
	"the fires can't be fought": "the fires could not be fought", "too few are left to save her": "too few were left to save her"}
const ROLES := ["to scout", "to defend the fleet", "on strike duty", "to watch with its radar", "to hunt submarines"]
const TURN := 60 * Sim.TPS       ## The turning point is the worst minute.

var j: Journal
var shots := {}                  ## id: its row
var side := [{}, {}]             ## The same numbers as Fleet.stat.
var weapons := [{}, {}]          ## Weapon: {fired, and how many of every fate}
var strikes: Array = []          ## {n, s, t, plan, jets, escorts, shots: rows, layers: {layer: n}, hits, sunk, lost, kills: rows, first, last}
var u := {}                      ## id: {hits: rows it took, stopped: {weapon: n}, kills: rows, made: rows of its hits on ships, fired: {weapon: n}, sorties, story: rows, sunk: rows}
var marks: Array = []            ## For the timeline: {t, s, k: strike, sunk or zone, text, i}
var types := [{}, {}]            ## Aircraft: {had, bought, sorties, kills, missiles, fired, hits, lost: {how: n}, left, end}


func _init(journal: Journal) -> void:
	j = journal
	for s in 2:
		side[s] = {"asm": 0, "hits": 0, "ships": 0, "planes": 0, "stopped": 0, "strikes": 0}
	for id: int in j.units:
		u[id] = {"hits": [], "stopped": {}, "kills": [], "made": [], "fired": {}, "sorties": 0, "story": [], "sunk": []}
		var n: Dictionary = j.units[id]
		if n.kind == "jet":
			var d := _type(n)
			d.had += 1
			d.bought += int(n.t > 0)
			if n.fate == "": d.end += 1
			elif n.fate == "left": d.left += 1
			else: d.lost[n.fate] = d.lost.get(n.fate, 0) + 1
			if Data.PLANES[n.type].get("raid", false):      # They come from land, in the air already.
				u[id].sorties = 1
				d.sorties += 1
	for s: Dictionary in j.strikes:
		var o := s.duplicate()
		o.merge({"shots": [], "layers": {}, "hits": [], "sunk": [], "lost": [], "kills": [], "first": -1, "last": -1})
		for l: Array in LAYERS:
			o.layers[l[0]] = 0
		strikes.append(o)
	for r: Dictionary in j.rows:
		_add(r)


func _type(n: Dictionary) -> Dictionary:
	var d: Dictionary = types[n.side]
	if not d.has(n.type):
		d[n.type] = {"had": 0, "bought": 0, "sorties": 0, "kills": 0, "missiles": 0, "fired": 0, "hits": 0, "lost": {}, "by": {}, "left": 0, "end": 0}
	return d[n.type]


func _strike(n: int) -> Dictionary:
	return strikes[n - 1] if n > 0 and n <= strikes.size() else {}


func _weapon(s: int, w: String) -> Dictionary:
	if not weapons[s].has(w):
		var d := {"fired": 0}
		for f: String in Journal.FATES:
			d[f] = 0
		weapons[s][w] = d
	return weapons[s][w]


func _add(r: Dictionary) -> void:
	var s: int = r.s
	for k: String in ["by", "at", "on"]:
		if r.has(k) and u.has(r[k]) and not (k == "on" and r.k in ["down", "wound"]) and (k != "at" or not r.k in ["burst", "fire"] or r.w == "guns"):
			u[r[k]].story.append(r)
	match r.k:
		"fire":
			shots[r.id] = r
			var d := _weapon(s, r.w)
			d.fired += 1
			d[r.fate] += 1
			if u.has(r.by):
				u[r.by].fired[r.w] = u[r.by].fired.get(r.w, 0) + 1
			if Data.WEAPONS[r.w].kind == "asm":
				side[s].asm += 1
				if u.has(r.by) and j.units[r.by].kind == "jet":
					_type(j.units[r.by]).fired += 1
				var t := _strike(r.st)
				if t:
					t.shots.append(r)
					t.layers[layer(r)] += 1
					t.first = r.t if t.first < 0 else t.first
					t.last = maxi(t.last, r.end)
		"burst":
			var d := _weapon(s, r.w)
			d.fired += r.n
			d.hit += r.h
			d.miss += r.n - r.h
			if u.has(r.by):
				u[r.by].fired[r.w] = u[r.by].fired.get(r.w, 0) + r.n
		"strike":
			side[s].strikes += 1
			marks.append({"t": r.t, "s": s, "k": "strike", "i": r.st})
		"stop":
			side[s].stopped += 1
			if u.has(r.by):
				u[r.by].stopped[r.w] = u[r.by].stopped.get(r.w, 0) + 1
				if j.units[r.by].kind == "jet":
					_type(j.units[r.by]).missiles += 1
		"hit":
			side[s].hits += 1
			u[r.at].hits.append(r)
			if u.has(r.by):
				u[r.by].made.append(r)
				if j.units[r.by].kind == "jet":
					_type(j.units[r.by]).hits += 1
			if _strike(r.st): _strike(r.st).hits.append(r)
		"down":
			side[s].planes += 1
			var by: Dictionary = _type(j.units[r.at]).by
			by[r.w] = by.get(r.w, 0) + 1
			if u.has(r.by):
				u[r.by].kills.append(r)
				if j.units[r.by].kind == "jet":
					_type(j.units[r.by]).kills += 1
			if _strike(r.get("on", 0)): _strike(r.on).lost.append(r)
			if _strike(r.st): _strike(r.st).kills.append(r)
		"deck":
			if r.how in ["lost", "boom"]:
				side[s].planes += 1
		"sunk":
			side[s].ships += 1
			if u.has(r.by): u[r.by].sunk.append(r)
			if _strike(r.st): _strike(r.st).sunk.append(r)
			marks.append({"t": r.t, "s": 1 - s, "k": "sunk", "i": r.at})
		"zone":
			marks.append({"t": r.t, "s": s, "k": "zone", "i": 0, "x": r.x, "y": r.y})
		"launch":
			u[r.by].sorties += 1
			_type(j.units[r.by]).sorties += 1


## Where an anti-ship missile ended, see LAYERS.
static func layer(r: Dictionary) -> String:
	match r.fate:
		"stop":
			if not Data.WEAPONS.has(r.sw): return "guns"
			if Data.WEAPONS[r.sw].kind == "aam": return "fighters"
			return "long" if Data.WEAPONS[r.sw].range >= 10.0 else "short"
		"fooled": return "chaff"
		"hit": return "hit"
		"air": return "air"
	return "spent"


# ---------------------------------------------------------------- words

static func clock(t: int) -> String:
	return "%d:%02d" % [t / 1200, t / Sim.TPS % 60]


## The square of the map: A to J from west to east, 1 to 6 from north to south.
static func where(r: Dictionary) -> String:
	return "%s%d" % ["ABCDEFGHIJ"[clampi(r.x / 100, 0, 9)], clampi(r.y / 100, 0, 5) + 1] if r.has("x") else ""


static func weapon(w: String) -> String:
	return Data.WEAPONS[w].name if Data.WEAPONS.has(w) else GUNS.get(w, w)


## With its article: a Harpoon, an SM-2.
static func one(w: String) -> String:
	return GUNS[w].to_lower() if GUNS.has(w) else article(weapon(w))


static func article(n: String) -> String:
	for k: String in ["AIM-", "SM-", "S-3", "SH-", "R-", "RPK", "RBU", "F-", "F/A", "Ura"]:
		if n.begins_with(k): return "an " + n
	return "a " + n


## As many of them as n says: 1 Harpoon, 2 Harpoons, 2 Kh-22s, 2 AIM-54 Phoenixes.
static func plural(name: String, n: int) -> String:
	return name if n == 1 else name + ("es" if name.ends_with("x") or name.ends_with("torpedo") else "s")


static func some(n: int, w: String) -> String:
	if GUNS.has(w):
		return many(n, "shell from deck guns", "shells from deck guns") if w == "guns" else (many(n, "burst from ", "bursts from ") + GUNS[w].to_lower())
	return "%d %s" % [n, plural(weapon(w), n)]


static func many(n: int, one: String, more := "") -> String:
	return "%d %s" % [n, one if n == 1 else (more if more else one + "s")]


static func list(a: Array) -> String:
	return "nobody" if a.is_empty() else (a[0] if a.size() == 1 else ", ".join(a.slice(0, -1)) + " and " + a[-1])


func nation(s: int) -> String:
	return Data.NATIONS[j.head.players[s].nation].name


## To begin a sentence with. Inside of one it is "the USA".
func the_side(s: int, start := true) -> String:
	return ("The USA" if start else "the USA") if j.head.players[s].nation == "usa" else nation(s)


## More than one fleet on each side.
func teams() -> bool:
	return j.head.players.size() > 2


## Who led this fleet. Computers are told apart by their carriers, see Battle.admirals_of().
func admiral(f: int) -> String:
	var n: Array = j.head.get("names", [])
	return n[f] if f < n.size() else "Fleet %d" % (f + 1)


## Who did it: the side, or with several fleets the one who led it.
func doer(r: Dictionary) -> String:
	return admiral(r.f) if teams() and r.has("f") else the_side(r.s)


## The same at the end of a line, if it is worth saying.
func of(id: int) -> String:
	return admiral(j.units[id].f) if teams() and j.units.has(id) and j.units[id].has("f") else ""


## A ship, an aircraft or a missile.
func who(id: int) -> String:
	if j.units.has(id):
		return j.units[id].name
	if shots.has(id):
		return one(shots[id].w)
	return "somebody"


## Which part of the ship, for people who don't count sections.
func _section(r: Dictionary) -> String:
	var d: Dictionary = Data.SHIPS[j.units[r.at].type]
	var part := clampi(int(r.cell * 5 / int(d.cells)), 0, 4)
	return "%s %s (section %d of %d)" % [["near the bow", "forward", "amidships", "aft", "near the stern"][part], {-1: "on the port side", 1: "on the starboard side", 0: "under the keel" if Data.WEAPONS.has(r.w) and Data.WEAPONS[r.w].kind == "torp" else "on the deck"}[int(r.side)], r.cell + 1, d.cells]


## {"SM-2": 3} as words.
static func counts(d: Dictionary) -> String:
	var a := []
	for k: String in d:
		a.append(some(d[k], k))
	return list(a)


func parts_out(r: Dictionary) -> String:
	var gone: Array = r.out.filter(func(p: Array) -> bool: return p[1] == 2).map(func(p: Array) -> String: return p[0])
	var down: Array = r.out.filter(func(p: Array) -> bool: return p[1] == 1).map(func(p: Array) -> String: return p[0])
	var t := ""
	if down: t += " Out of order: %s." % ", ".join(down)
	if gone: t += " Destroyed: %s." % ", ".join(gone)
	return t


func group(r: Dictionary) -> String:
	match r.k:
		"strike", "now", "recall", "vampire": return "attack"
		"decoy": return "defence" if r.what == "ship_chaff" else "air"
		"wound", "down", "notch": return "air"
		"launch", "land", "left", "deck", "hangar", "aboard", "joined": return "deck"
		"hit", "sunk", "broken", "fixed", "fire_on", "fire_out", "water", "dry", "mags", "doubt", "spares": return "damage"
		"spotted", "found", "zone", "defcon", "over", "other": return "contact"
		"order", "bought": return "order"
		"heard", "torpedo", "turned", "sub_up", "sub_down", "sub_home", "sub_fixed": return "subs"
		"burst": return {"close-in guns": "defence", "guns": "attack", "gun": "air"}.get(r.w, "subs")
	var f: Dictionary = r if r.k == "fire" else shots.get(r.get("m", 0), {})
	if f.is_empty():
		return "defence"
	match Data.WEAPONS[f.w].kind:
		"asm": return "attack" if r.k == "fire" else "defence"
		"torp", "rocket": return "subs"
		"aam": return "defence" if shots.has(f.at) else "air"
	return "defence"


## One event as a sentence.
func say(r: Dictionary) -> String:
	var by: String = who(r.by) if r.get("by", 0) else "Somebody"
	var at: String = who(r.at) if r.get("at", 0) else "nobody"
	var w: String = one(r.w) if r.has("w") else ""
	var m: Dictionary = shots.get(r.get("m", 0), {})
	var what: String = one(m.w) if m else "a missile"
	var from: String = who(m.by) if m else "somebody"
	var big := what[0].to_upper() + what.substr(1)
	match r.k:
		"fire":
			var kind: String = Data.WEAPONS[r.w].kind
			if kind == "asm":
				return "%s fires %s at %s%s." % [by, w, at, " (strike %d)" % r.st if r.st else ""]
			if kind == "rocket":
				return "%s fires %s to drop a torpedo on %s." % [by, w, at if r.at else "a submarine"]
			return "%s %s %s at %s." % [by, "drops" if j.units.has(r.by) and kind == "torp" and j.units[r.by].kind == "jet" else "fires", w, at + (" from " + who(shots[r.at].by) if shots.has(r.at) else "")]
		"burst":
			if r.w == "close-in guns":
				return "The close-in guns of %s fire %s at %s and %s." % [by, many(r.n, "burst"), at, "hit" if r.h else "miss"]
			if r.w == "guns":
				return "%s fires %s at %s%s, %s." % [by, many(r.n, "shell"), at, " until " + clock(r.t1) if r.t1 - r.t > 40 else "", many(r.h, "hit")]
			if r.w == "gun":
				return "%s fires its cannon at %s%s." % [by, at, " and hits" if r.h else " and misses"]
			return "%s fires a salvo of rockets (%s) and %s." % [by, weapon(r.w), "hits" if r.h else "misses"]
		"stop": return "%s stops %s from %s with %s." % [by, what, from, w if Data.WEAPONS.has(r.w) else "close-in guns"]
		"miss": return "%s from %s misses %s." % [big, from, at]
		"spent": return "%s from %s finds no target and is lost." % [big, from]
		"lost": return "%s loses its guidance: %s is gone." % [big, by]
		"notch": return "%s turns sideways between the waves, and %s from %s loses it." % [by, what, from]
		"turned": return "%s from %s goes for the decoy of %s." % [big, from, at]
		"fooled": return "%s from %s is wasted: %s." % [big, from, {"ship_chaff": "it flew into the chaff of %s" % at, "chaff": "it went for the chaff of %s" % at, "flares": "it went for the flares of %s, or could not follow its turn" % at, "notch": "%s had shaken it off" % at, "decoy": "it followed the decoy of %s" % at}[r.how]]
		"decoy": return "%s %s %s%s." % [by, "fires" if r.what == "ship_chaff" else "throws out", {"flares": "flares", "chaff": "chaff", "ship_chaff": "a cloud of chaff"}[r.what], " against %s" % what if m else ""]
		"hit": return "%s is hit by %s from %s, %s.%s%s" % [at, w, by, _section(r), " Her back is broken." if r.get("snaps", false) else "", parts_out(r)]
		"wound": return "%s is damaged by %s from %s: %s. It turns for home." % [at, "splinters of " + w if r.get("near", false) else (w if Data.WEAPONS.has(r.w) else "the cannon"), by, ["", "an engine is out", "it loses fuel", "it is on fire", "its controls are hit"][r.what]]
		"down":
			var t := "%s is shot down by %s with %s." % [at, by, w if Data.WEAPONS.has(r.w) else "its cannon"] if not r.get("late", false) else "%s goes down: the damage from %s (%s) was too much." % [at, by, weapon(r.w)]
			return t + (" %s go down with it." % many(r.left, "anti-ship missile") if r.left and r.get("on", 0) else "").replace("missile go down", "missile goes down")
		"deck":
			var why := "the fire spreads" if r.w == "fire" else "after a hit by " + w
			return {"fire": "%s catches fire on the deck of %s: %s.", "hurt": "%s is damaged on the deck of %s: %s.", "lost": "%s burns out on the deck of %s: %s.", "boom": "The weapons of %s blow up on the deck of %s: %s."}[r.how].replace(":", ":" if r.w == "fire" else "") % [at, who(r.on), why]
		"hangar": return "%s burns in the hangar of %s." % [at, who(r.on)]
		"aboard": return "%s go down with %s." % [many(r.got.size(), "aircraft", "aircraft"), at]
		"sunk":
			var last := " Last hit: %s from %s." % [weapon(r.w), by] if r.by else ""
			return "%s %s%s.%s" % [at, FATE[r.how], " because " + WHY.get(r.why, r.why) if r.why and r.how == 1 else "", last]
		"broken": return at + "%s.%s" % [" loses systems to the fire" if r.fire else " loses systems", parts_out(r)]
		"fixed": return "%s repairs: %s." % [by, ", ".join(r.out)]
		"fire_on": return "%s burns in %s." % [at, many(r.n, "section")]
		"fire_out": return "%s: all fires are out." % by
		"water": return "%s has taken %d%% of the water she can bear%s." % [at, r.n, " and leans %d degrees" % absi(r.list) if absi(r.list) > 1 else ""]
		"dry": return "%s: the last water is pumped out." % by
		"mags": return "%s floods a magazine before the fire reaches it." % by
		"doubt": return "The crew of %s thinks of leaving: %s." % [at, r.why]
		"spares": return "New parts are flown out to %s." % by
		"launch": return "%s takes off %s." % [by, "for strike %d" % r.st if r.st else ROLES[r.role]]
		"land": return "%s lands%s." % [by, " with damage" if r.hurt else ""]
		"left": return "%s flies back to its base on land." % by
		"joined": return "%s has no carrier left. %s of that fleet go on with %s." % [admiral(r.f), many(r.n, "aircraft", "aircraft"), admiral(r.to)] if r.n else "%s has no carrier left." % admiral(r.f)
		"strike": return "%s orders strike %d: %s%s." % [doer(r), r.st, many(r.n, "missile"), ", %d of them from ships" % r.ships_n if r.ships_n and r.ships_n < r.n else (", all from ships" if r.ships_n else ", all from aircraft")]
		"now": return "%s stops waiting: everybody fires as soon as the target is in reach." % doer(r)
		"recall": return "%s calls off everything that has not been fired yet." % doer(r)
		"vampire": return "%s sees missiles coming%s: %s from %s is the first." % [the_side(r.s), " for " + admiral(r.f) if teams() and r.has("f") else "", what, from]
		"spotted": return "%s finds %s." % [the_side(r.s), at]
		"found": return "%s is in sight of the enemy and switches her radars on." % at
		"heard": return "%s hears %s%s." % [the_side(r.s), at, {"missiles": ": it fired missiles", "radar": ": it is at the surface"}.get(r.how, " with the sonar of " + (article(Data.PLANES[r.how].name.get_slice(" ", 0)) if Data.PLANES.has(r.how) else r.how))]
		"torpedo": return "%s hears a torpedo from %s." % [at, from]
		"sub_up": return "Emergency blow: %s comes up." % by
		"sub_down": return "%s dives again." % by
		"sub_home": return "%s breaks off and heads home with damage." % by
		"sub_fixed": return "%s is repaired and goes back to sea." % by
		"zone": return "%s takes the sea zone in %s." % [the_side(r.s), where(r)]
		"defcon": return "DEFCON 1: no more new ships, repairs or air defence missiles. Points, launchers and jets are faster than ever." if r.n == 1 else "DEFCON %d: points, launchers and jets are faster now." % r.n
		"over": return "The battle is over. %s has won." % the_side(r.s)
		"bought": return "%s receives %s." % [doer(r), list(r.got.map(func(id: int) -> String: return who(id))) if r.got else Data.label(r.what)]
		"order": return "%s: %s" % [admiral(r.f) if teams() else nation(r.s), _order(r.o)]
	return "%s (%s)" % [r.k, r.get("what", "")]


func _order(o: Dictionary) -> String:
	match o.t:
		"marker": return "the fleet sails to %s." % where({"x": o.x * 10 / Sim.U, "y": o.y * 10 / Sim.U})
		"stance": return ["hunt silently, radars off.", "fight, radars on.", "fall back home."][clampi(o.v, 0, 2)]
		"air": return "air plan %d%% scout, %d%% defend, %d%% strike." % [o.scout, o.defend, 100 - o.scout - o.defend]
		"subs": return "submarines hunt." if o.hunt else "submarines guard the fleet."
		"buy": return "buy %s." % Data.label(o.item)
		"repeat": return "%s buying %s." % ["keep" if o.on else "stop", Data.label(o.item)]
		"care": return "look after %s%s." % [who(o.ship), ", section %d" % (int(o.cell) + 1) if o.get("cell", -1) >= 0 else ""] if o.ship >= 0 else "look after no ship in particular."
		"spares": return "new parts for %s." % who(o.ship)
		"strike": return "strike %s with %d%% of everything%s." % [who(o.target), o.pct, ", all at once" if o.get("together", false) else ""]
		"salvo": return "strike %s%s%s." % [list(o.aim.map(func(a: Array) -> String: return who(a[0]))), ", all at once" if o.together else ", in two waves", ", with escorts" if o.escort else ""]
		"now": return "fire now."
		"recall": return "call off the strike."
	return str(o.t)


# ---------------------------------------------------------------- the story

## The carrier of this side. With several the one that was lost last, or one that is left.
func carrier(s: int) -> int:
	var all := carriers(s)
	for id: int in all:
		if j.units[id].fate == "": return id
	return all[-1] if all else 0


## Those that were lost first come first.
func carriers(s: int) -> Array:
	var all: Array = j.units.keys().filter(func(id: int) -> bool: return j.units[id].side == s and j.units[id].type == Data.NATIONS[j.head.players[s].nation].carrier)
	var end := func(id: int) -> int: return j.units[id].end if j.units[id].fate else 1 << 40
	all.sort_custom(func(a: int, b: int) -> bool: return end.call(a) < end.call(b) if end.call(a) != end.call(b) else a < b)
	return all


func hits_by_weapon(hits: Array) -> Dictionary:
	var d := {}
	for r: Dictionary in hits:
		d[r.w] = d.get(r.w, 0) + 1
	return d


## What a ship or an aircraft costs.
static func worth(n: Dictionary) -> int:
	return int(Data.PLANES[n.type].cost) if n.kind == "jet" else Data.worth(n.type)


## The minute in which one side lost most, compared to the other: {t0, t1, s: who lost by it, lost: [points, points], who: [units, units]}.
## Only what was really lost counts, not what arrived meanwhile. Empty if nothing stands out.
func turn() -> Dictionary:
	var gone: Array = j.units.values().filter(func(n: Dictionary) -> bool: return not n.fate in ["", "left"] and n.end <= int(j.head.tick) - 15 * Sim.TPS)      # The end itself is not a turning point.
	gone.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.end < b.end if a.end != b.end else a.id < b.id)
	var best := {}
	var most := 350
	for i in gone.size():
		var lost := [0, 0]
		for k in range(i, gone.size()):
			if gone[k].end > gone[i].end + TURN:
				break
			lost[gone[k].side] += worth(gone[k])
			if absi(lost[0] - lost[1]) > most:
				most = absi(lost[0] - lost[1])
				best = {"t0": gone[i].end, "t1": gone[k].end, "s": 0 if lost[0] > lost[1] else 1, "lost": lost.duplicate()}
	if best:
		best.who = [0, 1].map(func(s: int) -> Array: return gone.filter(func(n: Dictionary) -> bool: return n.side == s and n.end >= best.t0 and n.end <= best.t1))
		best.lost = best.who.map(func(a: Array) -> int: return a.reduce(func(sum_: int, n: Dictionary) -> int: return sum_ + worth(n), 0))
	return best


## How it was decided, in a few plain sentences.
func story() -> Array:
	var out := []
	var win: int = j.head.winner
	if win >= 0:
		var c := carrier(1 - win)
		if teams():
			for s: int in [1 - win, win]:
				var gone := carriers(s).filter(func(id: int) -> bool: return j.units[id].fate != "")
				out.append("%s lost %s: %s." % [the_side(s), "all carriers" if s != win else many(gone.size(), "carrier"), list(gone.map(func(id: int) -> String: return "%s (%s) at %s" % [who(id), of(id), clock(j.units[id].end)]))] if gone else "%s lost no carrier." % the_side(s))
		var n := u[c] as Dictionary
		var blow := {}
		for r: Dictionary in n.story:
			if r.k == "sunk" and r.at == c: blow = r
		var t := "%s was hit %s" % [who(c), many(n.hits.size(), "time")]
		if n.hits: t += " (%s)" % counts(hits_by_weapon(n.hits))
		t += " and %s at %s" % [FATE[blow.get("how", 2)], clock(j.head.tick)]
		if blow.get("how", 0) == 1 and blow.why:
			t += " because " + WHY.get(blow.why, blow.why)
		out.append(t + ".")
		var by := {}
		for r: Dictionary in n.hits:
			if r.st: by[r.st] = by.get(r.st, 0) + 1
		var top := 0
		for k: int in by:
			if by[k] > by.get(top, 0): top = k
		if top:
			var s: Dictionary = strikes[top - 1]
			out.append("The heaviest blow was strike %d at %s: %s fired, %d stopped or fooled, %s on the carrier." % [top, clock(s.t), many(s.shots.size(), "missile"), stopped(s), many(by[top], "hit")])
	else:
		var a: Array = j.samples[-1]
		var d: int = a[1] - a[5]
		out.append("You left after %s, before %s. %s" % [clock(j.head.tick), "one side had lost all its carriers" if teams() else "either carrier was lost", "Both sides were equally strong." if absi(d) < 100 else "%s was ahead by %d points' worth of ships and aircraft." % [the_side(0 if d > 0 else 1), absi(d)]])
	var m := turn()
	if m:
		var lost := [m.s, 1 - m.s].map(func(s: int) -> String:
			var what: Array = m.who[s].filter(func(n: Dictionary) -> bool: return n.kind != "jet").map(func(n: Dictionary) -> String: return n.name)
			var jets: int = m.who[s].size() - what.size()
			if jets: what.append(many(jets, "aircraft", "aircraft"))
			return "%s lost %s" % [the_side(s, false), "%s, worth %d points" % [list(what), m.lost[s]] if what else "nothing"])
		out.append("%s came %s: %s, while %s." % ["The worst minute" if win < 0 else ("The turning point" if win != m.s else "The winner's worst minute"), "between %s and %s" % [clock(m.t0), clock(m.t1)] if clock(m.t0) != clock(m.t1) else "at " + clock(m.t0), lost[0], lost[1]])
	elif win >= 0:
		out.append("There was no single turning point: both sides wore each other down.")
	for s: int in ([win, 1 - win] if win >= 0 else [int(j.head.side), 1 - int(j.head.side)]):
		var c := left(s)
		out.append("%s ends with %d of %s and %d of %d aircraft." % [the_side(s), c[0], many(c[1], "ship or submarine", "ships and submarines"), c[2], c[3]])
	return out


## For one side: ships left, ships it had, aircraft left, aircraft it had.
func left(s: int) -> Array:
	var a := [0, 0, 0, 0]
	for o: Dictionary in j.units.values():
		if o.side == s:
			var k := 2 if o.kind == "jet" else 0
			a[k] += int(o.fate in ["", "left"])
			a[k + 1] += 1
	return a


## What every fleet did and lost: {name, side, carrier, ships, had, jets, wing, strikes, asm, hits, sunk, down, stopped, worth: points' worth it destroyed}
func fleets() -> Array:
	var out := []
	for i in j.head.players.size():
		out.append({"name": admiral(i), "side": j.head.players[i].team, "carrier": 0, "ships": 0, "had": 0, "jets": 0, "wing": 0, "strikes": 0, "asm": 0, "hits": 0, "sunk": 0, "down": 0, "stopped": 0, "worth": 0})
	for id: int in j.units:
		var n: Dictionary = j.units[id]
		var o: Dictionary = out[n.get("f", n.side)]
		var d: Dictionary = u[id]
		if n.kind == "jet":
			o.wing += 1
			o.jets += int(not n.fate in ["", "left"])
		else:
			o.had += 1
			o.ships += int(n.fate != "")
			if n.type == Data.NATIONS[j.head.players[n.side].nation].carrier: o.carrier = id
		for w: String in d.fired:
			if Data.WEAPONS.has(w) and Data.WEAPONS[w].kind == "asm": o.asm += d.fired[w]
		o.hits += d.made.size()
		o.sunk += d.sunk.size()
		o.down += d.kills.size()
		o.stopped += sum(d.stopped)
		for r: Dictionary in d.sunk + d.kills: o.worth += worth(j.units[r.at])
	for s: Dictionary in strikes: out[s.get("f", s.s)].strikes += 1
	return out


func stopped(s: Dictionary) -> int:
	return s.layers.fighters + s.layers.long + s.layers.short + s.layers.guns + s.layers.chaff


func sum(d: Dictionary) -> int:
	var n := 0
	for k: Variant in d:
		n += d[k]
	return n


## {title, icon, s, name, text} for whoever stood out.
func honours() -> Array:
	var out := []
	var best := func(score: Callable) -> int:
		var top := [0, 0]
		for id: int in u:
			var v: int = score.call(id)
			if v > top[0]: top = [v, id]
		return top[1]
	var add := func(title: String, id: int, text: String) -> void:
		out.append({"title": title, "icon": j.units[id].type, "s": j.units[id].side, "name": who(id), "text": text, "id": id})
	var id: int = best.call(func(i: int) -> int: return (sum(u[i].stopped) * 100 + u[i].kills.size() * 100) if j.units[i].kind != "jet" else 0)
	if id:
		add.call("Best ship", id, " and ".join((["stopped " + many(sum(u[id].stopped), "missile")] if u[id].stopped else []) + (["shot down " + many(u[id].kills.size(), "aircraft", "aircraft")] if u[id].kills else [])))
	id = best.call(func(i: int) -> int: return u[i].kills.size() * 100 + sum(u[i].stopped) if j.units[i].kind == "jet" and u[i].kills else 0)
	if id:
		add.call("Best aircraft", id, "shot down %s%s" % [list(_names(u[id].kills)), ", and stopped %s" % many(sum(u[id].stopped), "missile") if u[id].stopped else ""])
	var far := {}
	var d := 0.0
	for r: Dictionary in j.rows:
		if r.k == "down" and shots.has(r.m):
			var f: Dictionary = shots[r.m]
			var l := Vector2(f.x - r.x, f.y - r.y).length() / 200.0      # In screens, as in the arsenal.
			if l > d:
				d = l
				far = r
	if far and j.units.has(far.by):
		add.call("Longest kill", far.by, "shot down %s from %.1f screens away with %s" % [who(far.at), d, one(far.w)])
	var top := {}
	for s: Dictionary in strikes:
		if s.hits and (top.is_empty() or s.hits.size() + s.sunk.size() * 3 > top.hits.size() + top.sunk.size() * 3):
			top = s
	if top:
		var from: Dictionary = top.shots[0]
		out.append({"title": "Deadliest strike", "icon": from.w, "s": top.s, "name": "Strike %d, %s" % [top.n, admiral(top.f) if teams() and top.has("f") else nation(top.s)], "strike": top.n,
			"text": "%d of %s hit%s" % [top.hits.size(), many(top.shots.size(), "missile"), "" if top.shots.size() > 1 else "s"]
				+ (", sank %s" % list(_names(top.sunk)) if top.sunk else "")
				+ ("%s wrecked %s" % [" and" if top.sunk else ",", list(wrecked(top).map(func(i: int) -> String: return "%s (lost at %s)" % [who(i), clock(j.units[i].end)]))] if wrecked(top) else "")})
	id = best.call(func(i: int) -> int: return u[i].made.size() * 10 + u[i].sunk.size() * 15)
	if id:
		add.call("Deadliest attacker", id, "%s on ships%s" % [many(u[id].made.size(), "hit"), ", sank %s" % list(_names(u[id].sunk)) if u[id].sunk else ""])
	id = best.call(func(i: int) -> int: return u[i].hits.size() if j.units[i].kind != "jet" and j.units[i].fate == "" else 0)
	if id and u[id].hits.size() > 1:
		add.call("Toughest ship", id, "took %s and is still afloat" % many(u[id].hits.size(), "hit"))
	return out


## Ships that this strike hit harder than any other and that were lost later, though not to the last hit of this strike.
func wrecked(s: Dictionary) -> Array:
	var out := []
	for r: Dictionary in s.hits:
		if r.at in out or not j.units[r.at].fate or s.sunk.any(func(q: Dictionary) -> bool: return q.at == r.at):
			continue
		var by := {}
		for q: Dictionary in u[r.at].hits: by[q.st] = by.get(q.st, 0) + 1
		if by[s.n] == by.values().max(): out.append(r.at)
	return out


## Names, but no more than three of them.
func _names(a: Array) -> Array:
	var n: Array = a.slice(0, 3 if a.size() == 3 else 2).map(func(r: Dictionary) -> String: return who(r.at))
	if a.size() > n.size():
		n.append("%d more" % (a.size() - n.size()))
	return n
