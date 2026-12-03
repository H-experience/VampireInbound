class_name Hull
extends RefCounted
## The damage of one ship. There are no hit points: a hit opens the hull, starts a fire and breaks what is near it.
## Water and fire then spread by themselves, and the crew works against them. Whole numbers only, once a second.
##
## Sections are counted from the bow. Water goes from 0 to FULL, everything else from 0 to 1000.

enum Fate { AFLOAT, ABANDONED, SUNK, ROLLED, EXPLODED }

const FULL := 100000
const SINKS := 38            ## Percent of the whole ship that may be under water.
const ROLLS := 300           ## List in tenths of a degree that nothing comes back from.
const NO_HOPE := 30          ## Seconds in which nothing speaks for staying on board.
## What the crew repairs first.
const FIRST := {"power": 390, "control": 360, "cats": 350, "radar": 340, "sam0": 320, "sam1": 310, "wires": 300, "engine": 290, "ciws": 280, "rudder": 270, "tanks": 385, "sonar": 250, "tubes": 240, "asm": 200, "gun": 150}

class Part:
	var kind: String
	var name: String
	var cell: int
	var broken := 0          ## Work left. At 0 it runs.
	var wreck := false       ## Burnt out or torn apart: needs new parts, from home or for points.

var n := 10
var tons := 8500
var hands := 10              ## Work the crew gets done in a second.
var hole := PackedInt32Array()
var water := PackedInt32Array()
var side := PackedInt32Array()      ## On which side the water stands, -100 (port) to 100.
var leak := PackedInt32Array()      ## Torn bulkhead between this section and the next one aft.
var fire := PackedInt32Array()
var burnt := PackedInt32Array()     ## What is already gone. A section burns only once.
var parts: Array[Part] = []
var mags: Array = []                ## Sections with a magazine,
var wet := {}                       ## and those the crew has flooded to be safe.
var crew := 1000
var ballast := 0                    ## Water let in on purpose on the other side.
var list := 0                       ## Tenths of a degree, to starboard.
var trim := 0                       ## The same, bow down.
var hopeless := 0
var reason := ""                    ## Why the crew thinks about leaving.
var fate := Fate.AFLOAT
var sinks := SINKS
var boat := false                   ## A submarine: cannot roll over, but has little to spare before it goes down.
var press := 100                    ## Percent of the normal force of the water. More further down.
var busy: Array = []                ## Sections where the crew is right now.
var doing := ""                     ## What it is doing there, for the player.
var _before := 0
var _runs := {}                     ## What works() found out, until something changes.


func _init(d: Dictionary) -> void:
	n = d.cells
	tons = d.tons
	hands = d.hands
	mags = d.mags
	boat = d.has("sub")
	sinks = d.get("sinks", SINKS)
	hole.resize(n); water.resize(n); side.resize(n); leak.resize(n); fire.resize(n); burnt.resize(n)
	for p: Array in d.parts:
		var q := Part.new()
		q.kind = p[0]
		q.name = p[1]
		q.cell = p[2]
		parts.append(q)


# ---------------------------------------------------------------- what still works

## Percent of this kind that runs. Without electricity most things don't.
func works(kind: String) -> int:
	if not _runs.has(kind):
		_runs[kind] = _count(kind)
	return _runs[kind]


func _count(kind: String) -> int:
	var all := 0
	var ok := 0
	for p in parts:
		if p.kind == kind:
			all += 1
			ok += int(p.broken == 0)
	if all == 0:
		return 100
	if kind != "power" and kind != "rudder" and works("power") == 0:
		return 0
	return ok * 100 / all


func total_water() -> int:
	var w := 0
	for x in water:
		w += x
	return w / n + absi(ballast) * 20


## Percent of the water it can take.
func flooded() -> int:
	return total_water() * 100 / (FULL * sinks / 100)


func burning() -> int:
	var k := 0
	for x in fire:
		k += int(x > 0)
	return k


func gutted() -> int:
	var k := 0
	for x in burnt:
		k += x
	return k / n


## How bad it is, 0 to 100. For the computer admiral; the player sees the parts, not a number.
func trouble() -> int:
	var down := 0
	for p in parts:
		down += int(p.broken > 0)
	return clampi(maxi(flooded(), maxi(gutted() / 6, down * 80 / parts.size())), 0, 100)


func wrecks() -> int:
	var k := 0
	for p in parts:
		k += int(p.wreck)
	return k


func sound() -> bool:
	return trouble() == 0 and burning() == 0 and total_water() == 0


# ---------------------------------------------------------------- a hit

