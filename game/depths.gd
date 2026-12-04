class_name Depths
extends Node2D
## Everything below the waves: submarines, torpedoes, sonar, and what happens above when they meet. Only for the eye.

const GLASS := preload("res://shaders/deep.gdshader")
const SIZE := {"mk48": 40.0, "type65": 46.0, "mk46": 27.0, "umgt": 27.0}
const HELO := Color(0.45, 1.0, 0.85)

var b: Battle
var boats := {}                  ## id: Boat
var _told := {}
var _blown := {}               ## id: when it blew its tanks


## One submarine. Lives on for a while after it was lost.
class Boat extends Sprite2D:
	var s: Sim.Sub
	var l: float
	var shown := 0.0
	var deep := 1.0
	var heading := 0.0
	var raw := 0.0
	var lost := -1.0
	var rises := false
	var down := {}              ## Systems that were out when we last looked.


func setup(battle: Battle) -> Depths:
	b = battle
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return self


func sees(s: Sim.Ship) -> bool:
	return s.team == b.me.team or b.reveal or b.sim.visible(s)


func _boat(s: Sim.Sub) -> Boat:
	if boats.has(s.id):
		return boats[s.id]
	var o := Boat.new()
	o.s = s
	o.l = Data.SHIPS[s.type].size * Battle.PX * Battle.BIG
	o.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	o.material = ShaderMaterial.new()
	o.material.shader = GLASS
	o.material.set_shader_parameter("team", Art.paint(s.team))
	if Art.meta.is_empty(): Art._load()
	o.texture = Art.tex[s.type]
	o.region_enabled = true
	o.scale = Vector2.ONE * o.l / Art.meta[s.type].px
	o.raw = s.dir * TAU / 1024.0
	o.show_behind_parent = true
	add_child(o)
	boats[s.id] = o
	return o


func spot(o: Boat, t: float, side := 0.0) -> Vector2:
	return o.position + Vector2(t, side).rotated(o.heading) * Vector2(1, Art.TILT) * o.l


# ---------------------------------------------------------------- every frame

func step(delta: float) -> void:
	for s: Sim.Sub in b.sim.subs:
		_boat(s)
	for id: int in boats.keys():
		var o: Boat = boats[id]
		if o.lost >= 0.0:
			_lost(o, delta)
		else:
			o.position = b.at(o.s, b.alpha)
			o.raw = lerp_angle(o.raw, o.s.dir * TAU / 1024.0, minf(1.0, delta * 8.0))
			o.heading = Art.true_dir(o.raw)
			o.deep = move_toward(o.deep, 0.0 if o.s.up else 1.0, delta * 0.4)
			o.shown = move_toward(o.shown, 1.0 if sees(o.s) else 0.0, delta * 1.6)
		var rest := [0.0]
		o.region_rect = Art.frame(o.s.type, o.heading, 0.0, rest)
		o.rotation = rest[0]
		o.modulate.a = o.shown
		o.visible = o.shown > 0.01
		o.material.set_shader_parameter("now", b.now)
		o.material.set_shader_parameter("deep", o.deep)
		o.material.set_shader_parameter("glow", (0.6 if b.cam.zoom.x > 0.42 else 0.9) + (0.25 * sin(b.now * 6.0) if b.sim.visible(o.s) and o.s.team == b.me.team else 0.0))
	queue_redraw()


