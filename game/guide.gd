class_name Guide
extends RefCounted
## The first steps of a new player: six things to do once, in any order. They sit on top of the line with the tips, see Hud._hint().
## Only looks at the battle. Once all are done, or somebody has closed it, it does not come back (Sfx.level.first).

const STEPS := ["SAIL", "BUY", "FIND", "STRIKE", "WATCH", "REPAIR"]
enum { SAIL, BUY, FIND, STRIKE, WATCH, REPAIR }
const ENOUGH := 12             ## Missiles that are worth a first strike.
const LATE := 130.0            ## Seconds after which the scouts need help. Before that, more of them only make the first strike smaller.

var b: Battle
var done := {}                 ## step: when
var now := -1                  ## The step the line is about.
var _t := 0.0
var _end := 0.0                ## Seconds since everything is done.
var _stay := true              ## The view stays with the fleet, until the player looks somewhere else.
var _cam := Vector2.INF
var _zoom := 0.0
var _was := Vector2.ZERO       ## Where the carrier was.


func _init(battle: Battle) -> void:
	b = battle


func on() -> bool:
	return Sfx.level.first > 0.0


func close() -> void:
	Sfx.set_level("first", 0.0)
	Sfx.save()


func step(delta: float) -> void:
	if not on(): return
	_t += delta
	if b.hud.over >= 0.0 or not b.me.alive:
		if done.has(STRIKE): close()      # Whoever has fired has seen what matters.
		return
	_follow()
	var me := b.me
	if b.sim.zones.any(func(z: Dictionary) -> bool: return z.owner == me.team or IMath.dist(z.x - me.mx, z.y - me.my) < Sim.ZONE_R): _tick(SAIL)
	if b._bought or me.repeat: _tick(BUY)
	if b.target: _tick(FIND)
	if me.stat.strikes > 0: _tick(STRIKE)
	if _under_way() and b.target and _in_view(b.pos(b.target.lx, b.target.ly)): _tick(WATCH)
	if b.picked and b.picked in b.hurt(): _tick(REPAIR)
	if done.size() == STEPS.size() and not b.picked and not b.planning:      # They hide the line.
		_end += delta
		if _end > 8.0: close()


func _tick(i: int) -> void:
	if done.has(i): return
	done[i] = _t
	Sfx.play("click", -6.0, 0.0)


## Without this a new player looks at an empty sea, because the fleet has sailed on.
func _follow() -> void:
	var c := b.at(b.me.carrier, b.alpha)
	if _cam != Vector2.INF and b.cam.position != _cam: _stay = b.cam.zoom.x != _zoom and _in_view(c)      # Zooming does not count.
	if b.cam.position.distance_to(c + Vector2(0, Battle.BOTTOM / 2 / b.cam.zoom.x)) < 12.0: _stay = true      # F was pressed.
	if _stay and _cam != Vector2.INF and b.cam.zoom.x > 0.3:      # Not while the whole map is shown.
		b.cam.position += c - _was
		b._clamp_cam()
	_was = c
	_cam = b.cam.position
	_zoom = b.cam.zoom.x


func _in_view(p: Vector2) -> bool:
	var q := (p - b.cam.position) * b.cam.zoom.x + b.hud.size / 2.0
	return Rect2(0, 0, b.hud.size.x, b.hud.size.y - Battle.BOTTOM).has_point(q)


func _under_way() -> bool:
	return not b.me.op.is_empty() and b.sim.tick < b.me.op.hit + 4 * Sim.TPS


## What to do now. Empty while there is something else to say.
func line() -> String:
	now = -1
	var me := b.me
	var s := b.sim
	if _t < 4.0 or done.size() == STEPS.size():
		return "That is all you need. Now sink the enemy carrier!" if _end > 0.0 else ""
	if not done.has(REPAIR):
		var sick: Array = b.hurt().filter(func(o: Sim.Ship) -> bool: return o.hull.trouble() > ENOUGH)
		if sick:
			now = REPAIR
			return "%s is damaged. Press H to look after her: her crew then works three times as fast." % sick[0].name
	if not done.has(STRIKE) and b.target:
		now = STRIKE
		if b.hud._plans.get(100, {"n": 0}).n >= ENOUGH: return "The enemy is in range. Press R to fire everything!"
		if b.inbound == 0: return "Enemy found, but too far away. Right-click the sea near them to get closer."
		now = -1
	if not done.has(WATCH) and _under_way() and me.op.hit - s.tick < 22 * Sim.TPS:
		now = WATCH
		return "Your missiles are about to arrive. Click the enemy in STRIKE to watch."
	if b.inbound > 0 or _under_way(): return ""
	if not done.has(SAIL) and (done.has(BUY) or me.points < 500000):      # Whoever is stuck with one may do the other.
		now = SAIL
		return "Right-click a circle on the small map to sail there. These sea zones bring points."
	if not done.has(BUY) and _can_buy():
		now = BUY
		return "You have %d points. Click a picture in REINFORCE to buy it." % (me.points / 1000)
	if not _in_view(b.pos(me.carrier.x, me.carrier.y)):
		return "Your fleet is out of view. Press F to go back to it."
	if not done.has(FIND):
		if absi(me.mx - me.carrier.x) + absi(me.my - me.carrier.y) < 3 * Sim.U and nearest_zone() != Vector2.INF:      # Waiting finds nobody.
			now = SAIL
			return "Nobody here. Right-click the next circle to sail on: the enemy wants them too."
		if me.points > 450000 and _can_buy():
			now = BUY
			return "You have %d points again. Click a picture in REINFORCE to buy more." % (me.points / 1000)
		now = FIND
		return "Your scouts are searching the dark part of the sea." + (" Press U to send more of them." if _more() else " Soon they find the enemy.")
	return ""


