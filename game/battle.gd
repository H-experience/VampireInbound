class_name Battle
extends Node2D
## Shows the battle and passes the player's orders on. Reads the simulation, never changes it.

const PX := 96.0                          ## Pixels for one map unit.
const BIG := 1.3                          ## Ships are drawn larger than they are.
const K := PX / Sim.U
const SIZE := Vector2(Sim.W, Sim.H) * K
const JET := {"f14b": 58.0, "fa18c": 50.0, "e2c": 58.0, "su33": 58.0, "ka31": 44.0, "ka27": 44.0, "sh60": 60.0, "tu22m3": 92.0, "b52h": 116.0}
const HELOS := ["ka31", "ka27", "sh60"]
## How every missile looks: smoke colour, width, seconds it hangs, seconds the motor burns, how high it climbs, flame.
const LOOK := {
	"granit": [Color(0.80, 0.80, 0.79, 0.66), 38.0, 4.4, 99.0, 120.0, Color(1.0, 0.55, 0.18)],
	"bazalt": [Color(0.70, 0.69, 0.66, 0.66), 34.0, 3.8, 99.0, 100.0, Color(1.0, 0.42, 0.12)],
	"kh22": [Color(0.93, 0.90, 0.84, 0.66), 40.0, 5.0, 99.0, 235.0, Color(1.0, 0.75, 0.3)],
	"moskit": [Color(0.72, 0.74, 0.76, 0.55), 26.0, 2.2, 99.0, 7.0, Color(1.0, 0.5, 0.2)],
	"harpoon": [Color(0.82, 0.85, 0.87, 0.34), 17.0, 1.5, 99.0, 7.0, Color(1.0, 0.8, 0.45)],
	"sm2": [Color(0.97, 0.97, 0.97, 0.62), 22.0, 2.3, 4.0, 110.0, Color(1.0, 0.85, 0.5)],
	"sparrow": [Color(0.95, 0.95, 0.95, 0.5), 16.0, 1.3, 2.0, 20.0, Color(1.0, 0.85, 0.5)],
	"s300f": [Color(0.88, 0.86, 0.82, 0.62), 26.0, 2.5, 3.5, 110.0, Color(1.0, 0.65, 0.3)],
	"uragan": [Color(0.86, 0.86, 0.84, 0.55), 20.0, 1.8, 2.5, 50.0, Color(1.0, 0.65, 0.3)],
	"kinzhal": [Color(0.85, 0.86, 0.86, 0.5), 14.0, 1.1, 1.6, 20.0, Color(1.0, 0.65, 0.3)],
	"phoenix": [Color(1.0, 1.0, 1.0, 0.72), 24.0, 3.6, 99.0, 230.0, Color(1.0, 0.82, 0.4)],       # A thick white arc, high over everything.
	"amraam": [Color(0.86, 0.92, 1.0, 0.34), 11.0, 0.9, 1.6, 55.0, Color(0.75, 0.88, 1.0)],       # Almost no smoke.
	"aim7": [Color(0.97, 0.97, 0.95, 0.62), 19.0, 2.1, 2.6, 22.0, Color(1.0, 0.9, 0.6)],
	"sidewinder": [Color(1.0, 0.80, 0.62, 0.5), 12.0, 1.4, 1.5, 0.0, Color(1.0, 0.45, 0.15)],     # Short, orange, all over the place.
	"r27": [Color(0.84, 0.83, 0.76, 0.6), 18.0, 2.2, 2.8, 40.0, Color(1.0, 0.72, 0.35)],
	"r27t": [Color(1.0, 0.84, 0.66, 0.6), 17.0, 2.2, 2.8, 12.0, Color(1.0, 0.5, 0.2)],
	"r73": [Color(1.0, 0.72, 0.60, 0.55), 13.0, 1.6, 1.8, 0.0, Color(1.0, 0.32, 0.15)],
}
const TAGS := {"phoenix": "AIM-54", "amraam": "AIM-120", "aim7": "AIM-7", "sidewinder": "AIM-9", "r27": "R-27ER", "r27t": "R-27ET", "r73": "R-73"}
const MSL_PX := {"granit": 44.0, "kh22": 46.0, "moskit": 36.0, "bazalt": 43.0, "harpoon": 27.0, "sm2": 27.0, "sparrow": 20.0, "s300f": 31.0, "uragan": 25.0, "kinzhal": 17.0,
	"phoenix": 29.0, "amraam": 24.0, "aim7": 25.0, "sidewinder": 19.0, "r27": 27.0, "r27t": 27.0, "r73": 20.0}
const AIM := Color(1.0, 0.62, 0.2)        ## Rings around targets: neither blue nor red, those are the two navies.
const ALLY := Color(0.72, 0.84, 0.95)     ## Messages about the fleets of friends: calmer than those about the own one.
const SPEEDS := [1.0, 2.0, 4.0]
const BOTTOM := 292.0                     ## Height of the panel.

static var test := 0                      ## Not 0 in tests: the seed of every battle, and the real mouse does not count.
var reel: Reel                            ## Shows a moment of a battle that is over.
static var config := {"nation": "usa", "level": "normal", "seed": 0}

var sim: Sim
var link: Match                           ## Other people play too. Null: alone against the computer.
static var past: Array = []               ## [Sim, Journal] of a battle that had already begun when this computer came to it.
var journal: Journal                      ## Everything that happens, for the debrief.
var me: Sim.Fleet
var admirals: Array = []
var alpha := 0.0
var ticked := false                       ## The battle went on in this frame.
var now := 0.0
var paused := false
var speed := 0
var wish := 0                             ## The speed this player would like, with others.
var reveal := false
var target: Sim.Ship                      ## What STRIKE points at.
var _chosen := false                      ## The player has picked it, so it stays.
var planning := false                     ## The strike planner is open.
var aim: Array = []                       ## Its targets: [ship, share]
var fire: Dictionary = {}                 ## Missiles per kind of shooter; all of them where nothing is set.
var together := true
var escort := true
var aimed := -99.0                        ## When a click on the sea last opened or changed the plan, in seconds of real time.
var _stay := true                         ## The view stays with the fleet.
var _cam_was := Vector2.INF
var _zoom_was := 0.0
var _carrier_was := Vector2.ZERO
var picked: Sim.Ship                      ## Own ship whose details are shown.
var ship_views := {}
var jet_looks := {}                       ## id: [direction, bank, how visible, height, what is left of the step from the deck, size on deck, seconds in the air, nose up, degrees left of a full roll, was evading]
var deck_spots := {}                      ## id: [place, direction, size] where a jet was last drawn before it took off or landed.
var msl_looks := {}                       ## id: Shot
var shots: Array[Shot] = []               ## The same for all that fly, as in sim.missiles. New after every tick.
var clouds: ColorRect
var low := Node2D.new()        ## Missiles against ships. They fly into the fire, not over it. Drawn by _draw_air.
var depths := Depths.new()                ## Submarines and torpedoes.
var wrecks: Wrecks                        ## Aircraft on their way down.
var pilots: Pilots                        ## Crews that got out.
var _care := -1
var _watched := -1
var _look := 0.0
var _told := {}
var on_screen := Rect2()                  ## The part of the sea that can be seen, and a bit more. Nothing else has to be drawn.
var rafts: Array = []                     ## [place, drift, age, size if not 1]
var _rafts := 0                           ## How many are drawn.
var mood: Mood                            ## Time of day and weather.
var ears := Ears.new(self)                ## What there is to hear besides single events.
var heat := 0.0                           ## How hot the music is.
var _fight := 0.0
var banner := ""
var banner_t := 0.0
var banner_sub := ""                      ## What it means, or what to do.
var banner_bad := false                   ## An alarm.
var _contact := {"t": -99.0, "n": 0, "types": []}      ## Ships found at the same time share one message.
var _bought := {}                         ## The same for purchases: {id: [how many, time]}
var _announced := {}
var _taken: Array[Rect2] = []             ## Where on the screen something is written already.
var hovered: Sim.Ship                     ## The ship under the mouse.
var inbound := 0                          ## Enemy missiles we can see that come for this fleet.
var inbound_eta := 0.0
var theirs := {}                          ## The same for friends: {fleet: [how many, seconds]}
var names: Array = []                     ## Who leads each fleet, if there are other people.
var last_lost: Sim.Ship                   ## The last carrier that was lost.
var feed: Array = []                      ## [text, colour, time, key, how often]
var kills: Array = []                     ## The kill log: {t, kind, lost: team, who, team, with, what, n, p}
var names_held := false                   ## Alt is down.
var _alt_at := -9.0
var frozen_hud := false                   ## For recordings: ignore the real mouse.
var _grab := Vector2.INF                   ## Where the left button went down on the sea: dragging from there moves the view (for fingers).
var _panning := false
var _leaving := 0                         ## When the player left a quick match, which waits for the surrender.
var _reported := false                    ## The result of a quick match that counts is with the server.

var water: ColorRect
var foam: Puffs
var smoke: Puffs
var light: Puffs
var blasts: Blasts                        ## Whatever blows up.
var pyro: Pyro                            ## Whatever burns and flies.
var ships := Node2D.new()
var shades := Node2D.new()
var jets: Array[Node2D] = [Node2D.new(), Node2D.new()]
var floats := Node2D.new()                ## Life rafts.
var zones: Zones
var ground := Node2D.new()
var air := Node2D.new()
var over := Node2D.new()
var cam := Camera2D.new()
var hud: Hud
var peek: Peek                            ## Shows the action in a small window.
var director: Director                    ## Finds the action by itself.
var screen: ColorRect

var _acc := 0.0
var _slow := 0.0                          ## Seconds of slow motion left, when a carrier dies.
var _seen_msl := {}
var _waves: Array = []
var _flash := 0.0
var _danger := 0.0
var _kick := Vector2.ZERO
var _drag := false
var _tags: Array = []                     ## [place, text, colour, age]
var _sparks: Array = []                   ## Flares and chaff: [kind, place, speed, age, life, size]
var _last_alert := Vector2.ZERO
var _fx_tick := 0
var _lit := PackedInt64Array()            ## What the water shader knows about who sees what.
var _spawn: Array = []
var _tp := PackedVector2Array()
var _tc := PackedColorArray()


## How a missile looks. Everything but the place is worked out once a tick, not once a frame.
class Shot:
	var m: Sim.Missile
	var from := -1.0          ## The height it was let go at. Below zero: from a ship.
	var h := 0.0              ## Height now,
	var was := 0.0            ## and a tick ago.
	var climb := 0.0
	var smoke := Vector2.INF  ## Where the smoke has got to.
	var seen := false
	var way := 0.0            ## Where it points on screen.
	var long: float           ## In pixels.
	var size: float           ## The same, for its picture.
	var look: Array
	var at := -1              ## The tick for which the rest is right: its picture and its shadow, and how far they are turned.
	var pic: Rect2
	var turn := 0.0
	var shade: Rect2
	var shade_turn := 0.0
	var puffed := 0.0         ## When the smoke was there.
	var smoked := INF         ## The way its last piece went,
	var last: Array = []      ## and what it was like.
	var wet := -1.0           ## How high it was there, if it left a wake.
	var hop := false          ## It has just left a ship, see Pyro.rise(): how far it is drawn from where it is,
	var a0 := Vector2.ZERO    ## a tick ago
	var a1 := Vector2.ZERO    ## and now.
	var start := Vector2.ZERO
	var up := false           ## Straight up first.
	var hop_s := 1.0
	var high := 0.0


func _shot(m: Sim.Missile) -> Shot:
	var l := Shot.new()
	l.m = m
	l.long = MSL_PX[m.type]
	l.size = l.long / Art.meta[m.type].px
	l.look = LOOK[m.type]
	msl_looks[m.id] = l
	return l