## Once a tick: wakes, bubbles and what drips out of a damaged boat.
func trails(tick: int) -> void:
	for t in b.sim.torps:
		if not shows(t):
			continue
		var p := b.pos(t.px, t.py)
		var big := 1.0 if SIZE[t.type] > 30.0 else 0.7
		b.foam.add(p + Vector2(randf_range(-2, 2), randf_range(-2, 2)), randf_range(15, 22) * big, 4.2, Puffs.SMOKE, Color(0.86, 0.97, 1.0, 0.5))
		if randf() < 0.4:
			b.foam.add(p, 12 * big, 0.9, Puffs.RING, Color(0.9, 1, 1, 0.55))
	for o: Boat in boats.values():
		if o.lost >= 0.0 or o.shown < 0.3:
			continue
		if o.s.speed > 60 and (tick + o.s.id) % 5 == 0:
			b.foam.add(spot(o, -0.46) + Vector2(randf_range(-5, 5), randf_range(-4, 4)), randf_range(26, 40), 4.5, Puffs.SMOKE, Color(0.7, 0.92, 0.95, 0.13 + 0.1 * float(o.s.speed > 150)))
		var h := o.s.hull
		if o.s.up:
			for i in h.n:
				if h.fire[i] > 0 and randf() < 0.12 + h.fire[i] / 2500.0:
					b.smoke.add(spot(o, 0.46 - 0.92 * (i + 0.5) / h.n) - Vector2(0, 12), randf_range(34, 66), randf_range(2.0, 4.0), Puffs.PLUME, Color(0.1, 0.1, 0.1, 0.55))
			if tick % 4 == 0:
				b.foam.add(spot(o, randf_range(-0.5, 0.5), 0.05 * (1 if randf() < 0.5 else -1)), randf_range(24, 44), 2.0, Puffs.SMOKE, Color(0.88, 0.97, 1, 0.5))
		for i in h.n:      # Air from every hole.
			if h.hole[i] > 20 and (tick + i) % 4 == 0 and not o.s.up:
				b.foam.add(spot(o, 0.46 - 0.92 * (i + 0.5) / h.n, randf_range(-0.03, 0.03)), randf_range(10, 16 + h.hole[i] * 0.08), 1.5, Puffs.RING, Color(0.9, 1, 1, 0.75))
		if o.s.wound:
			if tick % 6 == 0:
				b.foam.add(spot(o, randf_range(-0.2, 0.2), randf_range(-0.03, 0.03)), randf_range(8, 18), 1.2, Puffs.RING, Color(0.9, 1, 1, 0.7))
			if tick % 8 == 0:
				b.foam.add(spot(o, randf_range(-0.3, 0.0)), randf_range(50, 90), 10.0, Puffs.SMOKE, Color(0.02, 0.03, 0.04, 0.26))
	for p in b.sim.planes:
		if p.asw and p.dip > b.sim.tick and p.alive and p.st == Sim.P.AIR and (p.team == b.me.team or b.reveal or b.sim.visible(p)):
			var q := b.pos(p.x, p.y)
			if tick % 6 == p.id % 6:
				b.foam.add(q, randf_range(70, 100), 1.0, Puffs.RING, Color(0.9, 0.97, 1, 0.35))
			if p.dip - b.sim.tick == 5 * Sim.TPS:
				b.sound("ping", q, -14.0)


func shows(t: Sim.Torpedo) -> bool:
	return t.team == b.me.team or t.seen or b.reveal


func _draw() -> void:
	var z1 := 1.0 / b.cam.zoom.x
	for t in b.sim.torps:
		if not shows(t):
			continue
		var p := b.at(t, b.alpha)
		var dir := t.dir * TAU / 1024.0
		var l: float = SIZE[t.type] * maxf(1.0, 0.55 * z1)
		Art.draw(self, "mk46" if t.type == "umgt" else t.type, p, Art.true_dir(dir), l, Color(0.62, 0.86, 0.92, 0.9))
		if t.team != b.me.team or b.cam.zoom.x < 0.42:
			draw_arc(p, l * 0.75, 0, TAU, 20, Color(Art.paint(t.team).lightened(0.2), 0.45 + 0.3 * sin(b.now * 9.0 + t.id)), 2.0 * z1)
	for p in b.sim.planes:
		if not p.asw or p.dip <= b.sim.tick or not p.alive or p.st != Sim.P.AIR or not (p.team == b.me.team or b.reveal):
			continue
		var q := b.pos(p.x, p.y)
		for i in 3:
			var k := fmod(b.now * 0.45 + i / 3.0, 1.0)
			draw_arc(q, p.sonar * Battle.K * k, 0, TAU, 48, Color(HELO, 0.34 * (1.0 - k)), 2.5 * z1)
	# Where one of theirs was last heard.
	for s: Sim.Sub in b.sim.subs:
		if s.team == b.me.team or b.reveal or b.sim.visible(s) or b.sim.tick - s.seen > Deep.LOST:
			continue
		var age := float(b.sim.tick - s.seen) / Deep.LOST
		var p := b.pos(s.lx, s.ly)
		draw_arc(p, 50 + 420 * age, 0, TAU, 48, Color(1, 0.5, 0.35, 0.65 * (1.0 - age)), 2.5 * z1)