## power: how much of the whole ship it would take, in thousandths. low: at the waterline. from: which side, -1 port, 1 starboard, 0 from above.
func hit(sim: Sim, cell: int, power: int, low: bool, from: int) -> void:
	_runs.clear()
	var rip := power * (95 if low else 50) / 100
	for k: int in [-1, 0, 1]:
		var i := cell + k
		if i < 0 or i >= n:
			continue
		var part := 60 if k == 0 else 20
		hole[i] = mini(1000, hole[i] + rip * part / 100)
		if from != 0:
			side[i] = clampi(side[i] + from * (90 if k == 0 else 40), -100, 100)
		if i < n - 1:
			leak[i] = mini(1000, leak[i] + power * (3 if k == 0 or k == -1 else 1))
	_ignite(cell, 160 + power * 2 + sim.rnd(150))
	if power > 100:
		_ignite(cell + (1 if sim.rnd(2) == 0 else -1), power)
	crew = maxi(0, crew - power / 4 - 3)
	for p in parts:
		if p.cell == cell and sim.rnd(100) < 60 + power / 6:
			_break(p, 450 + sim.rnd(500) + power)
		elif absi(p.cell - cell) == 1 and sim.rnd(100) < power / 5:
			_break(p, 300 + sim.rnd(300))
	if cell in mags and not wet.has(cell) and sim.rnd(1000) < 4 + power / 9:
		fate = Fate.EXPLODED


## Something goes off in the water beside a submarine. skin: percent that the outer hull keeps away from the inner one.
func crush(sim: Sim, cell: int, power: int, skin: int, from: int) -> void:
	_runs.clear()
	var rip := power * (100 - skin) / 100 * (60 + sim.rnd(80)) / 100
	for k: int in [-1, 0, 1]:
		var i := cell + k
		if i < 0 or i >= n:
			continue
		hole[i] = mini(1000, hole[i] + rip * (60 if k == 0 else 20) / 100)
		side[i] = clampi(side[i] + from * 60, -100, 100)
		if i < n - 1:
			leak[i] = mini(1000, leak[i] + rip / 12)
	if sim.rnd(100) < 45:
		_ignite(cell, 120 + sim.rnd(260))
	crew = maxi(0, crew - rip / 5 - 5)
	for p in parts:
		var d := absi(p.cell - cell)
		if sim.rnd(100) < [75, 45, 15][mini(d, 2)]:      # The shock breaks things far away from the hole.
			_break(p, 250 + sim.rnd(450) + power / [1, 3, 8][mini(d, 2)])


## A shell from a gun: holes in the upper works, small fires.
func shell(sim: Sim, cell: int, power: int) -> void:
	_runs.clear()
	hole[cell] = mini(1000, hole[cell] + power / 4)
	_ignite(cell, 30 + power * 2)
	crew = maxi(0, crew - 1 - power / 10)
	for p in parts:
		if p.cell == cell and sim.rnd(100) < 30:
			_break(p, 150 + sim.rnd(250))


func _ignite(i: int, much: int) -> void:
	if i >= 0 and i < n and burnt[i] < 1000 and water[i] < FULL / 2:
		fire[i] = mini(1000, fire[i] + much)


func _break(p: Part, much: int) -> void:
	p.broken += much
	if p.broken >= 1000:
		p.broken = 1000
		p.wreck = true


# ---------------------------------------------------------------- every second

## haste: percent of normal work. where: the section the player sends everybody to, or -1. yard: at home, with spare parts.
func step(sim: Sim, haste: int, where: int, yard: bool) -> void:
	if fate != Fate.AFLOAT:
		return
	if sound() and not (yard and (crew < 1000 or gutted() > 0)):
		busy.clear()
		doing = ""
		return
	_flood()
	_burn(sim)
	_runs.clear()
	_work(haste, where, yard)
	_runs.clear()
	_lean()
	_decide()


func _flood() -> void:
	var power := works("power") > 0
	var under := total_water() * 100 / FULL
	for i in n:
		if hole[i] > 0 and water[i] < FULL:
			water[i] = mini(FULL, water[i] + hole[i] * ((FULL * 3 / 2 - water[i]) / 100) / 120 * n / 10 * press / 100)
	for i in n - 1:
		# Once the ship lies deep, water runs over the top of the bulkheads as well.
		var open := leak[i] + 2 + (60 if under > 24 else 0)
		var run := (water[i] - water[i + 1]) / 100 * open / 80
		water[i] -= run
		water[i + 1] += run
		side[i + 1] += (side[i] - side[i + 1]) * mini(absi(run), 2000) / 40000
	var pump := (900 if power else 200) * n / 10
	for k in 3:      # The wettest sections first.
		var worst := 0
		for i in n:
			if water[i] > water[worst]:
				worst = i
		var out := mini(water[worst], pump / 3)
		water[worst] -= out
	for i in n:
		if water[i] == 0 and hole[i] == 0:
			side[i] = 0


