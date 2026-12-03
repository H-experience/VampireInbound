extends Node
## How often every weapon and decoy is used in battles between two AIs.   godot --headless res://tests/usage.tscn -- --n=6
func _ready() -> void:
	var n := 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="): n = int(a.trim_prefix("--n="))
	var fired := {}; var fooled := {}; var kills := {}; var other := {}; var ended := {}
	for k in n:
		var s := Sim.new([{"team": 0, "nation": "usa"}, {"team": 1, "nation": "russia"}], 500 + k)
		var ai := [Admiral.new(s, 0, "normal", k), Admiral.new(s, 1, "normal", k + 50)]
		while s.winner < 0 and s.tick < 40 * 1200:
			for a: Admiral in ai: a.step()
			s.step()
			for e: Array in s.events:
				match e[0]:
					"asm", "sam", "aam": fired[e[1].type] = fired.get(e[1].type, 0) + 1
					"fooled": fooled[e[1].type] = fooled.get(e[1].type, 0) + 1
					"lost": ended[e[1].type] = ended.get(e[1].type, 0) + 1
					"down": kills[e[1].type] = kills.get(e[1].type, 0) + 1
					"flares", "chaff", "ship_chaff", "sunk", "gun", "guns", "burning", "notched": other[e[0]] = other.get(e[0], 0) + 1
			s.events.clear()
		s.dispose()
	print("per battle:")
	for t: String in Data.WEAPONS: print("%-11s fired %6.1f  decoyed %5.1f  lost its guide %4.1f" % [t, fired.get(t, 0) / float(n), fooled.get(t, 0) / float(n), ended.get(t, 0) / float(n)])
	for t: String in other: print("%-11s %6.1f" % [t, other[t] / float(n)])
	for t: String in kills: print("%-11s shot down %5.1f" % [t, kills[t] / float(n)])
	get_tree().quit()