func _ready() -> void:
	var seed_: int = config.seed if config.seed else test if test else randi() % 100000 + 1
	if reel:
		sim = past[0]
		journal = past[1]
		past = []
		me = sim.fleets[journal.head.get("you", sim.fleets.find_custom(func(f: Sim.Fleet) -> bool: return f.team == int(journal.head.side)))]
		names = reel.j.head.get("names", [])
		reveal = true
		Art.nations(journal.head.players)
	elif Net.link and Net.link.on:
		link = Net.link
		link.told.connect(_told_by)
		if past:
			sim = past[0]
			journal = past[1]
		else:
			sim = Sim.new(link.players(), link.seed_)
			link.played = 0
		past = []
		me = sim.fleets[link.fleet(link.you)]
		wish = link.seats[link.you].get("speed", 0)
		Art.nations(link.players())
		names = admirals_of(link)
		if not journal: journal = new_journal(sim, link)
		if sim.tick == 0:
			for o: Dictionary in opening(me): order(o)
	else:
		var other: String = "russia" if config.nation == "usa" else "usa"
		var players := []
		for i: int in config.get("size", 1): players += [{"team": 0, "nation": config.nation}, {"team": 1, "nation": other}]
		if config.get("tutorial", false): players[1].small = true      # Nobody commands it but the Tutorial.
		sim = Sim.new(players, seed_)
		me = sim.fleets[0]
		Art.nations([config])
		if not config.get("tutorial", false):
			for i in range(1, players.size()): admirals.append(Admiral.new(sim, i, config.level, seed_ + i - 1))
		journal = Journal.new(sim, 0, config.level, seed_)
		if config.get("watch", false):      # Nobody commands, and everything is in view.
			admirals.append(Admiral.new(sim, 0, config.level, seed_ + players.size()))
			reveal = true
			journal.watched()
		if config.get("watch", false): sim.order(0, {"t": "air", "scout": 30, "defend": 35})
		else:
			for o: Dictionary in opening(me): sim.order(0, o)
	water = ColorRect.new()
	water.position = -Vector2(2500, 2500)
	water.size = SIZE + Vector2(5000, 5000)
	water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	water.material = ShaderMaterial.new()
	water.material.shader = preload("res://shaders/water.gdshader")
	water.material.set_shader_parameter("size", SIZE)
	var sea := Node2D.new()
	sea.add_child(water)
	add_child(sea)
	foam = Puffs.new().setup(8192)
	add_child(foam)
	blasts = Blasts.new(self)
	add_child(blasts.sea)
	pyro = Pyro.new(self)
	add_child(pyro.exhaust.wakes)
	add_child(pyro.gleam)
	add_child(depths.setup(self))
	floats.draw.connect(func() -> void: Rafts.draw(self, floats))
	add_child(floats)
	zones = Zones.new(self)
	add_child(zones)
	add_child(ground)
	add_child(ships)
	wrecks = Wrecks.new(self)
	pilots = Pilots.new(self)
	smoke = Puffs.new().setup(32768)
	add_child(smoke)
	add_child(pyro.exhaust.trails)
	add_child(pyro.smoke)
	add_child(pyro.blaze)
	low.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(low)
	add_child(blasts.bits)
	add_child(blasts.films)
	add_child(shades)
	clouds = ColorRect.new()
	clouds.position = water.position
	clouds.size = water.size
	clouds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clouds.material = ShaderMaterial.new()
	clouds.material.shader = preload("res://shaders/clouds.gdshader")
	clouds.material.set_shader_parameter("size", water.size)
	clouds.material.set_shader_parameter("corner", water.position)
	add_child(clouds)
	add_child(pyro.exhaust.motors)
	add_child(air)
	for i in 2:
		jets[i].material = Art.material(i)
		jets[i].texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		jets[i].draw.connect(_draw_jets.bind(i))
		add_child(jets[i])
	air.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	shades.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	shades.draw.connect(_draw_shades)
	add_child(pyro.air)
	light = Puffs.new().setup(4096, true)
	add_child(light)
	add_child(over)
	ground.draw.connect(_draw_ground)
	air.draw.connect(_draw_air)
	over.draw.connect(_draw_over)
	add_child(cam)
	cam.position = pos(me.carrier.x, me.carrier.y) + Vector2(400 * me.face, 100)
	cam.zoom = Vector2.ONE * 0.8
	cam.make_current()
	var fx := CanvasLayer.new()
	fx.layer = 1
	screen = ColorRect.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.material = ShaderMaterial.new()
	screen.material.shader = preload("res://shaders/screen.gdshader")
	fx.add_child(screen)
	add_child(fx)
	var top := CanvasLayer.new()
	top.layer = 2
	hud = Hud.new()
	hud.b = self
	peek = Peek.new(self)
	top.add_child(peek)
	top.add_child(hud)
	director = Director.new(self)
	top.add_child(director)
	add_child(top)
	mood = Mood.new().setup(self, config.get("mood", "day" if config.get("first", false) else Mood.pick(seed_)) if not link else Mood.pick(link.seed_))
	light.add_sibling(mood)
	journal.head.mood = mood.kind
	blasts.mood(mood)
	pyro.mood(mood)
	if not link and config.get("first", false): hud.guide = Guide.new(self)
	if not link and not reel and config.get("tutorial", false): hud.guide = Tutorial.new(self)
	if director.watch: director.turn(true)
	Sfx.battle(0.0)
	for s in sim.ships:
		_add_ship(s)
	Sinking.warm(over, cam.position, JET.keys().filter(func(n: String) -> bool: return ResourceLoader.exists("res://assets/jets/%s.glb" % n)))
	if sim.winner >= 0: hud.over = 0.0      # Came back too late.
	var more := sim.fleets.size() > 2
	var with := friends().map(who)
	if sim.tick == 0 and hud.guide is Tutorial: announce("TUTORIAL", "Twelve steps from the first order to a sunken carrier", false, 5.0)
	elif sim.tick == 0: announce("SINK THE ENEMY CARRIER%s" % ("S" if more else ""), "You fight with %s. Your ships have a green ring" % Tally.list(with) if with else "Your scouts are already searching for her", false, 7.0 if with else 5.0)


## The names of all who lead a fleet. Several computers get numbers.
static func admirals_of(m: Match) -> Array:
	var all := range(m.players().size()).map(func(f: int) -> String: return m.called(m.seat_of(f)))
	var n := all.count("Computer")
	for i in range(all.size() - 1, -1, -1):
		if n > 1 and all[i] == "Computer":
			all[i] = "Computer %d" % all.count("Computer")
	return all


## How the player's own fleet starts, see Sfx.start: so many scouts and jets for a strike, all others defend; submarines guard or hunt.
static func opening(f: Sim.Fleet) -> Array:
	var n := f.planes.filter(func(p: Sim.Jet) -> bool: return not p.aew and not p.asw and not p.raid).size()
	if n == 0: return [{"t": "subs", "hunt": Sfx.start.hunt}]
	var scouts := mini(int(Sfx.start.scouts), n)
	var strike := mini(int(Sfx.start.strike), n - scouts)
	var s := roundi(scouts * 100.0 / n)      # Sim._assign_roles() makes jets of it again.
	var k := roundi(strike * 100.0 / n)
	return [{"t": "air", "scout": s, "defend": 100 - s - k}, {"t": "subs", "hunt": Sfx.start.hunt}]


func who(f: Sim.Fleet) -> String:
	return names[f.id] if f.id < names.size() else "Fleet %d" % (f.id + 1)


## The other fleets of this side, also those without a carrier.
func friends() -> Array:
	return sim.fleets.filter(func(f: Sim.Fleet) -> bool: return f != me and f.team == me.team)


func ally(s: Sim.Ship) -> bool:
	return s.fleet != me and s.team == me.team


## There is still something this player can give orders to.
func leads() -> bool:
	return sim.winner < 0 and (me.alive or me.ships.any(func(s: Sim.Ship) -> bool: return s.alive) or me.subs.any(func(s: Sim.Ship) -> bool: return s.alive))


## The ship this player looks from: the carrier, then whatever is left, then the carriers of friends.
func flag() -> Sim.Ship:
	if me.alive: return me.carrier
	for s: Sim.Ship in me.ships + me.subs + friends().map(func(f: Sim.Fleet) -> Sim.Ship: return f.carrier):
		if s.alive: return s
	return me.carrier


## Books the battle into the career, once it has ended. Nothing for battles of two computers and for looks back.
func career() -> Dictionary:
	if reel or config.get("watch", false) or not journal or sim.winner < 0: return {}
	if not link: return Career.award(journal, 0, "tutorial" if config.get("tutorial", false) else str(config.level))
	var enemy := ""
	for i in link.seats.size():
		var st: Dictionary = link.seats[i]
		if st.team == link.seats[link.you].team or st.who == Match.Who.CLOSED: continue
		if st.who == Match.Who.HUMAN: enemy = "human"
		elif enemy != "human" and Match.LEVELS.find(st.level) > Match.LEVELS.find(enemy): enemy = st.level
	return Career.award(journal, link.fleet(link.you), enemy if enemy else "normal")


static func new_journal(sim_: Sim, m: Match) -> Journal:
	var j := Journal.new(sim_, sim_.fleets[m.fleet(m.you)].team, "online", m.seed_)
	j.head.names = admirals_of(m)
	j.head.you = m.fleet(m.you)
	return j


func pos(x: int, y: int) -> Vector2:
	return Vector2(x, y) * K


func at(o, a: float) -> Vector2:
	return Vector2(lerpf(o.px, o.x, a), lerpf(o.py, o.y, a)) * K


func order(o: Dictionary) -> void:
	if linked() and not link.hosting:
		link.order(o)
		return
	sim.order(me.id, o)
	if linked(): return      # With the next turn, see _guests().
	if paused and hud.over < 0.0:      # You can plan in peace and see at once what you ordered.
		sim.order_now()
		_heard()


## A message at the left. One with the same key replaces the older one, the same text again is counted.
func say(text: String, c := Color(0.8, 0.88, 0.9), key := "") -> void:
	var n := 1
	for f: Array in feed:
		if f[3] == (key if key else text) and now - f[2] < Hud.FEED_S:
			n += int(f[4])
			feed.erase(f)
			break
	feed.append([text if key or n == 1 else "%s  x%d" % [text, n], c, now, key if key else text, n])
	if feed.size() > 7:
		feed.pop_front()


## A headline across the screen, with a line below it. While an alarm is shown, anything else goes to the messages.
func announce(text: String, sub: String, bad: bool, secs := 3.5) -> void:
	if banner_t > 0.3 and banner_bad and not bad:
		say("%s%s: %s." % [text.left(1), text.substr(1).to_lower() if not text.begins_with("DEFCON") else text.substr(1), sub], Hud.GOLD)
		return
	banner = text
	banner_sub = sub
	banner_bad = bad
	banner_t = secs


## Where something is, seen from the own carrier.
func bearing(p: Vector2) -> String:
	var d := p - pos(flag().x, flag().y)
	return ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][posmod(roundi(d.angle() / (PI / 4)), 8)]


## A ship in a message. Nobody knows the names of the enemy by heart.
func called(s: Sim.Ship) -> String:
	return s.name if s.fleet == me else "%s's %s" % [who(s.fleet), s.name] if s.team == me.team else "the enemy %s %s" % ["submarine" if s is Sim.Sub else ("carrier" if s.slot < 0 else "ship"), s.name]


## The same for the kill log.
func tagged(s: Sim.Ship) -> String:
	return "%s (%s)" % [s.name, who(s.fleet)] if ally(s) else s.name


## What happens to friends is told, but not in the colour of an alarm.
func tone(s: Sim.Ship, c: Color) -> Color:
	return ALLY if ally(s) else c


static func start(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)


## Own ships with damage. The one that needs the admiral most comes first, and the carrier before all others, because the battle is over without her.
func hurt() -> Array:
	var all := (me.ships + me.subs).filter(func(s: Sim.Ship) -> bool: return s.alive and not s.hull.sound())
	var need := func(s: Sim.Ship) -> int: return (s.hull.trouble() + s.hull.burning() * 10) * (3 if s == me.carrier else 1)
	all.sort_custom(func(x: Sim.Ship, y: Sim.Ship) -> bool: return need.call(x) > need.call(y))
	return all


func _add_ship(s: Sim.Ship) -> void:
	var v := ShipView.new().setup(s, self)
	ships.add_child(v)
	ship_views[s.id] = v


# ---------------------------------------------------------------- every frame

func _heard() -> void:
	journal.take()
	for e: Array in sim.events:
		_event(e)
		director.event(e)
	sim.events.clear()


## Is an order of this kind still on its way to the battle?
func waits(kind: String) -> bool:
	return link.waits(kind) if linked() and not link.hosting else not sim._orders.is_empty()


## Other computers play the same battle. Once it is decided every computer lets it run on for itself.
func linked() -> bool:
	return link != null and sim.winner < 0


func _told_by(from: String, text: String) -> void:
	if from:
		say("%s: %s" % [from, text], Color(1.0, 0.95, 0.7))
		Sfx.play("radio", -8.0)
	else: say(text + ".", Color(0.65, 0.85, 1.0))


## Nobody is there any more. The computer leads all other fleets, and nothing is lost.
func alone(why: String) -> void:
	if not link: return
	if config.get("rated", "") and sim.winner < 0 and not _reported:      # The opponent is gone: a win, unless the opponent says otherwise.
		_reported = true
		Seek.report(config.rated, true)
	link.told.disconnect(_told_by)
	link = null
	Net.leave()
	paused = false
	config = {"nation": me.nation, "level": "normal", "seed": 0}      # For "Fight again".
	for f in sim.fleets:
		if f != me: admirals.append(Admiral.new(sim, f.id, "normal", f.id + 1))
	if sim.winner < 0: announce("YOU SAIL ON ALONE", "%s. The computer takes command of the other fleets" % why, false, 6.0)


## One tick of the battle.
func _step() -> void:
	for a: Admiral in admirals:
		a.step()
	if linked() and link.hosting: link.turn(sim)
	if reel: reel.feed()
	sim.step()
	if link and sim.winner < 0: link.stepped(sim)
	if sim.winner >= 0 and config.get("rated", "") and not _reported:
		_reported = true
		Seek.report(config.rated, sim.winner == me.team)
	_heard()
	_trails()


## The battle together with others: how far it goes in this frame. Gives back the seconds.
func _together(delta: float) -> float:
	if link.error:
		alone(link.error)
		return 0.0
	if not link.on and link.store() == 0 and link.stream.size() >= link.total:      # The host has called it off.
		again.call_deferred()
		return 0.0
	if link.reload:
		link.reload = false
		journal = null      # Nothing of this one is right.
		Loading.open(get_tree())
		set_process(false)
		return 0.0
	speed = link.speed
	var k: float = SPEEDS[speed]
	if link.hosting:
		link.here = true
		paused = link.halt != ""
		if paused:
			if link.idle(sim):
				link.turn(sim, false)
				sim.order_now()
				_heard()
			return 0.0
		# Whoever is missing is replaced by the computer.
		var bots: Array = link.bots().map(link.fleet)
		admirals = admirals.filter(func(a: Admiral) -> bool: return a.f.id in bots)
		for i: int in bots:
			if not admirals.any(func(a: Admiral) -> bool: return a.f.id == i): admirals.append(Admiral.new(sim, i, link.seats[link.seat_of(i)].level, link.seed_ + i))
		_acc += delta * k * Sim.TPS
		return delta * k
	if not link.here and link.stream.size() >= link.total and link.store() < Sim.TPS: link.here = true
	# Orders given during a pause.
	while link.store() > 0 and not link.stream[link.played][0]:
		link.next(sim)
		sim.order_now()
		_heard()
	paused = link.halt != "" and link.store() == 0
	if paused:
		_acc = minf(_acc, 1.0)
		return 0.0
	_acc += delta * k * link.pace(k) * Sim.TPS
	return delta * k


## A guest takes over the turns up to the next step. False if there is none yet.
func _next_turn() -> bool:
	while link.store() > 0:
		if link.next(sim): return true
		sim.order_now()
		_heard()
	return false


