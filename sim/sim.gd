class_name Sim
extends RefCounted
## The whole battle, without any graphics. Players, AI admirals and later network players all act
## through order(); nothing else may change the battle. Same seed and same orders give the same result.

const U := 10000             ## One map unit.
const TPS := 20              ## Ticks a second.
const W := 100 * U
const H := 60 * U
const VIS := 14              ## Ticks a sighting stays live. Every unit is checked once per 10 ticks.
const CONTACT := 45 * TPS    ## How long an old sighting is still good enough to shoot at.
const SEEKER := 10 * U       ## A missile finds its own target within this distance.
const ADRIFT := 3 * Sim.TPS    ## An air defence missile whose target is gone flies on so long, then blows itself up.
const REASSIGN := 5 * U        ## A ship's fire control sends a missile whose target is gone to another one this close.
const SEEK_AIR := 2 * U        ## How far the seeker of an air-to-air missile that homes by itself finds another target.
const SEEK_CONE := 866         ## Its cone: cosine x 1000 of 30 degrees off the nose. It never turns back.
const ZONE_R := 7 * U
const ZONES := [[50, 30], [34, 12], [34, 48], [66, 12], [66, 48]]
const CAT := 60              ## Ticks from the catapult to the bow, and from the first wire to a stop.
const TRAP := 40
const SHIP_SPEED := 160      ## Per tick, 0.32 units a second.
const SLOTS := [[6, 0], [4, -4], [4, 4], [0, -6], [0, 6], [9, -4], [9, 4], [-5, 0]]

enum Stance { HUNT, FIGHT, BACK }
enum Role { SCOUT, DEFEND, STRIKE, AEW, ASW }
enum W_ { NONE, ENGINE, FUEL, FIRE, CONTROLS }
enum P { READY, QUEUED, CAT, AIR, HOME, TRAP, REARM, GONE }   ## What an aircraft is doing.

class Ship:
	var id: int
	var type: String
	var name: String
	var fleet: Fleet
	var team: int
	var x: int
	var y: int
	var px: int
	var py: int
	var dir: int
	var speed := 0
	var gx := 0                 ## Where it is going, and how it gets there. See sim/helm.gd.
	var gy := 0
	var post_x := 0             ## Its place in the formation. Something may lie there.
	var post_y := 0
	var want := 0
	var course := 0
	var veer := 0
	var late := 0               ## Ticks it has been sailing around others. Who looks for a way for too long takes a narrow one.
	var brake := false
	var tight := false
	var push_x := 0
	var push_y := 0
	var vx := 0                 ## How others expect her to move, for Helm.look.
	var vy := 0
	var half := 0               ## Half its length and half its beam, as large as it is drawn.
	var beam := 0
	var hull: Hull
	var by: Fleet               ## Who hit it last.
	var by_what := ["", ""]     ## And with what: [ship or aircraft, weapon]. Only for the log.
	var slot := -1              ## Place in the formation, -1 for the carrier.
	var asm := ""
	var asm_n := 0
	var asm_max := 0
	var asm_queue: Array = []   ## [tick, weapon, target ship, arrival fan, planned tick]. The tick is HELD while it waits for the aircraft.
	var sams: Array = []        ## [weapon, rounds, max, interval, next shot]
	var ciws := 0
	var gun: Array = []
	var chaff := Data.SHIP_CHAFF
	var chaff_until := 0        ## One salvo covers everything that arrives in the same moment.
	var loud_until := 0         ## Firing gives the position away.
	var seen := -99999          ## Last tick the enemy saw it, and where.
	var lx := 0
	var ly := 0
	var reload := 0
	var gun_at := 0
	var sonar := 0
	var towed := 0              ## Percent of the torpedoes that follow the decoy behind it.
	var rocket := ""            ## Against submarines.
	var rocket_at := 0
	var rbu := ""
	var rbu_at := 0
	var alive := true

## For a submarine, seen, lx and ly are the last time the enemy heard it. See sim/deep.gd.
class Sub extends Ship:
	var pace := 190
	var noise := 100
	var torp := ""
	var torps := 0              ## Loaded,
	var tubes := 0              ## and how many fit.
	var load := 0
	var skin := 0
	var empty := false          ## Going home for torpedoes and missiles.
	var up := false             ## At the surface: less water comes in, but everybody sees it and guns reach it.
	var rise := 0               ## Seconds it has wanted to come up, with somebody above it.
	var fire_at := 0
	var away_until := 0         ## Getting away after firing.
	var search := 0
	var wound := false          ## Going home with damage.

class Torpedo:
	var id: int
	var type: String
	var team: int
	var fleet: Fleet
	var src := ""
	var target: Ship
	var x: int
	var y: int
	var px: int
	var py: int
	var dir: int
	var speed: int
	var dies := 0
	var seen := false           ## The other side has heard it.
	var tried := false
	var fooled := false
	var lost := false           ## Its target went down: it runs on straight until it finds another or its run ends.
	var alive := true

class Jet:
	var id: int
	var type: String
	var fleet: Fleet
	var team: int
	var x: int
	var y: int
	var px: int
	var py: int
	var dir: int
	var hp: int
	var speed: int
	var turn: int
	var role := 0
	var aew := false
	var raid := false
	var asw := false
	var sonar := 0
	var dip := 0                ## Hovers with its sonar in the water until this tick.
	var torp := ""
	var torps := 0
	var st := 0
	var timer := 0
	var out_until := 0
	var gx := 0                 ## Where it is going.
	var gy := 0
	var aams: Array = []        ## [weapon, rounds, range, max]
	var asm := ""
	var asm_n := 0
	var fire_at := 0            ## Strike: the tick its missiles leave.
	var target: Ship = null
	var on_strike := false
	var by_what := ["", ""]     ## Who wounded it.
	var aim: Array = []         ## Strike: one ship for every missile, if the admiral chose them.
	var next_shot := 0
	var hot_until := 0          ## Chasing somebody: burners on.
	var merged_until := 0       ## Only the gun left, but an enemy is right there.
	var gun := 0
	var notch_until := 0        ## Turning sideways to a radar missile.
	var notch_dir := 0
	var notch_side := 0
	var notch_d := 0
	var wound := W_.NONE        ## What is broken on it. It goes home with that.
	var limp := 0               ## The tick it goes down because of that, if at all.
	var seen := -99999
	var engaged := 0            ## Interceptors on their way to it.
	var dodge := 0
	var flares := 0             ## Salvos left.
	var chaff := 0
	var cm_until := 0
	var cm_ir := false          ## Which kind is burning right now.
	var clean := false          ## Loaded for air combat only.
	var spot := -1              ## Where it stands on deck, an index into Data.PARK. -1 is in the hangar or away.
	var burns := 0              ## On fire on deck until this tick, then it's lost or put out.
	var mend := false           ## Damaged on deck, being repaired.
	var alive := true

class Missile:
	var id: int
	var type: String
	var kind: int               ## 0 anti-ship, 1 interceptor.
	var team: int
	var fleet: Fleet
	var x: int
	var y: int
	var px: int
	var py: int
	var dir: int
	var speed: int
	var full: int               ## Its top speed. Those dropped by aircraft fall first, then accelerate.
	var lit := 0                ## The tick its motor lights.
	var evade := 0                  ## Percent of the hits it slips away from.
	var want := 1                   ## Interceptors on it at the same time.
	var skim := false
	var target = null           ## Ship for anti-ship, plane or missile for interceptors.
	var gx := 0
	var gy := 0
	var d0 := 1
	var fan := 0
	var agile := 40
	var ir := false
	var src := ""               ## Ship or type of aircraft that fired it.
	var led: Jet = null         ## Who has to keep the target lit up.
	var tried := false          ## Countermeasures get one chance against each missile.
	var fooled := false         ## It follows a decoy now.
	var adrift := false         ## Air defence: its target was destroyed by something else and there is no other. It flies on, then blows itself up.
	var notched := false        ## It has lost its target and flies on into nothing.
	var shake := 0
	var born := 0
	var dies := 0
	var seen := -99999
	var engaged := 0
	var alive := true

class Fleet:
	var id: int
	var team: int
	var gave_up := false        ## Has surrendered. When every fleet of a team has, the team has lost.
	var nation: String
	var small := false          ## The tutorial's enemy: one escort, half the wing, no submarine.
	var face: int               ## 1 looks right, -1 looks left.
	var carrier: Ship
	var ships: Array[Ship] = []
	var subs: Array[Ship] = []
	var hunt := true            ## What submarines do: look for the enemy, or guard the fleet.
	var planes: Array[Jet] = []
	var hx: int
	var hy: int
	var mx: int                 ## The marker.
	var my: int
	var stance := Stance.HUNT
	var air := [20, 40, 40]     ## Percent for scout, defend, strike.
	var points := 0             ## In thousandths.
	var earned := 0
	var repeat := {}
	var repeat_next := 0
	var alert_until := 0        ## Incoming missiles: radars on, whatever the stance.
	var deck_free := 0          ## Next tick the catapults are free.
	var blocked := {}           ## Spots with a burnt-out jet on them: the tick they are free again.
	var trap_free := 0
	var arrivals := 0
	var op := {}                ## The strike under way: {from: tick ordered, fire: first launch, first, hit: when the ships' and the last missiles should arrive, n, jets, asm: fired before it, stack: ships wait for the aircraft, held: some still do}
	var care := -1              ## The ship the admiral looks after, and the section everybody is sent to.
	var care_cell := -1
	var alive := true
	var stat := {"asm": 0, "hits": 0, "ships": 0, "planes": 0, "stopped": 0, "strikes": 0}

var tick := 0
var fleets: Array[Fleet] = []
var ships: Array[Ship] = []
var subs: Array[Ship] = []        ## All of them are Sub. Apart from the ships, because hardly anything can touch them.
var wrecks: Array = []             ## What still floats of lost ships: [x, y, half its length, the tick it is gone, dir, half its beam]
var torps: Array[Torpedo] = []
var drops: Array = []              ## Torpedoes under a parachute: [tick, type, x, y, target, fleet, who]
var planes: Array[Jet] = []      ## Only those off the deck or on it and alive; all of them.
var missiles: Array[Missile] = []
var shells: Array = []             ## [tick it lands, target, damage, whose]
var zones: Array = []              ## {x, y, owner, by, t}
var events: Array = []             ## For graphics and sound. Never read by the battle itself.
var winner := -1
var surrendered := -1              ## The team that gave up, or -1.
var _orders: Array = []
var log: Array = []                ## Every order with its tick: a complete replay.
var _rng: int
var _next_id := 1
var _sense: Array = [PackedInt64Array(), PackedInt64Array()]  ## Per team: x, y, ship range, air range, skim range.
var _last_vampire := PackedInt64Array()      ## For every fleet.
var _named := {}                   ## Type: how many ships of it there were.
## Per team, new in every tick: enemy anti-ship missiles in the air, those of them it sees, and the enemy aircraft it sees.
## In the same order as in missiles and planes. Whoever uses them still has to ask who is alive.
var _inbound: Array[Array] = [[], []]
var _threats: Array[Array] = [[], []]
var _bandits: Array[Array] = [[], []]
var _cos := IMath.COS              ## Quicker to reach from here.
var _sin := IMath.SIN
var _weapon := {}                  ## Weapon numbers turned into map units and ticks.