## Symbols and names on top of everything.
func over(ci: CanvasItem) -> void:
	var z1 := 1.0 / b.cam.zoom.x
	for s: Sim.Sub in b.sim.subs:
		var named: bool = boats.has(s.id) and boats[s.id].shown >= 0.5      # Still fading, with her name below.
		if s.team != b.me.team and not named and not b.reveal and not b.sim.visible(s) and b.sim.tick - s.seen <= Deep.LOST:
			b.label(b.pos(s.lx, s.ly), "SUBMARINE?", 17, Color(1, 0.66, 0.5, 1.0 - 0.5 * float(b.sim.tick - s.seen) / Deep.LOST))
	for o: Boat in boats.values():
		if o.lost >= 0.0 or o.shown < 0.5:
			continue
		var c: Color = Art.paint(o.s.team)
		if o.s == b.picked:
			ci.draw_arc(o.position, o.l * 0.55, 0, TAU, 48, Color(0.4, 1, 0.6, 0.8), 2.5 * z1)
		if b.cam.zoom.x < 0.42:
			var r := 10.0 * z1
			var flip := 1.0 if o.s.team == b.me.team else -1.0      # Half a symbol, the other half is under water.
			var half := PackedVector2Array([o.position + Vector2(-r * 1.2, 0), o.position + Vector2(r * 1.2, 0), o.position + Vector2(r * 0.6, r * flip), o.position + Vector2(-r * 0.6, r * flip)])
			ci.draw_colored_polygon(half, Color(c.lightened(0.15), 0.95) if not b.ally(o.s) else Color(c.darkened(0.6), 0.9))
			if b.ally(o.s): ci.draw_polyline(half, c.lightened(0.15), 2.0 * z1)
			ci.draw_line(o.position - Vector2(r * 1.5, 0), o.position + Vector2(r * 1.5, 0), Color.WHITE, 2 * z1)
		var under := o.position + Vector2(0, maxf(o.l * 0.1 + 26, 28 * z1))
		if o.s.team != b.me.team:
			b.label(under, Data.label(o.s.type).to_upper() + " SUBMARINE", 16, Color(1, 0.66, 0.5))
		elif o.s.up:
			b.label(under, "EMERGENCY BLOW" if b.sim.tick - int(_blown.get(o.s.id, -9999)) < 12 * Sim.TPS else "SURFACED, FLOODING" if o.s.hull.flooded() > 30 else "SURFACED", 16, Color(1, 0.55, 0.35, 0.6 + 0.4 * sin(b.now * 6.0)))
		elif o.s.wound:
			if not b.ally(o.s): b.label(under, "DAMAGED, GOING HOME", 16, Color(1, 0.75, 0.4))
		elif b.sim.visible(o.s):
			if not b.ally(o.s): b.label(under, "THEY HEAR IT", 16, Color(1, 0.6, 0.4, 0.6 + 0.4 * sin(b.now * 6.0)))


# ---------------------------------------------------------------- what happened

func _say(key: String, every: float, text: String, c: Color) -> bool:
	if _told.get(key, -99.0) > b.now - every:
		return false
	_told[key] = b.now
	b.say(text, c)
	return true