func _process(delta: float) -> void:
	if _leaving and (sim.winner >= 0 and Time.get_ticks_msec() - _leaving > 1500 or Time.get_ticks_msec() - _leaving > 6000):
		leave()
		return
	_camera(delta)
	var game := 0.0
	if linked() and delta > 0.0:
		game = _together(delta)
		if not journal: return
	elif not paused and not linked():
		game = delta * SPEEDS[speed]
		if _slow > 0.0:
			_slow -= delta
			game = delta * 0.3
		_acc += game * Sim.TPS
	ticked = _acc >= 1.0
	var steps := 0
	while _acc >= 1.0:
		if linked() and not link.hosting and not _next_turn():
			if link.here: link.starved()
			_acc = 1.0
			break
		_acc -= 1.0
		steps += 1
		_step()
		if steps >= 12:
			_acc = 0.0
	if link: link.over = sim.winner >= 0
	alpha = minf(_acc, 1.0)
	now += game
	for p: Puffs in [foam, smoke, light]:
		p.advance(now)
	blasts.step()
	pyro.step(game)
	for v: ShipView in ship_views.values():
		v.update(game, alpha)
	depths.step(game)
	_jets(game)
	_fall(game)
	_music(delta)
	ears.step(game, delta)
	_water()
	if director.on: _stay = false
	else: _follow()
	director.step(delta)
	peek.step(delta)
	mood.step(delta)
	_screen(delta)
	if target and (not target.alive or not sim.known(target)):
		target = null
		_chosen = false
	aim = aim.filter(func(a: Array) -> bool: return a[0].alive and sim.known(a[0]))
	if not target:
		target = aim[0][0] if aim else best_target()
	if planning and aim.is_empty() and target:
		aim = [[target, 1]]
	if picked and not picked.alive:
		picked = null
	# Whoever the admiral looks at works faster.
	var care := picked.id if picked and picked.fleet == me else -1
	if care != _care:
		_care = care
		order({"t": "care", "ship": care})
	_reports(delta)
	hovered = null
	if not hud.menu and hud.over < 0.0 and hud.on_sea():
		hovered = _ship_at(get_canvas_transform().affine_inverse() * hud.mouse)
	banner_t -= delta
	on_screen = get_canvas_transform().affine_inverse() * Rect2(Vector2(-250, -250), get_viewport_rect().size + Vector2(500, 500))
	for n: Array in _tags:
		n[3] += game
	_tags = _tags.filter(func(n: Array) -> bool: return n[3] < 1.5)
	_decoys(game)
	zones.step()
	if hud.guide: hud.guide.step(delta)
	if not rafts.is_empty() or _rafts > 0:
		floats.queue_redraw()
	_rafts = rafts.size()
	ground.queue_redraw()
	air.queue_redraw()
	shades.queue_redraw()
	jets[0].queue_redraw()
	jets[1].queue_redraw()
	over.queue_redraw()


## The juiciest ship we know about: the carrier if possible, otherwise the closest.
func best_target() -> Sim.Ship:
	var best: Sim.Ship = null
	var bs := INF
	for s in sim.ships:
		if s.team != me.team and sim.known(s):
			var score := pos(s.lx, s.ly).distance_to(pos(flag().x, flag().y)) if me.carrier else 0.0
			if s.slot < 0:
				score -= 1e6
			if score < bs:
				bs = score
				best = s
	return best


func _water() -> void:
	var a := sim.sensors(me.team)
	if reveal:
		a = [SIZE.x / K / 2, SIZE.y / K / 2, 99999 / K, 0, 0]
	if a != _lit:
		_lit = a
		# With many fleets there are more than the shader takes. Those that see nothing that another one doesn't are left out.
		var v: Array[Vector4] = []
		for i in range(0, a.size(), 5):
			var n := Vector4(a[i] * K, a[i + 1] * K, a[i + 2] * K, 0)
			if a.size() > 40 * 5:
				for o in v:
					if o.z >= n.z and Vector2(o.x - n.x, o.y - n.y).length_squared() <= (o.z - n.z + 16.0) * (o.z - n.z + 16.0):
						n.z = 0.0
						break
			if n.z > 0.0: v.append(n)
		v = v.slice(0, 96)
		var n := v.size()
		v.resize(96)
		for m: ShaderMaterial in [water.material, clouds.material]:
			m.set_shader_parameter("sensor_count", n)
			m.set_shader_parameter("sensors", v)
	water.material.set_shader_parameter("now", now)
	clouds.material.set_shader_parameter("now", now)
	clouds.material.set_shader_parameter("eye", cam.get_screen_center_position())
	clouds.material.set_shader_parameter("power", smoothstep(0.15, 0.6, cam.zoom.x) * (1.0 - 0.85 * smoothstep(0.75, 1.5, cam.zoom.x)))      # Close up you are below them.


func _screen(delta: float) -> void:
	var vp := get_viewport_rect().size
	var list: Array[Vector4] = []
	for w: Array in _waves:
		w[1] += delta
		var t: float = w[1] / w[3]
		if t < 1.0 and list.size() < 8:
			var sp: Vector2 = get_canvas_transform() * (w[0] as Vector2) / vp
			list.append(Vector4(sp.x, sp.y, w[2] * cam.zoom.x * sqrt(t) / vp.y, w[4] * (1.0 - t)))
	_waves = _waves.filter(func(w: Array) -> bool: return w[1] < w[3])
	while list.size() < 8:
		list.append(Vector4.ZERO)
	_flash = move_toward(_flash, 0.0, delta * 1.6)
	_danger = move_toward(_danger, (0.55 + 0.3 * sin(now * 5.0)) if inbound > 0 and not director.on else 0.0, delta * 2.0)
	var m: ShaderMaterial = screen.material
	m.set_shader_parameter("waves", list)
	m.set_shader_parameter("aspect", vp.x / vp.y)
	m.set_shader_parameter("flash", _flash)
	m.set_shader_parameter("danger", _danger)
	screen.visible = _danger > 0.0 or _flash > 0.0 or not _waves.is_empty()


func wave(p: Vector2, radius: float, life: float, power: float) -> void:
	_waves.append([p, 0.0, radius, life, power])
	if _waves.size() > 8:
		_waves.pop_front()


func sound(key: String, p: Vector2, volume := 0.0) -> void:
	Sfx.at(key, p, volume)


## Something on board goes off. ring: hard enough to be seen on the water around it.
func explode(p: Vector2, size: float, ring: bool) -> void:
	blasts.bang(p, size * 0.85)
	blasts.spray(p, size * 0.8, int(14 * size), int(5 * size))
	if ring:
		blasts.shock(p, 300 * size, 1.0)
		wave(p, 360 * size, 0.6, 0.0022 + 0.0022 * size)


# ---------------------------------------------------------------- what happened

func _can_see(m: Sim.Missile) -> bool:
	if m.team == me.team or reveal:
		return true
	if m.kind == 0:
		return sim.visible(m)
	if not _seen_msl.has(m.id) or (sim.tick + m.id) % 10 == 0:
		_seen_msl[m.id] = sim._seen_by(me.team, m.x, m.y, 3, 100)
	return _seen_msl[m.id]


## Keeps what happened for the kill log. who and with may be empty.
func _log(kind: String, lost: int, what: String, who: String, with: String, p: Vector2) -> void:
	if not who and not with:
		who = "Enemy fire" if lost == me.team else "Our fire"
	elif lost == me.team and not Data.PLANES.has(who) and not reveal:      # We only know the name of a ship we know about.
		for s in sim.ships:
			if s.name == who and not sim.known(s):
				who = "Unseen ship"
		for s in sim.subs:
			if s.name == who and sim.tick - s.seen > Deep.LOST:
				who = "Unseen submarine"
	if Data.PLANES.has(who):
		who = Data.PLANES[who].name.get_slice(" ", 0)
	if Data.WEAPONS.has(with):
		with = Data.WEAPONS[with].name
	for k in range(kills.size() - 1, maxi(-1, kills.size() - 9), -1):
		var o: Dictionary = kills[k]
		if o.kind == kind and o.lost == lost and o.what == what and o.who == who and o.with == with and now - o.t < 6.0 and kind != "kill":
			o.n += 1
			o.t = now
			return
	kills.append({"t": now, "at": sim.tick, "kind": kind, "lost": lost, "what": what, "who": who, "with": with, "n": 1, "p": p})
	if kills.size() > 600:
		kills.pop_front()


## What goes into the kill log. Also for what happened before this computer came.
func note(e: Array) -> void:
	match e[0]:
		"hit":
			_log("damage", e[1].team, tagged(e[1]), e[5] if e.size() > 5 else "", e[4], pos(e[1].x, e[1].y))
		"burning":
			_log("damage", e[1].team, Data.PLANES[e[1].type].name.get_slice(" ", 0), e[2] if e.size() > 2 else "", e[3] if e.size() > 3 else "", pos(e[1].x, e[1].y))
		"down":
			_log("kill", e[1].team, Data.PLANES[e[1].type].name.get_slice(" ", 0), e[2] if e.size() > 2 else "", e[3] if e.size() > 3 else "", pos(e[1].x, e[1].y))
		"sunk":
			if e[1].slot < 0: last_lost = e[1]
			_log("kill", e[1].team, tagged(e[1]), e[3] if e.size() > 3 else "", e[4] if e.size() > 4 else "", pos(e[1].x, e[1].y))
		"hangar":
			if e[1].team == me.team or reveal or sim.visible(e[1]): _log("kill", e[1].team, Data.PLANES[e[2].type].name.get_slice(" ", 0), "Hangar fire", "", pos(e[1].x, e[1].y))
		"deck":
			var sees: bool = e[1].team == me.team or reveal or sim.visible(e[1])
			if sees and e[3] != "fire":
				_log("damage" if e[3] == "hurt" else "kill", e[1].team, Data.PLANES[e[2].type].name.get_slice(" ", 0) + " on deck", e[4], "" if e[5] == "fire" else e[5], pos(e[1].x, e[1].y))
		"stopped":
			_log("stop", e[1].team, Data.WEAPONS[e[1].type].name, e[2] if e.size() > 2 else "", e[3] if e.size() > 3 else "", pos(e[1].x, e[1].y))