## players: [{"team": 0, "nation": "usa"}, ...], any number on each side.
func _init(players: Array, seed_: int = 1) -> void:
	_rng = seed_ * 2654435761 + 1013904223 & 0x7fffffff
	for id: String in Data.WEAPONS:
		var w: Dictionary = Data.WEAPONS[id]
		_weapon[id] = {"range": roundi(w.range * U), "speed": roundi(w.speed * U / TPS), "kind": w.kind, "dmg": w.get("dmg", 0),
			"evade": w.get("evade", 0), "skim": w.get("skim", false), "pk_msl": w.get("pk_msl", 0), "shake": w.get("shake", 0), "drop": roundi(w.get("drop", 0.0) * TPS),
			"ir": w.get("ir", false), "led": w.get("led", false), "agile": w.get("agile", 40), "cone": w.get("cone", 180)}
	for z: Array in ZONES:
		zones.append({"x": z[0] * U, "y": z[1] * U, "owner": -1, "by": -1, "t": 0})
	var on_team := [0, 0]
	var count := [0, 0]
	for p: Dictionary in players:
		count[p.team] += 1
	for p: Dictionary in players:
		var f := Fleet.new()
		f.id = fleets.size()
		f.team = p.team
		f.nation = p.nation
		f.face = 1 if f.team == 0 else -1
		f.hx = 12 * U if f.team == 0 else W - 12 * U
		f.hy = H * (on_team[f.team] * 2 + 1) / (count[f.team] * 2)
		on_team[f.team] += 1
		f.mx = f.hx
		f.my = f.hy
		f.points = Data.START_POINTS * 1000
		f.small = p.get("small", false)
		fleets.append(f)
		var nation: Dictionary = Data.NATIONS[f.nation]
		var escorts: Array = nation.escorts.slice(0, 1) if f.small else nation.escorts
		var boats: Array = [] if f.small else nation.subs
		f.carrier = _add_ship(f, nation.carrier, f.hx, f.hy, -1)
		for i in escorts.size():
			_add_ship(f, escorts[i], f.hx + SLOTS[i][0] * U * f.face, f.hy + SLOTS[i][1] * U, i)
		for i in boats.size():
			var boat := _add_sub(f, boats[i], f.hx + 9 * U * f.face, clampi(f.hy + (9 if i else -9) * U, 2 * U, H - 2 * U))
			boat.asm_n = int(Data.SHIPS[boat.type].get("first", boat.asm_max))
		for w: Array in nation.wing:
			for i in maxi(1, int(w[1]) / 2) if f.small else int(w[1]):
				_add_plane(f, w[0])
		_assign_roles(f)
	_last_vampire.resize(fleets.size())
	_last_vampire.fill(-99999)
	_rebuild_sensors()


func defcon() -> int:
	return 5 - mini(4, tick / int(Data.DEFCON_EVERY * TPS))


## How much faster everything goes by now, in percent.
func heat() -> int:
	return Data.DEFCON[5 - defcon()]


func rnd(n: int) -> int:
	_rng = (_rng * 1103515245 + 12345) & 0x7fffffff
	return (_rng >> 8) % n


# ---------------------------------------------------------------- orders

func order(fleet: int, o: Dictionary) -> void:
	_orders.append([fleet, o])


## Orders given while the battle stands still count at once, and go into the log as if they came with the next tick.
func order_now() -> void:
	tick += 1
	_run_orders()
	tick -= 1


func _run_orders() -> void:
	for pair: Array in _orders:
		var f := fleets[pair[0]]
		var o: Dictionary = pair[1]
		log.append([tick, pair[0], o])
		if winner >= 0 or not f.alive and o.t in ["air", "buy", "repeat"]:      # Without a carrier the other ships still fight on.
			continue
		match o.t:
			"marker":
				f.mx = clampi(o.x, 4 * U, W - 4 * U)
				f.my = clampi(o.y, 4 * U, H - 4 * U)
				if f.stance == Stance.BACK:
					f.stance = Stance.HUNT
			"stance":
				f.stance = clampi(o.v, 0, 2)
			"air":
				var s := clampi(o.scout, 0, 100)
				var d := clampi(o.defend, 0, 100 - s)
				f.air = [s, d, 100 - s - d]
				_assign_roles(f)
			"subs":
				f.hunt = o.hunt
				for s: Sub in f.subs:
					s.search = 0
					s.away_until = 0
			"buy":
				buy(f, o.item)
			"repeat":
				if o.on:
					f.repeat[o.item] = true
				else:
					f.repeat.erase(o.item)
			"care":
				f.care = o.ship
				f.care_cell = o.get("cell", -1)
			"spares":
				var s := ship_by_id(o.ship)
				if s and s.fleet == f and s.hull.wrecks() > 0 and f.points >= spares_cost(s) * 1000:
					f.points -= spares_cost(s) * 1000
					for p in s.hull.parts:
						p.wreck = false
					events.append(["spares", s])
			"salvo":
				var aim := []
				for a: Array in o.aim:
					var t := ship_by_id(a[0])
					if t and t.team != f.team:
						aim.append([t, clampi(a[1], 1, 9)])
				_salvo(f, plan_salvo(f, aim, o.fire, o.together, o.escort), o.together)
			"surrender":
				f.gave_up = true
				if not fleets.any(func(x: Fleet) -> bool: return x.team == f.team and x.alive and not x.gave_up):
					winner = 1 - f.team
					surrendered = f.team
					events.append(["over", winner, "surrender"])
			"recall":
				_recall(f)
			"now":
				_fire_now(f)
			"strike":
				var t := ship_by_id(o.target)
				if t and t.team != f.team and not t is Sub:
					_strike(f, t, clampi(o.pct, 1, 100), o.get("together", false))
	_orders.clear()


func ship_by_id(id: int) -> Ship:
	for s in ships + subs:
		if s.id == id:
			return s
	return null


## Points for new parts, flown out to a ship at sea.
func spares_cost(s: Ship) -> int:
	return Data.worth(s.type) * Data.SPARES / 100


func shop_item(f: Fleet, id: String) -> Dictionary:
	for i: Dictionary in Data.NATIONS[f.nation].shop:
		if i.id == id:
			return i
	return {}


## Why something cannot be bought, or "" if it can.
func cant_buy(f: Fleet, id: String) -> String:
	var item := shop_item(f, id)
	if item.is_empty():
		return "Not available"
	if Data.SHIPS.has(id):
		if defcon() == 1:
			return "No more ships at DEFCON 1"
		if Data.SHIPS[id].has("sub"):
			if f.subs.size() >= Data.MAX_SUBS:
				return "No more than %d submarines" % Data.MAX_SUBS
			return "Not enough points" if f.points < int(item.cost) * 1000 else ""
		if f.ships.size() - 1 >= Data.MAX_ESCORTS:
			return "Formation full"
	elif Data.PLANES[id].get("raid", false):
		if f.planes.filter(func(p: Jet) -> bool: return p.raid).size() + int(item.n) > Data.MAX_BOMBERS:
			return "Bombers waiting"
	elif Data.PLANES[id].get("asw", false):
		if f.planes.filter(func(p: Jet) -> bool: return p.asw).size() + int(item.n) > Data.MAX_HELOS:
			return "Helicopter pads full"
	elif wing_size(f) + int(item.n) > int(Data.SHIPS[f.carrier.type].deck):
		return "Deck full"
	if f.points < int(item.cost) * 1000:
		return "Not enough points"
	return ""


func wing_size(f: Fleet) -> int:
	var n := 0
	for p in f.planes:
		if not p.raid and not p.asw:      # Helicopters also live on the pads of the escorts.
			n += 1
	return n


func buy(f: Fleet, id: String) -> bool:
	if cant_buy(f, id) != "":
		return false
	var item := shop_item(f, id)
	f.points -= int(item.cost) * 1000
	f.arrivals += 1
	if Data.SHIPS.has(id) and Data.SHIPS[id].has("sub"):
		_add_sub(f, id, 0 if f.team == 0 else W, clampi(f.carrier.y + (rnd(21) - 10) * U, 3 * U, H - 3 * U))
	elif Data.SHIPS.has(id):
		var used := {}
		for s in f.ships:
			used[s.slot] = true
		var slot := 0
		while used.has(slot):
			slot += 1
		var edge := 0 if f.team == 0 else W
		_add_ship(f, id, edge, clampi(f.carrier.y + SLOTS[slot][1] * U, U, H - U), slot)
	else:
		for i in int(item.n):
			_add_plane(f, id)
		_assign_roles(f)
	events.append(["bought", f.id, id])
	return true


func _add_ship(f: Fleet, type: String, x: int, y: int, slot: int) -> Ship:
	var s := Ship.new()
	_fit(s, f, type, x, y, slot)
	ships.append(s)
	f.ships.append(s)
	return s


func _add_sub(f: Fleet, type: String, x: int, y: int) -> Sub:
	var s := Sub.new()
	_fit(s, f, type, x, y, 99)
	var d: Dictionary = Data.SHIPS[type]
	s.noise = d.noise
	s.skin = d.skin
	s.torp = d.tubes[0]
	s.tubes = d.tubes[1]
	s.torps = s.tubes
	s.gx = x
	s.gy = y
	subs.append(s)
	f.subs.append(s)
	return s


func _fit(s: Ship, f: Fleet, type: String, x: int, y: int, slot: int) -> void:
	var d: Dictionary = Data.SHIPS[type]
	s.id = _next_id
	_next_id += 1
	s.type = type
	s.fleet = f
	s.team = f.team
	s.x = x; s.y = y; s.px = x; s.py = y
	s.dir = 0 if f.face == 1 else 512
	s.course = s.dir
	s.gx = x; s.gy = y
	s.half = roundi(d.size * U * 0.65)
	s.beam = s.half * (23 if slot < 0 else 13) / 100
	s.hull = Hull.new(d)
	s.slot = slot
	if d.asm:
		s.asm = d.asm[0]
		s.asm_n = d.asm[1]
		s.asm_max = d.asm[1]
	for m: Array in d.sam:
		s.sams.append([m[0], m[1], m[1], roundi(m[2] * TPS), 0])
	s.ciws = d.ciws
	s.gun = d.get("gun", [])
	var n: int = _named.get(type, 0)
	_named[type] = n + 1
	for i in d.names.size():      # The next one that nobody at sea has.
		s.name = d.names[(n + i) % d.names.size()]
		if not (ships + subs).any(func(o: Ship) -> bool: return o.name == s.name and o.alive): break
	s.sonar = roundi(d.get("sonar", 0.0) * U)
	s.towed = d.get("towed", 0)
	s.rocket = d.get("rocket", "")
	s.rbu = d.get("rbu", "")


func _add_plane(f: Fleet, type: String) -> Jet:
	var d: Dictionary = Data.PLANES[type]
	var p := Jet.new()
	p.id = _next_id
	_next_id += 1
	p.type = type
	p.fleet = f
	p.team = f.team
	p.speed = roundi(d.speed * U / TPS)
	p.turn = d.turn
	p.hp = d.hp
	p.aew = d.get("aew", false)
	p.raid = d.get("raid", false)
	p.asw = d.get("asw", false)
	p.sonar = roundi(d.get("sonar", 0.0) * U)
	if p.asw:
		p.torp = d.torp[0]
	if d.asm:
		p.asm = d.asm[0]
	if p.raid:
		p.role = Role.STRIKE
	_arm(p)
	if p.raid:
		# Land-based bombers wait at the home edge of the map until the next strike.
		p.st = P.AIR
		p.role = Role.STRIKE
		p.x = (-4 * U if f.team == 0 else W + 4 * U)
		p.y = clampi(f.hy + (rnd(16) - 8) * U, 4 * U, H - 4 * U)
		p.gx = 3 * U if f.team == 0 else W - 3 * U
		p.gy = p.y
		p.dir = 0 if f.team == 0 else 512
		p.out_until = 1 << 40
	else:
		p.x = f.carrier.x
		p.y = f.carrier.y
	p.px = p.x
	p.py = p.y
	planes.append(p)
	f.planes.append(p)
	return p