func event(e: Array) -> void:
	var sim := b.sim
	match e[0]:
		"sub_found":
			var s: Sim.Sub = e[2]
			var p := b.pos(s.x, s.y)
			if e[1] == b.me.team:
				var who: String = Data.PLANES[e[3]].name if Data.PLANES.has(e[3]) else e[3]
				b.say("Missiles out of the sea! There is an %s submarine." % Data.label(s.type).trim_suffix(" class") if e[3] == "missiles" and s.type == "oscar" else ("Submarine! It has just fired." if e[3] == "missiles" else ("Submarine at the surface! The radar sees it." if e[3] == "radar" else "Submarine! %s hears it." % who)), Color(1.0, 0.8, 0.4))
				Sfx.play("ping", -6.0, 0.0)
				b.hud.ping(p, HELO)
				b._last_alert = p
			elif s.fleet == b.me:
				_say("heard%d" % s.id, 20.0, "%s gave itself away by firing." % s.name if e[3] == "missiles" else ("They see %s at the surface." if e[3] == "radar" else "They have heard %s.") % s.name, Color(1, 0.65, 0.45))
		"torps":
			var s: Sim.Sub = e[1]
			if sees(s):
				var o := _boat(s)
				for i in 8:
					b.foam.add(spot(o, 0.5) + Vector2.from_angle(randf() * TAU) * randf() * 22, randf_range(14, 40), randf_range(0.7, 1.8), Puffs.RING, Color(0.92, 1, 1, 0.8))
				b.sound("torp", o.position, -4.0)
				b._tags.append([o.position - Vector2(0, 40), "TORPEDOES AWAY" if e[3] > 1 else "TORPEDO AWAY", Color(0.6, 1.0, 0.9), 0.0])
			if s.fleet == b.me:
				var what: String = Data.label(e[2].type) if e[2] is Sim.Sub else e[2].name
				b.say("%s fires %s at %s." % [s.name, "a torpedo" if e[3] == 1 else "%d torpedoes" % e[3], what], Color(0.6, 1.0, 0.7))
		"torpedo":
			var t: Sim.Torpedo = e[2]
			if e[1] == b.me.team and t.target.fleet != b.me and b.leads():
				if _say("at%d" % t.target.fleet.id, 20.0, "Torpedo heading for %s." % b.called(t.target), Battle.ALLY): b.hud.ping(b.pos(t.x, t.y), Battle.ALLY)
			elif e[1] == b.me.team and (not t.target is Sim.Sub or _told.get("alarm", -99.0) < b.now - 40.0):
				b._fight = 8.0
				b._last_alert = b.pos(t.target.x, t.target.y)
				if _told.get("alarm", -99.0) < b.now - 14.0:
					_told["alarm"] = b.now
					b.announce("TORPEDO IN THE WATER", "It heads for %s, from the %s    V: look there" % [t.target.name, b.bearing(b.pos(t.x, t.y))], true)
					Sfx.play("torpedo", -7.0, 0.0)
				else: _say("at%d" % t.target.id, 12.0, "Torpedo heading for %s!" % t.target.name, Color(1, 0.45, 0.35))
				b.hud.ping(b._last_alert, Color(1, 0.25, 0.2))
		"torp_hit":
			var s: Sim.Ship = e[1]
			b._log("damage", s.team, b.tagged(s), e[5], e[4], b.pos(s.x, s.y))
			_under(s, e[2], e[3], e[6])
		"torp_fooled":
			var t: Sim.Torpedo = e[1]
			if shows(t) or t.target.team == b.me.team:
				var p := b.pos(t.x, t.y)
				_bubbles(p, 50.0, 10)
				b._tags.append([p - Vector2(0, 20), "DECOYED", Color(0.6, 1.0, 0.85), 0.0])
		"torp_stopped":
			b._log("stop", e[1].team, Data.WEAPONS[e[1].type].name, e[2], e[3], b.pos(e[1].x, e[1].y))
			if shows(e[1]):
				_column(b.pos(e[1].x, e[1].y), 0.8)
				b._tags.append([b.pos(e[1].x, e[1].y) - Vector2(0, 30), "TORPEDO DESTROYED", Color(0.6, 1.0, 0.85), 0.0])
		"torp_end":
			if shows(e[1]): _bubbles(b.pos(e[1].x, e[1].y), 20.0, 5)
		"drop":
			var p: Sim.Jet = e[1]
			if p.team == b.me.team or b.reveal or sim.visible(p):
				var h := b.over_sea(p)
				b._sparks.append(["fish", h, b.pos(p.x, p.y), 0.0, 0.9, e[2].type])
				b._tags.append([h - Vector2(0, 30), "TORPEDO AWAY", HELO, 0.0])
		"asroc":
			var s: Sim.Ship = e[1]
			if s.team == b.me.team or b.reveal or sim.visible(s):
				var v: ShipView = b.ship_views.get(s.id)
				var from := v.position + v.along(0.25) if v else b.pos(s.x, s.y)
				b.light.add(from, 190, 0.35, Puffs.GLOW, Color(1, 0.85, 0.6, 0.9))
				for i in 5:
					b.smoke.add(from + Vector2(randf_range(-16, 16), randf_range(-12, 12)), randf_range(60, 110), randf_range(1.4, 2.6), Puffs.SMOKE, Color(0.9, 0.9, 0.9, 0.7))
				b._sparks.append(["asroc", from, b.pos(e[3], e[4]), 0.0, e[5] / float(Sim.TPS), "mk46"])
				b._tags.append([from - Vector2(0, 60), Data.WEAPONS[e[2]].name.to_upper(), Color(1.0, 0.9, 0.6), 0.0])
				b.sound("asm", from, -5.0)
		"rbu":
			var s: Sim.Ship = e[1]
			if s.team == b.me.team or b.reveal or sim.visible(s):
				var v: ShipView = b.ship_views.get(s.id)
				var from := v.position + v.along(0.36) if v else b.pos(s.x, s.y)
				var to := b.pos(e[2], e[3])
				for i in 10:
					b._sparks.append(["rocket", from, to + Vector2.from_angle(i * 2.4) * (14 + 11 * i) * Vector2(1, 0.8), -i * 0.11, 0.85 + 0.02 * i, 0.0])
				b.sound("flare", from, -2.0)
		"sub_hurt":
			var s: Sim.Sub = e[1]
			b._log("damage", s.team, b.tagged(s) if s.team == b.me.team else Data.label(s.type), e[2], e[3], b.pos(s.x, s.y))
			_column(b.pos(s.x, s.y), 1.1)
			if s.alive: b.say("%s is hit, water is coming in." % b.called(s) if s.team == b.me.team else "Hit on an enemy submarine!", b.tone(s, Color(1, 0.6, 0.4)) if s.team == b.me.team else Color(0.6, 1, 0.65))
		"sub_home":
			if e[1].fleet == b.me and not e[1].up: b.say("%s is damaged and goes home for repairs." % e[1].name, Color(1, 0.75, 0.45))
		"sub_up":
			var s: Sim.Sub = e[1]
			_blown[s.id] = b.sim.tick
			var p := b.pos(s.x, s.y)
			if sees(s):
				b.say("Emergency blow! %s is coming up." % (b.called(s) if s.team == b.me.team else "The enemy submarine"), b.tone(s, Color(1, 0.6, 0.4)) if s.team == b.me.team else Color(0.6, 1, 0.65))
				b.hud.ping(p, Color(1, 0.7, 0.4))
				var o := _boat(s)
				for i in 16:
					var q := spot(o, randf_range(-0.5, 0.5), 0.06 * (1 if i % 2 else -1))
					b.smoke.add(q - Vector2(0, randf_range(0, 22)), randf_range(34, 70), randf_range(0.9, 2.2), Puffs.SMOKE, Color(0.9, 0.98, 1.0, 0.8))
					b.foam.add(q, randf_range(60, 120), 2.6, Puffs.RING, Color(0.92, 1, 1, 0.8))
				b.sound("splash", p, -1.0)
		"sub_down":
			if e[1].fleet == b.me: b.say("%s has stopped the water and dives." % e[1].name, Color(0.65, 0.85, 1.0))
		"sub_fixed":
			if e[1].fleet == b.me: b.say("%s is repaired and leaves again." % e[1].name, Color(0.65, 0.85, 1.0))
		"sub_lost":
			var s: Sim.Sub = e[1]
			var p := b.pos(s.x, s.y)
			b._log("kill", s.team, b.tagged(s), e[2], e[3], p)
			b.say(Battle.start(("%s is lost." if not e[4] else "%s goes down. The crew gets out.") % b.called(s)), b.tone(s, Color(1, 0.45, 0.35)) if s.team == b.me.team else Color(0.6, 1, 0.65))
			b.hud.ping(p, Color.WHITE)
			if s.fleet == b.me:
				b._last_alert = p
				b.announce("SUBMARINE LOST", "%s%s    V: look there" % [s.name, ", the crew gets out" if e[4] else ""], true, 4.0)
			var o := _boat(s)
			o.position = p
			o.rises = e[4]
			o.lost = 4.2 if o.rises else 0.0      # It is already up, or never gets there.
			o.shown = 1.0
			if not o.rises: _column(p, 1.7)
			b._fight = 8.0