func _event(e: Array) -> void:
	depths.event(e)
	ears.event(e)
	note(e)
	match e[0]:
		"asm":
			var m: Sim.Missile = e[1]
			if e[2] is Sim.Jet:
				_let_go(m, e[2])      # Nothing to hear until the motor lights.
			elif _can_see(m) or sim.visible(e[2]):
				pyro.launch(m, e[2])
				sound(Sfx.LAUNCH[m.type], pos(m.x, m.y), Sfx.BLARE[Sfx.LAUNCH[m.type]])
		"sam":
			var m: Sim.Missile = e[1]
			if _can_see(m):
				pyro.launch(m, e[2])
				sound(Sfx.LAUNCH[m.type], pos(m.x, m.y), -8.5)
		"aam":
			_let_go(e[1], e[2])
		"ciws":
			var s: Sim.Ship = e[1]
			if sees(s):
				pyro.fire_at(s, e[2])
				sound("ciws" if s.fleet.nation == "usa" else "ak", pos(s.x, s.y), -8.0)
		"gun":
			if sees(e[1]):
				var from: ShipView = ship_views.get(e[1].id)
				var to: ShipView = ship_views.get(e[2].id)
				if from and e[2] is Sim.Sub and depths.boats.has(e[2].id):      # A boat that had to come up.
					var o: Depths.Boat = depths.boats[e[2].id]
					var q := depths.spot(o, randf_range(-0.4, 0.4)) if e[5] else o.position + Vector2.from_angle(randf() * TAU) * randf_range(60, 130) * Vector2(1, 0.8)
					_sparks.append(["shell", from.position + from.along(0.3 * signf((o.position - from.position).dot(from.along(0.5)))), q, -e[3] / float(Sim.TPS), e[4] / float(Sim.TPS), null])
				elif from and to:
					var near := signf((to.position - from.position).dot(from.along(0.5)))
					var q := to.position + (to.along(randf_range(-0.35, 0.35)) if e[5] else Vector2.from_angle(randf() * TAU) * randf_range(70, 150) * Vector2(1, 0.8))
					_sparks.append(["shell", from.position + from.along(0.3 * near), q, -e[3] / float(Sim.TPS), e[4] / float(Sim.TPS), to if e[5] else null])
		"guns":
			_burst(e[1], e[2])
		"notched":
			var j: Sim.Jet = e[2]
			if sees(j) and _tags.size() < 12 and cam.zoom.x > 0.4:
				_tags.append([over_sea(j) - Vector2(0, 26), "NOTCHED", Color(0.55, 0.95, 1.0), 0.0])
		"burning":
			var j: Sim.Jet = e[1]
			if sees(j):
				blasts.shot(over_sea(j), 0.8 if j.raid else 0.5, over_sea(j).distance_to(pos(j.x, j.y)))
				_tags.append([over_sea(j) - Vector2(0, 40), ["", "ENGINE OUT, RTB", "LOSING FUEL, RTB", "EMERGENCY, RTB", "CONTROLS HIT, RTB"][j.wound], Color(1.0, 0.6, 0.3), 0.0])
				sound("pop", over_sea(j), -4.0)
		"stopped":
			var m: Sim.Missile = e[1]
			if _can_see(m):
				var p := pos(m.x, m.y) - Vector2(0, height(m))
				var big := 1.0 if m.skim else 1.5
				var way := pos(m.x - m.px, m.y - m.py).normalized()
				blasts.shot(p, 0.5 * big, height(m), way)
				if m.type in ["granit", "kh22", "bazalt"]: blasts.air(p, 0.62, height(m), way)      # As big as a fighter, and still full of fuel.
				pyro.shatter(m)
				sound("pop", p, -7.0)
		"missed":      # It loses the target, shoots past and blows itself up.
			var m: Sim.Missile = e[1]
			if _can_see(m):
				var l: Shot = msl_looks.get(m.id)
				var q := pos(m.x, m.y) - Vector2(0, height(e[2]))
				var from := pos(m.px, m.py) - Vector2(0, l.h if l else height(m))
				var way := (q - from).normalized().rotated(randf_range(0.10, 0.28) * (1 if randf() < 0.5 else -1))
				_sparks.append(["past", from, way * m.speed * K * Sim.TPS, 0.0, randf_range(0.35, 0.6), m.type])
		"flares", "chaff":
			var j: Sim.Jet = e[1]
			if sees(j):
				_drop(j, e[0] == "flares")
		"ship_chaff":
			if sees(e[1]):
				_mortars(e[1])
		"fooled":
			var m: Sim.Missile = e[1]
			if _can_see(m):
				var p := pos(m.x, m.y) - Vector2(0, height(m))
				light.add(p, 90, 0.25, Puffs.GLOW, Color(1, 0.9, 0.7, 0.9))
				pyro.puff(p, 70 if m.kind == 1 else 120, 2.0, Color(0.6, 0.6, 0.6, 0.6), Vector2.ZERO, 0.3, 0.6)
				if m.notched:      # Blows itself up far away.
					return
				if m.kind == 0:
					blasts.column(pos(m.x, m.y), 0.8)
				if _tags.size() < 12 and cam.zoom.x > 0.4:
					_tags.append([p, "DECOYED", Color(0.6, 1.0, 0.85), 0.0])
				sound("pop", p, -14.0)
		"lost":
			if _can_see(e[1]):
				pyro.puff(pos(e[1].x, e[1].y) - Vector2(0, height(e[1])), 48, 1.4, Color(0.55, 0.55, 0.55, 0.5))
		"splash":
			if e[1].kind == 0 and _can_see(e[1]):
				blasts.column(pos(e[1].x, e[1].y), 0.65)
			elif e[1].adrift and _can_see(e[1]):      # Blows itself up: its target is gone.
				pyro.puff(pos(e[1].x, e[1].y) - Vector2(0, height(e[1])), 40, 1.2, Color(0.55, 0.55, 0.55, 0.5))
		"hit":
			_ship_hit(e[1], e[2], e[3], e[4])
		"sunk":
			_ship_sunk(e[1], e[2])
		"now":
			if e[1] == me.id:
				say("Firing now. Whoever is not in reach yet follows.", Color(0.6, 1.0, 0.7))
				Sfx.play("strike", -4.0, 0.0)
		"recall":
			if e[1] == me.id: say("Strike called off.", Color(1, 0.85, 0.5))
		"deck":
			if ship_views.has(e[1].id):
				ship_views[e[1].id].on_deck(e[2], e[3])
			if e[1].fleet == me and e[3] == "fire" and not _told.get("deck", -99.0) > now - 15.0:
				_told["deck"] = now
				say("Jets are burning on deck!", Color(1, 0.5, 0.35))
		"hangar":
			if e[1].fleet == me and not _told.get("hangar", -99.0) > now - 8.0:
				_told["hangar"] = now
				say("Fire in the hangar! Aircraft are burning.", Color(1, 0.5, 0.35))
		"spares":
			if e[1].fleet == me:
				say("New parts for %s." % e[1].name, Color(0.65, 0.85, 1.0))
				Sfx.play("buy", -8.0, 0.0)
		"down":
			_jet_down(e[1])
		"spotted":
			if e[1] == me.team:
				var s: Sim.Ship = e[2]
				_contact_made(s)
				Sfx.play("contact", -6.0, 0.0)
				_last_alert = pos(s.x, s.y)
				hud.ping(_last_alert, Color(1.0, 0.75, 0.3))
		"found":
			if e[1] == me.id and me.stance == Sim.Stance.HUNT:
				say("They have found us. Radars on.", Color(1.0, 0.6, 0.45))
				Sfx.play("radio", -8.0)
		"vampire":
			var to: Sim.Fleet = e[2].target.fleet
			if e[1] == me.team and to != me and leads():
				say("Missiles heading for %s." % who(to), ALLY, "vampire%d" % to.id)
				hud.ping(pos(e[2].x, e[2].y), ALLY)
			elif e[1] == me.team:
				announce("VAMPIRE! VAMPIRE! VAMPIRE!", "Enemy missiles from the %s    V: look there" % bearing(pos(e[2].x, e[2].y)), true, 4.0)
				Sfx.play("vampire", -6.0, 0.0)
				_last_alert = pos(e[2].x, e[2].y)
				hud.ping(_last_alert, Color(1, 0.25, 0.2))
		"strike":
			if e[1] == me.id:
				if e[5] > 0 and e[2] > e[5] and e[3] == e[4]:
					say("Strike ordered: %d missiles from ships and aircraft, all there in %d seconds." % [e[2], (e[4] + Sim.LATE) / Sim.TPS], Color(0.6, 1.0, 0.7))
				elif e[5] > 0:
					say("Missiles away! %d from the ships, first hits in %d seconds." % [e[5], (e[3] + Sim.LATE) / Sim.TPS], Color(0.6, 1.0, 0.7))
				if e[2] > e[5] and not (e[5] > 0 and e[3] == e[4]):
					say("Air strike launching: %d missiles, over the target in %d seconds." % [e[2] - e[5], (e[4] + Sim.LATE) / Sim.TPS], Color(0.6, 1.0, 0.7))
				Sfx.play("strike", -4.0, 0.0)
			elif sim.fleets[e[1]].team == me.team and e[2] >= 8:
				say("%s launches a strike: %d missiles." % [who(sim.fleets[e[1]]), e[2]], ALLY, "strike%d" % e[1])
		"joined":
			var what := "%d aircraft" % e[3]
			if e[3] and e[1] == me.id: say("Your %s in the air go on with %s." % [what, who(sim.fleets[e[2]])], Color(0.65, 0.85, 1.0))
			elif e[3] and e[2] == me.id: say("%s of %s are yours now." % [what, who(sim.fleets[e[1]])], Color(0.65, 0.85, 1.0))
		"bought":
			if e[1] == me.id:
				var had: Array = _bought.get(e[2], [0, -99.0])
				var n: int = int(sim.shop_item(me, e[2]).n) + (int(had[0]) if now - float(had[1]) < Hud.FEED_S else 0)
				_bought[e[2]] = [n, now]
				say("%s%s on the way." % ["%d x " % n if n > 1 else "", Data.label(e[2])], Color(0.65, 0.85, 1.0), "buy" + str(e[2]))
				Sfx.play("buy", -8.0, 0.0)
		"zone":
			var mine: bool = e[2] == me.team
			say("Sea zone %s." % ("secured, more points coming in" if mine else "lost to the enemy"), Color(0.6, 1.0, 0.7) if mine else Color(1, 0.7, 0.45))
			hud.ping(pos(e[1].x, e[1].y), Art.paint(e[2]))
		"defcon":
			announce("DEFCON %d" % e[1], "No more new ships, repairs or air defence missiles" if e[1] == 1 else "Everything speeds up: points, reloading and jets are %d%% faster than at the start" % (sim.heat() - 100), false, 7.0 if e[1] == 1 else 4.5)
			Sfx.play("defcon", -5.0, 0.0)
		"over":
			hud.over = 0.0
			if e.size() > 2:
				var lost: bool = e[1] != me.team
				announce("YOU SURRENDER" if lost else "THE ENEMY SURRENDERS", "The battle is lost" if lost else "The battle is won", lost, 5.0)


## Ships that are found together are told together. The first one, and the carrier, are worth a headline.
func _contact_made(s: Sim.Ship) -> void:
	if now - float(_contact.t) > 5.0:
		_contact = {"t": now, "n": int(_contact.n) + 1, "types": []}
	_contact.types.append(s.type)
	var names := PackedStringArray()
	for t: String in Data.SHIPS:
		var n: int = _contact.types.count(t)
		if n: names.append(("%d x " % n if n > 1 else "") + Data.label(t))
	var where := bearing(pos(s.x, s.y))
	say("Contact in the %s: %s" % [where, ", ".join(names)], Color(1.0, 0.8, 0.4), "contact%d" % _contact.n)
	var big := s.slot < 0
	if big and not _chosen and not planning and (not target or target.slot >= 0): target = s      # The one that counts.
	if now - float(_announced.get(big, -999.0)) < 90.0 or not big and not _announced.is_empty():
		return
	_announced[big] = now
	announce("ENEMY CARRIER FOUND" if big else "ENEMY FOUND", "In the %s    V: look there    T: plan a strike" % where, false, 5.0)


func _ship_hit(s: Sim.Ship, cell: int, from: int, weapon: String) -> void:
	var v: ShipView = ship_views.get(s.id)
	if not v:
		return
	var see: bool = sees(s)
	var p := v.position + v.section(cell, from * 0.05)
	var size: float = {"harpoon": 0.9, "moskit": 1.05, "granit": 1.5}.get(weapon, 1.2)
	v.hit(v.spot(0, -from).normalized() if from else Vector2.DOWN, size * 0.4)
	if not see:
		light.add(p, 320, 0.5, Puffs.GLOW, Color(1, 0.6, 0.3, 0.6))  # A glow on the horizon: something was hit.
		return
	var out := v.spot(0, from).normalized() if from else Vector2.ZERO
	blasts.hit(p, out, size, v, cell, from, clampf(s.hull.fire[cell] / 700.0, 0.0, 1.0))
	wave(p, 360 * size, 0.6, 0.0022 + 0.0022 * size)
	_flash = minf(0.1, _flash + 0.035 * size * clampf(cam.zoom.x, 0.2, 1.0))
	_kick += Vector2.from_angle(randf() * TAU) * 2.5 * size
	sound(Sfx.IMPACT.get(weapon, "hit"), p, 3.0)
	if s.team == me.team:
		_last_alert = p


const SHORT := {"radar": "RADAR", "power": "POWER", "engine": "ENGINES", "sam0": "AIR DEFENCE", "sam1": "AIR DEFENCE", "asm": "LAUNCHERS", "gun": "GUN", "ciws": "CLOSE-IN GUNS", "control": "DAMAGE CONTROL", "cats": "CATAPULTS", "wires": "WIRES", "rudder": "STEERING", "sonar": "SONAR", "tubes": "TORPEDO ROOM", "tanks": "BALLAST TANKS"}


## Looks over the own ships: says what fails and what runs again.
func _reports(delta: float) -> void:
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.5
	for s in me.ships + me.subs:
		var v: Node2D = depths.boats.get(s.id) if s is Sim.Sub else ship_views.get(s.id)
		if not v or not s.alive:
			continue
		var n := 0
		for k: String in SHORT:
			var out := s.hull.works(k) == 0
			if out == v.down.get(k, false):
				continue
			v.down[k] = out
			n += 1
			if n <= 3 and _tags.size() < 14 and cam.zoom.x > 0.3:
				_tags.append([v.position - Vector2(0, v.l * 0.12 + n * 24.0), SHORT[k] + (" OUT" if out else " BACK"), Color(1.0, 0.6, 0.35) if out else Color(0.5, 1.0, 0.65), -0.12 * n])
			if s.slot < 0 and k == "cats":
				say("The flight deck is damaged, nothing can take off." if out else "The flight deck works again.", Color(1, 0.6, 0.4) if out else Color(0.6, 1, 0.7))
		var why := s.hull.reason if s.hull.hopeless > 4 else ""
		if why and _told.get(s.id, "") != why:
			_told[s.id] = why
			say("%s: the crew may abandon ship, %s." % [s.name, why], Color(1, 0.5, 0.35))
			hud.ping(v.position, Color(1, 0.4, 0.3))


func _ship_sunk(s: Sim.Ship, how: int) -> void:
	var v: ShipView = ship_views.get(s.id)
	if v:
		v.shown = 1.0
		v.visible = true
		v.modulate.a = 1.0
		v.sink(how)
	var p := pos(s.x, s.y)
	var mine := s.team == me.team
	var what: String = ["", "The crew of %s abandons ship.", "%s is sinking.", "%s rolls over.", "The magazine of %s explodes!"][how]
	if mine and how == Hull.Fate.ABANDONED and s.hull.reason:
		what = what.trim_suffix(".") + ", " + s.hull.reason + "."
	say(start(what % called(s)), tone(s, Color(1, 0.45, 0.35)) if mine else Color(0.6, 1, 0.65))
	if how == Hull.Fate.EXPLODED:
		blasts.magazine(p, 1.45 if s.slot < 0 else 1.0, v.along(1.0).normalized() if v else Vector2.RIGHT, v.l * 0.42 if v else 80.0)
		wave(p, 900, 1.1, 0.008)
		_flash = maxf(_flash, 0.17)
	else:
		explode(p + (v.section(randi() % s.hull.n) if v else Vector2.ZERO), 1.1, true)
	sound("magazine" if how == Hull.Fate.EXPLODED else "sunk", p, 4.0 if how == Hull.Fate.EXPLODED else (4.0 if s.slot < 0 else -1.0))
	Sfx.play("radio", -9.0)
	hud.ping(p, Color(1, 1, 1))
	if s.slot < 0 and sim.winner < 0: _carrier_lost(s)
	elif s.slot < 0:
		_slow = 3.0
		if director.on: return      # It is there already.
		cam.position = p + Vector2(0, BOTTOM / 2 / cam.zoom.x)
		if cam.zoom.x < 0.9 and not frozen_hud:      # From far away nobody would see the end of her.
			create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).tween_method(func(z: float) -> void:
				cam.zoom = Vector2.ONE * z
				look_at_map(p), cam.zoom.x, 1.0, 1.6)


## One of several carriers is gone, and the battle goes on.
func _carrier_lost(s: Sim.Ship) -> void:
	var left := 0
	for f in sim.fleets: left += int(f.alive and f.team == s.team)
	if s.team != me.team:
		announce("ENEMY CARRIER SUNK", "%s of %s. %d left" % [s.name, who(s.fleet), left], false, 5.0)
	elif s.fleet != me:
		announce("%s HAS LOST THE CARRIER" % who(s.fleet).to_upper(), "%d of your side %s left" % [left, "is" if left == 1 else "are"], false, 5.0)
	else:
		_last_alert = pos(s.x, s.y)
		picked = null
		announce("YOUR CARRIER IS LOST", "You still lead your other ships" if leads() else "The battle is not over: your friends fight on", true, 8.0)
		if linked():      # Nobody has to wait for this player now.
			wish = SPEEDS.size() - 1
			link.ask({"t": "speed", "v": wish})


## how: which way it comes apart, see Wrecks.How. Usually chance decides.
func _jet_down(j: Sim.Jet, how := -1, out := -1.0) -> void:
	if not sees(j):
		return
	var p := over_sea(j)
	wrecks.down(j, how, out)
	sound("fireball", p, -5.0)
	_fight = 8.0


func _fall(delta: float) -> void:
	if delta <= 0.0:
		return
	wrecks.step(delta)
	Rafts.step(self, delta)
	pilots.step(delta)


## Something heavy hits the water: a tall column, spray and rings.
func _splash(p: Vector2, size: float) -> void:
	blasts.column(p, size)
	if size > 0.8:
		wave(p, 170 * size, 0.5, 0.0016 * size)
	sound("splash", p, -6.0 if size > 0.8 else -14.0)