func _arm(p: Jet) -> void:
	var d: Dictionary = Data.PLANES[p.type]
	p.aams.clear()
	# Strike jets carry anti-ship missiles, the others more air-to-air.
	p.clean = d.has("clean") and p.role != Role.STRIKE
	for a: Array in (d.clean if p.clean else d.aam):
		p.aams.append([a[0], a[1], _weapon[a[0]].range, a[1]])
	p.asm_n = d.asm[1] if d.asm and not p.clean else 0
	p.gun = Data.GUN_BURSTS if d.aam else 0
	p.torps = d.torp[1] if p.asw else 0
	p.flares = d.cm[0]
	p.chaff = d.cm[1]


## Shares out the fighters between the three jobs. Strike gets those that carry anti-ship missiles first,
## defence those that don't.
func _assign_roles(f: Fleet) -> void:
	var pool: Array[Jet] = []
	for p in f.planes:
		if p.aew:
			p.role = Role.AEW
		elif p.asw:
			p.role = Role.ASW
		elif not p.raid:
			pool.append(p)
	var n := pool.size()
	var scouts: int = (n * f.air[0] + 50) / 100
	var strike: int = mini(n - scouts, (n * f.air[2] + 50) / 100)
	pool.sort_custom(func(a: Jet, b: Jet) -> bool: return a.id < b.id if (a.asm != "") == (b.asm != "") else a.asm != "")
	for i in n:
		var p := pool[i]
		var role: int = Role.STRIKE if i < strike else (Role.DEFEND if i < n - scouts else Role.SCOUT)
		if not p.on_strike:
			p.role = role
			if p.st == P.QUEUED and role == Role.STRIKE:
				p.st = P.READY      # Strike jets wait on deck until they are sent.
			if p.st == P.READY and Data.PLANES[p.type].has("clean") and p.clean == (role == Role.STRIKE):
				# Wrong weapons under the wings: the deck crew swaps them.
				if tick == 0:
					_arm(p)
				else:
					p.st = P.REARM
					p.timer = tick + 8 * TPS


# ---------------------------------------------------------------- the strike

func visible(t) -> bool:
	return tick - t.seen <= VIS


## An enemy ship that can be shot at: seen now, or not too long ago.
func known(s: Ship) -> bool:
	return s.alive and tick - s.seen <= CONTACT


## What a strike would do: every shooter, when it fires, and when it all arrives.
## together: with aircraft, the ships hold their missiles until the aircraft fly past, and it all arrives at once.
func plan_strike(f: Fleet, t: Ship, pct: int, together := false) -> Dictionary:
	var out := {"n": 0, "eta": 0, "first": 0, "ships_n": 0, "ships": [], "planes": [], "escorts": [], "full": 0, "hold": false}
	if not known(t):
		return out
	var eta := 0
	for s in f.ships + f.subs:
		if s.asm_n <= 0 or not s.asm_queue.is_empty() or s.hull.works("asm") == 0:
			continue
		var w: Dictionary = _weapon[s.asm]
		var d := IMath.dist(t.lx - s.x, t.ly - s.y)
		if d > w.range:
			continue
		out.full += s.asm_n
		var n: int = (s.asm_n * pct + 99) / 100
		var fly: int = d / w.speed
		out.ships.append([s, n, fly])
		out.n += n
		eta = maxi(eta, fly)
	# Ships fire at once; the jets come in as a second wave of their own. Together, see below, it is one wave.
	out.first = eta
	out.ships_n = out.n
	eta = 0
	var jets: Array[Jet] = []
	var escorts: Array[Jet] = []
	var bombers: Array[Jet] = []
	for p in f.planes:
		if p.role != Role.STRIKE or p.on_strike:
			continue
		if p.raid:
			bombers.append(p)
		elif p.st == P.READY:
			if p.asm_n > 0:
				jets.append(p)
			else:
				escorts.append(p)
	for p in jets + bombers:
		out.full += p.asm_n
	jets = jets.slice(0, (jets.size() * pct + 99) / 100)
	bombers = bombers.slice(0, (bombers.size() * pct + 99) / 100)
	escorts = escorts.slice(0, (escorts.size() * pct + 99) / 100)
	var gap := roundi(Data.SHIPS[f.carrier.type].launch * TPS * 0.55)
	var wait := maxi(0, f.deck_free - tick)
	for p in escorts:
		out.escorts.append(p)
	var i := escorts.size()
	for p in jets + bombers:
		var w: Dictionary = _weapon[p.asm]
		var reach: int = reach_of(p) * 9 / 10
		var d := IMath.dist(t.lx - p.x, t.ly - p.y)
		var fly: int = mini(reach, d) / w.speed
		var go: int = maxi(0, d - reach) / p.speed + 60
		if not p.raid:
			go += wait + i * gap + 40
			i += 1
		out.planes.append([p, go, fly])
		out.n += p.asm_n
		eta = maxi(eta, go + fly)
	out.eta = eta if eta > 0 else out.first
	if out.first == 0:
		out.first = eta
	if together and not out.planes.is_empty():
		out.eta = maxi(out.eta, out.first)
		out.first = out.eta
		out.hold = out.ships_n > 0
	return out


func _strike(f: Fleet, t: Ship, pct: int, together := false) -> void:
	var plan := plan_strike(f, t, pct, together)
	if plan.n == 0:
		return
	f.stat.strikes += 1
	var eta: int = plan.eta
	# Part of a big salvo goes for the ships around the target, so it isn't wasted on one hull.
	var near: Array[Ship] = []
	for s in ships:
		if s != t and s.team == t.team and known(s) and IMath.dist(s.lx - t.lx, s.ly - t.ly) < 9 * U:
			near.append(s)
	var k := 0
	for e: Array in plan.ships:
		var s: Ship = e[0]
		for i in int(e[1]):
			_queue(s, tick + int(plan.first) - int(e[2]) + i * 5, _share(t, near, k), plan.hold)
			k += 1
	for e: Array in plan.planes:
		var p: Jet = e[0]
		_send(p, t, tick + eta - int(e[2]))
	for p: Jet in plan.escorts:
		_send(p, t, tick + eta)
	_begin(f, plan)


## Everything that could fire at these targets, one entry per kind: {key, weapon, n: missiles, per: missiles each, far: missiles that are out of reach}.
## A key is the weapon for ships and the type for submarines and aircraft.
func shooters(f: Fleet, aim: Array) -> Array:
	var by := {}
	var out := []
	for s in f.ships + f.subs:
		if s.asm == "" or s.asm_max == 0:
			continue
		var key := s.type if s is Sub else s.asm
		if not by.has(key):
			by[key] = {"key": key, "weapon": s.asm, "n": 0, "per": 1, "far": 0, "who": [], "air": false, "sub": s is Sub}
			out.append(by[key])
		var e: Dictionary = by[key]
		if s.asm_n <= 0 or not s.asm_queue.is_empty() or s.hull.works("asm") == 0:
			continue
		if aim.any(func(a: Array) -> bool: return _reaches(s, a[0])):
			e.n += s.asm_n
			e.who.append(s)
		else:
			e.far += s.asm_n
	for p in f.planes:
		if p.asm == "" or p.role != Role.STRIKE:
			continue
		if not by.has(p.type):
			by[p.type] = {"key": p.type, "weapon": p.asm, "n": 0, "per": int(Data.PLANES[p.type].asm[1]), "far": 0, "who": [], "air": true}
			out.append(by[p.type])
		if p.on_strike or p.asm_n <= 0 or p.wound != W_.NONE or not (p.raid or p.st == P.READY):
			continue
		by[p.type].n += p.asm_n
		by[p.type].who.append(p)
	return out


## How far away an aircraft can let go of its anti-ship missiles. From high up they fly further than from a ship.
func reach_of(p: Jet) -> int:
	return roundi(Data.PLANES[p.type].reach * U) if Data.PLANES[p.type].has("reach") else int(_weapon[p.asm].range)


func _reaches(s: Ship, t: Ship) -> bool:
	return IMath.dist(t.lx - s.x, t.ly - s.y) <= int(_weapon[s.asm].range)


## The target that is furthest behind its share. near: only those around this one.
func _next_aim(aim: Array, given: Dictionary, s: Ship, near: Ship) -> Ship:
	var best: Ship = null
	var low := 1 << 40
	for a: Array in aim:
		var t: Ship = a[0]
		if s and not _reaches(s, t) or near and IMath.dist(t.lx - near.lx, t.ly - near.ly) > 12 * U:
			continue
		var has: int = given.get(t.id, 0) * 1000 / int(a[1])
		if has < low:
			low = has
			best = t
	if best:
		given[best.id] = given.get(best.id, 0) + 1
	return best


## A strike as the admiral wants it. aim: [[ship, share], ...], fire: missiles per key of shooters(), everything where it is missing.
func plan_salvo(f: Fleet, aim: Array, fire: Dictionary, together: bool, escort: bool) -> Dictionary:
	var out := {"n": 0, "eta": 0, "first": 0, "ships_n": 0, "ships": [], "planes": [], "escorts": [], "given": {}, "hold": false}
	aim = aim.filter(func(a: Array) -> bool: return known(a[0]) and not a[0] is Sub)
	if aim.is_empty():
		return out
	var late := 0
	var gap := roundi(Data.SHIPS[f.carrier.type].launch * TPS * 0.55)
	var wait := maxi(0, f.deck_free - tick)
	if escort:
		for p in f.planes:
			if p.role == Role.STRIKE and not p.on_strike and not p.raid and p.st == P.READY and p.asm_n == 0:
				out.escorts.append(p)
	var i: int = out.escorts.size()
	for e: Dictionary in shooters(f, aim):
		var left := clampi(fire.get(e.key, e.n), 0, e.n)
		var w: Dictionary = _weapon[e.weapon]
		if e.air:
			for p: Jet in e.who:
				if left <= 0:
					break
				var t := _next_aim(aim, out.given, null, null)
				var picks := [t]
				var each := mini(p.asm_n, left)
				for k in each - 1:
					picks.append(_next_aim(aim, out.given, null, t))
				left -= each
				var reach: int = reach_of(p) * 9 / 10
				var d := IMath.dist(t.lx - p.x, t.ly - p.y)
				var fly: int = mini(reach, d) / w.speed
				var go: int = maxi(0, d - reach) / p.speed + 60
				if not p.raid:
					go += wait + i * gap + 40
					i += 1
				out.planes.append([p, picks, fly])
				out.n += each
				late = maxi(late, go + fly)
		else:
			# One missile from each ship in turn.
			var has := {}
			while left > 0:
				for s: Ship in e.who:
					if left > 0 and has.get(s.id, 0) < s.asm_n:
						has[s.id] = has.get(s.id, 0) + 1
						left -= 1
						var t := _next_aim(aim, out.given, s, null)
						var fly: int = IMath.dist(t.lx - s.x, t.ly - s.y) / w.speed
						out.ships.append([s, t, fly, has[s.id] - 1])
						out.n += 1
						out.ships_n += 1
						out.first = maxi(out.first, fly)
	out.eta = late if late > 0 else out.first
	if out.ships_n == 0:
		out.first = out.eta
	if together:
		out.eta = maxi(out.eta, out.first)
		out.first = out.eta
		out.hold = out.ships_n > 0 and not out.planes.is_empty()
	if out.planes.is_empty():
		out.escorts.clear()
	return out


func _salvo(f: Fleet, plan: Dictionary, together: bool) -> void:
	if plan.n == 0:
		return
	f.stat.strikes += 1
	for e: Array in plan.ships:
		var s: Ship = e[0]
		_queue(s, tick + int(plan.first) - int(e[2]) + int(e[3]) * 5, e[1], plan.hold)
	for s in f.ships + f.subs:
		s.asm_queue.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for e: Array in plan.planes:
		var p: Jet = e[0]
		_send(p, e[1][0], tick + int(plan.eta) - int(e[2]))
		p.aim = e[1]
	for p: Jet in plan.escorts:
		_send(p, plan.planes[0][1][0], tick + int(plan.eta))
	_begin(f, plan)


