class_name Tutorial
extends Guide
## The tutorial mission (Battle.config.tutorial): one step after the other, each waits until the player has done it.
## The enemy is a small fleet without a computer admiral. Only this script gives it orders, and they go through Sim.order()
## like any other, so the journal and "Best moments" play the battle again exactly.

enum T { HELLO, LOOK, SAIL, SPEED, AIR, FIND, DEFEND, REPAIR, BUY, STRIKE, WATCH, WIN }
const TITLES := ["WELCOME", "LOOK AROUND", "SAIL", "TIME", "AIR", "FIND", "DEFEND", "REPAIR", "REINFORCE", "STRIKE", "WATCH", "WIN"]
const WIDE := 860.0
const HIGH := 116.0
const MIDDLE := 0                   ## The sea zone in the middle, see Sim.ZONES.
const SHOOT_PCT := 35               ## How much of its missiles the enemy fires with.
const WAIT_SHOT := 45.0             ## Seconds the enemy may need to find us before DEFEND is skipped.

var at: int = T.HELLO
var _since := 0.0                   ## Seconds in this step.
var _off := false
var _cam0 := Vector2.ZERO
var _zoom0 := 1.0
var _shot := false                  ## The enemy has fired back.
var _saw := false                   ## Its missiles were in the air.
var _quiet := 0.0                   ## Seconds since the last of them.
var _won := false


func _init(battle: Battle) -> void:
	super(battle)
	var s := b.sim
	var they := s.fleets[1]
	# She waits east of the middle, where the player's first sail brings her within reach.
	s.order(they.id, {"t": "marker", "x": 64 * Sim.U, "y": Sim.H / 2})
	s.order(they.id, {"t": "air", "scout": 25, "defend": 40})      # The rest loads for the one strike.
	b.paused = true


func on() -> bool:
	return not _off


func close() -> void:
	_off = true
	b.paused = false


func room() -> float:
	return HIGH + 56.0


func step(delta: float) -> void:
	_t += delta
	_since += delta
	_enemy(delta)
	if _off: return
	if b.sim.winner >= 0:
		if b.sim.winner == b.me.team and not _won:
			_won = true
			at = T.WIN
			Sfx.play("click", -6.0, 0.0)
			b.announce("TUTORIAL COMPLETE", "You know everything an admiral needs. Try a real battle next", false, 7.0)
		return
	if _since < 1.2 and at != T.HELLO: return      # Every tick stays in view for a moment.
	if _done(): _next()


func _next() -> void:
	at = mini(at + 1, T.WIN)
	_since = 0.0
	Sfx.play("click", -6.0, 0.0)
	match at:
		T.LOOK:
			_cam0 = b.cam.position
			_zoom0 = b.cam.zoom.x
		T.REPAIR:
			if b.hurt().is_empty(): _next()      # Nothing got through.


## Whether the player has done what the step asks.
func _done() -> bool:
	var me := b.me
	match at:
		T.LOOK: return b.cam.position.distance_to(_cam0) > 500.0 or absf(b.cam.zoom.x - _zoom0) > 0.12
		T.SAIL:
			var z: Dictionary = b.sim.zones[MIDDLE]
			return IMath.dist(z.x - me.mx, z.y - me.my) < Sim.ZONE_R
		T.SPEED: return b.speed > 0
		T.AIR: return me.air[0] >= 45
		T.FIND: return b.target != null
		T.BUY: return not b._bought.is_empty() or not me.repeat.is_empty()
		T.STRIKE: return me.stat.strikes > 0
		T.WATCH: return (_under_way() and b.target and b.in_view(b.pos(b.target.lx, b.target.ly))) or not _under_way()
		T.DEFEND: return (_saw and _quiet > 4.0) or (not _shot and _since > WAIT_SHOT)
		T.REPAIR: return b.hurt().is_empty() or (b.picked and b.picked in b.hurt())
	return false


## The enemy fires once, as soon as it knows where the player is after FIND, so DEFEND has something to show.
## Before the player's first strike, because a big first salvo can end the tutorial.
func _enemy(delta: float) -> void:
	var s := b.sim
	var they := s.fleets[1]
	if at >= T.DEFEND and not _shot and they.alive and me_alive():
		if s.plan_strike(they, b.me.carrier, SHOOT_PCT).n > 0:
			s.order(they.id, {"t": "strike", "target": b.me.carrier.id, "pct": SHOOT_PCT})
			_shot = true
	if _shot:
		if b.inbound > 0:
			_saw = true
			_quiet = 0.0
		else:
			_quiet += delta


func me_alive() -> bool:
	return b.me.alive and b.me.carrier != null