## The gun of a jet: a stream of tracers into the other one.
func _burst(j: Sim.Jet, o: Sim.Jet) -> void:
	if not sees(j):
		return
	var p := over_sea(j)
	var q := over_sea(o)
	pyro.burst(p, q)
	_tags.append([p - Vector2(0, 24), "GUNS GUNS GUNS", Color(1.0, 0.9, 0.4), 0.0])
	sound("m61" if j.fleet.nation == "usa" else "gsh", p, -7.0)


## Where an aircraft is on screen, with its height.
func over_sea(j: Sim.Jet) -> Vector2:
	var v: Array = jet_looks.get(j.id, [])
	return pos(j.x, j.y) - Vector2(0, v[3] if v else 90.0)


func _let_go(m: Sim.Missile, j: Sim.Jet) -> void:
	var v: Array = jet_looks.get(j.id, [])
	var l := _shot(m)
	l.from = v[3] if v else 90.0
	l.h = l.from
	l.was = l.from


## The motor lights: only now it is loud and bright.
func _ignite(m: Sim.Missile) -> void:
	if not _can_see(m):
		return
	var p := pos(m.x, m.y) - Vector2(0, height(m))
	var c: Color = LOOK[m.type][5]
	var big := 2.2 if m.kind == 0 else (1.8 if m.type == "phoenix" else 1.0)
	light.add(p, 70 * big, 0.25, Puffs.GLOW, Color(c, 0.95))
	for k in 3: pyro.puff(p, randf_range(32, 52) * big, randf_range(0.9, 1.7), Color(LOOK[m.type][0], 0.6), Vector2.from_angle(randf() * TAU) * 22.0 * big, 0.22, 1.4)
	if m.kind == 1 and _tags.size() < 12 and cam.zoom.x > 0.45:
		_tags.append([p + Vector2(randf_range(-10, 10), -16), TAGS[m.type], c.lerp(Color.WHITE, 0.35), 0.0])
	if m.kind == 0:
		sound(Sfx.LAUNCH[m.type], p, Sfx.BLARE[Sfx.LAUNCH[m.type]] - 3.0)
	else:
		sound("fox2" if m.ir else ("phoenix" if m.type == "phoenix" else "fox"), p, -13.0)


func _music(delta: float) -> void:
	_fight -= delta
	if inbound > 0 or sim.missiles.size() > 25:
		_fight = maxf(_fight, 5.0)
	heat = move_toward(heat, 1.0 if _fight > 0.0 and not paused else 0.0, delta * (0.5 if _fight > 0.0 else 0.2))
	Sfx.battle(heat)


## How high something flies, in pixels. Only for the eye.
func height(m: Sim.Missile) -> float:
	var l: Shot = msl_looks.get(m.id)
	return lerpf(l.was, l.h, alpha) if l else _plan_height(m, -1.0)


## Where a missile is drawn right now. The smoke follows exactly the same line.
func _msl_at(m: Sim.Missile) -> Vector2:
	var l: Shot = msl_looks.get(m.id)
	return at(m, alpha) - Vector2(0, height(m)) + (l.a0.lerp(l.a1, alpha) if l and l.hop else Vector2.ZERO)


## The height it should have at the end of this tick. from: where it was let go, below zero for a ship.
func _plan_height(m: Sim.Missile, from: float) -> float:
	var t := float(sim.tick - m.lit) / Sim.TPS          # Below zero while it is still falling.
	var top: float = LOOK[m.type][4]
	var h0 := 8.0
	if from >= 0.0:       # Drops away under the wing and then catches itself.
		var deep := 15.0 if m.kind == 1 else 26.0
		var long: float = maxf(0.05, Data.WEAPONS[m.type].get("drop", 0.0))
		h0 = from - (deep * pow(clampf(1.0 + t / long, 0.0, 1.0), 2.0) if t < 0.0 else deep * (1.0 if long > 0.1 else 0.0))
		if t < 0.0:
			return h0
	if m.kind == 1:
		var to := 60.0
		if m.target is Sim.Jet:
			var v: Array = jet_looks.get(m.target.id, [])
			to = v[3] if v else 90.0
		elif m.target:
			to = height(m.target)
		var d := Vector2(m.target.x - m.x, m.target.y - m.y).length() if m.target else 0.0
		var near := clampf(d / m.d0, 0.0, 1.0)
		# Long shots climb first and come down on the target. Shots from close by go straight there.
		var loft := top * clampf((m.d0 - 5.0 * Sim.U) / (7.0 * Sim.U), 0.0, 1.0)
		var way := clampf((d - 2.0 * Sim.U) / maxf(1.0, m.d0 - 2.0 * Sim.U), 0.0, 1.0)
		return lerpf(to, h0, near * near) + loft * sin(PI * pow(1.0 - way, 0.62))
	if m.skim:
		return lerpf(h0, 7.0, smoothstep(0.0, 1.8, t)) if from >= 0.0 else 7.0 + 26.0 * maxf(0.0, sin(minf(t / 1.8, 1.0) * PI))
	# The big ones cruise high and dive at the end.
	var left := Vector2(m.gx - m.x, m.gy - m.y).length() / Sim.U
	return lerpf(h0, lerpf(9.0, top, smoothstep(0.2, 4.5, left)), smoothstep(0.0, 2.0, t))


func _trails() -> void:
	_fx_tick += 1
	depths.trails(_fx_tick)
	pyro.exhaust.tick()
	var tick := sim.tick
	shots.clear()
	for m in sim.missiles:
		var l: Shot = msl_looks.get(m.id)
		if not l:
			l = _shot(m)
			l.h = _plan_height(m, -1.0)
			l.was = l.h
		else:
			l.was = l.h
			# Climbs and dives in a curve, also when it picks a new target.
			var most := maxf(2.5, m.speed * K * 0.8)
			l.climb = lerpf(l.climb, clampf(_plan_height(m, l.from) - l.was, -most, most), 0.3 if tick >= m.lit else 1.0)
			l.h = l.was + l.climb
		shots.append(l)
		if l.from >= 0.0 and tick == maxi(m.lit, m.born + 1):
			_ignite(m)
		l.seen = _can_see(m)
		if not l.seen:
			l.smoke = Vector2.INF
			continue
		# The direction it flies on screen, when it climbs or dives as well.
		var was := Vector2(m.px, m.py) * K - Vector2(0, l.was)
		var is_ := Vector2(m.x, m.y) * K - Vector2(0, l.h)
		if l.hop:
			pyro.rise(l)
			was += l.a0
			is_ += l.a1
		var way := is_ - was
		l.way = way.angle() if way.length_squared() > 1.0 else (-PI / 2 if l.hop and l.up else m.dir * TAU / 1024.0)
		if tick < m.lit: l.smoke = Vector2.INF
		else: pyro.exhaust.missile(l, was, is_)
		if m.kind == 0 and l.from < 0.0 and tick == m.born + int(Exhaust.BOOST * Sim.TPS): pyro.drop(l, is_)
	if msl_looks.size() > shots.size():      # Some are gone.
		for l: Shot in msl_looks.values(): if not l.m.alive: pyro.exhaust.ended(l)
		msl_looks.clear()
		for l in shots:
			msl_looks[l.m.id] = l
		for id: int in _seen_msl.keys():
			if not msl_looks.has(id):
				_seen_msl.erase(id)
	for j in sim.planes:
		var v: Array = jet_looks.get(j.id, [])
		if v.is_empty() or v[2] < 0.3:
			continue
		var p := pos(j.px, j.py) - Vector2(0, v[3])
		var back: Vector2 = Vector2.from_angle(v[0]) * JET[j.type] * 0.45
		if j.wound == Sim.W_.FUEL: pyro.exhaust.streak(j.id * 4, p - back, 22.0, 3.4, Color(0.93, 0.96, 0.98, 0.75), Exhaust.VAPOUR)
		elif j.wound == Sim.W_.ENGINE: pyro.exhaust.streak(j.id * 4, p - back + back.orthogonal() * 0.12, 30.0, 3.0, Color(0.2, 0.2, 0.2, 0.75))
		elif j.wound == Sim.W_.CONTROLS: pyro.exhaust.streak(j.id * 4, p - back, 16.0, 1.6, Color(0.4, 0.4, 0.4, 0.4))
		elif j.wound == Sim.W_.FIRE: pyro.exhaust.streak(j.id * 4, p - back * 0.6, 54.0, 5.0, Color(0.09, 0.085, 0.08, 1.2))
		elif v[3] > 120.0 and not j.type in HELOS and cam.zoom.x > 0.3 and in_sight(p):
			# Vapour trails, only up high.
			var w := clampf((v[3] - 120.0) / 40.0, 0.25, 1.0)
			for side: float in [-1.0, 1.0]:
				pyro.exhaust.streak(j.id * 4 + int(side), p - back * 1.15 + back.orthogonal() * side * 0.17, 11.0 + 5.0 * w, 2.4 + 3.4 * w, Color(1, 1, 1, 0.55 * w), Exhaust.VAPOUR, 0.14)
	for s in sim.ships:
		var v: ShipView = ship_views.get(s.id)
		if not v or not v.visible:
			continue
		var p := pos(s.x, s.y)
		if s.speed > 60 and _fx_tick % 3 == s.id % 3:
			foam.add(p + v.spot(-0.5 * v.l / v.m1, 0) + Vector2(randf_range(-5, 5), randf_range(-5, 5)), v.l * 0.2, 6.5, Puffs.SMOKE, Color(0.74, 0.88, 0.91, 0.42))
			for side: float in [-1.0, 1.0]:
				foam.add(p + v.spot(0.38 * v.l / v.m1, side * 0.05 * v.l / v.m1), 34, 2.6, Puffs.SMOKE, Color(0.88, 0.95, 0.97, 0.5))
		var h := s.hull
		for i in h.n:
			# What the pumps throw overboard.
			if h.water[i] > 2500 and (_fx_tick + i * 7) % 5 == 0 and h.works("power") > 0:
				var side := -1.0 if h.side[i] > 0 else 1.0
				foam.add(p + v.spot((0.46 - 0.92 * (i + 0.5) / h.n) * v.l / v.m1, side * 0.075 * v.l / v.m1), 20, 1.1, Puffs.SMOKE, Color(0.92, 0.98, 1.0, 0.7))
		v.wash()
		if h.flooded() > 20 and _fx_tick % 12 == s.id % 12:     # Oil.
			foam.add(p + Vector2(randf_range(-30, 30), randf_range(-12, 12)), randf_range(70, 120), 9.0, Puffs.SMOKE, Color(0.02, 0.03, 0.04, 0.3))


## How high an aircraft wants to be, in pixels.
func _wanted_height(p: Sim.Jet) -> float:
	var h := 112.0 + (p.id % 5) * 8.0
	match p.type:
		"e2c": h = 185.0
		"ka31": h = 78.0
		"ka27", "sh60": h = 30.0 if p.dip > sim.tick else 36.0      # Low all the time, or it goes up and down with every dip.
		"b52h": h = 178.0
		"tu22m3": h = 160.0
	if p.limp > 0:
		return clampf(float(p.limp - sim.tick) / Sim.TPS * 6.0, 26.0, 90.0)
	if sim.tick < p.notch_until:
		return 24.0             # Into the notch, down to the waves.
	if sim.tick < p.dodge:
		return 64.0
	if p.on_strike and p.asm_n > 0 and not p.raid and p.target and Vector2(p.target.lx - p.x, p.target.ly - p.y).length() < 26.0 * Sim.U:
		return 40.0             # Under the radar.
	if p.st == Sim.P.HOME and p.fleet.carrier and p.fleet.carrier.alive:
		return minf(h, 16.0 + 0.17 * maxf(0.0, at(p, alpha).distance_to(at(p.fleet.carrier, alpha)) - 90.0))
	return h


func _jets(delta: float) -> void:
	var seen := {}
	for p in sim.planes:
		if not p.alive or (p.st != Sim.P.AIR and p.st != Sim.P.HOME):
			continue
		seen[p.id] = true
		var rot := p.dir * TAU / 1024.0
		var v: Array = jet_looks.get(p.id, [])
		if v.is_empty():
			v = [rot, 0.0, 1.0 if p.team == me.team else 0.0, _wanted_height(p), Vector2.ZERO, 0.0, 9.0, 0.0, 0.0, false]
			var deck: Array = deck_spots.get(p.id, [])
			if deck:           # Carries on from exactly where it left the deck.
				v = [Art.seen_dir(deck[1]), 0.0, 1.0 if ship_views.has(p.fleet.carrier.id) and ship_views[p.fleet.carrier.id].visible else 0.0, 20.0, deck[0] - at(p, alpha) + Vector2(0, 20.0), deck[2], 0.0, 0.0, 0.0, false]
				deck_spots.erase(p.id)
			jet_looks[p.id] = v
		v[6] += delta
		var want := _wanted_height(p)
		var was: float = v[3]
		var rate := minf(24.0 + 30.0 * minf(1.0, v[6]) if want > was else 105.0, 8.0 + absf(want - was) * 3.0)
		if p.asw and p.st == Sim.P.AIR and p.limp == 0:      # A helicopter changes its height calmly.
			rate = minf(rate, 3.0 + absf(want - was) * 0.8)
		v[3] = move_toward(v[3], want, delta * rate)
		if not paused and delta > 0.0:
			_attitude(p, v, rot, (v[3] - was) / delta, delta)
			v[0] = lerp_angle(v[0], rot, 0.3 if v[6] > 1.0 else 0.06)
		v[2] = move_toward(v[2], 1.0 if p.team == me.team or reveal or sim.visible(p) else 0.0, 0.06)
		if p.st == Sim.P.HOME:
			deck_spots[p.id] = [_jet_at(p, v), Art.true_dir(v[0]), _jet_size(p, v)]
	for id: int in jet_looks.keys():
		if not seen.has(id):
			jet_looks.erase(id)
	for s in sim.ships:
		if not ship_views.has(s.id):
			_add_ship(s)