const LATE := 7 * TPS            ## Missiles climb, fan out and pick up speed: they arrive this much later than the straight way takes.
const HELD := 1 << 40            ## The tick of a missile that waits on its ship until the aircraft have flown past.
const GRACE := 60 * TPS          ## Held missiles go anyway this long after their planned tick, should the aircraft never come.


## One missile for a ship's strike queue. hold: it waits for the aircraft, see _unhold().
func _queue(s: Ship, at: int, t: Ship, hold: bool) -> void:
	s.asm_queue.append([HELD if hold else at, s.asm, t, _fan(), at])


## ALL AT ONCE with aircraft: ships and submarines keep their missiles until a strike aircraft on its way in has flown
## past them (closer to the target than the ship, or already in reach of it). Then they fire so that their missiles
## arrive with the aircraft's, never before their planned tick. With no aircraft left to wait for, they fire as planned.
func _unhold(f: Fleet) -> void:
	if not f.op.get("held", false):
		return
	var jets: Array[Jet] = []
	var wait := false
	for p in f.planes:
		if p.alive and p.on_strike and p.asm_n > 0:
			if p.st == P.AIR and _going_in(p):
				jets.append(p)
			else:
				wait = true
	var held := false
	for s in f.ships + f.subs:
		var q: Array = s.asm_queue
		if q.is_empty() or q[0][0] != HELD:
			continue
		var lands := -1
		if (jets.is_empty() and not wait) or tick >= int(q[0][4]) + GRACE:
			lands = 0
		for p in jets:
			var t := p.target
			var d := IMath.dist(t.lx - p.x, t.ly - p.y)
			var reach := reach_of(p)
			if d <= maxi(IMath.dist(t.lx - s.x, t.ly - s.y), reach + U):
				lands = maxi(p.fire_at, tick + maxi(0, d - reach) / p.speed) + mini(reach, d) / int(_weapon[p.asm].speed)
				f.op.hit = maxi(f.op.hit, lands + LATE)
				break
		if lands < 0:
			held = true
			continue
		var speed := int(_weapon[s.asm].speed)
		for i in q.size():
			var e: Array = q[i]
			var fly: int = IMath.dist(e[2].lx - s.x, e[2].ly - s.y) / speed
			e[0] = maxi(maxi(int(e[4]), tick + i * 5), lands - fly + i * 5)
		q.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if not held:
		f.op.held = false


## A strike aircraft that has formed up and is on its way in, see _gather().
func _going_in(p: Jet) -> bool:
	var t := p.target
	var d := IMath.dist(t.lx - p.x, t.ly - p.y) - reach_of(p) * 9 / 10
	return d <= 0 or tick + d / p.speed >= p.fire_at - 20


func _begin(f: Fleet, plan: Dictionary) -> void:
	var fire := tick + int(plan.eta)
	for s in f.ships + f.subs:
		for q: Array in s.asm_queue:
			fire = mini(fire, q[0])
	for p in f.planes:
		if p.alive and p.on_strike and p.asm_n > 0:
			fire = mini(fire, p.fire_at)
	f.op = {"from": tick, "fire": fire, "first": tick + int(plan.first) + LATE, "hit": tick + int(plan.eta) + LATE, "n": int(plan.n), "jets": plan.planes.size(), "asm": int(f.stat.asm), "held": plan.hold, "stack": plan.hold}
	events.append(["strike", f.id, plan.n, plan.first, plan.eta, plan.ships_n])


## Where the strike stands: {deck: jets still on board, up: jets in the air that have not fired, tubes: missiles waiting on ships,
## held: those of them that wait for the aircraft to fly past, left: not fired yet, fired}
func strike_state(f: Fleet) -> Dictionary:
	var o := {"deck": 0, "up": 0, "tubes": 0, "held": 0, "left": 0, "fired": 0}
	for s in f.ships + f.subs:
		o.tubes += s.asm_queue.size()
		if not s.asm_queue.is_empty() and s.asm_queue[0][0] == HELD:
			o.held += s.asm_queue.size()
	o.left = o.tubes
	for p in f.planes:
		if p.alive and p.on_strike and p.asm_n > 0:
			o.left += p.asm_n
			if p.st < P.AIR: o.deck += 1
			else: o.up += 1
	o.fired = f.stat.asm - f.op.get("asm", f.stat.asm)
	return o


## No more waiting for each other: everybody fires as soon as the target is in reach.
func _fire_now(f: Fleet) -> void:
	if f.op.get("now", false):
		return
	var any := false
	var fly := 0
	for s in f.ships + f.subs:
		for i in s.asm_queue.size():
			var q: Array = s.asm_queue[i]
			q[0] = mini(q[0], tick + i * 5)
			fly = maxi(fly, IMath.dist(q[2].lx - s.x, q[2].ly - s.y) / int(_weapon[s.asm].speed) + i * 5)
			any = true
	var late := fly
	var n := 0
	for p in f.planes:
		if not p.alive or not p.on_strike:
			continue
		if p.asm_n > 0:
			any = true
			p.fire_at = mini(p.fire_at, tick)
			var far := reach_of(p) * 9 / 10
			var d := IMath.dist(p.target.lx - p.x, p.target.ly - p.y)
			var wait := 0
			if p.st < P.AIR:
				n += 1
				wait = n * roundi(Data.SHIPS[f.carrier.type].launch * TPS * 0.55) + 40
			late = maxi(late, wait + maxi(0, d - far) / p.speed + mini(far, d) / int(_weapon[p.asm].speed))
	if not any:
		return
	for p in f.planes:
		if p.alive and p.on_strike and p.asm == "":
			p.fire_at = tick + late
	if f.op:
		if fly:
			f.op.first = mini(f.op.first, tick + fly + LATE)
		f.op.fire = tick
		f.op.now = true
		f.op.held = false
		f.op.hit = tick + late + LATE
	events.append(["now", f.id])


func _send(p: Jet, t: Ship, fire_at: int) -> void:
	p.on_strike = true
	p.aim = []
	p.target = t
	p.fire_at = fire_at
	if not p.raid:
		p.st = P.QUEUED
		p.timer = 0


## Calls off everything that has not been fired yet.
func _recall(f: Fleet) -> void:
	for s in f.ships + f.subs:
		s.asm_queue.clear()
	for p in f.planes:
		if not p.on_strike or (p.raid and p.asm_n == 0):
			continue
		p.on_strike = false       # Whoever is on the catapult turns back once in the air.
		if p.st == P.QUEUED:
			p.st = P.READY
		elif not p.raid and p.st == P.AIR:
			p.st = P.HOME
	f.op = {}
	events.append(["recall", f.id])


func _share(t: Ship, near: Array[Ship], k: int) -> Ship:
	return t if near.is_empty() or k % 10 < 6 else near[(k * 7 / 10) % near.size()]


func _fan() -> int:
	return rnd(150) - 75


func _launch_asm(from, weapon: String, t: Ship, fan: int, dir: int) -> bool:
	if not t.alive or tick - t.seen > CONTACT * 2:
		t = _other_target(from.team, t)
		if not t:
			return false
	var w: Dictionary = _weapon[weapon]
	var m := _missile(weapon, from.fleet, from.x, from.y, dir, w)
	m.kind = 0
	m.evade = w.evade
	m.want = 2 if w.evade >= 50 else 1
	m.skim = w.skim
	m.target = t
	m.gx = t.lx
	m.gy = t.ly
	m.d0 = maxi(U, IMath.dist(m.gx - m.x, m.gy - m.y))
	m.fan = fan
	m.dies = tick + w.range * 2 / w.speed + 100
	m.src = _who(from)
	_inbound[1 - m.team].append(m)
	if from is Jet:
		_dropped(m, from, w)
	from.fleet.stat.asm += 1
	events.append(["asm", m, from])
	return true


func _other_target(team: int, t: Ship) -> Ship:
	var best: Ship = null
	var bd := 14 * U
	for s in ships:
		if s.team != team and s.alive and known(s):
			var d := IMath.dist(s.lx - t.lx, s.ly - t.ly)
			if d < bd:
				bd = d
				best = s
	return best


func _missile(type: String, f: Fleet, x: int, y: int, dir: int, w: Dictionary) -> Missile:
	var m := Missile.new()
	m.id = _next_id
	_next_id += 1
	m.type = type
	m.team = f.team
	m.fleet = f
	m.x = x; m.y = y; m.px = x; m.py = y
	m.dir = dir
	m.speed = w.speed
	m.full = w.speed
	m.born = tick
	m.lit = tick
	missiles.append(m)
	return m


## Let go by an aircraft: no faster than that, and falling, until the motor lights.
func _dropped(m: Missile, p: Jet, w: Dictionary) -> void:
	m.speed = p.speed
	m.lit = tick + w.drop
	m.dies += w.drop + 8


func _who(o) -> String:
	return o.name if o is Ship else o.type


func _launch_interceptor(from, weapon: String, t) -> void:
	var w: Dictionary = _weapon[weapon]
	var m := _missile(weapon, from.fleet, from.x, from.y, from.dir, w)
	m.kind = 1
	m.target = t
	m.agile = w.agile
	m.ir = w.ir
	m.src = _who(from)
	if w.led and from is Jet:
		m.led = from
	m.shake = w.shake
	m.d0 = maxi(U, IMath.dist(t.x - m.x, t.y - m.y))
	m.dies = tick + w.range * 14 / 10 / w.speed + 10
	if from is Jet:
		_dropped(m, from, w)
	t.engaged += 1
	events.append(["sam" if from is Ship else "aam", m, from])


# ---------------------------------------------------------------- one tick

func step() -> void:
	tick += 1
	_run_orders()
	if tick % 5 == 0:
		_rebuild_sensors()
	_detect()
	Helm.look(self)
	for f in fleets:
		_unhold(f)
	for s in ships:
		_step_ship(s)
	for p in planes:
		_step_plane(p)
	for m in missiles:
		_step_missile(m)
	Deep.step(self)
	_shells()
	if tick % 5 == 0:
		for f in fleets:
			_deck(f)
	_sweep()
	if tick % TPS == 0:
		_second()


func _rebuild_sensors() -> void:
	for team in 2:
		var a := PackedInt64Array()
		for s in ships:
			if s.team == team and s.alive:
				if radar_on(s):
					a.append_array([s.x, s.y, 13 * U, 22 * U, 6 * U])
				else:
					a.append_array([s.x, s.y, 7 * U, 9 * U, 4 * U])
		for s in subs:
			if s.team == team and s.alive:
				a.append_array([s.x, s.y, 14 * U, 0, 0])
		for p in planes:
			if p.team == team and p.alive and (p.st == P.AIR or p.st == P.HOME):
				var see: Array = Data.PLANES[p.type].see
				a.append_array([p.x, p.y, int(see[0] * U), int(see[1] * U), int(see[2] * U)])
		_sense[team] = a


func sensors(team: int) -> PackedInt64Array:
	return _sense[team]


func radar_on(s: Ship) -> bool:
	return s.hull.works("radar") > 0 and (s.fleet.stance != Stance.HUNT or tick < s.fleet.alert_until)


## How visible a ship is, in percent.
func signature(s: Ship) -> int:
	if s.hull.burning() > 1:        # The smoke can be seen from far away.
		return 180
	if tick < s.loud_until:
		return 180
	return 120 if radar_on(s) else 50


