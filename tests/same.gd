extends Node
## Is a battle still exactly the same? Plays a few and prints fingerprints. Run it before and after a change to sim/ and compare the output.
##   godot --headless res://tests/same.tscn > before.txt
##   godot --headless res://tests/same.tscn -- --only=5 --times=ticks.txt     one of them, and the time of every tick in microseconds

## Level of the USA, of Russia, seed, fleets on each side, ticks at most.
const BATTLES := [["normal", "normal", 11, 1, 24000], ["normal", "normal", 12, 1, 24000], ["hard", "hard", 21, 1, 24000], ["hard", "hard", 22, 1, 24000], ["hard", "normal", 31, 2, 12000], ["hard", "hard", 41, 8, 4800]]
## Everything a unit knows that is a number or a word. The fingerprint of the battle only has the most important part.
const SHIP := ["id", "x", "y", "dir", "speed", "gx", "gy", "want", "course", "veer", "late", "brake", "tight", "push_x", "push_y", "by_what", "asm_n", "chaff", "chaff_until", "loud_until", "seen", "lx", "ly", "reload", "gun_at", "rocket_at", "rbu_at", "alive"]
const JET := ["id", "x", "y", "dir", "speed", "turn", "role", "dip", "torps", "st", "timer", "out_until", "gx", "gy", "asm_n", "fire_at", "on_strike", "by_what", "next_shot", "hot_until", "merged_until", "gun", "notch_until", "notch_dir", "notch_d", "wound", "limp", "seen", "engaged", "dodge", "flares", "chaff", "cm_until", "cm_ir", "clean", "spot", "burns", "mend", "alive"]
const MISSILE := ["id", "type", "x", "y", "dir", "speed", "gx", "gy", "d0", "fan", "tried", "fooled", "notched", "seen", "engaged", "alive"]


func _ready() -> void:
	var a := {"only": "", "times": ""}
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		a[kv[0]] = kv[1]
	for i in BATTLES.size():
		if a.only == "" or int(a.only) == i:
			_play(i, a.times)
	get_tree().quit()


func _play(i: int, times: String) -> void:
	var b: Array = BATTLES[i]
	var players := []
	for k in int(b[3]):
		players.append({"team": 0, "nation": "usa" if k % 2 == 0 else "russia"})
		players.append({"team": 1, "nation": "russia" if k % 2 == 0 else "usa"})
	var sim := Sim.new(players, b[2])
	var ai := []
	for f in sim.fleets:
		ai.append(Admiral.new(sim, f.id, b[f.team], b[2] * 10 + f.id))
	var told := 0                 # Everything that happened so far.
	var took := PackedStringArray()
	var most := 0
	while sim.winner < 0 and sim.tick < int(b[4]):
		for o: Admiral in ai:
			o.step()
		var t := Time.get_ticks_usec()
		sim.step()
		took.append(str(Time.get_ticks_usec() - t))
		most = maxi(most, sim.missiles.size())
		for e: Array in sim.events:
			told = hash([told, e.map(_plain)])
		sim.events.clear()
		if sim.tick % 600 == 0 or sim.winner >= 0:
			print("battle %d  tick %5d  %d  %d  events %d  ships %d planes %d missiles %d (most %d)" % [i, sim.tick, sim.fingerprint(), _all(sim), told, sim.ships.size(), sim.planes.size(), sim.missiles.size(), most])
	print("battle %d  winner %d  orders %d" % [i, sim.winner, hash(sim.log)])
	if times:
		var f := FileAccess.open(times, FileAccess.WRITE)
		f.store_string("\n".join(took))
	sim.dispose()


func _plain(v: Variant) -> Variant:
	return v.id if v is Object else (hash([v.x, v.y, v.owner]) if v is Dictionary else v)


func _all(sim: Sim) -> int:
	var h := hash([sim._rng, sim._next_id, sim.shells.map(func(e: Array) -> int: return e[0]), sim.wrecks, sim.zones])
	for p: Array in [[sim.ships, SHIP], [sim.subs, SHIP], [sim.planes, JET], [sim.missiles, MISSILE]]:
		for o: Object in p[0]:
			h = hash([h, p[1].map(o.get)])
	for s: Sim.Ship in sim.ships + sim.subs:
		h = hash([h, s.sams, s.hull.print_(), s.hull.hole, s.hull.side, s.hull.leak])
	for p in sim.planes:
		h = hash([h, p.aams, p.target.id if p.target else 0])
	for m in sim.missiles:
		h = hash([h, m.target.id if m.target else 0])
	for f in sim.fleets:
		h = hash([h, f.points, f.air, f.stance, f.alert_until, f.deck_free, f.trap_free, f.stat, f.op, f.alive])
	return h
