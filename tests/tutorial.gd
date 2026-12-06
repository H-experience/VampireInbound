extends Node
## Plays the tutorial through on both sides, the way a player would, and checks that every step is reached and the battle replays.
## godot --headless --fixed-fps 60 --disable-vsync res://tests/tutorial.tscn

const LONG := 2400.0      ## Battle seconds the whole tutorial may take at most.

var fails := 0
var b: Battle
var t: Tutorial


func check(ok: bool, what: String) -> void:
	print("  ok    " if ok else "  FAIL  ", what)
	if not ok: fails += 1


func _ready() -> void:
	Journal.keep = false
	for side: String in ["usa", "russia"]:
		await _play(side)
	print("All good" if fails == 0 else "%d failed" % fails)
	get_tree().quit(1 if fails else 0)


func frame() -> void:
	await get_tree().process_frame


## Waits until the tutorial is past this step, doing what the player would.
func past(step: int, act: Callable, most := 900.0) -> bool:
	var from := b.now
	while t.at <= step and b.sim.winner < 0 and b.now - from < most:
		act.call()
		await frame()
	print("        %-10s %5.0f s" % [Tutorial.TITLES[step], b.now - from])
	return t.at > step


func _play(side: String) -> void:
	print(side)
	Battle.config = {"nation": side, "level": "tutorial", "seed": 7, "mood": "day", "tutorial": true}
	b = load("res://game/battle.tscn").instantiate()
	add_child(b)
	await frame()
	t = b.hud.guide as Tutorial
	check(t != null, "the tutorial runs")
	check(b.admirals.is_empty(), "nobody else commands the enemy")
	var they := b.sim.fleets[1]
	check(they.small and they.ships.size() == 2 and they.subs.is_empty(), "the enemy is a small fleet")
	check(b.paused and t.at == Tutorial.T.HELLO, "it waits for BEGIN")
	await frame()
	check(b.sim.tick == 0, "nothing moves before BEGIN")
	t._start()
	b.speed = 0
	check(await past(Tutorial.T.LOOK, func() -> void: b.cam.position += Vector2(30, 0)), "looking around")
	var z: Dictionary = b.sim.zones[Tutorial.MIDDLE]
	check(await past(Tutorial.T.SAIL, func() -> void: if b.me.mx != z.x: b.order({"t": "marker", "x": z.x, "y": z.y})), "sailing to the middle")
	check(await past(Tutorial.T.SPEED, func() -> void: b.speed = 2), "time runs faster")
	check(await past(Tutorial.T.AIR, func() -> void: if b.me.air[0] < 45: b.hud.command.preset(0)), "more scouts")
	check(await past(Tutorial.T.FIND, func() -> void: pass), "the enemy is found")
	check(await past(Tutorial.T.DEFEND, func() -> void: pass), "the enemy fired")
	check(t._shot and t._saw, "her missiles were in the air")
	if t.at == Tutorial.T.REPAIR:
		check(await past(Tutorial.T.REPAIR, func() -> void: if b.hurt() and not b.picked: b.picked = b.hurt()[0]), "a damaged ship looked after")
	b.picked = null
	check(await past(Tutorial.T.BUY, _buy), "bought something")
	check(await past(Tutorial.T.STRIKE, _strike), "a strike")
	check(await past(Tutorial.T.WATCH, func() -> void: if b.target: b.look_at_map(b.pos(b.target.lx, b.target.ly))), "watched it")
	var from := b.now
	while b.sim.winner < 0 and b.now < LONG:
		_buy()
		_strike()
		await frame()
	print("        %-10s %5.0f s, all of it %.0f s" % ["WIN", b.now - from, b.now])
	check(b.sim.winner == b.me.team, "the enemy carrier sank")
	await frame()
	check(t._won and t.at == Tutorial.T.WIN, "TUTORIAL COMPLETE")
	b.journal.finish("won")
	var again := b.journal.replay()
	check(again.winner == b.me.team and str(again.fingerprint()) == b.journal.head.print, "the journal plays it again exactly")
	b.queue_free()
	await frame()


func _buy() -> void:
	if Engine.get_process_frames() % 30: return
	for id: String in ["b52h", "tu22m3", "fa18c", "su33", "burke", "sovremenny"]:
		if b.sim.cant_buy(b.me, id) == "":
			b.buy(id)
			return


## Fire everything when it is enough, otherwise sail towards the target.
func _strike() -> void:
	if Engine.get_process_frames() % 15 or not b.target: return
	var hold := b.me.op.size() > 0 and b.sim.tick < int(b.me.op.get("hit", 0)) + 4 * Sim.TPS
	if hold: return
	if b.sim.plan_strike(b.me, b.target, 100).n >= Guide.ENOUGH:
		b.strike(100)
		b.fire_plan()
	elif b.me.mx != b.target.lx:
		b.order({"t": "marker", "x": b.target.lx, "y": b.target.ly})