func _seen_by(team: int, x: int, y: int, which: int, pct: int) -> bool:
	var a: PackedInt64Array = _sense[team]
	for i in range(0, a.size(), 5):
		var r := a[i + which] * pct / 100
		var dx := a[i] - x
		if dx > r or dx < -r:
			continue
		var dy := a[i + 1] - y
		if dx * dx + dy * dy <= r * r:
			return true
	return false


func _detect() -> void:
	var now := tick % 10
	for team in 2:
		_inbound[team] = [] as Array[Missile]
		_threats[team] = [] as Array[Missile]
		_bandits[team] = [] as Array[Jet]
	for s in ships:
		if s.alive and s.id % 10 == now and _seen_by(1 - s.team, s.x, s.y, 2, signature(s)):
			if tick - s.seen > 20 * TPS:
				events.append(["spotted", 1 - s.team, s])
			# Once found, hiding is pointless: the radars come on by themselves.
			if tick >= s.fleet.alert_until:
				events.append(["found", s.fleet.id, s])
			s.fleet.alert_until = maxi(s.fleet.alert_until, tick + 12 * TPS)
			s.seen = tick
			s.lx = s.x
			s.ly = s.y
	for p in planes:
		if p.st < P.AIR or p.st > P.HOME or not p.alive:
			continue
		if p.id % 10 == now and _seen_by(1 - p.team, p.x, p.y, 3, Data.LOW if p.asw else 100):
			p.seen = tick
		if tick - p.seen <= VIS:
			_bandits[1 - p.team].append(p)
	for m in missiles:
		if m.kind != 0:
			continue
		_inbound[1 - m.team].append(m)
		if m.id % 10 == now and _seen_by(1 - m.team, m.x, m.y, 4 if m.skim else 3, 100):
			m.seen = tick
			for f in fleets:
				if f.team != m.team and f.alive:
					var dx := f.carrier.x - m.x
					var dy := f.carrier.y - m.y
					if dx * dx + dy * dy < 900 * U * U:
						f.alert_until = tick + 12 * TPS
			var at := m.target.fleet.id as int
			if tick - _last_vampire[at] > 20 * TPS:
				events.append(["vampire", 1 - m.team, m])
			_last_vampire[at] = tick
		if tick - m.seen <= VIS:
			_threats[1 - m.team].append(m)


func _step_ship(s: Ship) -> void:
	s.px = s.x
	s.py = s.y
	if not s.alive:
		return
	Helm.sail(self, s)
	# Anti-ship missiles waiting for their moment.
	while not s.asm_queue.is_empty() and s.asm_queue[0][0] <= tick and s.hull.works("asm") > 0:
		var q: Array = s.asm_queue.pop_front()
		if s.asm_n > 0:
			s.asm_n -= 1
			s.loud_until = tick + 8 * TPS
			_launch_asm(s, q[1], q[2], q[3], s.dir)
	var empty := 0               # Nothing to shoot at within this distance.
	for k in s.sams.size():
		var g: Array = s.sams[k]
		if g[1] > 0 and tick >= g[4]:
			var runs := s.hull.works("sam0" if k == 0 else "sam1")
			if runs == 0:
				g[4] = tick + 10
				continue
			var r: int = _weapon[g[0]].range
			var t = _pick_threat(s, r) if r > empty else null
			if t:
				g[1] -= 1
				g[4] = tick + g[3] * 100 / runs * (1 if s.hull.works("radar") > 0 else 3)
				_launch_interceptor(s, g[0], t)
			else:
				empty = maxi(empty, r)
				g[4] = tick + 4
	if tick % 4 == s.id % 4:
		_ciws(s)
	if tick >= s.gun_at:
		_guns(s)


## The most urgent thing in range that doesn't have enough interceptors on it yet.
func _pick_threat(s: Ship, r: int):
	var best = null
	var bs := 1 << 60
	var r2 := r * r
	var x := s.x
	var y := s.y
	var seen: Array[Missile] = _threats[s.team]
	for m in seen:
		var dx := m.x - x
		var dy := m.y - y
		var d := dx * dx + dy * dy
		if d <= r2 and m.engaged <= m.want and m.alive and not m.fooled:
			# One interceptor each first, the doubles later.
			var score := d + (r2 if m.engaged >= m.want else 0)
			if score < bs:
				bs = score
				best = m
	if best:
		return best
	var jets: Array[Jet] = _bandits[s.team]
	for p in jets:
		var dx := p.x - x
		var dy := p.y - y
		var d := dx * dx + dy * dy
		if d <= r2 and d < bs and p.engaged < p.hp and p.alive:
			bs = d
			best = p
	return best


func _ciws(s: Ship) -> void:
	var best: Missile = null
	var bd := 4 * U * U
	var x := s.x
	var y := s.y
	var all: Array[Missile] = _inbound[s.team]
	for m in all:
		var dx := m.x - x
		var dy := m.y - y
		var d := dx * dx + dy * dy
		if d < bd and m.alive and not m.fooled:
			bd = d
			best = m
	if best and s.hull.works("ciws") > 0:
		events.append(["ciws", s, best])
		if rnd(1000000) < s.ciws * s.hull.works("ciws") * (100 - best.evade):
			_hit_missile(best, s.fleet, s.name, "close-in guns")


## Deck guns against ships that come close. The shells need a moment to get there.
func _guns(s: Ship) -> void:
	s.gun_at = tick + 10
	if s.gun.is_empty() or s.hull.works("gun") == 0:
		return
	var r := roundi(s.gun[0] * U)
	var best: Ship = null
	var bd := r
	for t in ships:
		if t.team != s.team and tick - t.seen <= VIS and t.alive:
			var d := IMath.dist(t.x - s.x, t.y - s.y)
			if d < bd:
				bd = d
				best = t
	for t: Sub in subs:
		if t.up and t.team != s.team and tick - t.seen <= VIS and t.alive:
			var d := IMath.dist(t.x - s.x, t.y - s.y)
			if d < bd:
				bd = d
				best = t
	if not best:
		return
	s.gun_at = tick + roundi(s.gun[3] * TPS) * 100 / s.hull.works("gun")
	s.loud_until = maxi(s.loud_until, tick + 3 * TPS)
	for i in int(s.gun[2]):
		var fly := 5 + bd * TPS / (5 * U)
		var hit := rnd(100) < 75 - 40 * bd / r
		events.append(["gun", s, best, i * 3, fly, hit])
		if hit:
			shells.append([tick + i * 3 + fly, best, s.gun[1], s.fleet, s.name])


func _shells() -> void:
	var landed := false
	for e: Array in shells:
		if tick >= e[0]:
			landed = true
			_shell_ship(e[1], e[2], e[3], e[4])
	if landed:
		shells = shells.filter(func(e: Array) -> bool: return tick < e[0])


func _hit_missile(m: Missile, by: Fleet, src: String, with: String) -> void:
	m.alive = false
	by.stat.stopped += 1
	events.append(["stopped", m, src, with])


## A missile gets through. Those that skim the sea come in through the side, the others from above.
func _hurt_ship(t: Ship, m: Missile) -> void:
	if not t.alive:
		return
	var h := t.hull
	var off := ((m.dir - t.dir + 512) & 1023) - 512          # Above zero: it flies towards the starboard side, so it hits the port side.
	var from := 0
	if m.skim or rnd(100) < 35:
		from = -1 if off > 0 else 1
	# Most hit near the middle. Coming from ahead or astern, they hit that end.
	var cell := (rnd(h.n) + rnd(h.n)) / 2
	if absi(off) < 110:
		cell = h.n - 1 - rnd(h.n / 2)
	elif absi(off) > 402:
		cell = rnd(h.n / 2)
	t.by = m.fleet
	t.by_what = [m.src, m.type]
	h.hit(self, cell, int(_weapon[m.type].dmg) * 1000 / int(Data.SHIPS[t.type].stand), m.skim, from)
	events.append(["hit", t, cell, from, m.type, m.src])
	if t.slot < 0:
		var r := 10 + int(_weapon[m.type].dmg) / 10
		# Through the side most of it stays below deck.
		_deck_blast(t, _deck_x(t, cell), from * 26 if from else rnd(40) - 12, r * 6 / 10 if from else r, t.by_what)
	_fate(t)


func _shell_ship(t: Ship, dmg: int, by: Fleet, src: String) -> void:
	if not t.alive:
		return
	t.by = by
	t.by_what = [src, "guns"]
	var cell := rnd(t.hull.n)
	t.hull.shell(self, cell, dmg * 1000 / int(Data.SHIPS[t.type].stand))
	if t.slot < 0 and rnd(100) < 50:
		_deck_blast(t, _deck_x(t, cell), rnd(60) - 30, 7, t.by_what)


## Metres from the middle of a carrier to a section, forward is positive.
func _deck_x(t: Ship, cell: int) -> int:
	return int(Data.LONG[t.type]) * (46 * t.hull.n - 46 * (2 * cell + 1)) / (100 * t.hull.n)


func _deck_cell(t: Ship, x: int) -> int:
	return clampi((46 * int(Data.LONG[t.type]) - 100 * x) * t.hull.n / (92 * int(Data.LONG[t.type])), 0, t.hull.n - 1)


## Nobody aims at parked jets, but whatever hits the carrier also hits what stands next to it. r in metres.
func _deck_blast(t: Ship, x: int, y: int, r: int, what: Array) -> void:
	var park: Array = Data.PARK[t.type]
	for p in t.fleet.planes:
		if not p.alive or p.spot < 0 or p.burns > 0:
			continue
		var d := IMath.dist(int(park[p.spot][0]) - x, int(park[p.spot][1]) - y)
		if d <= r and rnd(100) < 70:
			_deck_fire(p, 4 + rnd(16), what)
		elif d <= r * 2 and rnd(100) < 45:
			_deck_hurt(t, p, what)


func _deck_fire(p: Jet, time: int, what: Array) -> void:
	p.burns = tick + time
	p.by_what = what
	p.on_strike = false
	p.st = P.REARM
	p.timer = 1 << 40
	events.append(["deck", p.fleet.carrier, p, "fire", what[0], what[1]])


func _deck_hurt(t: Ship, p: Jet, what: Array) -> void:
	p.by_what = what
	p.on_strike = false
	p.mend = true
	var late := tick + roundi(Data.SHIPS[t.type].rearm * TPS) * (200 + rnd(150)) / heat()
	p.timer = maxi(p.timer, late) if p.st == P.REARM else late
	p.st = P.REARM
	events.append(["deck", t, p, "hurt", what[0], what[1]])