func _bubbles(p: Vector2, r: float, n: int) -> void:
	for i in n:
		b.foam.add(p + Vector2.from_angle(randf() * TAU) * randf() * r * Vector2(1, 0.8), randf_range(10, 30), randf_range(0.8, 2.0), Puffs.RING, Color(0.92, 1, 1, 0.75))


## Something went off below: a dome of white water, then a tall column.
func _column(p: Vector2, size: float) -> void:
	b.light.add(p, 200 * size, 0.2, Puffs.GLOW, Color(0.45, 0.85, 0.95, 0.5))
	for i in int(14 * size):
		var up := randf()
		b.smoke.add(p + Vector2(randf_range(-26, 26) * (1.25 - up), -150 * up) * size, randf_range(44, 84) * size * (1.15 - 0.5 * up), randf_range(0.9, 2.1), Puffs.SMOKE, Color(0.9, 0.97, 1.0, 0.85))
	for i in 4:
		b.foam.add(p, (120 + 110 * i) * size, 0.9 + 0.5 * i, Puffs.RING, Color(0.92, 1, 1, 0.95 - 0.2 * i))
	for i in int(10 * size):
		b.foam.add(p + Vector2.from_angle(randf() * TAU) * randf() * 70 * size, randf_range(60, 120) * size, randf_range(3.5, 7.0), Puffs.SMOKE, Color(0.85, 0.96, 0.98, 0.5))
	b.wave(p, 300 * size, 0.7, 0.0028 * size)
	b.sound("deep", p, -1.0)