func _more() -> bool:
	return b.now > LATE and b.me.air[0] < 40


## The nearest that is not ours.
func nearest_zone() -> Vector2:
	var best := Vector2.INF
	var c := b.pos(b.me.carrier.x, b.me.carrier.y)
	for z: Dictionary in b.sim.zones:
		var p := b.pos(z.x, z.y)
		if z.owner == b.me.team: continue
		if best == Vector2.INF or p.distance_to(c) < best.distance_to(c): best = p
	return best


func _can_buy() -> Array:
	return Data.NATIONS[b.me.nation].shop.filter(func(i: Dictionary) -> bool: return b.sim.cant_buy(b.me, i.id) == "")


# ---------------------------------------------------------------- drawing

## The place where it happens shines.
func shine() -> void:
	var h := b.hud
	if now < 0 or h.menu or b.planning or b.picked: return
	var c := Color(Hud.GREEN, 0.45 + 0.55 * absf(sin(_t * 3.0)))
	if now == SAIL:
		if nearest_zone() != Vector2.INF: h.draw_arc(h._to_map(nearest_zone()), Sim.ZONE_R * h._map.size.x / Sim.W + 3.0, 0, TAU, 32, c, 3.5)
	elif now == STRIKE and b.hud._plans.get(100, {"n": 0}).n < ENOUGH:
		h.draw_arc(h._to_map(b.pos(b.target.lx, b.target.ly)), 16.0, 0, TAU, 32, c, 3.5)
	else:
		var can := _can_buy().map(func(i: Dictionary) -> String: return Data.label(i.id)) if now == BUY else []
		for o: Array in h._hot:
			var tip: String = o[3]
			var hit := false
			match now:
				BUY: hit = tip.contains("keep buying") and can.any(func(n: String) -> bool: return tip.get_slice(".", 0).ends_with(n))
				FIND: hit = _more() and tip.begins_with("Many scouts")
				STRIKE: hit = tip.contains("Fires all of everything")
				WATCH: hit = tip.contains("Click: look there") and o[0].position.y > h.size.y - Battle.BOTTOM
				REPAIR: hit = b.hurt().size() > 0 and tip.begins_with(b.hurt()[0].name + "\n")
			if hit: h.draw_rect(o[0].grow(1.5), c, false, 3.5)


## All steps in one row, and below it what to do now.
func draw(w: float, y: float, s: String) -> void:
	var h := b.hud
	if s == "" and (done.has(STRIKE) or _t < 4.0): return      # What is left comes by itself.
	var cmd := h.command
	var row := 22.0
	for n: String in STEPS: row += cmd.wide(n, Hud.LOW, Hud.BOLD) + 40.0
	var wide := maxf(row + 26.0, (cmd.wide(s, 17) if s else 0.0) + 36.0)
	var high := 64.0 if s else 34.0
	var r := Rect2(w / 2 - wide / 2, y - 12 - high, wide, high)
	h._cover.append(r)
	h.draw_rect(r, Color(0.03, 0.09, 0.09, 0.86))
	h.draw_rect(r, Color(0.4, 1, 0.65, 0.5), false, 1.5)
	var x := w / 2 - (row + 8.0) / 2
	for i in STEPS.size():
		var at: float = _t - done.get(i, _t)
		var ok := done.has(i)
		var c := Hud.GREEN if ok else (Color.WHITE if i == now else Hud.DIM)
		var q := Rect2(x, r.position.y + 10, 15, 15)
		h.draw_rect(q, Color(0, 0, 0, 0.5))
		h.draw_rect(q, Color(c, 0.6), false, 1.5)
		if ok:
			h.draw_polyline(PackedVector2Array([q.position + Vector2(3, 7), q.position + Vector2(6.5, 11.5), q.position + Vector2(13, 2)]), Hud.GREEN, 3.0)
			if at < 0.8: h.draw_rect(q.grow(2 + at * 14), Color(Hud.GREEN, 0.8 - at), false, 2.0)
		h.txt(Vector2(x + 21, r.position.y + 24), STEPS[i], Hud.LOW, c, Hud.BOLD)
		x += cmd.wide(STEPS[i], Hud.LOW, Hud.BOLD) + 40.0
	var off := Rect2(r.end.x - 27, r.position.y + 5, 22, 22)
	h.button("first", off, Color(0.5, 0.7, 0.75), false, true, close, Callable(), "No more first steps. You can get them back in the menu.")
	h.txt(off.position + Vector2(0, 17), "X", Hud.LOW, Hud.INK, Hud.BOLD, 1, 22)
	if s: h.txt(Vector2(0, r.end.y - 12), s, 17, Color(0.82, 1, 0.9), Hud.FONT, 1, w)
