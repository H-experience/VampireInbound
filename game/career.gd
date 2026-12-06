class_name Career
extends RefCounted
## The admiral's career: experience from every battle that reached its end, a rank, medals.
## Only for pride: nothing here makes a fleet stronger, so battles against people stay fair.
## Kept in user://career.json, apart from the settings. Tests and the lab use no file, see keep.

const FILE := "user://career.json"
## [experience needed, US Navy, short, Soviet Navy, short, sleeve stripes from the cuff up: w wide, n normal, t thin]
const RANKS := [
	[0, "Ensign", "ENS", "Junior Lieutenant", "JLt", "n"],
	[1000, "Lieutenant (junior grade)", "LTJG", "Lieutenant", "Lt", "nt"],
	[2500, "Lieutenant", "LT", "Senior Lieutenant", "SLt", "nn"],
	[4500, "Lieutenant Commander", "LCDR", "Captain-Lieutenant", "CptLt", "ntn"],
	[7000, "Commander", "CDR", "Captain 3rd Rank", "Cpt3", "nnn"],
	[10000, "Captain", "CAPT", "Captain 2nd Rank", "Cpt2", "nnnn"],
	[14000, "Rear Admiral (lower half)", "RDML", "Captain 1st Rank", "Cpt1", "w"],
	[19000, "Rear Admiral", "RADM", "Rear Admiral", "RAdm", "wn"],
	[25000, "Vice Admiral", "VADM", "Vice Admiral", "VAdm", "wnn"],
	[33000, "Admiral", "ADM", "Admiral", "Adm", "wnnn"],
	[43000, "Fleet Admiral", "FADM", "Admiral of the Fleet", "AdmF", "wnnnn"],
]
## id: [name, how to earn it, ribbon colours]
const MEDALS := {
	"graduate": ["Graduate", "Finish the tutorial", ["2b5aa8", "f2f2f2", "2b5aa8"]],
	"first_win": ["First victory", "Win a battle", ["c8a028", "8a1c1c", "c8a028"]],
	"first_blood": ["First blood", "Sink an enemy ship", ["8a1c1c", "f2f2f2", "8a1c1c"]],
	"carrier": ["Carrier killer", "Sink an enemy carrier yourself", ["1c1c1c", "c8a028", "1c1c1c"]],
	"sea_wolf": ["Sea wolf", "Sink a ship with a submarine", ["1b3d5c", "6fa8c8", "1b3d5c"]],
	"ace": ["Ace", "Shoot down 25 aircraft in one battle", ["4a90d9", "f2f2f2", "4a90d9"]],
	"shield": ["Shield of the fleet", "Stop 80 missiles and torpedoes in one battle", ["2e7d4f", "f2f2f2", "2e7d4f"]],
	"untouchable": ["Untouchable", "Win without losing a ship", ["f2f2f2", "2b5aa8", "f2f2f2"]],
	"hard": ["Hard school", "Win against the computer on Hard", ["5c2e7d", "c8a028", "5c2e7d"]],
	"human": ["Duelist", "Win against a human admiral", ["c8a028", "1b3d5c", "c8a028"]],
	"underdog": ["Underdog", "Win with fewer fleets than the enemy", ["d97a1c", "1c1c1c", "d97a1c"]],
	"veteran": ["Veteran", "Fight 25 battles to the end", ["6b6b6b", "c8a028", "6b6b6b"]],
}
## Times the experience, by who the enemy was.
const WORTH := {"easy": 0.5, "normal": 1.0, "hard": 1.5, "human": 1.5, "tutorial": 1.0}
const FOUGHT := 100
const WON := 200
const SHIP := 40
const CARRIER := 100             ## On top of SHIP.
const PLANE := 3
const STOP := 1
const VETERAN := 25
const ACE := 25               ## Aircraft shot down in one battle.
const SHIELD := 80            ## Missiles and torpedoes stopped in one battle.
const GOLD := Color(0.86, 0.7, 0.3)

static var file := FILE
static var keep := true          ## With Sfx.keep or Journal.keep off (tests, the lab) the player's file is neither read nor written.
static var data := {}
static var _loaded := false


static func _blank() -> Dictionary:
	return {"v": 1, "xp": 0, "battles": 0, "wins": 0, "sunk": 0, "down": 0, "stopped": 0, "medals": {}}


