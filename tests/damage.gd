extends Node
## What happens to each ship after a number of hits.   godot --headless res://tests/damage.tscn
## For each case: how many of 40 ships are lost, after how many seconds on average, and why.
const CASES := [["burke", "moskit", [1, 2, 3, 4, 6, 9]], ["burke", "granit", [1, 2, 3, 4]], ["ticonderoga", "granit", [1, 2, 3, 5]], ["nimitz", "granit", [2, 5, 10, 16, 24, 36]], ["nimitz", "kh22", [5, 10, 20, 35]],
	["sovremenny", "harpoon", [1, 2, 3, 4, 6, 9]], ["slava", "harpoon", [2, 4, 7, 11]], ["kirov", "harpoon", [2, 5, 9, 14]], ["kuznetsov", "harpoon", [3, 8, 15, 25, 40]]]
const WHY := ["afloat", "abandoned", "sunk", "rolled", "exploded"]


func _ready() -> void:
	for c: Array in CASES:
		for n: int in c[2]:
			for care: bool in [false, true]:
				_case(c[0], c[1], n, care)
	get_tree().quit()


func _case(type: String, weapon: String, hits: int, care: bool) -> void:
	var why := [0, 0, 0, 0, 0]
	var when := 0.0
	var back := 0.0
	var worst := 0.0
	var lean := 0.0
	var out := {}
	var d: Dictionary = Data.SHIPS[type]
	var w: Dictionary = Data.WEAPONS[weapon]
	for k in 40:
		var sim := Sim.new([{"team": 0, "nation": "usa"}, {"team": 1, "nation": "russia"}], 900 + k)
		var h := Hull.new(d)
		for i in hits:
			var from := (1 if k % 2 else -1) if w.skim or sim.rnd(100) < 35 else 0
			h.hit(sim, (sim.rnd(h.n) + sim.rnd(h.n)) / 2, int(w.dmg) * 1000 / int(d.stand), w.skim, from)
		for kind: String in Hull.FIRST:
			if h.works(kind) == 0:
				out[kind] = out.get(kind, 0) + 1
		var t := 0
		var most := 0
		var tilt := 0
		while t < 600 and h.fate == Hull.Fate.AFLOAT and (h.burning() > 0 or h.total_water() > 0 or t == 0 or h.parts.any(func(p: Hull.Part) -> bool: return p.broken > 0 and not p.wreck)):
			h.step(sim, Data.FOCUS if care else 100, -1, false)
			most = maxi(most, h.trouble())
			tilt = maxi(tilt, absi(h.list))
			t += 1
		why[h.fate] += 1
		if h.fate == 0: back += t
		else: when += t
		worst += most / 40.0
		lean += tilt / 400.0
		sim.dispose()
	var lost := 40 - int(why[0])
	print("%-11s %2d %-7s %s lost %2d/40 after %3.0f s %s  saved after %3.0f s  worst %3.0f  list %2.0f  knocked out at once %s" % [type, hits, weapon, "care" if care else "    ", lost, when / maxi(lost, 1),
		", ".join(range(1, 5).filter(func(i: int) -> bool: return why[i] > 0).map(func(i: int) -> String: return "%s %d" % [WHY[i], why[i]])), back / maxi(40 - lost, 1), worst, lean, out if not care else ""])