## Nose down in a dive, nose up in a climb, wings over in a turn. A fighter that starts to evade up high rolls all the way round on its way down.
func _attitude(p: Sim.Jet, v: Array, rot: float, climb: float, delta: float) -> void:
	var nimble: bool = Data.PLANES[p.type].turn >= 9
	var evading := p.st == Sim.P.AIR and sim.tick < maxi(p.notch_until, p.dodge)
	var lean := rad_to_deg(angle_difference(v[0], rot)) * 9.0
	if nimble and evading and not v[9] and v[3] > 60.0:
		v[8] = 360.0 * (signf(lean) if absf(lean) > 1.0 else (1.0 if p.id % 2 else -1.0))
	v[9] = evading
	var most := 74.0 if nimble and evading else 50.0
	if p.wound == Sim.W_.CONTROLS:      # Hard to keep level.
		lean += 34.0 * sin(now * 2.3 + p.id) + 14.0 * sin(now * 5.1)
	v[1] = lerpf(v[1], clampf(lean, -most, most), 1.0 - exp(-7.5 * delta))
	v[8] = move_toward(v[8], 0.0, delta * (140.0 + 340.0 * sin(PI * clampf(absf(v[8]) / 360.0, 0.0, 1.0))))
	var ahead := maxf(60.0, p.speed * K * Sim.TPS)
	var nose := rad_to_deg(atan2(climb / Art.RISE, ahead))
	v[7] = lerpf(v[7], clampf(nose, -42.0, 42.0), 1.0 - exp(-6.0 * delta))


func _jet_at(p: Sim.Jet, v: Array) -> Vector2:
	return at(p, alpha) - Vector2(0, v[3]) + v[4] * (1.0 - smoothstep(0.0, 1.6, v[6]))


## The higher, the closer to the eye.
func _jet_size(p: Sim.Jet, v: Array) -> float:
	var l: float = JET[p.type] * (0.9 + v[3] * 0.0019)
	return lerpf(v[5], l, smoothstep(0.0, 2.0, v[6])) if v[5] > 0.0 else l


func _jet_pic(p: Sim.Jet) -> String:
	# Tomcats sweep their wings back when they are in a hurry.
	return "f14b_swept" if p.type == "f14b" and p.st == Sim.P.AIR and (sim.tick < p.hot_until or sim.tick < p.dodge) else p.type


func _draw_shades() -> void:
	for p in sim.planes:
		var v: Array = jet_looks.get(p.id, [])
		if v and v[2] > 0.01 and in_sight(Vector2(p.x, p.y) * K):
			Art.draw(shades, _jet_pic(p), _jet_at(p, v) + Vector2(0, v[3]) + Vector2(v[3], v[3] * 0.8) * 0.62, Art.true_dir(v[0]), JET[p.type] * 0.92, Color(0, 0, 0, clampf(0.46 - v[3] * 0.0014, 0.16, 0.42) * v[2]), v[1] - v[8], v[7])
	wrecks.shades(shades)


## Rotors are not part of the picture, they turn. l: how long the helicopter is.
func rotor(ci: CanvasItem, type: String, q: Vector2, l: float, a: float) -> void:
	var blades := 4 if type == "sh60" else 3
	for s: float in [1.0] if type == "sh60" else [1.0, -1.0]:
		var hub := q - Vector2(0, l * 0.14 if type == "sh60" else 9 + 3 * s)
		for i in blades:
			ci.draw_line(hub, hub + Vector2.from_angle(now * 13.0 * s + i * TAU / blades) * Vector2(1, Art.TILT) * l * (0.41 if type == "sh60" else 0.62), Color(0.08, 0.1, 0.11, 0.6 * a), 2.0)


func _draw_jets(team: int) -> void:
	var ci := jets[team]
	wrecks.draw(ci, team)
	for p in sim.planes:
		if p.team != team:
			continue
		var v: Array = jet_looks.get(p.id, [])
		if v.is_empty() or v[2] <= 0.01 or not in_sight(Vector2(p.x, p.y) * K):
			continue
		var q := _jet_at(p, v)
		var l := _jet_size(p, v) * maxf(1.0, 0.42 / cam.zoom.x)
		Art.draw(ci, _jet_pic(p), q, Art.true_dir(v[0]), l, Color(1, 1, 1, v[2]), v[1] - v[8], v[7])
		if p.type in HELOS:
			if p.dip > sim.tick and p.st == Sim.P.AIR and v[2] > 0.3:      # The sonar hangs in the water.
				ci.draw_line(q + Vector2(0, 4), q + Vector2(0, v[3]), Color(0.05, 0.08, 0.09, 0.75 * v[2]), 1.6)
			rotor(ci, p.type, q, l, v[2])
		elif sim.tick < maxi(p.hot_until, p.notch_until) and p.st == Sim.P.AIR and not p.aew:     # Burners.
			var dir := Art.true_dir(v[0])
			var d := Art.point(dir, 0.0, v[7], Vector3(1, 0, 0))
			for side: float in [-1.0, 1.0]:
				pyro.burner(q + Art.point(dir, v[1] - v[8], v[7], Vector3(-0.44, side * 0.045, 0.0)) * l, d, l, v[2], p.id * 0.3 + side)
		pyro.plane(p, v, q, l)


# ---------------------------------------------------------------- flares and chaff

func _drop(j: Sim.Jet, hot: bool) -> void:
	var p := over_sea(j)
	var d := Vector2.from_angle(j.dir * TAU / 1024.0)
	var big := 1.4 if Data.PLANES[j.type].get("raid", false) else 1.0
	var big_one := big > 1.0
	if hot:   # Pairs thrown out to both sides, one after the other.
		for i in 11 if big_one else 5:
			for side: float in [-1.0, 1.0]:
				_sparks.append(["flare", p, d * (95.0 - i * 6) + d.orthogonal() * side * randf_range(150, 190) * big, -i * 0.13, randf_range(1.5, 2.1), randf_range(0.85, 1.1) * big])
		sound("flare", p, -9.0)
	else:
		for i in 9 if big_one else 5:
			_sparks.append(["chaff", p - d * i * 9.0, d * 26.0 + Vector2(randf_range(-9, 9), randf_range(-9, 9)), -i * 0.09, randf_range(1.5, 2.2), big])
		sound("chaff", p, -11.0)


## Rockets from the ship burst into two glittering clouds beside it.
func _mortars(s: Sim.Ship) -> void:
	var v: ShipView = ship_views.get(s.id)
	if not v:
		return
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var to := v.spot((i - 1) * 75.0, side * 150.0) * Vector2(1, 1.1)
			_sparks.append(["mortar", v.position + v.along(0.05 * (i - 1)), to, -i * 0.12, 0.75, 1.0])
	sound("chaff", v.position, -4.0)


func _decoys(delta: float) -> void:
	if delta <= 0.0:
		return
	for f: Array in _sparks:
		var before: float = f[3]
		f[3] += delta
		if f[3] < 0.0:
			continue
		var t: float = f[3] / f[4]
		var step := int(f[3] * 40.0) != int(before * 40.0) or before < 0.0
		match f[0]:
			"flare":
				f[1] += f[2] * delta
				f[2] *= exp(-1.5 * delta)
				f[2].y += 34.0 * delta
				if f.size() == 6: f.append(1000000 + randi() % 1000000000)
				pyro.exhaust.streak(f[6], f[1], 15.0 * f[5], 2.6, Color(0.93, 0.92, 0.9, 0.62))
				pyro.flare(f[1], f[5], t, f[4])
			"chaff":
				f[1] += f[2] * delta
				f[2] = (f[2] as Vector2).lerp(Vector2(15, 9), 1.0 - exp(-2.5 * delta))      # Then it drifts and sinks.
				pyro.chaff(f[1], f[5], t, f[4])
			"scrap":
				var up := maxf(40.0, 60.0 - (f[2] as Vector2).y)
				blasts.bit(f[1] + Vector2(0, 14), f[2] + Vector2(0, up), up, 14.0, 1.9 * f[5], 1.0, 0.5 + 0.5 * f[4])
				f[3] = f[4]
			"past":
				var q: Vector2 = f[1]
				f[1] += f[2] * delta
				f[2] = f[2].rotated(signf(sin(f[4] * 999.0)) * 1.3 * delta)
				var look: Array = LOOK[f[5]]
				pyro.rocket(f, q, f[2], look[1], look[2] * 0.7, Color(look[0], 0.2), 0.0)
				if t >= 1.0:
					blasts.flash(f[1], 90)
					blasts.film("shot_" + "abcd"[randi() % 4], f[1], 80, 0.0, 1.0 if randf() < 0.5 else -1.0, randf_range(-1.3, 1.3), Color(0.45, 0.45, 0.45), 1.3)
			"shell":
				var way: Vector2 = f[2] - f[1]
				if before < 0.0:
					light.add(f[1], 100, 0.14, Puffs.GLOW, Color(1, 0.8, 0.4))
					light.add(f[1] + way.normalized() * 26, 70, 0.12, Puffs.GLOW, Color(1, 0.7, 0.3), Vector2(1.0, 0.3), way.angle())
					for k in 3: pyro.puff(f[1] + way.normalized() * (12 + 9 * k), randf_range(34, 56), randf_range(0.8, 1.7), Color(0.75, 0.72, 0.66, 0.5), way.normalized() * randf_range(20, 90), 0.22, 1.2)
					sound("gun", f[1], -8.0)
				if step:
					var q: Vector2 = f[1] + way * t - Vector2(0, sin(t * PI) * way.length() * 0.12)
					light.add(q, 34, 0.07, Puffs.GLOW, Color(1.0, 0.75, 0.35), Vector2(1.0, 0.16), (way - Vector2(0, cos(t * PI) * PI * way.length() * 0.12)).angle())
				if t >= 1.0:
					if f[5] and is_instance_valid(f[5]):
						blasts.bang(f[2], 0.3)
						blasts.spray(f[2], 0.5, 7, 2)
						f[5].hit(way.normalized(), -0.34)
						sound("pop", f[2], -10.0)
					else:
						blasts.column(f[2], 0.42)
			"asroc":
				var q: Vector2 = _lob(f, t)
				if t < 0.62: pyro.rocket(f, q, q - _lob(f, t - 0.02), 34.0, 3.4, Color(0.95, 0.95, 0.94, 1.1), 34.0)
				if t >= 1.0:
					_splash(f[2], 0.7)
			"fish":
				if t >= 1.0:
					_splash(f[2], 0.4)
			"rocket":
				var way: Vector2 = f[2] - f[1]
				if before < 0.0:
					light.add(f[1], 90, 0.14, Puffs.GLOW, Color(1, 0.8, 0.4))
					for k in 3: pyro.puff(f[1], randf_range(38, 64), randf_range(0.9, 1.9), Color(0.85, 0.85, 0.83, 0.55), -way.normalized().rotated(randf_range(-0.6, 0.6)) * randf_range(20, 110), 0.2, 1.3)
				var high := 40.0 + way.length() * 0.25
				pyro.rocket(f, f[1] + way * t - Vector2(0, sin(t * PI) * high), way - Vector2(0, cos(t * PI) * PI * high), 15.0, 1.5, Color(0.9, 0.9, 0.9, 0.7), 15.0 if t < 0.5 else 0.0)
				if t >= 1.0:
					blasts.column(f[2], 0.6)
					light.add(f[2], 80, 0.15, Puffs.GLOW, Color(0.7, 0.95, 1.0, 0.6))
					sound("pop", f[2], -8.0)
			"mortar":
				var q: Vector2 = f[1] + f[2] * t - Vector2(0, sin(t * PI) * 46.0)
				pyro.rocket(f, q, f[2] - Vector2(0, cos(t * PI) * PI * 46.0), 15.0, 1.6, Color(0.9, 0.9, 0.9, 0.7), 13.0)
				if t >= 1.0:
					light.add(q, 130, 0.25, Puffs.GLOW, Color(0.9, 0.95, 1.0, 0.8))
					for i in 4:
						pyro.puff(q + Vector2(randf_range(-22, 22), randf_range(-18, 18)), randf_range(60, 100), randf_range(1.6, 2.8), Color(0.82, 0.88, 0.92, 0.22), Vector2.ZERO, 0.25, 0.4, 0.5)
					for i in 3:
						_spawn.append(["chaff", q + Vector2(randf_range(-30, 30), randf_range(-24, 24)), Vector2(randf_range(-12, 12), 6), 0.0, 3.0, 2.0])
	_sparks = _sparks.filter(func(f: Array) -> bool: return f[3] < f[4])
	_sparks.append_array(_spawn)
	_spawn.clear()


## The way of a rocket that carries a torpedo: up, over, and the last part hanging from a parachute.
func _lob(f: Array, t: float) -> Vector2:
	var k := minf(t / 0.7, 1.0)
	var high := 150.0
	var p: Vector2 = (f[1] as Vector2).lerp(f[2], k)
	return p - Vector2(0, high * sin(k * PI * 0.62) / sin(PI * 0.62) if t < 0.7 else high * (1.0 - (t - 0.7) / 0.3))


# ---------------------------------------------------------------- drawing on the map

const PIC := Rect2(-32, -32, 64, 64)


## Which picture of it to show in this tick, and of its shadow.
func _face(l: Shot) -> void:
	l.at = sim.tick
	var rest := [0.0]
	l.pic = Art.frame(l.m.type, Art.true_dir(l.way), 0.0, rest)
	l.turn = rest[0]
	l.shade = Art.frame(l.m.type, Art.true_dir(l.m.dir * TAU / 1024.0), 0.0, rest)
	l.shade_turn = rest[0]