static func _mine() -> bool:
	return keep and (file != FILE or Sfx.keep and Journal.keep)


static func load_() -> void:
	if _loaded: return
	_loaded = true
	data = _blank()
	if not _mine() or not FileAccess.file_exists(file): return
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not v is Dictionary: return
	for k: String in ["xp", "battles", "wins", "sunk", "down", "stopped"]:
		data[k] = maxi(0, int(v.get(k, 0))) if v.get(k) is float or v.get(k) is int else 0
	if v.get("medals") is Dictionary:
		for id: String in v.medals:
			if MEDALS.has(id): data.medals[id] = str(v.medals[id])


static func save() -> void:
	if not _mine(): return
	var half := file + ".part"
	var f := FileAccess.open(half, FileAccess.WRITE)
	if not f: return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	if f.get_error() == OK: DirAccess.rename_absolute(half, file)
	else: DirAccess.remove_absolute(half)


## For tests: start again with nothing, in this file.
static func reset(file_ := FILE) -> void:
	file = file_
	_loaded = false
	data = {}
	if file != FILE and FileAccess.file_exists(file): DirAccess.remove_absolute(file)
	load_()


static func xp() -> int:
	load_()
	return data.xp


static func rank_of(x: int) -> int:
	var r := 0
	for i in RANKS.size():
		if x >= RANKS[i][0]: r = i
	return r


static func rank() -> int:
	return rank_of(xp())


static func title(r: int, nation := "usa") -> String:
	r = clampi(r, 0, RANKS.size() - 1)
	return RANKS[r][3] if nation == "russia" else RANKS[r][1]


static func short(r: int, nation := "usa") -> String:
	r = clampi(r, 0, RANKS.size() - 1)
	return RANKS[r][4] if nation == "russia" else RANKS[r][2]


## How far into this rank: 0 to 1. 1 at the top.
static func progress(x: int) -> float:
	var r := rank_of(x)
	if r == RANKS.size() - 1: return 1.0
	return float(x - RANKS[r][0]) / (RANKS[r + 1][0] - RANKS[r][0])


## What a finished battle was worth to the player of this fleet. enemy: easy, normal, hard, human or tutorial.
## {xp, lines: [[text, xp]], medals: new ones, before, after, stats}. Changes nothing, see award().
static func score(j: Journal, fleet: int, enemy: String, known := {}) -> Dictionary:
	var h := j.head
	var team: int = h.players[fleet].team
	var won: bool = int(h.winner) == team
	var carriers := [Data.NATIONS.usa.carrier, Data.NATIONS.russia.carrier]
	var mine := func(id: Variant) -> bool: return (id is float or id is int) and j.units.has(int(id)) and int(j.units[int(id)].f) == fleet
	var sunk := 0
	var tops := 0
	var by_sub := false
	var down := 0
	var stopped := 0
	for r: Dictionary in j.rows:
		match r.k:
			"sunk":
				if mine.call(r.get("by")) and j.units.has(int(r.at)) and int(j.units[int(r.at)].side) != team:
					sunk += 1
					if j.units[int(r.at)].type in carriers: tops += 1
					if j.units[int(r.by)].kind == "sub": by_sub = true
			"down":
				if mine.call(r.get("by")): down += 1
			"stop":
				if mine.call(r.get("by")): stopped += 1
	var lost := 0
	for u: Dictionary in j.units.values():
		if int(u.f) == fleet and u.kind != "jet" and u.fate == "sunk": lost += 1
	var sides := [0, 0]
	for p: Dictionary in h.players: sides[int(p.team)] += 1
	var lines := []
	var raw := 0
	for l: Array in [["Fought to the end", FOUGHT], ["Victory", WON if won else 0], ["%d enemy ship%s sunk" % [sunk, "" if sunk == 1 else "s"], sunk * SHIP],
			["Enemy carrier sunk" if tops == 1 else "%d enemy carriers sunk" % tops, tops * CARRIER], ["%d aircraft shot down" % down, down * PLANE],
			["%d missiles and torpedoes stopped" % stopped, stopped * STOP]]:
		if l[1] > 0:
			lines.append(l)
			raw += l[1]
	var times: float = WORTH.get(enemy, 1.0)
	if enemy == "tutorial" and known.has("graduate"): times = 0.0      # Once is enough.
	var total := roundi(raw * times)
	if times != 1.0:
		lines.append(["%s ×%s" % [{"easy": "Easy enemy", "hard": "Hard enemy", "human": "Human enemy", "tutorial": "Tutorial done before"}.get(enemy, enemy), str(times)], total - raw])
	var medals := []
	var earn := func(id: String, ok: bool) -> void:
		if ok and not known.has(id) and not id in medals: medals.append(id)
	earn.call("graduate", enemy == "tutorial" and won)
	earn.call("first_win", won)
	earn.call("first_blood", sunk > 0)
	earn.call("carrier", tops > 0)
	earn.call("sea_wolf", by_sub)
	earn.call("ace", down >= ACE)
	earn.call("shield", stopped >= SHIELD)
	earn.call("untouchable", won and lost == 0)
	earn.call("hard", won and enemy == "hard")
	earn.call("human", won and enemy == "human")
	earn.call("underdog", won and sides[team] < sides[1 - team])
	return {"xp": total, "lines": lines, "medals": medals, "won": won, "stats": {"sunk": sunk, "down": down, "stopped": stopped}}