## Who stands where, and what burns.
func _deck(f: Fleet) -> void:
	var c := f.carrier
	if not c.alive or not Data.PARK.has(c.type):
		return
	var park: Array = Data.PARK[c.type]
	var taken := {}
	for p in f.planes:
		if p.raid or not p.alive:
			continue
		if p.st > P.QUEUED and p.st != P.REARM:
			p.spot = -1
		if p.spot >= 0:
			taken[p.spot] = true
	for p in f.planes:
		if p.raid or not p.alive or p.spot >= 0 or (p.st > P.QUEUED and p.st != P.REARM):
			continue
		for i in park.size():
			if not taken.has(i) and int(f.blocked.get(i, 0)) <= tick:
				p.spot = i
				taken[i] = true
				break
	for p in f.planes:
		if not p.alive or p.spot < 0:
			continue
		var x := int(park[p.spot][0])
		var cell := _deck_cell(c, x)
		if p.burns == 0:
			# A fire below comes up through the deck.
			if tick % TPS == 0 and c.hull.fire[cell] > 300 and rnd(1000) < c.hull.fire[cell] / 40:
				_deck_fire(p, 60 + rnd(60), [c.by_what[0] if c.by_what[0] else "Deck fire", "fire"])
			continue
		if tick < p.burns:
			continue
		p.burns = 0
		if rnd(100) < 22:             # Put out in time.
			p.timer = 0
			_deck_hurt(c, p, p.by_what)
			continue
		# Fuel burns, weapons blow up and take the neighbours with them.
		var arms := p.asm_n
		for a: Array in p.aams:
			arms += int(a[1])
		var boom := arms > 0 and rnd(100) < 50
		p.alive = false
		f.blocked[p.spot] = tick + roundi(Data.CLEAR * TPS)
		(c.by if c.by else _enemy(f.team)).stat.planes += 1
		c.hull._ignite(cell, 110 if boom else 40)
		events.append(["deck", c, p, "boom" if boom else "lost", p.by_what[0], p.by_what[1]])
		if boom:
			for o in f.planes:
				if o.alive and o.spot >= 0 and o.burns == 0 and o != p:
					var d := IMath.dist(int(park[o.spot][0]) - x, int(park[o.spot][1]) - int(park[p.spot][1]))
					if d < 18 and rnd(100) < 38:
						_deck_fire(o, 20 + rnd(50), p.by_what)
					elif d < 26 and rnd(100) < 30:
						_deck_hurt(c, o, p.by_what)


## Once a second for every ship: fire, water and the crew.
func _damage(s: Ship) -> void:
	if not s.alive:
		return
	var f := s.fleet
	var yard := f.stance == Stance.BACK and absi(s.x - f.hx) < 14 * U and defcon() > 1
	var mine := f.care == s.id
	s.hull.step(self, (Data.FOCUS if mine else 100) * (2 if yard else 1), f.care_cell if mine else -1, yard)
	# Fire in the hangar takes the aircraft with it.
	for p in s.hull.parts:
		if p.kind == "hangar" and s.hull.fire[p.cell] > 350 and rnd(100) < 12:
			for j in f.planes:
				if not j.raid and j.alive and j.spot < 0 and (j.st == P.READY or j.st == P.REARM):
					j.alive = false
					events.append(["hangar", s, j])
					break
	_fate(s)


## Gone, or given up by its crew?
func _fate(t: Ship) -> void:
	if not t.alive or t.hull.fate == Hull.Fate.AFLOAT:
		return
	if t is Sub:
		Deep.lost(self, t)
		return
	t.alive = false
	Helm.wreck(self, t)
	var by := t.by if t.by else _enemy(t.team)
	by.stat.ships += 1
	by.points += Data.worth(t.type) * 200
	events.append(["sunk", t, t.hull.fate, t.by_what[0], t.by_what[1]])
	if t.slot < 0:
		t.fleet.alive = false
		for p in t.fleet.planes:
			# Jets in the air have nowhere to land. Those on deck go down with the ship.
			if not p.raid and (p.st < P.AIR or p.st > P.HOME):
				p.alive = false
		var to: Fleet = null
		for f in fleets:
			if f.team == t.team and f.alive and (not to or IMath.dist(f.carrier.x - t.x, f.carrier.y - t.y) < IMath.dist(to.carrier.x - t.x, to.carrier.y - t.y)):
				to = f
		if to:
			_join(t.fleet, to)
		elif winner < 0:
			winner = 1 - t.team
			events.append(["over", winner])


## The carrier is gone: what is in the air goes on with the closest friend who still has a deck.
func _join(f: Fleet, to: Fleet) -> void:
	var up := f.planes.filter(func(p: Jet) -> bool: return p.alive)
	f.planes = f.planes.filter(func(p: Jet) -> bool: return not p.alive)
	for p: Jet in up:
		p.fleet = to
		to.planes.append(p)
	_assign_roles(to)
	events.append(["joined", f.id, to.id, up.size()])


# ---------------------------------------------------------------- aircraft

func _step_plane(p: Jet) -> void:
	p.px = p.x
	p.py = p.y
	if not p.alive:
		return
	var f := p.fleet
	var c := f.carrier
	if p.st < P.AIR or p.st == P.TRAP or p.st == P.REARM:
		p.x = c.x
		p.y = c.y
	if p.limp > 0 and tick >= p.limp and (p.st == P.AIR or p.st == P.HOME):
		_down(p, _enemy(p.team), p.by_what)
		return
	match p.st:
		P.READY:
			# Strike jets wait on deck, armed. Everybody else flies as soon as there's room.
			if tick % 10 == p.id % 10 and p.role != Role.STRIKE and c.alive and _wanted_up(p):
				p.st = P.QUEUED
		P.QUEUED:
			if not c.alive:
				return
			if tick >= f.deck_free and c.hull.works("cats") > 0:
				# A strike leaves the deck almost twice as fast as a patrol.
				f.deck_free = tick + roundi(Data.SHIPS[c.type].launch * TPS * (0.55 if p.on_strike else 1.0)) * 100 / c.hull.works("cats")
				p.st = P.CAT
				p.spot = -1
				p.timer = tick + CAT
				events.append(["cat", p])
		P.CAT:
			if tick >= p.timer:
				p.st = P.AIR
				p.dir = c.dir
				p.out_until = tick + roundi(Data.PLANES[p.type].stay * TPS)
				# Over the bow, not over the middle of the ship.
				var bow := roundi(Data.SHIPS[c.type].size * 6200)
				p.x = c.x + _cos[c.dir] * bow / IMath.ONE
				p.y = c.y + _sin[c.dir] * bow / IMath.ONE
				p.px = p.x
				p.py = p.y
				p.gx = c.x + _cos[p.dir] * 4
				p.gy = c.y + _sin[p.dir] * 4
				p.next_shot = tick + 20
				p.timer = 0
				p.dip = 0
				events.append(["launched", p])
		P.AIR:
			_fly(p)
		P.HOME:
			if not c.alive:
				# No deck left: the crew heads for the edge of the map.
				p.gx = -5 * U if p.team == 0 else W + 5 * U
				p.gy = p.y
				_move_plane(p)
				if p.x < -3 * U or p.x > W + 3 * U:
					_gone(p)
				return
			# Comes round to approach from behind.
			var back := mini(6 * U, IMath.dist(p.x - c.x, p.y - c.y) * 6 / 10)
			p.gx = c.x - _cos[c.dir] * back / IMath.ONE
			p.gy = c.y - _sin[c.dir] * back / IMath.ONE
			_move_plane(p)
			if absi(p.x - c.x) + absi(p.y - c.y) < 15000 and tick >= f.trap_free:
				f.trap_free = tick + (16 if c.hull.works("wires") > 0 else 90)     # Without wires every landing goes into the net.
				p.st = P.TRAP
				p.timer = tick + TRAP
				p.dir = c.dir
				p.on_strike = false
				events.append(["trap", p])
		P.TRAP:
			if tick >= p.timer:
				p.st = P.REARM
				p.timer = tick + roundi(Data.SHIPS[c.type].rearm * TPS) * 100 / heat()
				if p.wound != W_.NONE:      # Into the hangar with it.
					p.timer += roundi(Data.SHIPS[c.type].rearm * TPS) * 2
					p.wound = W_.NONE
					p.limp = 0
					p.speed = roundi(Data.PLANES[p.type].speed * U / TPS)
					p.turn = Data.PLANES[p.type].turn
		P.REARM:
			if tick >= p.timer:
				_arm(p)
				p.mend = false
				p.st = P.READY


func _enemy(team: int) -> Fleet:
	for f in fleets:
		if f.team != team:
			return f
	return null


## Hit by a missile or a gun. A missile is the end of any jet; a big bomber may struggle on, and a gun often only wounds.
func _hit_plane(p: Jet, by: Fleet, gun := false, what := ["", ""]) -> void:
	if not p.alive:
		return
	if p.wound != W_.NONE or rnd(100) >= (Data.GUN_WOUNDS if gun else (Data.BOMBER_LIMPS if p.raid else 0)):
		_down(p, by, what)
		return
	_wound(p, what)


## Damaged but flying: everybody goes home with it.
func _wound(p: Jet, what: Array) -> void:
	p.by_what = what
	p.wound = 1 + rnd(4)
	match p.wound:
		W_.ENGINE:
			p.speed = p.speed * 65 / 100
		W_.FUEL:                    # Enough for a while. Who is close to home makes it.
			p.limp = tick + (25 + rnd(30)) * TPS
		W_.FIRE:
			p.speed = p.speed * 8 / 10
			p.limp = tick + (6 + rnd(20)) * TPS if rnd(100) < 75 else 1 << 40
		W_.CONTROLS:
			p.turn = maxi(2, p.turn / 3)
	p.asm_n = 0
	if p.raid:
		p.on_strike = true          # Turns for home like one that has fired everything.
	else:
		p.on_strike = false
		p.st = P.HOME
	events.append(["burning", p, what[0], what[1]])


func _down(p: Jet, by: Fleet, what := ["", ""]) -> void:
	p.alive = false
	by.stat.planes += 1
	by.points += int(Data.PLANES[p.type].cost) * 200
	events.append(["down", p, what[0], what[1]])


func _gone(p: Jet) -> void:
	p.alive = false
	p.st = P.GONE


## Keeps only part of a job in the air, so there is always somebody to take over.
func _wanted_up(p: Jet) -> bool:
	var up := 0
	var all := 0
	for o in p.fleet.planes:
		if o.role == p.role and o.alive and not o.on_strike:
			all += 1
			if o.st == P.QUEUED or o.st == P.CAT or o.st == P.AIR:
				up += 1
	if p.role == Role.AEW:
		return up < (2 if p.fleet.air[0] >= 20 else 1)
	if p.role == Role.DEFEND and tick < p.fleet.alert_until:
		return true
	return up < (all * 2 + 2) / 3


func _fly(p: Jet) -> void:
	var f := p.fleet
	if tick % 4 == p.id % 4:
		if p.on_strike:
			_think_strike(p)
		elif p.role == Role.AEW:
			_think_aew(p)
		elif p.asw:
			Deep.fly(self, p)
		elif p.role == Role.SCOUT:
			_think_scout(p)
		elif p.role == Role.DEFEND:
			_think_cap(p)
		elif not p.raid:
			p.st = P.HOME  # Moved to strike duty while flying: land and load up.
		else:
			_hold(p)
		if not p.aams.is_empty():
			_dogfight(p)
		if not p.raid and (tick > p.out_until or not f.alive or (not p.aams.is_empty() and p.aams[0][1] + p.aams[-1][1] == 0 and tick >= p.merged_until)):
			if not (p.on_strike and p.asm_n > 0 and f.alive):
				p.st = P.HOME
	_move_plane(p)
	if p.raid and p.on_strike and p.asm_n == 0 and (p.x < -3 * U or p.x > W + 3 * U):
		_gone(p)


func _move_plane(p: Jet) -> void:
	if tick < p.dip and p.st == P.AIR:
		return
	var want := IMath.angle(p.gx - p.x, p.gy - p.y)
	var rate := p.turn
	if tick < p.dodge:
		want = (p.dir + (220 if p.id % 2 == 0 else 804)) & 1023
		rate += 3
	elif tick < p.notch_until:
		want = p.notch_dir
		rate += 2
	p.dir = IMath.turn(p.dir, want, rate)
	p.x += _cos[p.dir] * p.speed / IMath.ONE
	p.y += _sin[p.dir] * p.speed / IMath.ONE


func _circle(p: Jet, cx: int, cy: int, r: int) -> void:
	var a := IMath.angle(p.x - cx, p.y - cy)
	a = (a + 120) & 1023
	p.gx = cx + _cos[a] * r / IMath.ONE
	p.gy = cy + _sin[a] * r / IMath.ONE


