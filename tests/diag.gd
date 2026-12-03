extends Node
## One AI battle, minute by minute: who has what left, and what killed what.
func _ready() -> void:
	var seed_ := 3
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="): seed_ = int(a.trim_prefix("--seed="))
	var sim: Sim = preload("res://tests/run_tests.gd").duel(seed_)
	var ai := [Admiral.new(sim, 0, "normal", seed_), Admiral.new(sim, 1, "normal", seed_)]
	var c := {}
	while sim.winner < 0 and sim.tick < 25 * 1200:
		for a: Admiral in ai: a.step()
		sim.step()
		for e: Array in sim.events:
			var k := ""
			match e[0]:
				"asm": k = "fired " + e[1].type
				"hit": k = "hit by " + e[4]
				"stopped": k = "stopped " + e[1].type
				"down": k = "down " + e[1].type
				"sam", "aam": k = "shot " + e[1].type
				"sunk": k = "SUNK " + e[1].name
				"strike": print("   %5.1f %s strike n=%d eta=%ds" % [sim.tick / 1200.0, sim.fleets[e[1]].nation, e[2], e[3] / 20])
			if k: c[k] = c.get(k, 0) + 1
		sim.events.clear()
		if sim.tick % 2400 == 0 or sim.winner >= 0:
			print("%.0f min %s" % [sim.tick / 1200.0, c])
			c.clear()
			for f in sim.fleets:
				var t := {}
				for p in f.planes:
					var k := "%s.%s" % [p.type, ["sc", "def", "str", "aew"][p.role]]
					t[k] = t.get(k, 0) + 1
				print("     %s pts %d st %d at %d,%d  %s  %s" % [f.nation, f.points / 1000, f.stance, f.carrier.x / 10000 if f.carrier else 0, f.carrier.y / 10000 if f.carrier else 0, t,
					", ".join(f.ships.map(func(s: Sim.Ship) -> String: return "%s trouble%d asm%d sam%s" % [s.type, s.hull.trouble(), s.asm_n, s.sams.map(func(g: Array) -> int: return g[1])]))])
	get_tree().quit()