func _draw_air() -> void:
	_tp.clear()
	_tc.clear()
	var fits := get_canvas_transform().affine_inverse() * Rect2(Vector2(-80, -80), get_viewport_rect().size + Vector2(160, 160))
	inbound = 0
	inbound_eta = INF
	theirs.clear()
	var leads_ := leads()
	var z := cam.zoom.x
	var far := maxf(1.0, 0.5 / z)
	var sheet: Texture2D = Art.tex.granit       # All missiles are on it.
	var tick := sim.tick
	var deck := low.get_canvas_item()
	RenderingServer.canvas_item_clear(deck)
	for l in shots:
		if not l.seen and not reveal:
			continue
		var m := l.m
		if m.kind == 0 and m.team != me.team:
			var eta := Vector2(m.target.x - m.x, m.target.y - m.y).length() / m.speed / Sim.TPS
			if not m.target.alive and m.target.slot < 0 and sim.winner < 0:
				pass             # Nobody has to fear for a wreck.
			elif m.target.fleet == me or not leads_:
				inbound += 1
				inbound_eta = minf(inbound_eta, eta)
			else:
				var had: Array = theirs.get(m.target.fleet, [0, INF])
				theirs[m.target.fleet] = [had[0] + 1, minf(had[1], eta)]
		var p := Vector2(lerpf(m.px, m.x, alpha), lerpf(m.py, m.y, alpha)) * K
		if not fits.has_point(p) and not peek.rect.has_point(p):
			continue
		if l.at != tick:
			_face(l)
		var h := lerpf(l.was, l.h, alpha)
		var q := p - Vector2(0, h)
		if l.hop: q += l.a0.lerp(l.a1, alpha)
		var long := l.long * far
		var size := Vector2.ONE * l.size * far
		var d := Vector2.from_angle(l.way)
		var on := deck if m.kind == 0 else air.get_canvas_item()
		if m.kind == 0 or h > 60.0:
			RenderingServer.canvas_item_add_set_transform(on, Transform2D(l.shade_turn, size, 0.0, p + Vector2(h, h * 0.8) * 0.62))
			RenderingServer.canvas_item_add_texture_rect_region(on, PIC, sheet.get_rid(), l.shade, Color(0, 0, 0, clampf(0.42 - h * 0.0013, 0.12, 0.38)))
		RenderingServer.canvas_item_add_set_transform(on, Transform2D(l.turn, size, 0.0, q))
		RenderingServer.canvas_item_add_texture_rect_region(on, PIC, sheet.get_rid(), l.pic)
		if on != deck: air.draw_set_transform(Vector2.ZERO)
		if z < 0.42 and m.kind == 0:    # From far away only the colour counts.
			_tri(q + d * long * 0.5, d, long * 0.7, 1.6 / z, Art.paint(m.team))
		if m.led and m.led.alive and z > 0.5 and not director.on and (m.led.team == me.team or reveal):
			# The shooter has to keep its radar on the target.
			air.draw_set_transform(Vector2.ZERO)
			air.draw_dashed_line(over_sea(m.led), q if not m.target is Sim.Jet else over_sea(m.target), Color(l.look[5], 0.16), 1.5, 14.0)
	air.draw_set_transform(Vector2.ZERO)
	for f: Array in _sparks:
		if f[0] == "past" and f[3] >= 0.0:
			Art.draw(air, f[5], f[1], Art.true_dir(f[2].angle()), MSL_PX[f[5]])
		elif f[0] == "asroc" and f[3] >= 0.0:
			var t: float = f[3] / f[4]
			var q := _lob(f, t)
			if t < 0.7:
				Art.draw(air, "sm2", q, Art.true_dir((_lob(f, t + 0.02) - q).angle()), 30.0)
			else:
				Art.draw(air, f[5], q, PI / 2, 22.0)
				air.draw_line(q - Vector2(0, 8), q - Vector2(7, 24), Color(1, 1, 1, 0.5), 1.0)
				air.draw_line(q - Vector2(0, 8), q - Vector2(-7, 24), Color(1, 1, 1, 0.5), 1.0)
				air.draw_circle(q - Vector2(0, 26), 10.0, Color(0.95, 0.96, 0.97))
				air.draw_circle(q - Vector2(0, 23), 8.0, Color(0.8, 0.84, 0.86))
		elif f[0] == "fish" and f[3] >= 0.0:
			var t: float = f[3] / f[4]
			Art.draw(air, "mk46" if f[5] == "umgt" else f[5], (f[1] as Vector2).lerp(f[2], t * t), PI / 2 * t, 24.0)
	pyro.draw(air)
	pilots.draw(air)
	if _tp:
		RenderingServer.canvas_item_add_triangle_array(air.get_canvas_item(), PackedInt32Array(), _tp, _tc)


## Collects triangles, so a thousand flames are one draw call.
func _tri(p: Vector2, d: Vector2, long: float, wide: float, c: Color) -> void:
	var o := d.orthogonal() * wide
	_tp.append(p + o)
	_tp.append(p - o)
	_tp.append(p - d * long)
	_tc.append(c)
	_tc.append(c)
	_tc.append(Color(c, 0.1))


func _draw_ground() -> void:
	var z1 := 1.0 / cam.zoom.x
	# Own ships among those of friends.
	if sim.fleets.size() > 2 and cam.zoom.x >= 0.42:
		for s in me.ships:
			var v: ShipView = ship_views.get(s.id)
			if v and s.alive:
				ground.draw_set_transform(v.position, Art.seen_dir(v.heading), Vector2(1.0, 0.36))
				ground.draw_arc(Vector2.ZERO, v.l * 0.56, 0, TAU, 48, Color(0.4, 1.0, 0.62, 0.55), 4.0 * z1)
		ground.draw_set_transform(Vector2.ZERO)
	# The fleet marker.
	if leads() and me.stance != Sim.Stance.BACK and not director.on:
		var p := pos(me.mx, me.my)
		var here := at(flag(), alpha)
		if p.distance_to(here) > 150:
			ground.draw_dashed_line(here, p, Color(0.5, 1.0, 0.75, 0.35), 2.5 * z1, 18 * z1)
			ground.draw_arc(p, 40 + 5 * sin(now * 3.0), 0, TAU, 32, Color(0.5, 1.0, 0.75, 0.8), 3.0 * z1)
			ground.draw_line(p - Vector2(0, 70), p, Color(0.5, 1.0, 0.75, 0.9), 3.0 * z1)
			ground.draw_colored_polygon(PackedVector2Array([p - Vector2(0, 70), p - Vector2(-44, 57), p - Vector2(0, 44)]), Color(0.5, 1.0, 0.75, 0.9))
	# Where enemies were last seen.
	for s in sim.ships:
		if s.team != me.team and sim.known(s) and not sim.visible(s) and not reveal:
			var p := pos(s.lx, s.ly)
			var fade := 1.0 - float(sim.tick - s.seen) / Sim.CONTACT
			var c := Art.paint(s.team).lightened(0.35)
			ground.draw_set_transform(p, 0.0)
			ground.draw_arc(Vector2.ZERO, 60 + 190 * (1.0 - fade), 0, TAU, 40, Color(c, 0.22 + 0.3 * fade), 2.0 * z1)
			Shapes._outline(ground, Data.SHIPS[s.type].size * PX * BIG, Shapes.hull(s.type), Color(c, 0.3 + 0.5 * fade), 2.0 * z1)
			ground.draw_set_transform(Vector2.ZERO)


func _text(ci: CanvasItem, p: Vector2, text: String, size: float, c: Color) -> void:
	var f := Hud.BOLD
	var k := maxf(1.0, 1.0 / cam.zoom.x)      # Never smaller on the screen than it says.
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	ci.draw_set_transform(p, 0.0, Vector2.ONE * size / 24.0 * k)
	ci.draw_string_outline(f, Vector2(-w / 2, 8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 5, Color(0, 0.04, 0.07, c.a * 0.8))
	ci.draw_string(f, Vector2(-w / 2, 8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, c)
	ci.draw_set_transform(Vector2.ZERO)


## The same, but not under the panels and the headline and not through other writing. Looks for room further down if it may, otherwise it is left out.
func label(p: Vector2, text: String, size: float, c: Color, moves := true) -> void:
	size = maxf(size, Hud.LOW)
	var px := size * maxf(1.0, cam.zoom.x)
	var q := get_canvas_transform() * p
	var w := Hud.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x * px / 24.0
	for i in 4 if moves else 1:
		var r := Rect2(q.x - w / 2 - 3, q.y - px * 0.55 + i * px * 1.15, w + 6, px * 1.1)
		if _taken.any(func(o: Rect2) -> bool: return o.intersects(r)): continue
		_taken.append(r)
		_text(over, p + Vector2(0, i * px * 1.15 / cam.zoom.x), text, size, c)
		return


## A name under everything we can see. Where many of a kind are close together they share one.
func _names() -> void:
	var view := get_canvas_transform()
	var screen_ := get_viewport_rect().grow(40)
	screen_.size.y -= BOTTOM
	var spots := {}
	var add := func(p: Vector2, text: String, team: int, size: float, wide: float) -> void:
		var q := view * p
		if not screen_.has_point(q):
			return
		var k := [text, team, int(q.x / wide), int(q.y / 34.0)]
		if spots.has(k):
			spots[k][0] += q
			spots[k][1] += 1
		else:
			spots[k] = [q, 1, text, team, size]
	for v: ShipView in ship_views.values():
		if v.dying < 0.0 and v.shown > 0.5:
			add.call(v.position + Vector2(0, v.l * 0.11 + 26), tagged(v.s), v.s.team, 17.0, 30.0)
			if cam.zoom.x > 0.4:
				add.call(v.position + Vector2(0, v.l * 0.11 + 26 + 16 / cam.zoom.x), Data.SHIPS[v.s.type].name, v.s.team, 14.0, 30.0)
	for o: Depths.Boat in depths.boats.values():
		if o.lost < 0.0 and o.shown > 0.5:
			add.call(o.position + Vector2(0, o.l * 0.1 + (40 if o.s.team != me.team else 14)), o.s.name if o.s.team == me.team or reveal else Data.label(o.s.type), o.s.team, 16.0, 30.0)
	for t in sim.torps:
		if depths.shows(t):
			add.call(at(t, alpha) + Vector2(0, 20), Data.WEAPONS[t.type].name, t.team, 14.0, 130.0)
	for p in sim.planes:
		var v: Array = jet_looks.get(p.id, [])
		if v and v[2] > 0.5:
			add.call(_jet_at(p, v) + Vector2(0, JET[p.type] * 0.42 + 8), Data.PLANES[p.type].name.get_slice(" ", 0), p.team, 14.0, 90.0)
	for l in shots:
		if l.seen or reveal:
			add.call(at(l.m, alpha) + Vector2(0, 16 - height(l.m)), Data.WEAPONS[l.m.type].name, l.m.team, 14.0, 130.0)
	var rows := {}
	over.draw_set_transform_matrix(view.affine_inverse())
	for s: Array in spots.values():
		var q: Vector2 = s[0] / s[1]
		var text: String = s[2] if s[1] == 1 else "%s x%d" % [s[2], s[1]]
		var w := Hud.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(s[4])).x
		# Moves down until nothing else is written there.
		for i in 5:
			var free := true
			for x in range(int((q.x - w / 2) / 24.0), int((q.x + w / 2) / 24.0) + 1):
				if rows.has(Vector2i(x, int(q.y / 17.0))): free = false
			if free: break
			q.y += 17.0
		for x in range(int((q.x - w / 2) / 24.0), int((q.x + w / 2) / 24.0) + 1):
			rows[Vector2i(x, int(q.y / 17.0))] = true
		var box := Rect2(q.x - w / 2, q.y - s[4], w, s[4] * 1.2)
		if hud.covers.any(func(o: Rect2) -> bool: return o.intersects(box)): continue
		_taken.append(box)
		var c: Color = Art.paint(s[3]).lightened(0.5)
		over.draw_string_outline(Hud.BOLD, q - Vector2(w / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(s[4]), 4, Color(0, 0.04, 0.07, 0.85))
		over.draw_string(Hud.BOLD, q - Vector2(w / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(s[4]), c)
	over.draw_set_transform(Vector2.ZERO)


func _named() -> bool:
	return names_held or Sfx.level.names > 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		names_held = false        # Alt-Tab.


func _draw_over() -> void:
	var z1 := 1.0 / cam.zoom.x
	_taken = hud.covers.duplicate()
	if _named():
		_names()
	for v: ShipView in ship_views.values():
		if v.dying >= 0.0 or v.shown < 0.5:
			continue
		var s := v.s
		var p := v.position
		var mine := s.team == me.team
		if cam.zoom.x < 0.42:
			# Seen from far away every ship becomes a symbol.
			var r := (15.0 if s.slot < 0 else 10.0) * z1
			var c: Color = Art.paint(s.team)
			if ally(s):      # A ring for friends, filled for the own ships.
				over.draw_circle(p, r, Color(c.darkened(0.7), 0.8))
				over.draw_arc(p, r * 0.88, 0, TAU, 24, c.lightened(0.15), r * 0.28)
			elif mine:
				over.draw_circle(p, r, Color(c, 0.85))
			else:
				over.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r * 1.3), p + Vector2(r * 1.3, 0), p + Vector2(0, r * 1.3), p + Vector2(-r * 1.3, 0)]), Color(c, 0.9))
			if s.slot < 0:
				over.draw_line(p - Vector2(r * .6, 0), p + Vector2(r * .6, 0), Color.WHITE, 3 * z1)
		if s.slot < 0 and ally(s) and not _named(): label(p + Vector2(0, maxf(v.l * 0.16 + 30, 30 * z1)), who(s.fleet).to_upper(), 17, Color(ALLY, 0.9))
		if s.fleet == me and not s.hull.sound() and s != picked and not director.on:
			var blink := 0.55 + 0.45 * sin(now * 6.0)
			label(p + Vector2(0, maxf(v.l * 0.16 + 30, 28 * z1)), "NEEDS HELP" if s.hull.trouble() > 30 else "DAMAGED", 16, Color(1, 0.55, 0.35, blink) if s.hull.trouble() > 30 else Color(1, 0.8, 0.4, 0.9))
		if s == picked:
			over.draw_arc(p, v.l * 0.55, 0, TAU, 48, Color(0.4, 1, 0.6, 0.8), 2.5 * z1)
	if not director.on: depths.over(over)
	if planning:
		for a: Array in aim:
			if a[0] != target or aim.size() > 1:
				var o: Sim.Ship = a[0]
				var q := at(o, alpha) if sim.visible(o) or reveal else pos(o.lx, o.ly)
				var l: float = Data.SHIPS[o.type].size * PX * BIG * 0.62
				over.draw_arc(q, l, 0, TAU, 40, Color(AIM, 0.9), 2.5 * z1)
				label(q + Vector2(0, l + 24 * maxf(1.0, z1)), "%d missiles" % hud.salvo.get("given", {}).get(o.id, 0), 18, Color(1, 0.8, 0.45))
	if target and not director.on:
		var p := at(target, alpha) if sim.visible(target) or reveal else pos(target.lx, target.ly)
		var r: float = Data.SHIPS[target.type].size * PX * BIG * 0.58 + 6 * sin(now * 4.0)
		for i in 4:
			over.draw_arc(p, r, i * PI / 2 + now * 0.4, i * PI / 2 + 0.9 + now * 0.4, 12, Color(AIM, 0.95), 4.0 * z1)
		label(p - Vector2(0, r + 18 * maxf(1.0, z1)), target.name, 18, Art.paint(target.team).lightened(0.55))
	if hovered and not director.on:
		var o: Node2D = depths.boats.get(hovered.id) if hovered is Sim.Sub else ship_views.get(hovered.id)
		var mine := hovered.team == me.team
		var q := o.position if mine or sim.visible(hovered) or reveal else pos(hovered.lx, hovered.ly)
		var r: float = maxf(Data.SHIPS[hovered.type].size * PX * BIG * 0.55, 18 * z1)
		if hovered != picked: over.draw_arc(q, r, 0, TAU, 48, Color(1, 1, 1, 0.55), 2.0 * z1)
		if hovered.fleet != me and hovered != target: label(q - Vector2(0, r + 18 * maxf(1.0, z1)), tagged(hovered), 18, Art.paint(hovered.team).lightened(0.55))
	for i in range(_tags.size() - 1, -1, -1):      # The latest first: where there is no room the older ones have to go.
		var n: Array = _tags[i]
		if n[3] >= 0.0: label(n[0] - Vector2(0, 26 * n[3]), n[1], 15, Color(n[2], minf(1.0, (1.5 - n[3]) * 2.0)), false)