## Bombers wait behind the carrier, covered by the fleet and still close enough to join its salvo.
func _hold(p: Jet) -> void:
	var c := p.fleet.carrier
	var k := p.id % 4
	_circle(p, clampi(c.x - (8 + k % 2 * 4) * U * p.fleet.face, 4 * U, W - 4 * U), clampi(c.y + (k * 4 - 6) * U, 4 * U, H - 4 * U), 3 * U)


func _think_aew(p: Jet) -> void:
	var first := true
	for o in p.fleet.planes:
		if o.aew and o.alive and o.st == P.AIR and o.id < p.id:
			first = false
	var out := 6 if first else 12
	var c := p.fleet.carrier
	_circle(p, clampi(c.x + out * U * p.fleet.face, 2 * U, W - 2 * U), c.y, 3 * U)


func _think_scout(p: Jet) -> void:
	var f := p.fleet
	if tick >= p.timer or absi(p.gx - p.x) + absi(p.gy - p.y) < 3 * U:
		# Search ahead: mostly the half of the sea where the enemy must be.
		p.timer = tick + 40 * TPS
		var depth := 25 + rnd(50)
		p.gx = clampi(f.carrier.x + depth * U * f.face, 3 * U, W - 3 * U)
		p.gy = (3 + rnd(54)) * U
	# Keep away from ships that shoot.
	for s in ships:
		if s.team != p.team and s.alive and tick - s.seen < 20 * TPS:
			var dx := p.x - s.lx
			var dy := p.y - s.ly
			var r := 12 * U
			if dx * dx + dy * dy < r * r:
				p.gx = clampi(p.x + signi(dx) * 8 * U, 3 * U, W - 3 * U)
				p.gy = clampi(p.y + signi(dy) * 8 * U, 3 * U, H - 3 * U)
				p.timer = tick + 5 * TPS
				return


func _think_cap(p: Jet) -> void:
	var f := p.fleet
	var k := p.id % 5 - 2
	var cx := clampi(f.carrier.x + 11 * U * f.face, 2 * U, W - 2 * U)
	_circle(p, cx, clampi(f.carrier.y + k * 5 * U, 2 * U, H - 2 * U), 3 * U)


func _think_strike(p: Jet) -> void:
	var t := p.target
	if p.asm == "" or p.asm_n == 0:
		if p.raid:
			p.gx = -6 * U if p.team == 0 else W + 6 * U
			p.gy = p.y
			return
		if p.asm != "" or tick > p.fire_at:
			p.st = P.HOME
			return
		# Escorts sweep ahead of the strike, but stay outside the enemy's ship missiles.
		if not _gather(p, t, 17 * U, p.fire_at - 24 * TPS):
			_stand_off(p, t, 17 * U)
		return
	if not t.alive or tick - t.seen > CONTACT * 2:
		var other := _other_target(p.team, t)
		if other:
			p.target = other
			t = other
		elif p.raid:
			p.on_strike = false
			return
		else:
			p.st = P.HOME
			return
	var reach := reach_of(p)
	if not _gather(p, t, reach * 9 / 10, p.fire_at - 20):
		_stand_off(p, t, reach * 9 / 10)
	if tick >= p.fire_at and IMath.dist(t.lx - p.x, t.ly - p.y) <= reach:
		p.asm_n -= 1
		p.fire_at = tick + (3 if p.raid else 8)     # A bomber empties its racks and turns away.
		var near: Array[Ship] = []
		for s in ships:
			if s != t and s.team == t.team and known(s) and IMath.dist(s.lx - t.lx, s.ly - t.ly) < 9 * U:
				near.append(s)
		var goal: Ship = _share(t, near, rnd(10))
		if not p.aim.is_empty():
			goal = p.aim.pop_back()
			if not known(goal):
				goal = t
		_launch_asm(p, p.asm, goal, _fan(), p.dir)


## The strike forms up ahead of the carrier and leaves together, in line abreast.
func _gather(p: Jet, t: Ship, r: int, there: int) -> bool:
	var dx := t.lx - p.x
	var dy := t.ly - p.y
	var d := IMath.dist(dx, dy)
	if d <= r:
		return false
	var k := p.id % 9 - 4
	if tick + (d - r) / p.speed < there:
		if p.raid:
			_hold(p)
			return true
		var c := p.fleet.carrier
		var x := clampi(c.x + (5 + p.id % 3) * U * p.fleet.face, 2 * U, W - 2 * U)
		_circle(p, x, clampi(c.y + k * 3 * U / 2, 2 * U, H - 2 * U), 2 * U)
		return true
	if d > r + 5 * U:
		# Each keeps its own lane, one and a half units from the next.
		p.gx = t.lx - dy * k * (3 * U / 2) / d
		p.gy = t.ly + dx * k * (3 * U / 2) / d
		return true
	return false


func _stand_off(p: Jet, t: Ship, r: int) -> void:
	var dx := p.x - t.lx
	var dy := p.y - t.ly
	var d := IMath.dist(dx, dy)
	if d > r:
		p.gx = t.lx
		p.gy = t.ly
	else:
		_circle(p, t.lx + dx * (r + 2 * U) / maxi(d, 1), t.ly + dy * (r + 2 * U) / maxi(d, 1), 2 * U)


## Picks an enemy in the air, chases it and shoots. Runs for every fighter, whatever its job.
func _dogfight(p: Jet) -> void:
	var jets: Array[Jet] = _bandits[p.team]
	var seen: Array[Missile] = _threats[p.team]
	if jets.is_empty() and (seen.is_empty() or p.role != Role.DEFEND):
		return
	var leash := 19 * U
	var cx := p.fleet.carrier.x
	var cy := p.fleet.carrier.y
	if p.role != Role.DEFEND or p.on_strike:
		cx = p.x
		cy = p.y
		leash = 9 * U if p.role == Role.SCOUT else 15 * U
	var longest := 0
	var shots := 0
	for a: Array in p.aams:
		if a[1] > 0:
			longest = maxi(longest, a[2])
			shots += a[1]
	if shots == 0:
		# Nothing left but the gun: only worth it against somebody who is already here.
		if p.gun == 0:
			return
		leash = 6 * U
		cx = p.x
		cy = p.y
	var best = null
	var bd := 1 << 60
	for o in jets:
		if absi(o.x - cx) > leash or absi(o.y - cy) > leash:
			continue
		if not o.alive or o.st < P.AIR or o.st > P.HOME or (o.engaged >= o.hp and shots > 0):
			continue
		var dx := o.x - p.x
		var dy := o.y - p.y
		var d := dx * dx + dy * dy
		if d < bd:
			bd = d
			best = o
	if p.role == Role.DEFEND and not p.on_strike and shots > 0:
		for m in seen:
			if absi(m.x - cx) > leash or absi(m.y - cy) > leash or m.engaged >= m.want or not m.alive:
				continue
			var dx := m.x - p.x
			var dy := m.y - p.y
			var d := (dx * dx + dy * dy) / 2  # Missiles go first.
			if d < bd:
				bd = d
				best = m
	if not best:
		return
	if not (p.on_strike and p.asm_n > 0):
		p.gx = best.x
		p.gy = best.y
		p.hot_until = tick + 10
	if shots == 0:
		p.merged_until = tick + 10
	if tick < p.next_shot:
		return
	var dist := IMath.dist(best.x - p.x, best.y - p.y)
	if dist > maxi(longest, 14000):
		return
	var off := absi(((IMath.angle(best.x - p.x, best.y - p.y) - p.dir + 512) & 1023) - 512)
	# The shortest missile that reaches, so the long ones are kept for far targets.
	var pick: Array = []
	for a: Array in p.aams:
		if a[1] > 0 and dist <= a[2] and off <= _weapon[a[0]].cone and (pick.is_empty() or a[2] < pick[2]):
			pick = a
	if best is Jet and p.gun > 0 and dist < 14000 and off < 70 and p.aams.all(func(a: Array) -> bool: return a[1] == 0 or not _weapon[a[0]].ir):
		# Merged and out of heat-seekers.
		p.gun -= 1
		p.next_shot = tick + 16
		events.append(["guns", p, best])
		if rnd(100) < Data.GUN_PK:
			_hit_plane(best, p.fleet, true, [p.type, "gun"])
		return
	if pick.is_empty():
		return
	pick[1] -= 1
	p.next_shot = tick + 24
	_launch_interceptor(p, pick[0], best)


# ---------------------------------------------------------------- missiles

func _step_missile(m: Missile) -> void:
	m.px = m.x
	m.py = m.y
	if not m.alive:
		return
	if tick >= m.dies:
		_spent(m)
		return
	if tick < m.lit:
		m.x += _cos[m.dir] * m.speed / IMath.ONE
		m.y += _sin[m.dir] * m.speed / IMath.ONE
		return
	if m.speed < m.full:
		m.speed = mini(m.full, m.speed + m.full / 14)
	if m.fooled:
		_chase_decoy(m)
		return
	if m.kind == 1:
		var t = m.target
		if m.led and not m.led.alive:
			events.append(["lost", m])
			_spent(m)
			return
		if not t.alive:
			t = _retarget(m)
			if not t:      # It does not vanish: it flies on and blows itself up a little later.
				if not m.adrift:
					m.adrift = true
					m.dies = mini(m.dies, tick + ADRIFT)
				m.x += _cos[m.dir] * m.speed / IMath.ONE
				m.y += _sin[m.dir] * m.speed / IMath.ONE
				return
			m.adrift = false
		var dx: int = t.x - m.x
		var dy: int = t.y - m.y
		var d := IMath.dist(dx, dy)
		if d <= m.speed + 800:
			_intercept(m, t)
			return
		if t is Jet:
			if not m.ir and d < 10 * U and not t.raid and not t.aew:
				_notch(t, m, d)
			if not m.tried and d < 3 * U:
				m.tried = true
				if _defend(t, m):
					_chase_decoy(m)
					return
		var a := IMath.angle(dx, dy)
		m.dir = IMath.turn(m.dir, a, m.agile + (tick - m.lit) * 10)
		m.x += _cos[m.dir] * m.speed / IMath.ONE
		m.y += _sin[m.dir] * m.speed / IMath.ONE
		return
	var t: Ship = m.target
	var dx := m.gx - m.x
	var dy := m.gy - m.y
	var d := IMath.dist(dx, dy)
	if t.alive and (d < SEEKER or tick - t.seen <= VIS):
		m.gx = t.x
		m.gy = t.y
		if d >= SEEKER or IMath.dist(t.x - m.x, t.y - m.y) < SEEKER + 3 * U:
			dx = m.gx - m.x
			dy = m.gy - m.y
			d = IMath.dist(dx, dy)
	if not m.tried and d < 4 * U and t.alive:
		m.tried = true
		if _ship_decoys(t, m):
			_chase_decoy(m)
			return
	if d <= m.speed + 1500:
		if t.alive and absi(t.x - m.x) + absi(t.y - m.y) < 3 * U:
			m.alive = false
			_hurt_ship(t, m)
			m.fleet.stat.hits += 1
			return
		# Nobody here: look around.
		var best: Ship = null
		var bd := SEEKER
		for s in ships:
			if s.team != m.team and s.alive:
				var sd := IMath.dist(s.x - m.x, s.y - m.y)
				if sd < bd:
					bd = sd
					best = s
		if not best:
			_spent(m)
			return
		m.target = best
		m.gx = best.x
		m.gy = best.y
		m.fan = 0
		return
	var a := IMath.angle(dx, dy) + m.fan * mini(d, m.d0) / m.d0
	m.dir = IMath.turn(m.dir, a & 1023, 10 + (tick - m.lit) / 2 if d > 4 * U else 400)
	m.x += _cos[m.dir] * m.speed / IMath.ONE
	m.y += _sin[m.dir] * m.speed / IMath.ONE


