class_name Admiral
extends RefCounted
## The computer player. It uses the same orders as a human and only looks at what its own side has spotted.

const LEVELS := {
	"easy": {"think": 14.0, "patience": 0.5, "buy": 120.0, "back": 0.7, "pct": 40},
	"normal": {"think": 5.0, "patience": 0.75, "buy": 11.0, "back": 0.7, "pct": 95},
	"hard": {"think": 3.0, "patience": 0.75, "buy": 2.0, "back": 0.7, "pct": 95},
}

var sim: Sim
var f: Sim.Fleet
var level: Dictionary
var _rng := RandomNumberGenerator.new()
var _next_think := 0
var _next_buy := 0
var _last_strike := -99999
var _next_aew := 0
var _next_helo := 0
var _visits := 0
var _air := []
var _plan: Array = []     ## What to buy next.


func _init(sim_: Sim, fleet: int, level_ := "normal", seed_ := 1) -> void:
	sim = sim_
	f = sim.fleets[fleet]
	level = LEVELS[level_]
	_rng.seed = hash([seed_, fleet])
	_next_think = 20 + _rng.randi() % 40


func step() -> void:
	if not f.alive or sim.winner >= 0:
		return
	if sim.tick >= _next_buy:
		_next_buy = sim.tick + int(level.buy * Sim.TPS)
		# Spend what has come in since the last visit, one purchase a tick.
		_visits = 3 if level.buy > 10.0 else maxi(1, int(level.buy / 2.0))
	if _visits > 0:
		_visits -= 1
		_shop()
	if sim.tick >= _next_think:
		_next_think = sim.tick + int(level.think * Sim.TPS)
		_think()


func _say(o: Dictionary) -> void:
	sim.order(f.id, o)


func _shop() -> void:
	if _plan.is_empty():
		_plan = {"usa": ["fa18c", "burke", "b52h", "f14b", "fa18c", "b52h", "losangeles", "ticonderoga"], "russia": ["tu22m3", "su33", "oscar", "sovremenny", "tu22m3", "slava", "su33", "tu22m3", "kirov"]}[f.nation].duplicate()
		if _rng.randf() < 0.5:
			_plan.reverse()
	var aew: String = "e2c" if f.nation == "usa" else "ka31"
	var want: String = _plan[0]
	# An empty deck comes first.
	var jets := {}
	for p in f.planes:
		jets[p.type] = jets.get(p.type, 0) + 1
	if f.nation == "usa" and sim.wing_size(f) < 16:
		want = "f14b" if jets.get("f14b", 0) * 2 < jets.get("fa18c", 0) else "fa18c"
	elif f.nation == "russia" and jets.get("su33", 0) < 6:
		want = "su33"
	if sim.tick > _next_aew and not f.planes.any(func(p: Sim.Jet) -> bool: return p.aew):
		want = aew
		if sim.cant_buy(f, aew) == "":
			_next_aew = sim.tick + 90 * Sim.TPS
	# Somebody has to listen for submarines.
	var helo: String = "sh60" if f.nation == "usa" else "ka27"
	if jets.get(helo, 0) < 3 and sim.tick > _next_helo and sim.cant_buy(f, helo) == "":
		want = helo
		_next_helo = sim.tick + 60 * Sim.TPS
	var why := sim.cant_buy(f, want)
	if why == "":
		_say({"t": "buy", "item": want})
	if why != "Not enough points" and want == _plan[0]:
		_plan.pop_front()