# ---------------------------------------------------------------- the player

func _camera(delta: float) -> void:
	_kick = _kick.lerp(Vector2.ZERO, minf(1.0, delta * 9.0))
	cam.offset = _kick * Sfx.level.shake * 2.0
	if frozen_hud or hud.talking():
		return
	var d := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	if d != Vector2.ZERO: director.touched()
	if d == Vector2.ZERO and not _drag and not director.on and not test and get_window().has_focus():
		var m := get_viewport().get_mouse_position()
		var vp := get_viewport_rect().size
		if Rect2(Vector2.ZERO, vp).has_point(m):
			d = Vector2(float(m.x > vp.x - 4) - float(m.x < 4), float(m.y > vp.y - 4) - float(m.y < 4))
	cam.position += d * 1300.0 * delta / cam.zoom.x
	_clamp_cam()


## Otherwise the fleet sails out of the picture. Looking anywhere else ends it, F starts it again.
func _follow() -> void:
	if not me.carrier or frozen_hud and not hud.guide: return      # The lab has its own camera.
	var c := at(me.carrier, alpha)
	if _cam_was != Vector2.INF and cam.position != _cam_was: _stay = cam.zoom.x != _zoom_was and in_view(c)      # Zooming does not count.
	if cam.position.distance_to(c + Vector2(0, BOTTOM / 2 / cam.zoom.x)) < 12.0: _stay = true      # F was pressed.
	if _stay and _cam_was != Vector2.INF and me.alive and cam.zoom.x > 0.3:      # Not while the whole map is shown.
		cam.position += c - _carrier_was
		_clamp_cam()
	_carrier_was = c
	_cam_was = cam.position
	_zoom_was = cam.zoom.x


func in_view(p: Vector2) -> bool:
	var q := (p - cam.position) * cam.zoom.x + hud.size / 2.0
	return Rect2(0, 0, hud.size.x, hud.size.y - BOTTOM).has_point(q)


func _clamp_cam() -> void:
	cam.position = cam.position.clamp(Vector2.ZERO, SIZE + Vector2(0, BOTTOM / cam.zoom.x))


func look_at_map(p: Vector2) -> void:
	cam.position = p + Vector2(0, BOTTOM / 2 / cam.zoom.x)
	_clamp_cam()


func _unhandled_input(e: InputEvent) -> void:
	if frozen_hud:
		return
	if director.input(e): return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_MIDDLE:
			_drag = e.pressed
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var before := get_global_mouse_position()
			cam.zoom = Vector2.ONE * clampf(cam.zoom.x * (1.15 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1 / 1.15), 0.19, 1.8)
			cam.force_update_scroll()
			cam.position += before - get_global_mouse_position()
		elif e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
			set_marker(get_canvas_transform().affine_inverse() * e.position)
		elif e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_grab = e.position
			_panning = false
			_click(get_canvas_transform().affine_inverse() * e.position)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			_grab = Vector2.INF
	elif e is InputEventMouseMotion and _drag:
		cam.position -= e.relative / cam.zoom.x
	elif e is InputEventMouseMotion and _grab != Vector2.INF and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if not _panning and e.position.distance_to(_grab) > Touch.STILL: _panning = true
		if _panning:
			cam.position -= e.relative / cam.zoom.x
			_clamp_cam()
			director.touched()
	elif e is InputEventKey and e.keycode == KEY_ALT:
		if e.echo:
			return
		names_held = e.pressed
		if e.pressed:
			var t := Time.get_ticks_msec() / 1000.0
			if t - _alt_at < 0.35:
				Sfx.set_level("names", 1.0 - Sfx.level.names)
				Sfx.save()
				say("Nameplates stay on." if Sfx.level.names > 0.0 else "Nameplates only while you hold Alt.")
				_alt_at = -9.0
			else:
				_alt_at = t
	elif e is InputEventKey and e.pressed and not e.echo:
		_key(e.physical_keycode)


func set_marker(p: Vector2) -> void:
	if leads():
		order({"t": "marker", "x": int(p.x / K), "y": int(p.y / K)})
		foam.add(p, 190, 0.8, Puffs.RING, Color(0.5, 1, 0.75, 1))
		Sfx.play("click", -4.0, 0.0)


## The ship at this place that a click would mean.
func _ship_at(p: Vector2) -> Sim.Ship:
	var best: Sim.Ship = null
	var bd := 130.0 * maxf(1.0, 0.5 / cam.zoom.x)
	for s in sim.ships:
		var q := pos(s.x, s.y)
		if s.team != me.team and not sim.visible(s):
			if not sim.known(s):
				continue
			q = pos(s.lx, s.ly)
		if q.distance_to(p) < bd:
			bd = q.distance_to(p)
			best = s
	for s in sim.subs:
		if s.team == me.team and pos(s.x, s.y).distance_to(p) < bd:
			bd = pos(s.x, s.y).distance_to(p)
			best = s
	return best


func _click(p: Vector2) -> void:
	var best := _ship_at(p)
	if best and best.team != me.team:
		aim_at(best)
		aimed = Time.get_ticks_msec() / 1000.0
		Sfx.play("contact", -10.0, 0.0)
	else:
		picked = best if best and not ally(best) else null
		if best and ally(best): say("%s is led by %s." % [best.name, who(best.fleet)], ALLY, "theirs")
		if picked:
			planning = false
			Sfx.play("click", -4.0, 0.0)


## A click on an enemy: opens the planner with it, or adds it to the targets, or takes it off again.
func aim_at(s: Sim.Ship) -> void:
	if not planning:
		aim = [[s, 1]]
		plan(true)
	elif aim.any(func(a: Array) -> bool: return a[0] == s):
		if aim.size() > 1:
			aim = aim.filter(func(a: Array) -> bool: return a[0] != s)
	elif aim.size() < 6:
		aim.append([s, 1])
	target = aim[0][0]
	_chosen = true


func plan(on: bool) -> void:
	planning = on and (target != null or not aim.is_empty())
	if planning:
		picked = null
		if aim.is_empty():
			aim = [[target, 1]]


func fire_plan() -> void:
	var p := sim.plan_salvo(me, aim, fire, together, escort)
	if p.n == 0:
		Sfx.play("deny", -6.0, 0.0)
		return
	order({"t": "salvo", "aim": aim.map(func(a: Array) -> Array: return [a[0].id, a[1]]), "fire": fire.duplicate(), "together": together, "escort": escort})
	planning = false
	fire.clear()


## Q, E, R and the three buttons in STRIKE: a plan with that share of every missile that reaches the target.
## Nothing is fired: R again or EXECUTE PLAN carries it out, see fire_plan().
func strike(pct: int) -> void:
	if not target or not leads() or sim.plan_strike(me, target, pct).n == 0:
		Sfx.play("deny", -6.0, 0.0)
		return
	if not planning or aim.is_empty(): aim = [[target, 1]]
	planning = true
	picked = null
	fire.clear()
	if pct < 100:
		for g: Dictionary in sim.shooters(me, aim):
			if g.n > 0: fire[g.key] = mini(g.n, ceili(g.n * pct / 100.0 / g.per) * g.per)
	hud._replan()


## What the submarines do.
func hunt(on: bool) -> void:
	if me.subs.is_empty() or on == me.hunt:
		return
	order({"t": "subs", "hunt": on})
	say("Submarines: go and hunt." if on else "Submarines: guard the fleet.", Color(0.6, 1.0, 0.9))
	Sfx.play("ping", -10.0, 0.0)


## Why something can't be bought right now, in words that say what to do about it.
func why_not(id: String) -> String:
	var why := sim.cant_buy(me, id)
	match why:
		"Not enough points": return "%s costs %d points, you have %d" % [Data.label(id), sim.shop_item(me, id).cost, me.points / 1000]
		"Formation full": return "%d escorts are the most" % Data.MAX_ESCORTS
		"Bombers waiting": return "%d bombers are the most. Send them on a strike first" % Data.MAX_BOMBERS
		"Helicopter pads full": return "%d helicopters are the most" % Data.MAX_HELOS
		"Deck full": return "The flight deck is full"
	return why


func buy(id: String) -> void:
	if sim.cant_buy(me, id) == "":
		order({"t": "buy", "item": id})
	else:
		say(why_not(id) + ".", Color(1, 0.7, 0.5), "cant")
		Sfx.play("deny", -6.0, 0.0)


## Is this place drawn anywhere?
func in_sight(p: Vector2) -> bool:
	return on_screen.has_point(p) or peek.rect.has_point(p)


## Everybody on this side can see it, or everything is in view.
func sees(o: Object) -> bool:
	return reveal or o.team == me.team or sim.visible(o)


func _key(k: int) -> void:
	if director.watch and not k in [KEY_SPACE, KEY_TAB, KEY_ESCAPE, KEY_F11, KEY_ALT]: return
	match k:
		KEY_SPACE:
			if linked():
				if link.lost_at: alone("The connection is lost")
				else: link.ask({"t": "pause", "on": link.halt == ""})
			elif hud.over < 0.0: paused = not paused
		KEY_TAB: faster()
		KEY_ENTER, KEY_KP_ENTER:
			if link: hud.talk()
		KEY_Z: order({"t": "stance", "v": 0})
		KEY_X: order({"t": "stance", "v": 1})
		KEY_C: order({"t": "stance", "v": 2})
		KEY_Q: strike(25)
		KEY_E: strike(50)
		KEY_R:      # Plan everything, then carry it out. FIRE NOW has no key: one R too many would spoil the wave.
			if planning: fire_plan()
			elif not hud.holding(): strike(100)
		KEY_T: plan(not planning)
		KEY_G: hunt(not me.hunt)
		KEY_U, KEY_I, KEY_O, KEY_P: hud.command.preset([KEY_U, KEY_I, KEY_O, KEY_P].find(k))
		KEY_K: director.turn(not director.on and sim.winner < 0)
		KEY_L: hud.log_open = not hud.log_open
		KEY_F: watch()
		KEY_H:
			var all := hurt()
			if all:            # Pressed again: the next one.
				picked = all[(all.find(picked) + 1) % all.size()]
				planning = false
				look_at_map(pos(picked.x, picked.y))
			else:
				say("None of your ships is damaged.", Color(0.6, 1.0, 0.7))
		KEY_V:
			if _last_alert != Vector2.ZERO: look_at_map(_last_alert)
		KEY_M: cam.zoom = Vector2.ONE * (0.2 if cam.zoom.x > 0.3 else 0.8); look_at_map(SIZE / 2 if cam.zoom.x < 0.3 else get_global_mouse_position())
		KEY_F11: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
		KEY_ESCAPE:
			if director.watch: leave()
			elif director.on: director.turn(false)
			elif hud.over >= 0.0: hud.result()
			elif planning and not hud.menu: planning = false
			else:
				hud.menu = not hud.menu
				if not linked(): paused = hud.menu
		_:
			if k >= KEY_1 and k < KEY_1 + Data.NATIONS[me.nation].shop.size():
				buy(Data.NATIONS[me.nation].shop[k - KEY_1].id)


## Looks at the own carrier. Without one: at what is left, and pressed again at the next friend.
func watch(f: Sim.Fleet = null) -> void:
	var all := [flag()] if me.alive or f else ([flag()] if leads() else []) + friends().filter(func(o: Sim.Fleet) -> bool: return o.alive).map(func(o: Sim.Fleet) -> Sim.Ship: return o.carrier)
	if all.is_empty(): return
	_watched = posmod(_watched + 1, all.size())
	var s: Sim.Ship = f.carrier if f else all[_watched]
	look_at_map(pos(s.x, s.y))


## The next speed. With others it is only a wish, and the slowest wish counts.
func faster() -> void:
	if linked():
		wish = (wish + 1) % SPEEDS.size()
		link.ask({"t": "speed", "v": wish})
	else: speed = (speed + 1) % SPEEDS.size()


## Also when the window is closed in the middle of a battle.
func _exit_tree() -> void:
	if not journal:      # It is played again from the beginning, see _together().
		sim.dispose()
		return
	journal.finish()
	journal.save()


## Leaving a quick match gives it up: first the surrender has to be in the battle, see _process().
func leave() -> void:
	if config.get("duel", false) and link and sim.winner < 0 and leads() and not _leaving:
		surrender()
		_leaving = Time.get_ticks_msec()
		return
	journal.finish()
	sim.dispose()
	Net.leave()
	get_tree().change_scene_to_file("res://game/menu.tscn")


## Gives the battle up: the enemy wins. With friends on the same side it is their battle now.
func surrender() -> void:
	if sim.winner >= 0 or not leads(): return
	order({"t": "surrender"})
	hud.menu = false
	paused = false


## With others: back to the lobby. After a quick match: the next one.
func again() -> void:
	if config.get("duel", false):
		leave()
		Seek.search()
		return
	journal.finish()
	if link and Net.link:
		if link.hosting: link.stop()
		else: link.give_up()
		sim.dispose()
		get_tree().change_scene_to_file("res://game/menu.tscn")
		return
	sim.dispose()
	get_tree().reload_current_scene()