## Turns a fighter until the missile is exactly at its side. The closest one counts.
func _notch(t: Jet, m: Missile, d: int) -> void:
	var fresh := tick >= t.notch_until
	if not fresh and d > t.notch_d + m.full:
		return
	var a := IMath.angle(m.x - t.x, m.y - t.y)
	if fresh:
		t.notch_side = 256 if absi(((a + 256 - t.dir + 512) & 1023) - 512) <= 256 else 768
	t.notch_dir = (a + t.notch_side) & 1023
	t.notch_until = tick + 8
	t.notch_d = d


## The missile is almost there. True if the aircraft shakes it off; otherwise it is about to be hit.
func _defend(t: Jet, m: Missile) -> bool:
	var big := t.raid or t.aew
	var decoy := true
	if tick >= t.cm_until or t.cm_ir != m.ir:
		decoy = (t.flares if m.ir else t.chaff) > 0
		if decoy:
			if m.ir:
				t.flares -= 1
			else:
				t.chaff -= 1
			t.cm_until = tick + 22
			t.cm_ir = m.ir
			events.append(["flares" if m.ir else "chaff", t])
	var side := absi(absi(((IMath.angle(m.x - t.x, m.y - t.y) - t.dir + 512) & 1023) - 512) - 256) < 60
	var pk := 0
	if big:
		pk = Data.BIG_DECOY if decoy else 0
	elif m.ir:
		pk = m.shake if decoy else m.shake / 3
		t.dodge = tick + 16
	else:
		pk = m.shake + (Data.NOTCH_CHAFF if decoy else 0)
		if not side:
			pk = pk * Data.NOTCH_LATE / 100
	if rnd(100) >= pk:
		return false
	m.fooled = true
	t.engaged -= 1
	if not m.ir and not big and side:
		# Lost between the waves: it flies on into nothing.
		m.notched = true
		m.gx = m.x + _cos[m.dir] * 5 * U / IMath.ONE
		m.gy = m.y + _sin[m.dir] * 5 * U / IMath.ONE
		events.append(["notched", m, t])
	else:
		m.gx = t.x - _cos[t.dir] * 5000 / IMath.ONE
		m.gy = t.y - _sin[t.dir] * 5000 / IMath.ONE
	return true


func _ship_decoys(t: Ship, m: Missile) -> bool:
	if tick >= t.chaff_until:
		if t.chaff <= 0:
			return false
		t.chaff -= 1
		t.chaff_until = tick + 3 * TPS
		events.append(["ship_chaff", t, m])
	if rnd(100) >= Data.SHIP_CHAFF_PK:
		return false
	m.fooled = true
	# Into the cloud beside the ship.
	var side := 1 if m.id % 2 == 0 else -1
	m.gx = t.x - _sin[t.dir] * side * 24000 / IMath.ONE
	m.gy = t.y + _cos[t.dir] * side * 24000 / IMath.ONE
	return true


func _chase_decoy(m: Missile) -> void:
	var dx := m.gx - m.x
	var dy := m.gy - m.y
	if IMath.dist(dx, dy) <= m.speed + 800:
		events.append(["fooled", m])
		m.alive = false
		# A near miss: a few splinters may reach the aircraft.
		if m.target is Jet and not m.notched and m.target.alive and m.target.wound == W_.NONE \
				and IMath.dist(m.target.x - m.x, m.target.y - m.y) < 2 * U and rnd(100) < Data.SHRAPNEL:
			_wound(m.target, [m.src, m.type])
		return
	m.dir = IMath.turn(m.dir, IMath.angle(dx, dy), 120)
	m.x += _cos[m.dir] * m.speed / IMath.ONE
	m.y += _sin[m.dir] * m.speed / IMath.ONE


func _spent(m: Missile) -> void:
	m.alive = false
	if m.kind == 1 and not m.fooled:
		m.target.engaged -= 1
	events.append(["splash", m])


## Another target for an air defence missile whose own is gone, as a real one would get it.
## A ship's missile is guided by the ship's fire control (illuminator, datalink): the ship sends it to the next incoming
## missile in reach, as Aegis does. A Fox 1 follows its aircraft's one lock: none. Those that home by themselves (their
## own radar: Phoenix and AMRAAM, or infrared) take the nearest of the same kind, only in the cone ahead of their seeker
## and close by. Null: none.
func _retarget(m: Missile):
	var w: Dictionary = _weapon[m.type]
	if w.kind == "sam":
		return _reassign(m)
	if w.get("led", false):
		return null
	var best = null
	var bd := SEEK_AIR
	var pool: Array = _threats[m.team] if m.target is Missile else planes
	for o in pool:
		if not o.alive or o.team == m.team:
			continue
		if o is Missile and o.engaged > o.want or o is Jet and o.st != P.AIR and o.st != P.HOME:
			continue
		var dx: int = o.x - m.x
		var dy: int = o.y - m.y
		var d := IMath.dist(dx, dy)
		if d < bd and (dx * _cos[m.dir] + dy * _sin[m.dir]) * 1000 > d * IMath.ONE * SEEK_CONE:
			bd = d
			best = o
	if best:
		m.target.engaged -= 1
		best.engaged += 1
		m.target = best
	return best


## The ship's fire control sends its missile to the nearest incoming missile in reach that is not covered yet.
func _reassign(m: Missile):
	var best = null
	var bd := REASSIGN
	for o: Missile in _threats[m.team]:
		if o.alive and o.engaged <= o.want:
			var d := IMath.dist(o.x - m.x, o.y - m.y)
			if d < bd:
				bd = d
				best = o
	if best:
		m.target.engaged -= 1
		best.engaged += 1
		m.target = best
	return best


func _intercept(m: Missile, t) -> void:
	m.alive = false
	t.engaged -= 1
	m.x = t.x
	m.y = t.y
	var w: Dictionary = _weapon[m.type]
	if t is Missile:
		if rnd(10000) < w.pk_msl * (100 - t.evade):
			_hit_missile(t, m.fleet, m.src, m.type)
		else:
			events.append(["missed", m, t])
		return
	_hit_plane(t, m.fleet, false, [m.src, m.type])


# ---------------------------------------------------------------- housekeeping

func _sweep() -> void:
	var gone := false
	for m in missiles:
		if not m.alive:
			gone = true
			break
	if gone:
		missiles = missiles.filter(func(m: Missile) -> bool: return m.alive)
	if tick % 10 != 0:
		return
	if torps.any(func(t: Torpedo) -> bool: return not t.alive):
		torps = torps.filter(func(t: Torpedo) -> bool: return t.alive)
	for s in ships:
		if not s.alive:
			ships = ships.filter(func(o: Ship) -> bool: return o.alive)
			for f in fleets:
				f.ships = f.ships.filter(func(o: Ship) -> bool: return o.alive)
			break
	for s in subs:
		if not s.alive:
			for o: Sub in subs:
				if not o.alive and o.up:
					Helm.wreck(self, o)
			subs = subs.filter(func(o: Ship) -> bool: return o.alive)
			for f in fleets:
				f.subs = f.subs.filter(func(o: Ship) -> bool: return o.alive)
			break
	for p in planes:
		if not p.alive:
			planes = planes.filter(func(o: Jet) -> bool: return o.alive)
			for f in fleets:
				f.planes = f.planes.filter(func(o: Jet) -> bool: return o.alive)
				if f.alive:
					_assign_roles(f)
			break


func _second() -> void:
	if tick % int(Data.DEFCON_EVERY * TPS) == 0 and tick <= int(Data.DEFCON_EVERY * TPS) * 4:
		events.append(["defcon", defcon()])
	for z: Dictionary in zones:
		var here := [0, 0]
		for s in ships:
			if s.alive and IMath.dist(s.x - z.x, s.y - z.y) < ZONE_R:
				here[s.team] += 1
		var by := -1 if (here[0] > 0) == (here[1] > 0) else (0 if here[0] > 0 else 1)
		if by >= 0 and by != z.owner:
			if z.by != by:
				z.by = by
				z.t = 0
			z.t += 1
			if z.t >= 8:
				z.owner = by
				z.t = 0
				events.append(["zone", z, by])
		else:
			z.t = maxi(0, z.t - 1)
	for f in fleets:
		if not f.alive and winner >= 0:      # Its other ships still burn and flood.
			for s: Ship in f.ships.duplicate():
				_damage(s)
			for s: Sub in f.subs:
				Deep._care(self, s, false)
			continue
		var gain := int(Data.INCOME * 1000) if f.alive else 0      # Without a carrier no more points.
		for z: Dictionary in zones:
			if z.owner == f.team and f.alive:
				gain += int(Data.ZONE_INCOME * 1000)
		gain = gain * heat() / 100
		if fleets.size() > 2: gain = gain * Data.TEAM_INCOME[f.nation] / 100
		f.points += gain
		f.earned = gain
		if not f.repeat.is_empty() and f.alive:
			# Standing purchases take turns, so a cheap one never starves an expensive one.
			var items: Array = f.repeat.keys()
			var id: String = items[f.repeat_next % items.size()]
			var why := cant_buy(f, id)
			if why == "":
				buy(f, id)
				f.repeat_next += 1
			elif why != "Not enough points":
				f.repeat_next += 1
		for s: Ship in f.ships.duplicate():
			_resupply(s)
		for s: Sub in f.subs:
			Deep.second(self, s)


## Launchers refill by themselves: slowly at sea, quickly after falling back.
func _resupply(s: Ship) -> void:
	var home := s.fleet.stance == Stance.BACK and absi(s.x - s.fleet.hx) < 14 * U
	s.reload += heat() * (4 if home else 1)
	if s.reload >= 1600:
		s.reload -= 1600
		if s.asm_n < s.asm_max and s.asm_queue.is_empty():
			s.asm_n += 1
	if s.chaff < Data.SHIP_CHAFF and defcon() > 1 and tick / TPS % (4 if home else 15) == 0:
		s.chaff += 1
	for g: Array in s.sams:
		if g[1] < g[2] and defcon() > 1 and tick / TPS % (1 if home else 4) == 0:
			g[1] += 1
	_damage(s)


## A fingerprint of the battle, to prove that two runs are the same.
func fingerprint() -> int:
	var h := tick
	for s in ships:
		h = hash([h, s.id, s.x, s.y, s.dir, s.hull.print_(), s.asm_n])
	for s: Sub in subs:
		h = hash([h, s.id, s.x, s.y, s.dir, s.torps, s.asm_n, s.wound, s.up, s.empty, s.load, s.reload, s.gx, s.gy, s.seen, s.hull.print_()])
	for t in torps:
		h = hash([h, t.id, t.x, t.y, t.dir])
	for d: Array in drops:
		h = hash([h, d[0], d[2], d[3]])
	for p in planes:
		h = hash([h, p.id, p.x, p.y, p.st, p.asm_n, p.dip])
	for m in missiles:
		h = hash([h, m.id, m.x, m.y, m.dir])
	for f in fleets:
		h = hash([h, f.points, f.hunt])
	return hash([h, _rng])


## Units point at each other, so a finished battle has to be taken apart to free its memory.
func dispose() -> void:
	for t in torps:
		t.target = null
		t.fleet = null
	drops.clear()
	for m in missiles:
		m.target = null
		m.fleet = null
		m.led = null
	for f in fleets:
		for p in f.planes:
			p.fleet = null
			p.target = null
		for s in f.ships + f.subs:
			s.fleet = null
			s.by = null
			s.asm_queue.clear()
		f.ships.clear()
		f.subs.clear()
		f.planes.clear()
		f.carrier = null
	ships.clear()
	planes.clear()
	missiles.clear()
	wrecks.clear()
	shells.clear()
	events.clear()