## Books a battle that has ended into the career and saves it. Returns score() with before and after.
static func award(j: Journal, fleet: int, enemy: String) -> Dictionary:
	load_()
	if int(j.head.get("winner", -1)) < 0: return {}
	var s := score(j, fleet, enemy, data.medals)
	s.before = data.xp
	data.xp += s.xp
	data.battles += 1
	data.wins += int(s.won)
	for k: String in ["sunk", "down", "stopped"]: data[k] += s.stats[k]
	if data.battles >= VETERAN and not data.medals.has("veteran"): s.medals.append("veteran")
	var today := Time.get_date_string_from_system()
	for id: String in s.medals: data.medals[id] = today
	s.after = data.xp
	s.promoted = rank_of(s.after) > rank_of(s.before)
	save()
	return s


# ---------------------------------------------------------------- pictures

## Gold sleeve stripes with the star above, as on a dress uniform.
static func insignia(ci: CanvasItem, r: int, box: Rect2, nation := "usa") -> void:
	r = clampi(r, 0, RANKS.size() - 1)
	var stripes: String = RANKS[r][5]
	var cloth := Color(0.05, 0.08, 0.16) if nation != "russia" else Color(0.03, 0.04, 0.07)
	ci.draw_rect(box, cloth)
	ci.draw_rect(box, Color(GOLD, 0.35), false, 1.0)
	var unit := box.size.y / 16.0
	var heights := {"w": 2.6, "n": 1.25, "t": 0.6}
	var y := box.end.y - unit * 1.6
	for c in stripes:
		var hh: float = heights[c] * unit
		ci.draw_rect(Rect2(box.position.x + unit, y - hh, box.size.x - 2 * unit, hh), GOLD)
		y -= hh + unit * 0.9
	var star := Vector2(box.get_center().x, maxf(box.position.y + unit * 2.6, y - unit * 2.2))
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(star + Vector2.from_angle(-PI / 2 + i * PI / 5) * unit * (1.8 if i % 2 == 0 else 0.75))
	ci.draw_colored_polygon(pts, GOLD if nation != "russia" else Color(0.85, 0.2, 0.15))


## A ribbon with its medal under it. Dim if not yet earned.
static func medal(ci: CanvasItem, id: String, box: Rect2, earned: bool) -> void:
	var cols: Array = MEDALS[id][2]
	var a := 1.0 if earned else 0.18
	var rib := Rect2(box.position, Vector2(box.size.x, box.size.y * 0.42))
	var w := rib.size.x / 5.0
	for i in 5:
		ci.draw_rect(Rect2(rib.position.x + i * w, rib.position.y, w + 0.5, rib.size.y), Color(Color(cols[[0, 1, 2, 1, 0][i]]), a))
	var c := Vector2(box.get_center().x, rib.end.y + (box.size.y - rib.size.y) * 0.5)
	var rad := minf(box.size.x * 0.32, (box.size.y - rib.size.y) * 0.45)
	ci.draw_line(Vector2(c.x, rib.end.y), c, Color(GOLD, a), 2.0)
	ci.draw_circle(c, rad, Color(GOLD.darkened(0.25), a))
	ci.draw_circle(c, rad * 0.78, Color(GOLD, a))
	ci.draw_circle(c, rad * 0.38, Color(Color(cols[1]), a))