func _burn(sim: Sim) -> void:
	var lost := 0
	for i in n:
		if fire[i] <= 0:
			continue
		if water[i] > FULL / 2:
			fire[i] = maxi(0, fire[i] - 60)
			continue
		fire[i] = mini(1000, fire[i] + 3 + fire[i] / 70)
		burnt[i] = mini(1000, burnt[i] + 1 + fire[i] / 90)
		if burnt[i] >= 1000:
			fire[i] = maxi(0, fire[i] - 40)      # Nothing left to burn.
		lost += fire[i]
		if fire[i] > 500 and sim.rnd(1000) < fire[i] / 14:
			_ignite(i + (1 if sim.rnd(2) == 0 else -1), 120)
		for p in parts:
			if p.cell == i and fire[i] > 250:
				p.broken = mini(1000, p.broken + fire[i] / 90)
				if fire[i] > 700 and burnt[i] > 500:
					p.wreck = true
		if i in mags and not wet.has(i) and fire[i] > 500:
			if sim.rnd(100) < (22 if works("control") > 0 else 6):
				wet[i] = true        # The magazine is flooded in time. What is fired from it stays silent until it is dry.
				water[i] = mini(FULL, water[i] + 14000)
				for p in parts:
					if p.cell == i and p.kind in ["sam0", "sam1", "asm", "gun"]:
						p.broken = maxi(p.broken, 700)
			elif fire[i] > 650 and sim.rnd(1000) < 12:
				fate = Fate.EXPLODED
	crew = maxi(0, crew - lost / 1800)


func _work(haste: int, where: int, yard: bool) -> void:
	var can := hands * 10 * (200 + crew * 8 / 10) / 1000 * haste / 100     # In tenths.
	if works("control") == 0:
		can = can * 6 / 10
	var jobs: Array = []           # [how urgent, what, section, part]
	for i in n:
		var here := 5000 if i == where else 0
		if fire[i] > 0:
			jobs.append([here + 420 + fire[i] / 2 + (600 if i in mags and not wet.has(i) else 0), 0, i, null])
		if hole[i] > 0:
			jobs.append([here + 400 + hole[i] * 3 * (FULL - water[i] * 8 / 10) / FULL, 1, i, null])
	for p in parts:
		if p.broken > 0 and (not p.wreck or yard) and fire[p.cell] < 200 and water[p.cell] < FULL / 2:
			jobs.append([(5000 if p.cell == where else 0) + FIRST.get(p.kind, 100) - p.broken / 40, 2, p.cell, p])
	jobs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[2] * 3 + a[1] < b[2] * 3 + b[1])
	busy.clear()
	doing = ""
	var mains := 30 if works("power") > 0 else 16        # Without pumps there is little water in the hoses.
	for k in mini(3, jobs.size()):
		var j: Array = jobs[k]
		var w: int = can * ([50, 30, 20][k] if jobs.size() > 2 else (60 if jobs.size() == 2 and k == 0 else (40 if jobs.size() == 2 else 100))) / 100
		var i: int = j[2]
		if not i in busy:
			busy.append(i)
		match j[1]:
			0:
				fire[i] = maxi(0, fire[i] - w * mains / 100)
				if k == 0: doing = "Fighting the fire"
			1:
				hole[i] = maxi(0, hole[i] - maxi(1, w / 10))
				if k == 0: doing = "Closing the hull"
			2:
				var p: Part = j[3]
				p.broken = maxi(0, p.broken - maxi(1, w * 2 / 10))
				if p.broken == 0:
					p.wreck = false
				if k == 0: doing = "Repairing: " + p.name
	if jobs.is_empty() and total_water() > 0:
		doing = "Pumping"
	for i in n:
		if fire[i] == 0 and water[i] < 3000:
			wet.erase(i)
		if fire[i] == 0 and hole[i] == 0:
			leak[i] = maxi(0, leak[i] - 4)
		if yard:
			burnt[i] = maxi(0, burnt[i] - 5)
	if yard:
		crew = mini(1000, crew + 4)


## Water on one side makes it lean, water at one end pulls that end down.
func _lean() -> void:
	var l := 0
	var t := 0
	for i in n:
		l += water[i] / 100 * side[i] / 100 * (1000 - water[i] / 200) / 1000
		t += water[i] / 100 * (n - 1 - 2 * i) / (n - 1)
	var leans := l * 17 / (n * 10)
	# The crew floods the other side on purpose. That keeps it upright, but lower.
	if works("control") > 0:
		ballast += clampi(clampi(-leans, -110, 110) - ballast, -3, 3)
	list = leans + ballast
	trim = t * 2 / (n * 5)


## Does staying on board still make sense?
func _decide() -> void:
	var w := total_water()
	var rises := w - _before
	_before = w
	if fate != Fate.AFLOAT:
		return
	if w * 100 >= FULL * sinks:
		fate = Fate.SUNK
	elif absi(list) >= ROLLS and not boat:
		fate = Fate.ROLLED
	if fate != Fate.AFLOAT:
		return
	var left := FULL * sinks / 100 - w
	reason = ""
	if flooded() > 55 and rises > 0 and left / rises < 45:     # The water wins, and soon.
		reason = "the flooding can't be stopped"
	elif absi(list) > 200 and not boat:
		reason = "she is rolling over"
	elif gutted() > 520:
		reason = "she is burnt out"
	elif burning() * 10 >= n * 6 and works("power") == 0:      # Fire everywhere and no water to fight it.
		reason = "the fires can't be fought"
	elif crew < 300:
		reason = "too few are left to save her"
	hopeless = hopeless + 1 if reason else maxi(0, hopeless - 2)
	if hopeless >= NO_HOPE:
		fate = Fate.ABANDONED


func print_() -> int:
	return hash([hole, water, fire, burnt, crew, list, parts.map(func(p: Part) -> int: return p.broken)])