## What to do now, in at most two lines.
func line() -> String:
	var me := b.me
	match at:
		T.HELLO: return "Welcome, Admiral. This is your carrier group: the carrier in the middle, her escorts around her.\nYou never steer a ship or a jet. You decide where the fleet goes, what the jets do, what to buy and when to strike."
		T.LOOK: return "Move the view with W A S D and zoom with the wheel.\nF brings you back to your fleet, M shows the whole sea."
		T.SAIL: return "Right-click the shining circle in the middle of the small map: the fleet sails there.\nSea zones bring points, and this one is close to the enemy."
		T.SPEED: return "The sea is wide. Press Tab to let time run faster, again for even faster.\nSpace pauses whenever you need to think. Orders work while paused."
		T.AIR: return "AIR splits your jets into SCOUT, DEFEND and STRIKE.\nPress U, or click FIND: more scouts to search for the enemy."
		T.FIND:
			return "Your scouts fly into the dark part of the sea. What they see appears there.\nWait until they find the enemy." + ("" if b.speed > 0 else " Tab makes it quicker.")
		T.BUY:
			if _can_buy().is_empty(): return "Zones and time bring points. You need more of them for anything in REINFORCE.\nWait a moment, or sail on to the next zone."
			return "You have %d points. Click a picture in REINFORCE to buy it: jets, bombers or ships.\nRight-click one to keep buying it whenever there are points." % (me.points / 1000)
		T.STRIKE:
			if b.target == null: return "The enemy has slipped out of sight. Your scouts look for her again.\nSail towards where you saw her last."
			if b.hud._plans.get(100, {"n": 0}).n >= ENOUGH: return ("Check the plan: who fires how many. Press R or EXECUTE PLAN to carry it out." if b.planning else "The enemy is in range. Press R: it plans a strike with everything that reaches her.\nQ plans a quarter, E half. Click more enemies in the plan to add them.")
			return "The enemy is too far for your missiles. Right-click the sea near her to sail closer.\nThe bottom bar counts the missiles that can reach her."
		T.WATCH: return "Your strike is under way. Click the enemy in STRIKE to look there,\nor press K: the film camera follows the action until you press K again."
		T.DEFEND:
			if b.inbound > 0: return "VAMPIRE INBOUND: enemy missiles! Your ships and jets shoot them down by themselves.\nPress I to send more jets to DEFEND: they stop missiles further out."
			if _saw: return "That was all of them. Everything that got through left damage behind."
			return "The enemy is looking for you too, and she will fire as soon as she knows where you are.\nAlarms appear on the left side. V jumps to the last one."
		T.REPAIR:
			var sick := b.hurt()
			return "%s is damaged. There are no hit points: sections flood and burn, systems break.\nPress H to look after her: her crew then works three times as fast." % (sick[0].name if sick else "A ship")
		T.WIN: return "That is all there is to it. Strike again until her carrier sinks.\nPoints keep coming: buy bombers and ships, and fire when the bottom bar says the salvo is big."
	return ""


## The shine of the base class knows these places.
func shine() -> void:
	now = {T.SAIL: SAIL, T.AIR: FIND, T.BUY: BUY, T.STRIKE: STRIKE, T.WATCH: WATCH, T.REPAIR: REPAIR}.get(at, -1)
	if at == T.STRIKE and b.target == null: now = -1
	super()


func nearest_zone() -> Vector2:
	if at == T.SAIL:
		var z: Dictionary = b.sim.zones[MIDDLE]
		return b.pos(z.x, z.y)
	return super()


func _more() -> bool:
	return at == T.AIR


# ---------------------------------------------------------------- drawing

func draw(w: float, y: float, _s: String) -> void:
	var h := b.hud
	var lines := line().split("\n")
	var wide := WIDE
	for l: String in lines: wide = maxf(wide, h.command.wide(l, 18) + 40.0 + (170.0 if at == T.HELLO else 0.0))      # Room for BEGIN.
	var r := Rect2(w / 2 - wide / 2, y - 14 - HIGH, wide, HIGH)
	h._cover.append(r)
	h.draw_rect(r, Color(0.03, 0.08, 0.1, 0.92))
	h.draw_rect(r, Color(Hud.GOLD, 0.6), false, 2.0)
	var bar := Rect2(r.position + Vector2(16, 34), Vector2(wide - 32, 4))
	h.draw_rect(bar, Color(1, 1, 1, 0.1))
	h.draw_rect(Rect2(bar.position, Vector2(bar.size.x * at / float(T.WIN), bar.size.y)), Hud.GOLD)
	h.txt(r.position + Vector2(16, 26), "TUTORIAL  %d / %d   %s" % [at + 1, TITLES.size(), TITLES[at]], Hud.LOW, Hud.GOLD, Hud.BOLD)
	for i in lines.size():
		h.txt(r.position + Vector2(16, 64 + 25 * i), lines[i], 18, Color(0.88, 0.97, 0.94) if i == 0 else Color(0.68, 0.82, 0.82))
	var off := Rect2(r.end.x - 30, r.position.y + 8, 22, 22)
	h.button("tutorial_off", off, Color(0.5, 0.7, 0.75), false, true, close, Callable(), "Hide the tutorial. The battle goes on.")
	h.txt(off.position + Vector2(0, 17), "X", Hud.LOW, Hud.INK, Hud.BOLD, 1, 22)
	if at == T.HELLO:
		var go := Rect2(r.end.x - 156, r.end.y - 46, 140, 36)
		h.button("tutorial_next", go, Hud.GOLD, true, true, _start, Callable(), "Starts the battle.")
		h.txt(go.position + Vector2(0, 25), "BEGIN", 18, Color.WHITE, Hud.BOLD, 1, go.size.x)


func _start() -> void:
	b.paused = false
	_next()