func _think() -> void:
	var c := f.carrier
	var spotted: Array[Sim.Ship] = []
	for s in sim.ships:
		if s.team != f.team and sim.known(s):
			spotted.append(s)
	var asm := 0
	var asm_max := 1
	for s in f.ships:
		asm += s.asm_n
		asm_max += s.asm_max
	var hurt := 0.0
	for s in f.ships:
		hurt = maxf(hurt, s.hull.trouble() / 100.0)
	_repairs()
	var danger := sim.tick < f.alert_until
	# Submarines hunt, unless one of theirs is close to the carrier.
	var close := sim.subs.any(func(s: Sim.Ship) -> bool: return s.team != f.team and sim.tick - s.seen < 60 * Sim.TPS and IMath.dist(s.lx - c.x, s.ly - c.y) < 12 * Sim.U)
	if not f.subs.is_empty() and f.hunt == close:
		_say({"t": "subs", "hunt": not close})

	if f.nation == "usa":
		_set_air([10, 35, 55] if not spotted.is_empty() else [20, 35, 45])
	else:
		_set_air([10, 60, 30] if not spotted.is_empty() else [30, 50, 20])

	# Strike when the salvo is big enough to matter.
	var best: Sim.Ship = null
	var best_plan := {}
	for s in spotted:
		var plan := sim.plan_strike(f, s, 100)
		var worth: float = plan.n * (1.5 if s.slot < 0 else 1.0)
		if plan.n > 0 and (best == null or worth > best_plan.n * (1.5 if best.slot < 0 else 1.0)):
			best = s
			best_plan = plan
	if best:
		var full := 0
		for s in f.ships:
			full += s.asm_max if s.asm in ["granit", "bazalt"] else 0
		for p in f.planes:
			if p.asm != "" and p.role == Sim.Role.STRIKE:
				full += 4
		var since := (sim.tick - _last_strike) / float(Sim.TPS)
		# Waiting for a full salvo is good, waiting forever is not.
		var tired := clampf(1.0 - (since - 60.0) / 150.0, 0.25, 1.0)
		if best_plan.n >= maxf(full, 24.0) * level.patience * tired:
			_say({"t": "strike", "target": best.id, "pct": level.pct})
			_last_strike = sim.tick

	# Where to be.
	if f.stance == Sim.Stance.BACK:
		if sim.defcon() == 1 or (asm > asm_max * 0.8 and hurt < 0.3):
			_say({"t": "stance", "v": Sim.Stance.HUNT})
		return
	if sim.defcon() > 1 and not danger and level.back > 0.0 and hurt > level.back:
		_say({"t": "stance", "v": Sim.Stance.BACK})
		return
	var stance := Sim.Stance.FIGHT if danger or not spotted.is_empty() else Sim.Stance.HUNT
	if f.stance != stance:
		_say({"t": "stance", "v": stance})
	if sim.tick % (20 * Sim.TPS) < int(level.think * Sim.TPS) + 1:
		_move(spotted, c)


## Looks after the ship that needs it most, and buys new parts when there is enough to spend.
func _repairs() -> void:
	var worst: Sim.Ship = null
	var need := 0
	for s: Sim.Ship in f.ships + f.subs:
		var bad := s.hull.trouble() + s.hull.burning() * 12 + (20 if s.slot < 0 else 0)
		if not s.hull.sound() and bad > need:
			need = bad
			worst = s
		if s.hull.wrecks() > 1 and f.points > (sim.spares_cost(s) + 60) * 1000:
			_say({"t": "spares", "ship": s.id})
	if worst and f.care != worst.id:
		_say({"t": "care", "ship": worst.id})


func _move(spotted: Array[Sim.Ship], c: Sim.Ship) -> void:
	# Take the nearest free zone; with none left, close in on the enemy.
	var goal := Vector2i(Sim.W / 2 + 12 * Sim.U * f.face, Sim.H / 2)
	var bd := 1 << 60
	for z: Dictionary in sim.zones:
		if z.owner != f.team:
			var d := IMath.dist(z.x - c.x, z.y - c.y)
			if d < bd:
				bd = d
				goal = Vector2i(z.x - 9 * Sim.U * f.face, z.y)
	if (bd == 1 << 60 or sim.defcon() == 1) and not spotted.is_empty():
		goal = Vector2i(spotted[0].lx - 20 * Sim.U * f.face, spotted[0].ly)
	elif bd == 1 << 60 or sim.defcon() == 1:
		# Nothing in sight and nothing left to take: go and look for them.
		goal = Vector2i(Sim.W / 2 + 30 * Sim.U * f.face, (15 + _rng.randi() % 30) * Sim.U)
	# Long-range weapons want distance. The lower the DEFCON, the closer it dares to go.
	var keep: int = [12, 17, 23, 28, 32][sim.defcon() - 1] * Sim.U
	for s in spotted:
		if IMath.dist(s.lx - goal.x, s.ly - goal.y) < keep:
			goal.x = s.lx - keep * f.face
	goal.x = clampi(goal.x, 5 * Sim.U, Sim.W - 5 * Sim.U)
	_say({"t": "marker", "x": goal.x, "y": goal.y})


func _set_air(a: Array) -> void:
	if _air != a:
		_air = a
		_say({"t": "air", "scout": a[0], "defend": a[1]})