## A torpedo under a ship: the water lifts it up.
func _under(s: Sim.Ship, cell: int, from: int, snaps: bool) -> void:
	var v: ShipView = b.ship_views.get(s.id)
	if not v:
		return
	var p := v.position + v.section(cell, from * 0.07)
	var see: bool = s.team == b.me.team or b.reveal or b.sim.visible(s)
	if not see:
		b.light.add(p, 320, 0.5, Puffs.GLOW, Color(0.7, 0.9, 1.0, 0.5))
		return
	_column(p, 1.9 if snaps else 1.5)
	v.hit(Vector2.UP, 0.1)
	b.light.add(p, 170, 0.3, Puffs.GLOW, Color(1, 0.65, 0.3, 0.6))
	for i in 8:
		b._sparks.append(["scrap", p, Vector2.from_angle(randf() * TAU) * randf_range(50, 170) - Vector2(0, 90), 0.0, randf_range(0.7, 1.4), 1.0])
	b._flash = minf(0.12, b._flash + 0.05 * clampf(b.cam.zoom.x, 0.2, 1.0))
	b._kick += Vector2(randf_range(-1, 1), -4.0)
	b.sound("hit", p, -4.0)
	if s.team == b.me.team:
		b._last_alert = p
	if snaps:
		b._tags.append([p - Vector2(0, 80), "BACK BROKEN", Color(1, 0.6, 0.35), 0.0])


## Comes up through the foam and sinks from there, or goes down where it is.
func _lost(o: Boat, delta: float) -> void:
	var was := o.lost
	o.lost += delta
	var t := o.lost
	if t < 11.0 and int(t * 16.0) != int(was * 16.0):
		var q := spot(o, randf_range(-0.45, 0.45), randf_range(-0.07, 0.07))
		b.foam.add(q, randf_range(18, 60), randf_range(1.0, 2.2), Puffs.RING, Color(0.92, 1, 1, 0.8))
		b.foam.add(q, randf_range(40, 90), randf_range(2.0, 4.0), Puffs.SMOKE, Color(0.86, 0.97, 1.0, 0.45 if o.rises and t < 5.0 else 0.25))
		if randf() < 0.35:
			b.foam.add(q + Vector2(randf_range(-40, 40), randf_range(-24, 24)), randf_range(80, 150), 13.0, Puffs.SMOKE, Color(0.02, 0.03, 0.04, 0.3))
	if not o.rises:
		o.material.set_shader_parameter("gone", smoothstep(2.0, 8.0, t))
		o.scale = Vector2.ONE * o.l / Art.meta[o.s.type].px * (1.0 - 0.16 * smoothstep(0.0, 8.0, t))
		if t > 1.2 and was <= 1.2:      # Something inside lets go.
			_column(spot(o, randf_range(-0.3, 0.3)), 0.9)
		if t > 11.0:
			_end(o)
		return
	o.deep = move_toward(o.deep, 0.0, delta * 0.5)
	if t > 4.2 and t < 8.0 and randf() < delta * 9.0:
		b.smoke.add(spot(o, 0.1) - Vector2(0, 14), randf_range(40, 80), randf_range(2.0, 4.0), Puffs.PLUME, Color(0.1, 0.1, 0.1, 0.6))
	if t > 4.4 and t < 8.0 and int(t * 1.6) != int(was * 1.6):
		b.rafts.append([spot(o, randf_range(-0.2, 0.2), 0.1), Vector2(randf_range(-9, 9), randf_range(9, 18)), 0.0])
	if t > 8.0:
		# From here on it sinks like any other ship.
		var v := ShipView.new().setup(o.s, b)
		v.position = o.position
		v.shown = 1.0
		v._raw = o.raw
		v.heading = o.heading
		v._turn()
		b.ships.add_child(v)
		b.ship_views[o.s.id] = v
		v.sink(Hull.Fate.SUNK)
		_end(o)


func _end(o: Boat) -> void:
	boats.erase(o.s.id)
	o.queue_free()
