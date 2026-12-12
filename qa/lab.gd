extends Node
## Stages clips inside the real game. Record them with:  python3 qa/record.py
## Watch one live with:  godot res://qa/lab.tscn -- --clip=salvo

const CLIPS := {   # seconds, side, zoom
	"fires": [34.0, "usa", 1.5], "launches": [46.0, "russia", 1.15],
	"blasts": [33.0, "usa", 1.7], "magazine": [34.0, "usa", 1.25],
	"night": [44.0, "usa", 0.6], "storm": [34.0, "russia", 0.6], "dusk": [18.0, "usa", 0.8],
	"first": [60.0, "usa", 0.8], "tutorial": [100.0, "usa", 0.8], "licenses": [13.0, "usa", 0.8],
	"listen": [62.0, "usa", 1.2],
	"reds": [44.0, "russia", 0.6], "paused": [22.0, "usa", 0.6],
	"lean": [66.0, "usa", 2.6], "lean_rus": [44.0, "russia", 2.6], "low": [40.0, "usa", 0.78], "surfaced": [56.0, "usa", 1.3],
	"subhunt": [42.0, "usa", 1.25], "torpedo": [34.0, "usa", 1.6], "orphan": [20.0, "usa", 1.6], "seekers": [22.0, "usa", 1.7], "subloss": [40.0, "usa", 1.7], "oscarfire": [32.0, "russia", 0.95], "rbu": [26.0, "russia", 1.5], "subwar": [60.0, "usa", 0.5], "debrief": [42.0, "usa", 0.8],
	"passing": [62.0, "usa", 0.95], "slide": [44.0, "usa", 3.0],
	"deckfire": [44.0, "usa", 2.9], "deckhit": [34.0, "russia", 3.1],
	"progress": [52.0, "usa", 0.55], "log": [34.0, "usa", 0.5], "names": [26.0, "usa", 0.5], "eject": [50.0, "usa", 3.2],
	"menu": [5.0, "usa", 0.8], "lobby": [19.0, "usa", 0.8], "career": [28.0, "usa", 0.8], "ladder": [13.0, "usa", 0.8], "arsenal": [16.0, "usa", 0.8], "deck": [14.0, "usa", 1.5], "deck_rus": [12.0, "russia", 1.5],
	"strike_rus": [34.0, "russia", 0.5], "g_plan": [48.0, "russia", 0.95], "g_vampire": [70.0, "usa", 0.9], "f_cat": [6.5, "usa", 4.2], "f_ski": [6.5, "russia", 4.2], "f_fox": [9.0, "usa", 3.6], "f_merge": [7.0, "usa", 4.0], "f_flares": [8.0, "usa", 3.2], "f_guns": [6.0, "usa", 3.6], "f_head": [3.1, "usa", 2.6], "tg_usa": [9.0, "usa", 3.0], "tg_rus": [9.0, "russia", 3.0], "tg_duel": [20.0, "usa", 1.7], "ai_stack": [44.0, "usa", 0.5], "strike_usa": [46.0, "usa", 0.55],
	"holds": [18.0, "usa", 0.62], "breaks": [23.0, "usa", 0.62], "dogfight": [18.0, "usa", 0.7], "missiles": [33.0, "usa", 1.9], "flares": [14.0, "russia", 1.5],
	"notch": [24.0, "russia", 1.35], "rolls": [32.0, "usa", 3.0], "crash": [47.0, "usa", 3.2], "guns": [13.0, "usa", 1.9], "shipguns": [20.0, "usa", 1.0], "altitude": [24.0, "usa", 1.1], "settings": [12.0, "usa", 0.8],
	"controls": [30.0, "usa", 0.6], "b52": [47.0, "usa", 0.62], "slava": [22.0, "russia", 0.8], "sink": [50.0, "usa", 2.5], "saved": [46.0, "usa", 1.25], "lost": [48.0, "usa", 1.25], "endings": [70.0, "usa", 1.95], "plan": [60.0, "russia", 0.55], "bombers": [34.0, "russia", 0.6], "wounds": [30.0, "usa", 2.6], "map": [24.0, "russia", 0.2], "battle": [40.0, "usa", 0.45],
}
var b: Battle
var clip := "holds"
var left := 10.0
var cue: Array = []       ## [time, what to do]
var follow: Callable
var t := 0.0
var eye := Vector2.ZERO    ## Where a moving camera is. A lambda cannot keep a local variable.


func _ready() -> void:
	Seek.ask_at = 1 << 40      # Battles of the lab never ask for a quick match.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--clip="):
			clip = a.trim_prefix("--clip=")
	seed(hash(clip))
	Sfx.keep = false
	for k: String in Sfx.VOLUME: Sfx.set_level(k, Sfx.VOLUME[k])      # Not what the player has set.
	for k: String in Sfx.level:
		if k == "names" or k.begins_with("log_"): Sfx.level[k] = 1.0 if k in ["names", "log_kill", "log_ours", "log_theirs"] else 0.0      # As a new player has them.
	Sfx.level.first = float(clip == "first")
	Sfx.last = {"side": "usa", "level": "easy"}
	left = CLIPS[clip][0]
	if clip in ["menu", "arsenal", "settings", "first", "tutorial", "licenses", "lobby"]:
		var m: Control = load("res://game/menu.tscn").instantiate()
		add_child(m)
		if clip == "settings":
			_settings(m)
		if clip == "first":
			_first(m)
		if clip in ["tutorial", "licenses", "lobby"]:
			call("_" + clip, m)
		if clip == "arsenal":
			m.arsenal.call_deferred()
			var show := ["f14b", "phoenix", "amraam", "sidewinder", "b52h", "kuznetsov", "slava", "bazalt", "r73", "su33"]
			for i in show.size():
				at(i * 1.6, func() -> void:
					var a: Arsenal = m.get_child(-1)
					a.side = "usa" if i < 5 else "russia"
					a.pick = show[i])
		return
	if clip == "debrief":
		_debrief()
		return
	if clip == "career":
		_career()
		return
	if clip == "ladder":
		_ladder()
		return
	if "--hires" in OS.get_cmdline_user_args(): _hires()
	Battle.config = {"nation": CLIPS[clip][1], "level": "normal", "seed": 11, "mood": arg("mood", clip if clip in Mood.ALL else {"fires": "dusk", "launches": "night"}.get(clip, "dawn" if clip.begins_with("f_") else "day"))}
	for a in OS.get_cmdline_user_args():      # --mood=night shows any clip at another time of day.
		if a.begins_with("--mood="): Battle.config.mood = a.trim_prefix("--mood=")
	b = load("res://game/battle.tscn").instantiate()
	add_child(b)
	b.frozen_hud = true
	b.hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.cam.zoom = Vector2.ONE * float(arg("zoom", str(CLIPS[clip][2])))
	b.admirals.clear()
	call("_" + clip)
	# Pictures for the page of the game: --still=12.5,20 saves them at these seconds, --bare leaves out everything written.
	for a in OS.get_cmdline_user_args():
		if a == "--bare":
			b.hud.visible = false
			b.over.visible = false
		if a.begins_with("--still="):
			for x in a.trim_prefix("--still=").split(","):
				cue.append([float(x), func() -> void:
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("res://build/tmp/still_%s_%s%s.png" % [clip, x, "" if b.mood.kind == "day" or clip in Mood.ALL else "_" + b.mood.kind])])
			cue.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
			left = cue[-1][0] + 0.5


## --hires: the sheets qa/trailer_jets.py renders at a higher resolution, for close-ups in the trailer.
func _hires() -> void:
	if Art.meta.is_empty(): Art._load()
	var dir := ProjectSettings.globalize_path("res://build/trailer/units/")
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "units.json"))
	for n: String in meta:
		var img := Image.load_from_file(dir + n + ".png")
		if img == null: continue
		img.generate_mipmaps()
		var m: Dictionary = Art.meta[n].duplicate()
		m.merge(meta[n], true)
		Art.meta[n] = m
		Art.tex[n] = ImageTexture.create_from_image(img)
		print("HIRES ", n, " ", img.get_size())


## --mood=night and --zoom=0.4 show a clip in another light and from further away.
static func arg(name_: String, other: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name_): return a.get_slice("=", 1)
	return other


func _process(delta: float) -> void:
	t += delta
	while not cue.is_empty() and cue[0][0] <= t:
		cue.pop_front()[1].call()
	if follow.is_valid():
		follow.call()
	left -= delta
	if left <= 0.0:
		get_tree().quit()


func at(time: float, f: Callable) -> void:
	cue.append([time, f])


func look(x: float, y: float) -> void:
	b.look_at_map(Vector2(x, y) * Battle.PX)


## A pointer that can be seen in the recording.
func pointer() -> Node2D:
	var dot := Node2D.new()
	dot.draw.connect(func() -> void:
		dot.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(0, 30), Vector2(8, 23), Vector2(21, 22)]), Color.WHITE)
		dot.draw_polyline(PackedVector2Array([Vector2.ZERO, Vector2(0, 30), Vector2(8, 23), Vector2(21, 22), Vector2.ZERO]), Color.BLACK, 2.0))
	return dot


## Every page after a battle that two computers have fought before the recording starts.
func _debrief() -> void:
	var s := Sim.new([{"team": 0, "nation": "usa"}, {"team": 1, "nation": "russia"}], 507)
	var ai := [Admiral.new(s, 0, "hard", 9), Admiral.new(s, 1, "normal", 507)]
	var j := Journal.new(s, 0, "normal", 507)
	while s.winner < 0 and s.tick < 30000:
		for x: Admiral in ai: x.step()
		s.step()
		j.take()
		s.events.clear()
	j.finish()
	s.dispose()
	var d := Debrief.open(j, self)
	d.buttons = [["Main menu", func() -> void: pass], ["Fight again", func() -> void: pass]]
	d.frozen = true
	var dot := pointer()
	d.add_child(dot)
	var size := get_viewport().get_visible_rect().size
	var goal := [size * Vector2(0.5, 0.6)]
	dot.position = goal[0]
	follow = func() -> void:
		dot.position = dot.position.lerp(goal[0], 0.07)
		d.mouse = dot.position
	var to := func(time: float, x: float, y: float) -> void: at(time, func() -> void: goal[0] = size * Vector2(x, y))
	for i in range(1, 7):
		to.call(5.0 * i + 0.4, 0.085 + 0.139 * i, 0.107)
		at(5.0 * i + 1.6, func() -> void: d._go(i))
	to.call(7.2, 0.3, 0.35)
	to.call(8.4, 0.75, 0.35)
	to.call(12.2, 0.15, 0.34)
	at(13.4, func() -> void: d._click(dot.position))
	to.call(17.4, 0.25, 0.4)
	to.call(22.2, 0.15, 0.4)
	at(23.4, func() -> void: d._click(dot.position))
	to.call(32.4, 0.4, 0.5)
	for i in 30: at(33.5 + i * 0.22, func() -> void: d._roll["log"] = int(d._roll.get("log", 0)) + 3)
	cue.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])


## Puts a whole fleet somewhere, in formation.
func place(fleet: int, x: int, y: int) -> void:
	var f := b.sim.fleets[fleet]
	f.mx = x * Sim.U
	f.my = y * Sim.U
	for s in f.ships:
		s.x = f.mx + (Sim.SLOTS[s.slot][0] * Sim.U * f.face if s.slot >= 0 else 0)
		s.y = f.my + (Sim.SLOTS[s.slot][1] * Sim.U if s.slot >= 0 else 0)
		s.px = s.x
		s.py = s.y
	for p in f.planes:
		if not p.raid:
			p.x = f.mx; p.y = f.my; p.px = p.x; p.py = p.y


## Lets water into a ship on one side, and nobody pumps: the crew of the lab decides how far she leans. Sections from a to z, percent.
func flood(s: Sim.Ship, a: int, z: int, side: int, full: int) -> void:
	for i in s.hull.n:
		if i >= a and i <= z and (absi(s.hull.list) < 230 and s.hull.flooded() < 80 or full < 30):
			s.hull.water[i] = move_toward(s.hull.water[i], Hull.FULL * full / 100, 2500)
			s.hull.side[i] = side * 100
		s.hull.hole[i] = 0
	s.hull.ballast = 0
	s.hull._lean()


## Moves a submarine, heading that way.
func boat(fleet: int, i: int, x: float, y: float, dir: int) -> Sim.Sub:
	var s: Sim.Sub = b.sim.fleets[fleet].subs[i]
	s.x = int(x * Sim.U)
	s.y = int(y * Sim.U)
	s.px = s.x
	s.py = s.y
	s.dir = dir
	s.gx = s.x
	s.gy = s.y
	return s


func know(team: int) -> void:
	for s in b.sim.ships:
		if s.team != team:
			s.seen = b.sim.tick
			s.lx = s.x
			s.ly = s.y


func launch(n: int, weapon: String, from: int, to: int, x: float, y: float) -> void:
	var src := b.sim.fleets[from].ships[1]
	for i in n:
		var ts := b.sim.fleets[to].ships
		var target: Sim.Ship = ts[i % ts.size()]
		target.seen = b.sim.tick; target.lx = target.x; target.ly = target.y
		b.sim._launch_asm(src, weapon, target, b.sim._fan() / 3, 512 if from else 0)
		var m: Sim.Missile = b.sim.missiles[-1]
		m.x = int((x + randf() * 5.0) * Sim.U)
		m.y = int((y + (randf() - 0.5) * 17.0) * Sim.U)
		m.px = m.x
		m.py = m.y
		m.born -= 60


## Two helicopters listen, find an Oscar and go for it.
func _subhunt() -> void:
	place(0, 30, 30)
	place(1, 92, 30)
	b.sim.zones.clear()
	b.order({"t": "air", "scout": 0, "defend": 0})
	var boss := boat(1, 0, 41, 29.5, 512)
	boss.skin = 92
	boat(0, 0, 12, 50, 0)
	var n := 0
	for p in b.me.planes:
		if p.asw:
			p.st = Sim.P.AIR
			p.out_until = 99999
			p.x = int((36.5 + n % 2 * 2) * Sim.U)
			p.y = int((26 + n * 2.4) * Sim.U)
			p.px = p.x; p.py = p.y; p.gx = p.x; p.gy = p.y
			p.timer = 1
			n += 1
	at(20.0, func() -> void: boss.skin = 0)
	at(31.0, func() -> void:      # The end of it, should nobody have come back with a torpedo.
		if boss.alive: Deep._hurt_sub(b.sim, boss, b.me, "sh60", "mk46", 990, boss.dir + 256); boss.hull.fate = Hull.Fate.SUNK; Deep.lost(b.sim, boss))
	eye = Vector2(39, 30)
	follow = func() -> void:
		if boss.alive: eye = eye.lerp(Vector2(boss.x, boss.y) / Sim.U, 0.01)
		look(eye.x, eye.y)


## Torpedoes from nowhere, seen from the ships they are meant for.
func _torpedo() -> void:
	place(0, 30, 30)
	place(1, 92, 30)
	b.sim.zones.clear()
	b.order({"t": "air", "scout": 0, "defend": 0})
	for p in b.me.planes.duplicate():
		if p.asw: p.st = Sim.P.REARM; p.timer = 99999
	boat(0, 0, 12, 50, 0)
	var boss := boat(1, 0, 42.5, 25, 512)
	for o in b.me.ships: o.towed = 0
	var burke: Sim.Ship = b.me.ships[2]
	var go := func(t: Sim.Ship, n: int) -> void:
		for i in n:
			var q := Deep._torpedo(b.sim, "type65", boss.x, boss.y, t, b.sim.fleets[1], boss.name)
			q.dir = (q.dir + i * 40 - 20) & 1023
	at(0.6, func() -> void: go.call(burke, 2))
	at(13.0, func() -> void: go.call(b.me.carrier, 2))
	eye = Vector2(36.5, 26)
	follow = func() -> void:
		var all := b.sim.torps.filter(func(q: Sim.Torpedo) -> bool: return q.alive)
		if not all.is_empty(): eye = eye.lerp(Vector2(all[0].x, all[0].y) / Sim.U, 0.03)
		look(eye.x, eye.y)


## Two torpedoes for a Burke that something else sinks just before they arrive: they run on and fizzle out, nothing vanishes.
func _orphan() -> void:
	place(0, 30, 30)
	place(1, 92, 30)
	b.sim.zones.clear()
	b.order({"t": "air", "scout": 0, "defend": 0})
	for p in b.me.planes.duplicate():
		if p.asw: p.st = Sim.P.REARM; p.timer = 99999
	boat(0, 0, 12, 50, 0)
	var boss := boat(1, 0, 42.5, 25, 512)
	for o in b.me.ships: o.towed = 0
	var burke: Sim.Ship = b.me.ships[2]
	at(0.6, func() -> void:
		for i in 2:
			var q := Deep._torpedo(b.sim, "type65", boss.x, boss.y, burke, b.sim.fleets[1], boss.name)
			q.dir = (q.dir + i * 40 - 20) & 1023)
	follow = func() -> void:
		var all := b.sim.torps.filter(func(q: Sim.Torpedo) -> bool: return q.alive)
		if not burke.alive or all.is_empty(): pass
		elif IMath.dist(all[0].x - burke.x, all[0].y - burke.y) < 3 * Sim.U and burke.hull.fate == Hull.Fate.AFLOAT:      # Something else got her first.
			burke.hull.fate = Hull.Fate.SUNK
			b.sim._fate(burke)
		eye = eye.lerp(Vector2(all[0].x, all[0].y) / Sim.U if not all.is_empty() else eye, 0.03)
		look(eye.x, eye.y)
	eye = Vector2(36.5, 26)


## One floods, blows its tanks, comes up and is lost there, so the crew gets out. The other one never comes up.
func _subloss() -> void:
	place(0, 14, 10)
	place(1, 92, 30)
	b.sim.zones.clear()
	b.sim._add_sub(b.me, "losangeles", 0, 0)
	var one := boat(0, 0, 40, 28, 40)
	var two := boat(0, 1, 46, 33, 480)
	one.away_until = 99999
	two.away_until = 99999
	one.gx += 6 * Sim.U
	two.gx -= 6 * Sim.U
	var foe := b.sim.fleets[1]
	at(2.5, func() -> void:
		Deep._hurt_sub(b.sim, one, foe, "ka27", "umgt", 120, one.dir + 256)
		for p in one.hull.parts:      # So that the clip always shows the same.
			if p.kind == "tanks": p.broken = 0; p.wreck = false
		one.hull._runs.clear()
		one.hull.hole[4] = 420)
	at(4.5, func() -> void: b.picked = one)
	at(17.0, func() -> void: b.picked = null)
	at(18.0, func() -> void: one.hull.fate = Hull.Fate.SUNK; Deep.lost(b.sim, one))
	at(31.0, func() -> void:
		Deep._hurt_sub(b.sim, two, foe, "ka27", "umgt", 360, two.dir + 256)
		two.hull.fate = Hull.Fate.SUNK
		Deep.lost(b.sim, two))
	var to := func() -> Vector2: return Vector2(one.x, one.y) if t < 29.0 else Vector2(two.x, two.y)
	eye = to.call() / Sim.U
	follow = func() -> void:
		eye = eye.lerp(to.call() / Sim.U, 0.04)
		look(eye.x, eye.y)


## Twenty-four Granits out of the sea.
func _oscarfire() -> void:
	place(0, 14, 30)
	place(1, 80, 30)
	b.sim.zones.clear()
	b.order({"t": "air", "scout": 0, "defend": 0})
	var boss := boat(0, 0, 34, 30, 30)
	b.me.hunt = false
	boss.asm_n = 24
	for o in b.me.ships: o.asm_n = 0
	b.sim.fleets[1].subs.clear()
	b.sim.subs.assign([boss])
	know(0)
	at(2.5, func() -> void:
		know(0)
		b.order({"t": "strike", "target": b.sim.fleets[1].carrier.id, "pct": 100}))
	eye = Vector2(35, 30)
	follow = func() -> void:
		var ms := b.sim.missiles.filter(func(m: Sim.Missile) -> bool: return m.type == "granit")
		if ms.size() > 16 or t > 14.0 and not ms.is_empty():
			var sum := Vector2.ZERO
			for m: Sim.Missile in ms: sum += Vector2(m.x, m.y) / ms.size()
			eye = eye.lerp(sum / Sim.U, 0.02)
		look(eye.x, eye.y)


## The Kuznetsov group against torpedoes and a submarine that came too close.
func _rbu() -> void:
	place(0, 30, 30)
	place(1, 92, 30)
	b.sim.zones.clear()
	b.order({"t": "air", "scout": 0, "defend": 0})
	for p in b.me.planes:
		if p.asw: p.st = Sim.P.REARM; p.timer = 99999
	boat(0, 0, 12, 50, 0)
	var boss := boat(1, 0, 39, 33, 512)
	boss.away_until = 99999
	boss.gx = 33 * Sim.U
	boss.gy = 32 * Sim.U
	boss.pace = 60
	for o in b.me.ships: o.towed = 0
	at(0.5, func() -> void:
		for i in 2:
			var q := Deep._torpedo(b.sim, "mk48", boss.x, boss.y, b.me.carrier, b.sim.fleets[1], boss.name)
			q.dir = (q.dir + i * 40 - 20) & 1023)
	follow = func() -> void: look(34.2, 31)


## A whole battle, both sides played by the computer, where the submarines are.
func _subwar() -> void:
	b.admirals = [Admiral.new(b.sim, 0, "hard", 5), Admiral.new(b.sim, 1, "hard", 6)]
	place(0, 30, 30)
	place(1, 72, 30)
	boat(0, 0, 47, 22, 0)
	boat(1, 0, 54, 37, 512)
	b.reveal = true
	b.hud.visible = true
	follow = func() -> void: look(50, 30)


func _deck() -> void:
	b.order({"t": "air", "scout": 20, "defend": 80})
	b.sim.fleets[0].carrier.dir = 0
	follow = func() -> void: look(b.me.carrier.x / float(Sim.U), b.me.carrier.y / float(Sim.U))


func _deck_rus() -> void:
	_deck()


func _strike_rus() -> void:
	place(0, 22, 30)
	place(1, 62, 30)
	b.order({"t": "stance", "v": 1})
	for i in 4: b.sim._add_plane(b.me, "tu22m3")
	know(0)
	look(27, 30)
	at(2.0, func() -> void:
		know(0)
		b.strike(100))        # R: the plan opens with everything that reaches.
	at(4.5, b.fire_plan)       # R again: carried out.
	follow = func() -> void:
		if b.sim.tick % 40 == 0: know(0)
		# Travel along with the first missiles.
		var far := 0.0
		for m in b.sim.missiles:
			if m.kind == 0 and m.team == 0: far = maxf(far, m.x / float(Sim.U))
		if far > 0.0:
			var c: float = (b.cam.position.x) / Battle.PX
			look(lerpf(c, clampf(far - 4.0, 27, 58), 0.05), 30)


## Trailer: one jet leaves the deck, close up and a little slower. The others stay parked.
func _takeoff(team: int, type: String) -> void:
	b.sim.zones.clear()
	b.hud.visible = false
	var mine := b.sim.fleets.find(b.me)      # Whose deck: the side the clip plays.
	place(mine, 40, 30)
	place(1 - mine, 95, 30)
	var f := b.me
	var c := f.carrier
	c.dir = 0 if team == 0 else 512
	var jet: Array = [null]
	for p in f.planes:
		if p.type == type and jet[0] == null and p.st < Sim.P.AIR:
			jet[0] = p
			p.st = Sim.P.READY
		else:
			p.st = Sim.P.REARM if p.st != Sim.P.READY else p.st
			p.timer = 1 << 30
			p.role = Sim.Role.STRIKE
	var q: Sim.Jet = jet[0]
	q.role = Sim.Role.SCOUT
	Engine.time_scale = 0.7
	b.cam.position = b.at(c, b.alpha)
	b.cam.zoom = Vector2.ONE * 3.4
	at(0.6, func() -> void:
		q.st = Sim.P.QUEUED
		f.deck_free = b.sim.tick)
	follow = func() -> void:
		for p in f.planes:
			if p != q and p.st == Sim.P.QUEUED: p.st = Sim.P.READY
		if q.st == Sim.P.AIR:
			q.out_until = 1 << 30
			q.timer = 1 << 30
			q.gx = q.x + (40 if team == 0 else -40) * Sim.U
			q.gy = q.y
			b.cam.position = b.cam.position.lerp(b.over_sea(q) + Vector2(0, 10), 0.05)
			b.cam.zoom = b.cam.zoom.lerp(Vector2.ONE * 2.6, 0.01)
		else:
			b.cam.position = b.cam.position.lerp(b.at(c, b.alpha), 0.2)


func _tg_usa() -> void:
	_takeoff(0, "f14b")


func _tg_rus() -> void:
	_takeoff(1, "su33")


## Trailer: a Tomcat and a Flanker in five shots, each set up anew: a Phoenix the Su-33 notches, the merge,
## an R-73 the Tomcat flares, guns, and both nose to nose. Nobody can die, and the film ends before it would matter.
func _tg_duel() -> void:
	_empty()
	place(0, 8, 30)
	place(1, 92, 30)
	var us := _solo("f14b", 0, 45.8, 30, 0)
	var them := _solo("su33", 1, 54.2, 30.6, 512)
	Engine.time_scale = 0.75
	var shot := [0, 1.7]           # Which shot, and the zoom it wants.
	var put := func(p: Sim.Jet, x: float, y: float, dir: int) -> void:
		p.x = int(x * Sim.U); p.y = int(y * Sim.U); p.px = p.x; p.py = p.y; p.dir = dir
		p.gx = p.x + int(cos(dir * TAU / 1024) * 40 * Sim.U); p.gy = p.y + int(sin(dir * TAU / 1024) * 40 * Sim.U)
		p.timer = 1 << 30
		p.notch_until = 0; p.dodge = 0; p.merged_until = 0
	var arm := func(p: Sim.Jet, w: String, gun: int) -> void:
		p.aams.clear()
		if w: p.aams = [[w, 1, 300000, 9]]
		p.gun = gun
		p.next_shot = b.sim.tick + 10
	arm.call(us, "phoenix", 0)
	arm.call(them, "", 0)
	us.next_shot = b.sim.tick + 8
	b.cam.zoom = Vector2.ONE * 1.7
	b.cam.position = Vector2(50, 30.3) * Battle.PX
	at(4.6, func() -> void:          # The merge: nose to nose, close.
		b.sim.missiles.clear()
		put.call(us, 48.4, 30, 0); put.call(them, 51.6, 30.25, 512)
		arm.call(us, "", 0); arm.call(them, "", 0)
		shot[0] = 1; shot[1] = 3.0
		b.cam.position = Vector2(50, 30.1) * Battle.PX)
	at(7.2, func() -> void:          # The Flanker sits behind the Tomcat: an R-73, flares.
		b.sim.missiles.clear()
		put.call(us, 50.5, 30, 0); put.call(them, 46.0, 30.3, 0)
		arm.call(us, "", 0); arm.call(them, "r73", 0)
		them.next_shot = b.sim.tick + 6
		shot[0] = 2; shot[1] = 2.6)
	at(12.0, func() -> void:         # Guns: the Flanker on the Tomcat's tail, the Tomcat jinks.
		b.sim.missiles.clear()
		put.call(us, 50.2, 30, 0); put.call(them, 48.9, 30.2, 0)
		arm.call(us, "", 0); arm.call(them, "", 0)
		shot[0] = 3; shot[1] = 3.2)
	at(16.6, func() -> void:         # Nose to nose.
		b.sim.missiles.clear()
		put.call(us, 46.0, 30, 0); put.call(them, 54.0, 30.05, 512)
		Engine.time_scale = 0.35       # Slow, the way films stretch the last second.
		arm.call(us, "", 0); arm.call(them, "", 0)
		shot[0] = 4; shot[1] = 2.8
		b.cam.position = Vector2(50, 30) * Battle.PX)
	follow = func() -> void:
		for o in b.sim.ships: o.seen = -(1 << 30)     # Scouts keep away from ships they saw lately.
		for p: Sim.Jet in [us, them]:
			p.seen = b.sim.tick
			p.role = Sim.Role.SCOUT      # Or the air plan calls them home to defend.
			if p.st == Sim.P.HOME: p.st = Sim.P.AIR      # Out of missiles is no reason to land in a film.
			p.hp = 99
			p.out_until = 1 << 30
			if shot[0] in [1, 4]:        # Straight at each other.
				var o: Sim.Jet = them if p == us else us      # Aim past the other: a goal within 3 U counts as reached.
				var v := Vector2(o.x - p.x, o.y - p.y).normalized()
				p.gx = o.x + int(v.x * 20 * Sim.U); p.gy = o.y + int(v.y * 20 * Sim.U); p.timer = 1 << 30
		var d := Vector2(us.x - them.x, us.y - them.y).length() / float(Sim.U)
		if shot[0] == 3:                 # The Tomcat jinks, the Flanker follows and fires.
			us.gx = us.x + 30 * Sim.U; us.gy = int(30.0 * Sim.U + sin(t * 1.6) * 1.4 * Sim.U); us.timer = 1 << 30
			them.gx = us.x + 20 * Sim.U; them.gy = us.y; them.timer = 1 << 30
		if shot[0] in [3, 4] and b.sim.tick != int(get_meta("shot_tick", -1)) and b.sim.tick % 3 == 0:
			set_meta("shot_tick", b.sim.tick)
			if shot[0] == 3 and d < 2.2: b._burst(them, us)
			if shot[0] == 4 and d < 1.0 and not has_meta("cut"):
				set_meta("cut", true)
				print("TG CUT t=%.2f" % t)
			if shot[0] == 4 and d < 3.2:
				b._burst(us, them)
				b._burst(them, us)
		for m in b.sim.missiles:
			m.shake = 200      # Every missile is beaten.
			if m.fooled and not m.notched and not m.has_meta("off"):
				m.set_meta("off", true)      # Away after the flares, not into the tail of the jet.
				m.gx = m.x + 4 * Sim.U; m.gy = m.y + 3 * Sim.U
		for p: Sim.Jet in [us, them]:
			if not p.alive and not has_meta("dead"):
				set_meta("dead", true)
				print("TG DEAD %s at t=%.1f" % [p.type, t])
		var mid := (b.at(us, b.alpha) + b.at(them, b.alpha)) / 2
		var fit := 1920.0 / (Battle.PX * (d + 2.6))      # Both in the picture.
		var to: Vector2 = b.at(us, b.alpha).lerp(mid, 0.4) if shot[0] == 2 else mid
		b.cam.zoom = b.cam.zoom.lerp(Vector2.ONE * minf(shot[1], fit), 0.06)
		b.cam.position = b.cam.position.lerp(to, 0.1)
		var note := "%d %d" % [shot[0], b.sim.missiles.size()]
		if note != str(get_meta("tg", "")):
			set_meta("tg", note)
			print("TG t=%.1f shot=%d missiles=%d" % [t, shot[0], b.sim.missiles.size()])


## ---------------------------------------------------------------- the trailer's opening, shot by shot
## Each shot is its own clip at dawn, with the --hires sheets. Nobody can die: the film ends before it would matter.

## Both jets stay in the air, unhurt, and nothing written shows up.
func _film_keep(js: Array) -> void:
	for o in b.sim.ships: o.seen = -(1 << 30)      # Scouts keep away from ships they saw lately.
	for p: Sim.Jet in js:
		if not p.alive: continue
		p.seen = b.sim.tick
		p.role = Sim.Role.SCOUT
		if p.st == Sim.P.HOME: p.st = Sim.P.AIR
		p.out_until = 1 << 30
		p.wound = Sim.W_.NONE
		p.limp = 0
	b._tags.clear()
	for m in b.sim.missiles: m.shake = 200      # Every missile is beaten.


## Flies at a point and far beyond it: a goal within 3 U counts as reached.
func _aim(p: Sim.Jet, x: float, y: float) -> void:
	var v := Vector2(x * Sim.U - p.x, y * Sim.U - p.y).normalized()
	p.gx = p.x + int(v.x * 30 * Sim.U)
	p.gy = p.y + int(v.y * 30 * Sim.U)
	p.timer = 1 << 30


func _put(p: Sim.Jet, x: float, y: float, dir: int) -> void:
	p.x = int(x * Sim.U); p.y = int(y * Sim.U); p.px = p.x; p.py = p.y; p.dir = dir
	p.gx = p.x + int(cos(dir * TAU / 1024) * 40 * Sim.U); p.gy = p.y + int(sin(dir * TAU / 1024) * 40 * Sim.U)
	p.timer = 1 << 30
	p.notch_until = 0; p.dodge = 0


func _arm(p: Sim.Jet, w: String, gun := 0) -> void:
	p.aams.clear()
	if w: p.aams = [[w, 1, 300000, 9]]
	p.gun = gun
	p.next_shot = 1 << 30


func _film_sea(a: Array, z: Array) -> Array:
	_empty()
	Sfx.level["names"] = 0.0
	b.over.visible = false
	place(0, 4, 4)
	place(1, 96, 56)
	var us := _solo("f14b", 0, a[0], a[1], a[2])
	var them := _solo("su33", 1, z[0], z[1], z[2])
	_arm(us, ""); _arm(them, "")
	us.flares = 6; them.flares = 6; us.chaff = 6; them.chaff = 6
	return [us, them]


func _cam(to: Vector2, zoom: float, k := 0.08, kz := 0.05) -> void:
	b.cam.position = b.cam.position.lerp(to, k)
	b.cam.zoom = b.cam.zoom.lerp(Vector2.ONE * zoom, kz)


## Off the deck: close on the jet at the catapult or the ramp, burners lit, and the camera barely keeps up with it.
func _film_deck(type: String) -> void:
	b.sim.zones.clear()
	b.hud.visible = false
	b.over.visible = false
	Sfx.level["names"] = 0.0
	var mine := b.sim.fleets.find(b.me)
	place(mine, 40, 30)
	place(1 - mine, 95, 30)
	var f := b.me
	var c := f.carrier
	c.dir = 0 if f.face > 0 else 512
	var jet: Array = [null]
	for p in f.planes:
		if p.type == type and jet[0] == null and p.st < Sim.P.AIR:
			jet[0] = p
			p.st = Sim.P.READY
		else:
			p.st = Sim.P.REARM if p.st != Sim.P.READY else p.st
			p.timer = 1 << 30
			p.role = Sim.Role.STRIKE
	var q: Sim.Jet = jet[0]
	q.role = Sim.Role.SCOUT
	Engine.time_scale = 0.5
	var sv: ShipView = b.ship_views[c.id]
	var cats: Array = ShipView.CATS[c.type]
	var cc: Array = cats[q.id % cats.size()]
	var start := func() -> Vector2: return sv.position + sv.deck.position + sv.on_ship(cc[0], cc[1], 0.0)
	b.cam.zoom = Vector2.ONE * 5.2
	b.cam.position = start.call() + Vector2(60 * f.face, -10)
	at(0.6, func() -> void:
		q.st = Sim.P.QUEUED
		f.deck_free = b.sim.tick)
	follow = func() -> void:
		b._tags.clear()
		for p in f.planes:
			if p != q and p.st == Sim.P.QUEUED: p.st = Sim.P.READY
		if q.st == Sim.P.AIR:
			q.out_until = 1 << 30
			q.timer = 1 << 30
			q.hot_until = b.sim.tick + 99
			q.gx = q.x + 40 * f.face * Sim.U
			q.gy = q.y - 3 * Sim.U
			_cam(b.over_sea(q) + Vector2(70 * f.face, 0), 3.0, 0.07, 0.015)
			if not has_meta("off"):
				set_meta("off", true)
				print("FILM off the deck at t=%.2f" % t)
		elif q.st == Sim.P.CAT and b.deck_spots.has(q.id):
			_cam(b.deck_spots[q.id][0] + Vector2(60 * f.face, -10), 4.4, 0.08, 0.02)
		else:
			_cam(start.call() + Vector2(60 * f.face, -10), 5.2, 0.2)


func _f_cat() -> void:
	_film_deck("f14b")


func _f_ski() -> void:
	_film_deck("su33")


## Fox three: the Phoenix leaves the Tomcat, the camera rides along, the Flanker turns side on and dives, it goes past.
func _f_fox() -> void:
	var js := _film_sea([45.0, 30.0, 0], [57.0, 30.4, 512])
	var us: Sim.Jet = js[0]
	var them: Sim.Jet = js[1]
	_arm(us, "phoenix")
	us.next_shot = b.sim.tick + 50
	Engine.time_scale = 0.6
	b.cam.zoom = Vector2.ONE * 4.0
	b.cam.position = b.over_sea(us) + Vector2(150, 0)
	follow = func() -> void:
		_film_keep(js)
		us.hot_until = b.sim.tick + 99
		var m: Sim.Missile = null
		for x in b.sim.missiles:
			if x.alive and x.type == "phoenix": m = x
		if m and not has_meta("fired"):
			set_meta("fired", true); print("FILM fox three at t=%.2f" % t)
		var on_them := has_meta("cut")
		if m and not on_them:
			var gone := Vector2(m.x - us.x, m.y - us.y).length() / Sim.U
			if gone > 1.9:      # Cut: from here we wait with the Flanker.
				set_meta("cut", true); print("FILM cut to the flanker at t=%.2f" % t)
				b.cam.position = b.over_sea(them) + Vector2(-260, 0)
				b.cam.zoom = Vector2.ONE * 3.6
				on_them = true
		if not on_them:
			var to := b.over_sea(us) + Vector2(150, 0)
			if m: to = to.lerp(b._msl_at(m), 0.5)
			_cam(to, 4.0 if m == null else 3.2, 0.08, 0.03)
			return
		var tp := b.over_sea(them)
		if m:
			var d := Vector2(m.x - them.x, m.y - them.y).length() / Sim.U
			Engine.time_scale = 0.25 if d < 4.2 else 0.6
			_cam(tp.lerp(b._msl_at(m), 0.35), clampf(1920.0 / (Battle.PX * (d + 2.4)), 2.6, 3.6), 0.12, 0.05)
		else:
			if not has_meta("gone"):
				set_meta("gone", true); print("FILM phoenix gone at t=%.2f" % t)
			Engine.time_scale = move_toward(Engine.time_scale, 0.6, 0.01)
			_cam(tp, 3.4, 0.08)


## The merge: nose to nose, close, slow as they pass, then both break away.
func _f_merge() -> void:
	var js := _film_sea([46.4, 29.8, 0], [53.6, 30.5, 512])
	var us: Sim.Jet = js[0]
	var them: Sim.Jet = js[1]
	Engine.time_scale = 0.6
	b.cam.zoom = Vector2.ONE * 4.0
	b.cam.position = Vector2(50, 29.85) * Battle.PX
	follow = func() -> void:
		_film_keep(js)
		us.hot_until = b.sim.tick + 99
		them.hot_until = b.sim.tick + 99
		var d := Vector2(us.x - them.x, us.y - them.y).length() / Sim.U
		var past := us.x > them.x
		if not past:
			_aim(us, them.x / float(Sim.U), them.y / float(Sim.U) - 0.4)
			_aim(them, us.x / float(Sim.U), us.y / float(Sim.U) + 0.4)
		elif not has_meta("past"):
			set_meta("past", true); print("FILM merged at t=%.2f" % t)
			_aim(us, us.x / float(Sim.U) + 3, us.y / float(Sim.U) - 6)      # Both break, away from each other.
			_aim(them, them.x / float(Sim.U) - 3, them.y / float(Sim.U) + 6)
		Engine.time_scale = 0.22 if d < 1.4 else 0.6
		var mid := (b.over_sea(us) + b.over_sea(them)) / 2
		_cam(mid, clampf(1920.0 / (Battle.PX * (d + 2.0)), 2.6, 4.2), 0.06, 0.04)


## An R-73 from behind, flares, and it bursts on one of them just behind the Tomcat, which breaks hard.
func _f_flares() -> void:
	var js := _film_sea([50.0, 30.0, 0], [45.4, 30.2, 0])
	var us: Sim.Jet = js[0]
	var them: Sim.Jet = js[1]
	_arm(them, "r73")
	them.next_shot = b.sim.tick + 30
	Engine.time_scale = 0.7
	b.cam.zoom = Vector2.ONE * 3.2
	b.cam.position = (b.over_sea(us) + b.over_sea(them)) / 2
	follow = func() -> void:
		_film_keep(js)
		them.hot_until = b.sim.tick + 99
		var m: Sim.Missile = null
		for x in b.sim.missiles:
			if x.alive and x.type == "r73": m = x
		if m:
			if not has_meta("fired"):
				set_meta("fired", true); print("FILM r73 away at t=%.2f" % t)
			us.hot_until = b.sim.tick + 99
			var d := Vector2(m.x - us.x, m.y - us.y).length() / Sim.U
			Engine.time_scale = 0.3 if d < 3.0 else 0.7
			if m.fooled and not has_meta("fooled"):
				set_meta("fooled", true); print("FILM flares at t=%.2f" % t)
				_aim(us, us.x / float(Sim.U) + 4, us.y / float(Sim.U) + 5)      # Break right.
			_cam(b.over_sea(us).lerp(b._msl_at(m), 0.45), clampf(1920.0 / (Battle.PX * (d + 2.4)), 2.6, 3.8), 0.1, 0.05)
		else:
			if has_meta("fired") and not has_meta("gone"):
				set_meta("gone", true); print("FILM r73 gone at t=%.2f" % t)
			if has_meta("gone"): Engine.time_scale = move_toward(Engine.time_scale, 0.7, 0.01)
			_cam(b.over_sea(us).lerp(b.over_sea(them), 0.3), 3.2, 0.06)


## Guns: the Flanker on the Tomcat's tail, the Tomcat jinks left and right, tracers all around it.
func _f_guns() -> void:
	var js := _film_sea([50.0, 30.0, 0], [48.5, 30.15, 0])
	var us: Sim.Jet = js[0]
	var them: Sim.Jet = js[1]
	Engine.time_scale = 0.6
	b.cam.zoom = Vector2.ONE * 3.6
	b.cam.position = (b.over_sea(us) + b.over_sea(them)) / 2
	follow = func() -> void:
		_film_keep(js)
		us.hot_until = b.sim.tick + 99
		them.hot_until = b.sim.tick + 99
		_aim(us, us.x / float(Sim.U) + 6, 30.0 + sin(t * 2.4) * 2.2)
		_aim(them, us.x / float(Sim.U), us.y / float(Sim.U))
		var d := Vector2(us.x - them.x, us.y - them.y).length() / Sim.U
		if b.sim.tick % 4 == 0 and b.sim.tick != int(get_meta("tk", -1)) and d < 2.4 and t > 0.6:
			set_meta("tk", b.sim.tick)
			b._burst(them, us)
			b._tags.clear()
		_cam((b.over_sea(us) + b.over_sea(them)) / 2 + Vector2(40, 0), clampf(1920.0 / (Battle.PX * (d + 2.4)), 2.8, 3.8), 0.08)


## Nose to nose, both firing, slower and slower; the film cuts before they meet.
func _f_head() -> void:
	var js := _film_sea([46.2, 30.0, 0], [53.8, 30.05, 512])
	var us: Sim.Jet = js[0]
	var them: Sim.Jet = js[1]
	Engine.time_scale = 0.55
	b.cam.zoom = Vector2.ONE * 2.6
	b.cam.position = Vector2(50, 29.9) * Battle.PX
	follow = func() -> void:
		_film_keep(js)
		us.hot_until = b.sim.tick + 99
		them.hot_until = b.sim.tick + 99
		_aim(us, them.x / float(Sim.U), them.y / float(Sim.U))
		_aim(them, us.x / float(Sim.U), us.y / float(Sim.U))
		var d := Vector2(us.x - them.x, us.y - them.y).length() / Sim.U
		Engine.time_scale = lerpf(0.18, 0.55, clampf((d - 1.0) / 3.0, 0.0, 1.0))
		if b.sim.tick % 3 == 0 and b.sim.tick != int(get_meta("tk", -1)) and d < 3.4 and d > 0.7:
			set_meta("tk", b.sim.tick)
			b._burst(us, them)
			b._burst(them, us)
			b._tags.clear()
		if d < 0.9 and not has_meta("cut"):
			set_meta("cut", true); print("FILM cut at t=%.2f" % t)
		var mid := (b.over_sea(us) + b.over_sea(them)) / 2
		_cam(mid, clampf(1920.0 / (Battle.PX * (d + 1.6)), 2.4, 4.6), 0.1, 0.05)


## ---------------------------------------------------------------- the trailer's strike, so that it can be seen

## Words over the picture that stay the same size however far the camera is: [world position, text, colour, size].
var marks: Array = []


func _marks() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 40
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var vp := c.get_viewport_rect().size
		for m: Array in marks:
			var q: Vector2 = (m[0] - b.cam.position) * b.cam.zoom.x + vp / 2
			var w := Hud.BOLD.get_string_size(m[1], HORIZONTAL_ALIGNMENT_LEFT, -1, m[3]).x
			c.draw_string_outline(Hud.BOLD, q - Vector2(w / 2, 0), m[1], HORIZONTAL_ALIGNMENT_LEFT, -1, m[3], 7, Color(0, 0.03, 0.06, 0.9 * m[2].a))
			c.draw_string(Hud.BOLD, q - Vector2(w / 2, 0), m[1], HORIZONTAL_ALIGNMENT_LEFT, -1, m[3], m[2]))
	layer.add_child(c)
	add_child(layer)
	c.process_mode = Node.PROCESS_MODE_ALWAYS
	set_meta("marks", c)


## Russia: R plans the strike, R again carries it out. The ships hold their Granits while the Tu-22M3s come,
## and fire as the bombers pass over them. Then the whole salvo crosses the sea as one wave.
func _g_plan() -> void:
	place(0, 22, 30)
	place(1, 62, 30)
	b.order({"t": "stance", "v": 1})
	for i in 4: b.sim._add_plane(b.me, "tu22m3")
	Sfx.level["names"] = 0.0
	know(0)
	_marks()
	look(26, 30)
	b.cam.zoom = Vector2.ONE * 0.95
	var fired := {}
	at(1.5, func() -> void:
		know(0)
		b.strike(100)
		print("FILM plan at t=%.2f" % t))
	at(4.0, func() -> void:
		b.fire_plan()
		print("FILM execute at t=%.2f" % t))
	follow = func() -> void:
		if b.sim.tick % 40 == 0: know(0)
		marks.clear()
		var held := 0
		var ships_x := 0.0
		for s in b.me.ships:
			var q: Array = s.asm_queue
			if not q.is_empty() and q[0][0] == Sim.HELD:
				held += q.size()
				fired[-s.id - 1] = true      # This one waits: it will say FIRE.
				marks.append([b.at(s, b.alpha) - Vector2(0, 70), "HOLDING  %d" % q.size(), Color(1.0, 0.86, 0.35), 30])
			elif fired.has(-s.id - 1):
				if not fired.has(s.id): fired[s.id] = t
				var a := clampf(1.0 - (t - fired[s.id]) / 2.5, 0.0, 1.0)
				if a > 0.0: marks.append([b.at(s, b.alpha) - Vector2(0, 70), "FIRE", Color(1.0, 0.45, 0.2, a), 40])
			ships_x += s.x / float(Sim.U)
		if held > 0: set_meta("held", true)
		var bx := 0.0
		var bn := 0
		for p in b.me.planes:
			if p.type == "tu22m3" and p.alive and p.st == Sim.P.AIR:
				bx += p.x / float(Sim.U); bn += 1
				if p.x > 9 * Sim.U and p.asm_n > 0 and p == b.me.planes.filter(func(o: Sim.Jet) -> bool: return o.type == "tu22m3")[0]:
					marks.append([b.over_sea(p) - Vector2(0, 60), "TU-22M3 ×4", Color(0.85, 0.92, 1.0), 26])
		get_meta("marks").queue_redraw()
		# The clock: quick while the ships wait, real time as the bombers come over, quick again on the way.
		var far := 0.0
		for m in b.sim.missiles:
			if m.kind == 0 and m.team == b.me.team: far = maxf(far, m.x / float(Sim.U))
		if t < 4.5:
			Engine.time_scale = 1.0
		elif held > 0 and (bn == 0 or bx / bn < 17.0):
			Engine.time_scale = 4.0
		elif far < 34.0:
			Engine.time_scale = 1.0
		else:
			Engine.time_scale = 2.2
		far = maxf(far, float(get_meta("far", 0.0)))      # The camera never goes back.
		set_meta("far", far)
		if far > 0.0 and not has_meta("first"):
			set_meta("first", true); print("FILM first launch at t=%.2f" % t)
		if held == 0 and has_meta("held") and not has_meta("all"):
			set_meta("all", true); print("FILM all fired at t=%.2f" % t)
		if far < 32.0:
			look(lerpf(b.cam.position.x / Battle.PX, 25.5, 0.05), 30)
			b.cam.zoom = b.cam.zoom.lerp(Vector2.ONE * (0.95 if t < 4.5 else 0.88), 0.03)
		else:
			look(lerpf(b.cam.position.x / Battle.PX, clampf(far - 6.0, 26, 54), 0.06), 30)
			b.cam.zoom = b.cam.zoom.lerp(Vector2.ONE * 0.8, 0.02)


## The same strike from the other side: the computer stacks it, the wave arrives as one, VAMPIRE, and it hits.
func _g_vampire() -> void:
	place(0, 22, 30)
	place(1, 62, 30)
	var r := b.sim.fleets[1]
	for i in 4: b.sim._add_plane(r, "tu22m3")
	Sfx.level["names"] = 0.0
	know(0)
	know(1)
	at(1.0, func() -> void:
		know(1)
		b.sim.order(r.id, {"t": "strike", "target": b.me.carrier.id, "pct": 100, "together": true}))
	b.cam.zoom = Vector2.ONE * 0.9
	look(25, 30)
	follow = func() -> void:
		if b.sim.tick % 40 == 0:
			know(0)
			know(1)
		var near := 99.0
		var n := 0
		for m in b.sim.missiles:
			if m.team == 1 and m.kind == 0:
				near = minf(near, absf(m.x - b.me.carrier.x) / float(Sim.U))
				n += 1
		Engine.time_scale = 1.0 if near < 16.0 else 3.0
		if n > 0 and not has_meta("in"):
			set_meta("in", true); print("FILM missiles out at t=%.2f" % t)
		if near < 16.0 and not has_meta("close"):
			set_meta("close", true); print("FILM missiles close at t=%.2f" % t)
		var c := b.at(b.me.carrier, b.alpha)
		var z := 1.25 if near < 6.0 else (0.75 if near < 16.0 else 0.9)
		b.cam.position = b.cam.position.lerp(c + Vector2(110 if near < 6.0 else 260, 60), 0.04)
		b.cam.zoom = b.cam.zoom.lerp(Vector2.ONE * z, 0.03)


## The computer strikes as on Normal: its Granit ships wait for its Tu-22M3s.
func _ai_stack() -> void:
	place(0, 22, 30)
	place(1, 62, 30)
	var r := b.sim.fleets[1]
	for i in 4: b.sim._add_plane(r, "tu22m3")
	know(0)
	know(1)
	look(55, 30)
	at(2.0, func() -> void:
		know(1)
		b.sim.order(r.id, {"t": "strike", "target": b.me.carrier.id, "pct": Admiral.LEVELS.normal.pct, "together": Admiral.LEVELS.normal.together}))
	follow = func() -> void:
		if b.sim.tick % 40 == 0:
			know(0)
			know(1)
		var x := 0.0
		var n := 0
		for p in r.planes:
			if p.raid and p.asm_n > 0: x += p.x / float(Sim.U); n += 1
		for m in b.sim.missiles:
			if m.team == 1 and m.kind == 0: x += m.x / float(Sim.U); n += 1
		look(lerpf(b.cam.position.x / Battle.PX, clampf(x / n - 4.0, 27.0, 58.0) if n else 55.0, 0.04), 30)


func _night() -> void:
	_strike_usa()


func _storm() -> void:
	_strike_rus()


func _dusk() -> void:
	_dogfight()


func _strike_usa() -> void:
	place(0, 25, 30)
	place(1, 56, 30)
	b.sim.fleets[1].stance = 1
	b.order({"t": "air", "scout": 0, "defend": 20})
	_skip(10)
	know(0)
	look(30, 30)
	at(2.0, func() -> void:
		know(0)
		b.strike(100); b.fire_plan())
	follow = func() -> void:
		if b.sim.tick % 40 == 0: know(0)
		if t > 26.0:
			look(lerpf(b.cam.position.x / Battle.PX, 47, 0.01), 30)


## Six B-52s come in from land and let go of 48 Harpoons.
func _b52() -> void:
	place(0, 25, 30)
	place(1, 49, 30)
	b.order({"t": "air", "scout": 20, "defend": 80})
	b.sim.fleets[1].stance = 1
	for i in 6:
		var p := b.sim._add_plane(b.me, "b52h")
		p.x = (12 + i % 2 * 2) * Sim.U; p.y = (25 + i * 2) * Sim.U; p.px = p.x; p.py = p.y; p.gx = p.x + Sim.U * 4; p.gy = p.y
	know(0)
	look(20, 30)
	at(0.5, func() -> void:
		know(0)
		b.strike(100); b.fire_plan())
	follow = func() -> void:
		if b.sim.tick % 40 == 0: know(0)
		var x := 0.0
		var n := 0
		for p in b.me.planes:
			if p.raid and p.asm_n > 0: x += p.x / float(Sim.U); n += 1
		look(lerpf(b.cam.position.x / Battle.PX, x / n + 5.0 if n else 56.0, 0.012 if not n else 0.05), 30)


## A Slava empties its tubes.
func _slava() -> void:
	place(0, 25, 30)
	place(1, 60, 30)
	var k := b.me.ships[1]
	b.me.ships.erase(k)
	b.sim.ships.erase(k)
	var s: Sim.Ship = b.sim._add_ship(b.me, "slava", k.x, k.y, k.slot)
	for o in b.me.ships:
		if o != s: o.asm_n = 0
	for p in b.me.planes: p.asm_n = 0
	know(0)
	look(30, 30)
	at(2.0, func() -> void:
		know(0)
		b.strike(100); b.fire_plan())
	follow = func() -> void:
		if b.sim.tick % 40 == 0: know(0)
		var far := 0.0
		for m in b.sim.missiles:
			if m.kind == 0 and m.team == 0: far = maxf(far, m.x / float(Sim.U))
		if far > 36.0: look(lerpf(b.cam.position.x / Battle.PX, minf(far - 2.0, 56), 0.05), 30)


func _holds() -> void:
	place(0, 40, 30)
	b.order({"t": "stance", "v": 1})
	look(45, 30)
	at(0.5, func() -> void: launch(22, "granit", 1, 0, 68, 30))


func _breaks() -> void:
	place(0, 40, 30)
	for s in b.me.ships:
		for g: Array in s.sams: g[1] = 9
	look(45, 30)
	at(0.5, func() -> void: launch(40, "granit", 1, 0, 66, 30))
	at(2.0, func() -> void: launch(16, "moskit", 1, 0, 62, 30))


func _dogfight() -> void:
	place(0, 33, 30)
	place(1, 67, 30)
	look(50, 30)
	for f in b.sim.fleets:
		f.stance = 1
		var i := 0
		for p in f.planes:
			if p.aams.is_empty(): continue
			i += 1
			if i > 14: break
			p.st = Sim.P.AIR
			p.role = Sim.Role.DEFEND
			p.out_until = 1 << 30
			p.x = (50 - 9 * f.face) * Sim.U + i % 3 * 12000
			p.y = (22 + i) * Sim.U
			p.px = p.x; p.py = p.y
			p.dir = 0 if f.face == 1 else 512
			p.gx = 50 * Sim.U; p.gy = p.y


## Every air-to-air missile on its own, one after the other, against a jet that can't be shot down.
func _missiles() -> void:
	b.sim.zones.clear()
	var shows := [["f14b", "phoenix", 0, 14.5, 6.4], ["f14b", "phoenix", 0, 3.8, 3.0], ["fa18c", "amraam", 0, 7.5], ["f14b", "aim7", 0, 6.5], ["fa18c", "sidewinder", 0, 2.6], ["su33", "r27", 1, 7.5], ["su33", "r27t", 1, 6.5], ["su33", "r73", 1, 2.9]]
	for f in b.sim.fleets:
		f.planes.clear()
	b.sim.planes.clear()
	b.hud.visible = false
	look(50, 30)
	b.cam.position = Vector2(50, 30) * Battle.PX
	b.reveal = true
	Engine.time_scale = 0.6
	var now := [shows[0], null]
	var layer := CanvasLayer.new()
	add_child(layer)
	var card := Control.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(card)
	card.draw.connect(func() -> void:
		var s: Array = now[0]
		var d: Dictionary = Data.WEAPONS[s[1]]
		var r := Rect2(40, card.size.y - 300, 700, 260)
		card.draw_rect(r, Color(0.02, 0.07, 0.1, 0.88))
		card.draw_rect(r, Art.paint(0 if s[2] == 0 else 1), false, 3.0)
		Art.draw_icon(card, s[1], s[2], Rect2(r.position + Vector2(10, 10), Vector2(330, 240)))
		card.draw_string(Hud.BOLD, r.position + Vector2(350, 80), d.name, HORIZONTAL_ALIGNMENT_LEFT, 340, 34, Color.WHITE)
		card.draw_string(Hud.FONT, r.position + Vector2(350, 122), "from the " + Data.label(s[0]), HORIZONTAL_ALIGNMENT_LEFT, 340, 22, Color(0.75, 0.85, 0.9))
		card.draw_string(Hud.FONT, r.position + Vector2(350, 165), "Follows heat" if d.get("ir", false) else ("Guided by the jet" if d.get("led", false) else "Has its own radar"), HORIZONTAL_ALIGNMENT_LEFT, 340, 24, Hud.GOLD)
		card.draw_string(Hud.FONT, r.position + Vector2(350, 200), "Flares fool it" if d.get("ir", false) else "Notching shakes it off", HORIZONTAL_ALIGNMENT_LEFT, 340, 24, Hud.GREEN))
	follow = func() -> void:
		card.queue_redraw()
		for p in b.sim.planes:
			p.seen = b.sim.tick
			p.role = Sim.Role.SCOUT
			if p != now[1]: p.speed = 350 if now[0][3] < 4 else p.speed      # Stay close enough for the short ones.
		var at_: Vector2 = b.cam.position
		if now[1]: at_ = b.at(now[1], b.alpha) + Vector2(60, 20)
		for m in b.sim.missiles:
			if m.type == now[0][1]:
				at_ = b.at(m, b.alpha) - Vector2(0, b.height(m))
				break
		b.cam.position = b.cam.position.lerp(at_, 0.12)
	var when := 0.4
	for i in shows.size():
		at(when, func() -> void:
			for p in b.sim.planes: p.alive = false
			var s: Array = shows[i]
			var a := _solo(s[0], s[2], 50 - s[3] * 0.62, 31.5, 0)
			var t := _solo("su33" if s[2] == 0 else "fa18c", 1 - s[2], 50 + s[3] * 0.3, 29.0, 150)
			t.hp = 99
			t.engaged = -1
			var w: Array = a.aams.filter(func(x: Array) -> bool: return x[0] == s[1])[0]
			a.aams = [w]
			w[1] = 2
			t.aams.clear()
			now[0] = s
			now[1] = a
			a.next_shot = b.sim.tick + 12
			if s[3] > 10.0:          # Further than a scout would care about.
				a.next_shot = 1 << 30
				b.sim._launch_interceptor(a, s[1], t)
				b._event(b.sim.events.pop_back())
			b.cam.position = b.at(a, b.alpha))
		when += shows[i][4] if shows[i].size() > 4 else 3.6


func _solo(type: String, team: int, x: float, y: float, dir: int) -> Sim.Jet:
	var p := b.sim._add_plane(b.sim.fleets[team], type)
	p.st = Sim.P.AIR
	p.role = Sim.Role.SCOUT
	p.out_until = 1 << 30
	p.x = int(x * Sim.U); p.y = int(y * Sim.U)
	p.px = p.x; p.py = p.y
	p.dir = dir
	p.gx = p.x + (60 if cos(dir * TAU / 1024) > 0 else -60) * Sim.U
	p.gy = p.y
	p.timer = 1 << 30          # Keeps its course.
	p.seen = b.sim.tick
	return p


## Missiles whose target is shot down by something else first. A Phoenix has its own radar: it finds the next Flanker
## ahead. A Sparrow is guided by the Tomcat's radar: it flies on and blows itself up.
func _seekers() -> void:
	b.sim.zones.clear()
	for f in b.sim.fleets:
		f.planes.clear()
	b.sim.planes.clear()
	b.reveal = true
	b.hud.visible = false
	Engine.time_scale = 0.7
	var layer := CanvasLayer.new()
	add_child(layer)
	var card := Control.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(card)
	var now := ["phoenix", null]
	card.draw.connect(func() -> void:
		var r := Rect2(40, 40, 760, 120)
		card.draw_rect(r, Color(0.02, 0.07, 0.1, 0.88))
		card.draw_string(Hud.BOLD, r.position + Vector2(20, 48), Data.WEAPONS[now[0]].name, HORIZONTAL_ALIGNMENT_LEFT, 720, 32, Color.WHITE)
		card.draw_string(Hud.FONT, r.position + Vector2(20, 92), "Own radar: its target is gone, it takes the next one ahead" if now[0] == "phoenix" else "Guided by the Tomcat: its target is gone, it flies on and blows itself up", HORIZONTAL_ALIGNMENT_LEFT, 720, 22, Hud.GOLD))
	var scene := func(weapon: String) -> void:
		for p in b.sim.planes: p.alive = false
		now[0] = weapon
		var cat := _solo("f14b", 0, 38, 31, 0)
		var one := _solo("su33", 1, 47, 30.6, 0)
		var two := _solo("su33", 1, 47.8, 30.75, 0)
		for p: Sim.Jet in [cat, one, two]:
			p.aams.clear()
			p.next_shot = 1 << 30
		one.hp = 99
		two.hp = 99
		one.raid = true      # Bombers do not notch: the clip is about what happens after.
		two.raid = true
		cat.aams = [[weapon, 1, Data.WEAPONS[weapon].range, 1]]
		b.sim._launch_interceptor(cat, weapon, one)
		b._event(b.sim.events.pop_back())
		b.sim.missiles[-1].tried = true      # No chaff in this clip.
		now[1] = one
	follow = func() -> void:
		card.queue_redraw()
		for p in b.sim.planes: p.seen = b.sim.tick
		var at_: Vector2 = b.cam.position
		for m in b.sim.missiles:
			if m.type == now[0] and m.alive:
				at_ = b.at(m, b.alpha) - Vector2(0, b.height(m))
				var one: Sim.Jet = now[1]
				if one and one.alive and m.target == one and IMath.dist(one.x - m.x, one.y - m.y) < Sim.U:      # Something else got it first.
					b.sim._down(one, b.sim.fleets[0], ["test", "gun"])
				break
		b.cam.position = b.cam.position.lerp(at_, 0.1)
	look(44, 31)
	at(0.3, func() -> void: scene.call("phoenix"))
	at(11.0, func() -> void: scene.call("aim7"))
	cue.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])


## A tail chase: flares and chaff, close up.
func _flares() -> void:
	b.sim.zones.clear()
	for f in b.sim.fleets: f.planes.clear()
	b.sim.planes.clear()
	b.hud.visible = false
	var prey: Array = []
	var hunters: Array = []
	at(0.2, func() -> void:
		for i in 3:
			var p := _solo("su33", 0, 44 + i * 1.6, 9 + i * 1.9, 0)
			p.hp = 99
			p.aams.clear()
			prey.append(p)
			hunters.append(_solo("fa18c", 1, 41.6 + i * 1.5, 9.3 + i * 1.9, 0)))
	follow = func() -> void:
		for i in prey.size():
			var p: Sim.Jet = prey[i]
			var h: Sim.Jet = hunters[i]
			p.flares = 9; p.chaff = 9; p.hp = 99; p.seen = b.sim.tick
			for m in b.sim.missiles: m.shake = 200
			p.gx = p.x + 30 * Sim.U; p.gy = int((10 + i * 1.9 + 5 * sin(t * 1.3 + i)) * Sim.U)
			h.aams = [["sidewinder", 9, 40000, 9]] if i != 1 or t > 8.0 else [["amraam", 9, 120000, 9]]
			h.speed = p.speed
			h.gx = p.x; h.gy = p.y
			h.hp = 99
		if prey:
			b.cam.position = b.at(prey[1], b.alpha) - Vector2(90, 20)


## Uses the panel the way a player would, with a drawn pointer.
var _goal := [Vector2(900, 500)]
var _dot: Node2D


## A mouse pointer that goes to a button, by its explanation, and presses it: press.call(when, explanation, right button)
func _hand() -> Callable:
	place(0, 25, 30)
	place(1, 58, 30)
	b.sim.fleets[1].stance = 1
	b.me.points = 700000
	look(33, 30)
	var dot := pointer()
	_dot = dot
	b.hud.add_child(dot)
	dot.position = Vector2(900, 500)
	var goal := _goal
	follow = func() -> void:
		dot.position = dot.position.lerp(goal[0], 0.07)
		b.hud.mouse = dot.position
	var hot := func(tip: String) -> Array:
		for h: Array in b.hud._hot:
			if h[3].contains(tip): return h
		return []
	var press := func(time: float, tip: String, right := false) -> void:
		at(time, func() -> void: goal[0] = hot.call(tip)[0].get_center())
		at(time + 1.7, func() -> void: hot.call(tip)[2 if right else 1].call())
	return press


## A battle as Russia: own ships red, the enemy blue. Near, then the whole map.
func _reds() -> void:
	_battle()
	at(22.0, func() -> void: b.cam.zoom = Vector2.ONE * 0.3)
	at(33.0, func() -> void: b.cam.zoom = Vector2.ONE * 0.2)


## Orders while the battle stands still.
func _paused() -> void:
	var press := _hand()
	at(0.8, func() -> void: b.paused = true)
	press.call(2.0, "Radars on. You see")
	press.call(4.6, "Many defenders")
	press.call(7.2, "Two more jets for STRIKE")
	press.call(9.8, "Strike fighter")
	press.call(12.4, "Strike fighter", true)
	press.call(15.0, "Radars off. The enemy")
	at(18.5, func() -> void: b.paused = false)
	cue.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])


func _controls() -> void:
	var press := _hand()
	var goal := _goal
	var dot := _dot
	press.call(1.0, "Radars on. You see")
	at(4.0, func() -> void: goal[0] = b.hud.command._lanes[2].get_center())
	at(5.3, func() -> void: b.hud.command._drag = 2)
	at(5.4, func() -> void: goal[0] = b.hud.command._lanes[1].get_center())
	at(6.8, func() -> void: b.hud.command.drop(dot.position))
	press.call(8.0, "Arleigh Burke class. Destroyer")
	press.call(10.5, "Strike fighter", true)
	at(13.0, func() -> void: goal[0] = Vector2(1150, 330))
	at(14.6, func() -> void: b.set_marker(b.cam.get_canvas_transform().affine_inverse() * dot.position))
	at(16.0, func() -> void: know(0))
	press.call(17.0, "Plans a strike with all")
	at(19.5, func() -> void:
		for h: Array in b.hud._hot:
			if b.planning and h[3].contains("Carries out the plan"): _goal[0] = h[0].get_center())
	at(21.2, func() -> void: if b.planning: b.fire_plan())
	for i in 8: at(21.3 + i, func() -> void: know(0))
	cue.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])


## A carrier is hit until she is lost, and goes down.
func _sink() -> void:
	place(0, 12, 30)
	place(1, 50, 30)
	b.reveal = true
	b.hud.visible = false
	var c := b.sim.fleets[1].carrier
	for s in b.sim.fleets[1].ships:
		if s != c:
			s.x += 40 * Sim.U
			s.px = s.x
		for g: Array in s.sams: g[1] = 0
		s.ciws = 0
	b.sim.planes = b.sim.planes.filter(func(p: Sim.Jet) -> bool: return p.team == 0)
	b.sim.fleets[1].stance = 1
	c.dir = 960
	for k in 6: at(0.6 + k * 0.45, func() -> void: _strike_at(c, "harpoon", [3, 9, 5, 12, 7, 4][k], 1))
	at(5.0, func() -> void:
		c.hull.trim = 60
		c.hull.list = 50
		c.hull.fate = Hull.Fate.SUNK
		b.sim._fate(c))
	follow = func() -> void:
		b.hud.over = minf(b.hud.over, 3.0)
		b.cam.position = b.cam.position.lerp(b.pos(c.x, c.y), 0.2)


## One destroyer alone, hit from the side.
func _victim(type := "burke", team := 0) -> Sim.Ship:
	var f := b.sim.fleets[team]
	for o in b.sim.fleets:
		o.planes.clear()
	b.sim.planes.clear()
	b.sim.zones.clear()
	var s: Sim.Ship = null
	for o in f.ships:
		if o.type == type: s = o
	for o in b.sim.fleets:
		for t2 in o.ships:
			t2.y = 4 * Sim.U
			t2.py = t2.y
			t2.asm_n = 0
	f.carrier.x = 40 * Sim.U; f.carrier.y = 12 * Sim.U
	f.carrier.px = f.carrier.x; f.carrier.py = f.carrier.y
	f.mx = f.carrier.x; f.my = f.carrier.y
	s.x = 47 * Sim.U; s.y = 30 * Sim.U; s.px = s.x; s.py = s.y
	s.dir = 0
	return s


func _strike_at(s: Sim.Ship, weapon: String, cell: int, from: int) -> void:
	var w: Dictionary = Data.WEAPONS[weapon]
	s.hull.hit(b.sim, cell, int(w.dmg) * 1000 / int(Data.SHIPS[s.type].stand), from != 0, from)
	b._event(["hit", s, cell, from, weapon])


## How fires look: one that begins, one the crew fights, one nobody stops, and jets on a carrier. Then a destroyer goes down burning.
func _fires() -> void:
	var s := _victim("ticonderoga")
	b.hud.visible = false
	var c := b.me.carrier
	var small: Sim.Ship = b.me.ships.filter(func(o: Sim.Ship) -> bool: return o.type == "burke")[0]
	var put := func(o: Sim.Ship, x: float, y: float, dir: int) -> void:
		o.x = int(x * Sim.U); o.y = int(y * Sim.U); o.px = o.x; o.py = o.y; o.dir = dir
	put.call(small, 44.6, 27.6, 20)
	put.call(c, 49.5, 36.0, 1000)
	var keep := func(o: Sim.Ship, fires: Dictionary, crew: Array) -> void:
		for i in o.hull.n:
			o.hull.fire[i] = fires.get(i, 0)
			o.hull.burnt[i] = maxi(o.hull.burnt[i], int(fires.get(i, 0) * 0.8))
		o.hull.busy = crew
		o.hull.hopeless = 0
	at(1.0, func() -> void: _strike_at(s, "harpoon", 6, 1))
	at(27.0, func() -> void: small.hull.fate = Hull.Fate.SUNK; b.sim._fate(small))
	follow = func() -> void:
		var g := smoothstep(1.0, 7.0, t)
		if small.alive: keep.call(small, {3: int(60 + 240 * g), 7: int(90 * g)} if t < 13.0 else {2: 600, 3: 900, 4: 1000, 5: 950, 6: 800, 7: 900, 8: 500}, [])
		keep.call(s, {5: int(500 * g), 6: int(850 * g), 7: int(650 * g)}, [6, 5] if t > 7.0 else [])
		keep.call(c, {9: 700, 10: 900, 11: 800, 12: 400} if t > 14.0 else {10: 200}, [])
		b.cam.zoom = Vector2.ONE * float(arg("zoom", "1.7" if t < 14.0 else ("0.8" if t < 24.0 else "1.5")))
		if small.alive: eye = Vector2(small.x, small.y) / Sim.U
		if t < 14.0: look(s.x / float(Sim.U) + 0.5, s.y / float(Sim.U) - 0.2)
		elif t < 24.0: look((s.x + c.x) / 2.0 / Sim.U, (s.y + c.y) / 2.0 / Sim.U)
		else: look(eye.x + 0.4, eye.y - 0.2)


## Every way a missile starts, and what the close-in guns do about it.
func _launches() -> void:
	place(0, 30, 30)
	place(1, 60, 30)
	b.hud.visible = false
	b.sim.zones.clear()
	for o in b.sim.fleets: o.planes.clear()
	b.sim.planes.clear()
	b.order({"t": "air", "scout": 0, "defend": 0})
	for f in b.sim.fleets:
		for o in f.ships:
			o.asm_n = 0
			o.hull.hands = 1 << 20
	know(0)
	know(1)
	var by := {}
	for f in b.sim.fleets:
		for o in f.ships: by[o.type] = o
	var at_: Array = [by.get("kirov", b.me.ships[1])]
	var asm := func(o, kind: String, n: int) -> void:
		var foe := b.sim.fleets[1 - o.team]
		for i in n: at(t + i * 0.45, func() -> void:
			var to: Sim.Ship = foe.ships[i % foe.ships.size()]
			to.seen = b.sim.tick; to.lx = to.x; to.ly = to.y
			b.sim._launch_asm(o, kind, to, b.sim._fan() / 4, 0 if o.team == 0 else 512))
		cue.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var sam := func(o: Sim.Ship, kind: String, n: int) -> void:
		for i in n: at(t + i * 0.5, func() -> void:
			var all := b.sim.missiles.filter(func(m: Sim.Missile) -> bool: return m.kind == 0 and m.team != o.team)
			if all: b.sim._launch_interceptor(o, kind, all[i % all.size()]))
		cue.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var boss := boat(0, 0, 34, 40, 30)
	boss.skin = 92
	var show := func(o: Sim.Ship) -> void: at_[0] = o
	at(1.0, func() -> void: show.call(by.kirov if by.has("kirov") else b.me.carrier); asm.call(at_[0], "granit", 4))
	at(6.0, func() -> void: launch(8, "harpoon", 1, 0, 42, 30); sam.call(at_[0], "s300f", 6))
	if by.has("sovremenny"): at(11.0, func() -> void: show.call(by.sovremenny); asm.call(at_[0], "moskit", 4))
	at(16.0, func() -> void: show.call(boss); asm.call(boss, "granit", 4))
	at(21.0, func() -> void: show.call(by.get("ticonderoga", b.sim.fleets[1].ships[1])); launch(8, "moskit", 0, 1, 46, 30); sam.call(at_[0], "sm2", 6); asm.call(at_[0], "harpoon", 4))
	at(27.0, func() -> void:
		show.call(b.sim.fleets[1].carrier)
		for f in b.sim.fleets:
			for o in f.ships: o.sams.clear()
		for i in 5: at(t + i * 1.6, func() -> void:
			launch(2, "moskit", 0, 1, b.sim.fleets[1].carrier.x / float(Sim.U) - 8.0, b.sim.fleets[1].carrier.y / float(Sim.U))
			for m in b.sim.missiles.slice(-2): m.target = b.sim.fleets[1].carrier; m.y = m.target.y + randi_range(-2, 2) * Sim.U; m.py = m.y; m.gx = m.target.x; m.gy = m.target.y)
		cue.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0]))
	at(36.0, func() -> void:
		var o: Sim.Ship = by.get("kirov", b.me.carrier)
		show.call(o)
		for i in 5: at(t + i * 1.4, func() -> void:
			launch(3, "harpoon", 1, 0, o.x / float(Sim.U) + 4.5, o.y / float(Sim.U) + 1.0)
			for m in b.sim.missiles.slice(-3):
				m.target = o; m.gx = o.x; m.gy = o.y)
		cue.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0]))
	eye = Vector2(at_[0].x, at_[0].y) / Sim.U
	follow = func() -> void:
		for f in b.sim.fleets[1].ships: f.seen = b.sim.tick
		var o: Sim.Ship = at_[0]
		var to := Vector2(o.x, o.y) / Sim.U + Vector2(0.9 if o.team == 0 else -0.9, -0.3) * (1.0 if o.slot >= 0 or t < 26.0 else 1.4)
		eye = to if eye.distance_to(to) > 6.0 else eye.lerp(to, 0.04)
		b.hud.over = -1.0
		look(eye.x, eye.y)


## Everything that can blow up, one after the other.
func _blasts() -> void:
	var s := _victim("ticonderoga")
	b.hud.visible = false
	s.hull.hands = 1 << 20
	var p := func(x: float, y: float) -> Vector2: return b.pos(s.x, s.y) + Vector2(x, y)
	at(1.0, func() -> void: _strike_at(s, "harpoon", 5, 1))
	at(4.2, func() -> void: _strike_at(s, "moskit", 2, -1))
	at(7.4, func() -> void: _strike_at(s, "granit", 4, 1))
	for i in 5: at(11.5 + i * 0.4, func() -> void:
		var q: Vector2 = p.call(-280 + i * 130, -150 + 70 * sin(i * 2.1))
		if i % 2: b.blasts.air(q, [0.0, 0.75, 0.0, 0.6][i], [0.0, 120.0, 0.0, 100.0][i], Vector2(0.6, 0.5))
		else: b.blasts.shot(q, 0.5, 12.0, Vector2(0.6, 0.5))
		b.sound("pop", q))
	at(15.0, func() -> void: b.blasts.fuel(p.call(-230, 110), 1.0, 0.0))
	at(16.2, func() -> void: b.blasts.fuel(p.call(40, 130), 0.6, 0.0))
	at(19.0, func() -> void: b._splash(p.call(-220, 120), 1.5))
	at(19.5, func() -> void: b._splash(p.call(-60, 150), 0.9))
	at(19.9, func() -> void: b._splash(p.call(70, 120), 0.5))
	at(22.5, func() -> void: b.depths._column(p.call(-170, 130), 1.1))
	at(26.0, func() -> void: b.depths._under(s, 4, 1, true))
	follow = func() -> void: look(s.x / float(Sim.U), s.y / float(Sim.U))


## A cruiser blows up next to her neighbour, then a carrier.
func _magazine() -> void:
	var s := _victim("ticonderoga")
	b.hud.visible = false
	var c := b.me.carrier
	var mate: Sim.Ship = b.me.ships.filter(func(o: Sim.Ship) -> bool: return o.type == "burke")[0]
	mate.x = s.x - int(2.0 * Sim.U); mate.y = s.y - int(1.9 * Sim.U); mate.px = mate.x; mate.py = mate.y; mate.dir = 0
	var end := func(o: Sim.Ship) -> void:
		o.hull.fate = Hull.Fate.EXPLODED
		b.sim._fate(o)
	at(1.0, func() -> void: _strike_at(s, "moskit", 3, 1))
	at(2.2, func() -> void: end.call(s))
	at(15.0, func() -> void: c.x = s.x; c.y = s.y + 9 * Sim.U; c.px = c.x; c.py = c.y; c.dir = 40)
	at(17.0, func() -> void: _strike_at(c, "granit", 5, 1))
	at(18.2, func() -> void: end.call(c))
	var mid := Vector2(s.x, s.y) / Sim.U
	follow = func() -> void:
		b.hud.over = minf(b.hud.over, 3.0)
		b.cam.zoom = Vector2.ONE * (1.25 if t < 15.0 else 0.95)
		look(mid.x + 0.3, mid.y - 0.9 if t < 15.0 else mid.y + 7.4)


## For the ears: the same hits from close by and from high above, then a torpedo below the keel and a magazine. She only breaks at the end.
func _listen() -> void:
	var s := _victim("ticonderoga")
	b.hud.visible = false
	var tell := func(what: String) -> void: b._tags.append([s.x * Battle.K * Vector2.RIGHT + s.y * Battle.K * Vector2.DOWN - Vector2(0, 150.0 / b.cam.zoom.x), what, Color.WHITE, -2.0])
	var list := [["harpoon", 5, 4.0], ["moskit", 3, 4.5], ["granit", 6, 5.5]]
	var time := 2.0
	for high: bool in [false, true]:
		if high: at(time - 1.0, func() -> void: b.cam.zoom = Vector2.ONE * 0.3)
		for l: Array in list:
			at(time, func() -> void:
				tell.call(Data.WEAPONS[l[0]].name)
				b._event(["hit", s, l[1], 1, l[0]]))
			time += l[2]
	at(time - 1.0, func() -> void: b.cam.zoom = Vector2.ONE * 1.2)
	at(time + 1.0, func() -> void:
		tell.call("Torpedo")
		b._event(["torp_hit", s, 5, 1, "type65", "", true]))
	at(time + 9.0, func() -> void:
		s.hull.fate = Hull.Fate.EXPLODED
		b.sim._fate(s))
	follow = func() -> void: look(s.x / float(Sim.U), s.y / float(Sim.U) + 1.0)


## Two Harpoon-sized hits on a destroyer. Looking after her saves her.
func _saved() -> void:
	var s := _victim()
	at(2.0, func() -> void: _strike_at(s, "harpoon", 5, 1))
	at(3.2, func() -> void: _strike_at(s, "moskit", 2, 1))
	at(5.0, func() -> void: b.picked = s)
	at(15.0, func() -> void: b.order({"t": "care", "ship": s.id, "cell": 2}))
	at(27.0, func() -> void:
		for p in s.hull.parts: p.wreck = false
		b.order({"t": "care", "ship": s.id, "cell": -1}))
	follow = func() -> void: look(s.x / float(Sim.U) + 1.5, s.y / float(Sim.U))


## Four hits: nothing helps any more.
func _lost() -> void:
	var s := _victim()
	b.speed = 1
	for i in 4:
		at(1.5 + i * 0.7, func() -> void: _strike_at(s, "moskit", [6, 4, 7, 5][i], 1))
	at(5.0, func() -> void: b.picked = s)
	var last := [Vector2(47, 30)]
	follow = func() -> void:
		if s.alive: last[0] = Vector2(s.x, s.y) / Sim.U
		look(last[0].x + 1.5, last[0].y)


## Every way a ship can end, one after the other.
## The ways an escort goes down, three at a time.
func _endings() -> void:
	var ends := [["burke", 0, Sinking.How.CLASSIC, 20], ["slava", 1, Sinking.How.EARLY, 990], ["ticonderoga", 0, Sinking.How.LATE, 480],
		["sovremenny", 1, Sinking.How.PLUNGE, 470], ["kirov", 1, Sinking.How.TURTLE_STERN, 40], ["burke", 0, Sinking.How.BLAST, 530]]
	var fates := {Sinking.How.TURTLE_STERN: Hull.Fate.ROLLED, Sinking.How.BLAST: Hull.Fate.EXPLODED}
	b.reveal = true
	b.hud.visible = false
	var held: Array = []      # They keep their places.
	var mid := b.pos(47 * Sim.U, 30 * Sim.U)
	for i in ends.size():
		var e: Array = ends[i]
		var now := [null]
		var when := 0.2 + (i / 3) * 35.0
		at(when, func() -> void:
			b.sim.planes.clear()
			for o in b.sim.fleets: o.planes.clear()
			var s := b.sim._add_ship(b.sim.fleets[e[1]], e[0], 47 * Sim.U + (i % 3 - 1) * 335 * Sim.U / 96, 30 * Sim.U + (i % 3 - 1) * 50 * Sim.U / 96, 5)
			held.append([s, s.x, s.y, e[3]])
			s.dir = e[3]
			for k in 3: _strike_at(s, "moskit", [3, 1, 2][k], 1)
			now[0] = s)
		at(when + 2.0 + (i % 3) * 0.7 + (5.0 if i == 5 else 0.0), func() -> void:
			now[0].hull.trim = 60 if e[2] != Sinking.How.EARLY else -60
			now[0].hull.fate = fates.get(e[2], Hull.Fate.SUNK)
			Sinking.next = e[2]
			b.sim._fate(now[0]))
	cue.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	follow = func() -> void:
		b.cam.position = mid
		for h: Array in held:
			h[0].x = h[1]; h[0].y = h[2]; h[0].px = h[1]; h[0].py = h[2]
			h[0].dir = h[3]
			h[0].speed = 0


## A fleet under way. Two wrecks lie in front of it, then one of its own goes down, and it turns around.
func _passing() -> void:
	place(0, 24, 30)
	place(1, 92, 30)
	b.reveal = true
	b.hud.visible = false
	b.sim.zones.clear()
	b.order({"t": "air", "scout": 0, "defend": 0})
	for f in b.sim.fleets:
		f.planes.clear()
		f.subs.clear()
	b.sim.planes.clear()
	b.sim.subs.clear()
	b.order({"t": "marker", "x": 60 * Sim.U, "y": 30 * Sim.U})
	var c := b.me.carrier
	var foe := b.sim.fleets[1]
	var down := func(s: Sim.Ship, how: int) -> void:
		for k in 2: _strike_at(s, "harpoon", 3 + k, 1)
		s.hull.fate = Hull.Fate.SUNK
		Sinking.next = how
		b.sim._fate(s)
	for q: Array in [["kirov", 35.5, 30.6, 300, Sinking.How.CLASSIC], ["slava", 33.5, 35.0, 900, Sinking.How.LATE]]:
		var s := b.sim._add_ship(foe, q[0], int(q[1] * Sim.U), int(q[2] * Sim.U), 4)
		s.dir = q[3]
		s.sams.clear()
		s.gun = []
		at(0.5, func() -> void: down.call(s, q[4]))
	at(31.0, func() -> void: down.call(b.me.ships[1], Sinking.How.PLUNGE))
	at(42.0, func() -> void: b.order({"t": "marker", "x": 24 * Sim.U, "y": 33 * Sim.U}))
	eye = Vector2(30, 30)
	follow = func() -> void:
		eye = eye.lerp(Vector2(c.x, c.y) / Sim.U + Vector2(4.5, 0.5), 0.02)
		b.cam.position = eye * Battle.PX


## The same end as in sink, but for an American carrier, close enough to see every jet.
func _slide() -> void:
	place(0, 50, 30)
	place(1, 92, 30)
	b.hud.visible = false
	var c := b.me.carrier
	for s in b.me.ships:
		if s != c:
			s.x -= 40 * Sim.U
			s.px = s.x
	b.order({"t": "air", "scout": 0, "defend": 0})
	b.sim.planes = b.sim.planes.filter(func(p: Sim.Jet) -> bool: return p.team == 0)
	c.dir = 70
	at(0.5, func() -> void: _strike_at(c, "granit", 5, 1))
	at(2.0, func() -> void:
		c.hull.trim = 60
		c.hull.list = 50
		c.hull.fate = Hull.Fate.SUNK
		Sinking.next = Sinking.How.GRAND_ROLL
		b.sim._fate(c))
	follow = func() -> void:
		b.hud.over = minf(b.hud.over, 3.0)
		b.cam.position = b.pos(c.x, c.y)


## What can go wrong on an aircraft that is hit and still flies.
func _wounds() -> void:
	_empty()
	var now := [null]
	var show := [["b52h", 0, 1], ["tu22m3", 1, 2], ["b52h", 0, 3], ["su33", 1, 4], ["f14b", 0, 2]]
	for i in show.size():
		at(0.1 + i * 5.8, func() -> void:
			for p in b.sim.planes: p.alive = false
			now[0] = _solo(show[i][0], show[i][1], 46, 30, 0)
			b.cam.zoom = Vector2.ONE * (1.9 if i < 3 else 2.8))
		at(1.1 + i * 5.8, func() -> void:
			var p: Sim.Jet = now[0]
			p.wound = show[i][2]
			p.limp = b.sim.tick + 30 * Sim.TPS
			p.speed = p.speed * 7 / 10
			b._event(["burning", p, "", "sidewinder"]))
	follow = func() -> void:
		if not now[0]: return
		now[0].role = Sim.Role.SCOUT
		b.cam.position = b.cam.position.lerp(b.over_sea(now[0]), 0.15)


func _press_hot(tip: String, part := 0.5) -> void:
	for h: Array in b.hud._hot:
		if h[3].contains(tip):
			b.hud.mouse = h[0].position + h[0].size * Vector2(part, 0.5)
			h[1].call()
			b.hud._slide = {}
			return


func _point_at(tip: String, part := 0.5) -> void:
	for h: Array in b.hud._hot:
		if h[3].contains(tip): b.hud.mouse = h[0].position + h[0].size * Vector2(part, 0.5)


## Two targets, a chosen number of Granits and Kh-22s, and everything arrives in the same seconds.
func _plan() -> void:
	place(0, 24, 30)
	place(1, 62, 30)
	b.sim.fleets[1].stance = 1
	b.sim.zones.clear()
	for i in 6:
		var p := b.sim._add_plane(b.me, "tu22m3")
		p.x = (12 + i % 2 * 4) * Sim.U; p.y = (23 + i * 2) * Sim.U; p.px = p.x; p.py = p.y
	know(0)
	look(59, 30)
	var foe := b.sim.fleets[1].ships
	at(1.5, func() -> void: b.aim_at(foe[0]))
	at(3.5, func() -> void: b.aim_at(foe[1]))
	at(5.5, func() -> void: _press_hot("A bigger share"))
	at(6.3, func() -> void: _press_hot("A bigger share"))
	at(8.0, func() -> void: _press_hot("Drag, or", 0.7))
	at(9.5, func() -> void: _point_at("Ships hold their fire"))
	at(12.0, func() -> void: _point_at("Carries out the plan"))
	at(13.0, func() -> void:
		know(0)
		_press_hot("Carries out the plan"))
	at(13.5, func() -> void: b.hud.mouse = Vector2(800, 300))
	follow = func() -> void:
		if b.sim.tick % 40 == 0: know(0)
		if t < 13.2: return
		b.cam.zoom = b.cam.zoom.lerp(Vector2.ONE * 0.42, 0.02)
		var far := 0.0
		for m in b.sim.missiles:
			if m.kind == 0 and m.team == 0: far = maxf(far, m.x / float(Sim.U))
		look(lerpf(b.cam.position.x / Battle.PX, clampf(far - 6.0, 22, 58), 0.04), 30)


## New bombers fly in and wait behind the carrier.
func _bombers() -> void:
	place(0, 26, 30)
	b.sim.zones.clear()
	b.me.points = 900000
	look(20, 30)
	at(1.0, func() -> void: b.buy("tu22m3"))
	at(4.0, func() -> void: b.speed = 1)
	at(7.0, func() -> void: b.buy("tu22m3"))
	at(14.0, func() -> void: b.set_marker(Vector2(34, 22) * Battle.PX))
	follow = func() -> void: look(b.me.carrier.x / float(Sim.U) - 5.0, b.me.carrier.y / float(Sim.U))


## A strike that gets ready, and then is told not to wait any longer.
func _progress() -> void:
	place(0, 25, 30)
	place(1, 56, 30)
	b.sim.fleets[1].stance = 1
	b.order({"t": "air", "scout": 0, "defend": 20})
	for i in 2: b.sim._add_plane(b.me, "b52h")
	_skip(45)
	know(0)
	look(30, 30)
	at(1.5, func() -> void:
		know(0)
		b.strike(100); b.fire_plan())
	at(22.0, func() -> void: _point_at("Stop waiting"))
	at(25.0, func() -> void: _press_hot("Stop waiting"))
	at(26.0, func() -> void: b.hud.mouse = Vector2(800, 300))
	follow = func() -> void:
		if b.sim.tick % 40 == 0: know(0)
		if t > 34.0: look(lerpf(b.cam.position.x / Battle.PX, 50, 0.012), 30)


func _log() -> void:
	_battle()
	at(12.0, func() -> void: _point_at("The kill log"))
	at(13.0, func() -> void: _press_hot("The kill log"))
	at(17.0, func() -> void: _press_hot("Ships hit and"))
	at(21.0, func() -> void: _press_hot("Anti-ship missiles that"))
	at(25.0, func() -> void: _press_hot("What happened to them"))
	at(29.0, func() -> void: _press_hot("What happened to them"))
	at(30.0, func() -> void: b.hud.mouse = Vector2(1300, 130))


func _names() -> void:
	_battle()
	at(2.0, func() -> void: b.names_held = true)
	at(10.0, func() -> void: b.names_held = false)
	at(12.0, func() -> void: b.names_held = true)
	var go := follow
	follow = func() -> void:
		go.call()
		if t > 12.0: b.cam.zoom = b.cam.zoom.lerp(Vector2.ONE * (1.0 if t < 19.0 else 0.3), 0.03)


## Hits on a carrier with a full deck. Nobody aimed at the jets.
func _deckfire(nation := 0) -> void:
	place(0, 30, 30)
	place(1, 82, 30)
	b.hud.visible = false
	b.sim.zones.clear()
	var f := b.me
	var c := f.carrier
	for o in b.sim.fleets:
		for q in o.ships:
			if q != c:
				q.y = 6 * Sim.U
				q.py = q.y
			q.asm_n = 0
	b.order( {"t": "air", "scout": 0, "defend": 0})
	b.sim.fleets[1 - b.me.id].planes.clear()
	b.sim.planes = b.sim.planes.filter(func(p: Sim.Jet) -> bool: return p.fleet == f)
	c.x = 45 * Sim.U
	c.y = 30 * Sim.U
	c.px = c.x
	c.py = c.y
	f.mx = c.x
	f.my = c.y
	c.dir = 40
	var hits := [[3.0, 7, "kh22"], [12.0, 3, "kh22"], [19.0, 11, "granit"]] if nation == 0 else [[3.0, 9, "harpoon"], [8.0, 3, "harpoon"], [8.6, 4, "harpoon"]]
	for h: Array in hits:
		at(h[0], func() -> void:
			_strike_at(c, h[2], h[1], 0)
			c.by_what = ["tu22m3" if nation == 0 else "fa18c", h[2]]
			b.sim._deck_blast(c, b.sim._deck_x(c, h[1]), 16, 10 + int(Data.WEAPONS[h[2]].dmg) / 10, c.by_what))
	follow = func() -> void: b.cam.position = b.pos(c.x, c.y)


func _deckhit() -> void:
	_deckfire(1)


## Everybody who can get out gets out.
func _eject() -> void:
	_empty()
	b.hud.visible = false
	b.cam.position = Vector2(50, 30) * Battle.PX
	var H := Wrecks.How
	Engine.time_scale = 0.8
	# The last one: 0 normal, 1 too low, 2 upside down
	var show := [["f14b", 0, H.BACK, 6.4, 0], ["su33", 1, H.WING, 6.4, 0], ["fa18c", 0, H.BURST, 5.6, 0], ["fa18c", 0, H.BACK, 3.6, 1], ["f14b", 0, H.BACK, 4.2, 2],
		["tu22m3", 1, H.BACK, 7.0, 0], ["b52h", 0, H.WING, 7.2, 0], ["e2c", 0, H.WING, 5.0, 0], ["ka31", 1, H.BACK, 4.4, 0]]
	var now := [null]
	var when := 0.1
	for i in show.size():
		var s: Array = show[i]
		at(when, func() -> void:
			b.sim.planes.clear()
			for f in b.sim.fleets: f.planes.clear()
			b.wrecks.all.clear()
			b.pilots.all.clear()
			b.cam.zoom = Vector2.ONE * (2.1 if s[0] in ["b52h", "tu22m3"] else 3.2)
			now[0] = _solo(s[0], s[1], 47, 31 if s[1] == 0 else 30, 30 if s[1] == 0 else 980))
		at(when + 0.7, func() -> void:
			var p: Sim.Jet = now[0]
			now[0] = null
			p.alive = false
			b._jet_down(p, s[2], 1.0)
			for w in b.wrecks.all:
				if s[4] == 1:
					w.h = 48.0
					w.vh = -150.0
				if s[4] == 2:
					w.turn = PI
					w.spin = 0.0
					w.to_spin = 0.0)
		when += s[3]
	follow = func() -> void:
		var to := Vector2.ZERO
		var n := 0.0
		if now[0] and now[0].alive:
			now[0].seen = b.sim.tick
			now[0].role = Sim.Role.SCOUT
			to = b.over_sea(now[0])
			n = 1.0
		else:
			# Keeps the whole crew in the picture.
			var box := Rect2()
			for m in b.pilots.all:
				box = box.expand(m.at()) if box.size != Vector2.ZERO else Rect2(m.at() - Vector2(40, 40), Vector2(80, 80))
			if box.size != Vector2.ZERO:
				to = box.get_center()
				n = 1.0
				var fit := minf(900.0 / (box.size.x + 160.0), 560.0 / (box.size.y + 160.0))
				b.cam.zoom = b.cam.zoom.lerp(Vector2.ONE * clampf(fit, 1.6, 3.2 if not b.wrecks.all.any(func(w: Wrecks.Piece) -> bool: return w.big) else 2.1), 0.05)
			else:
				for w in b.wrecks.all:
					if w.part in ["", "hull", "front"]:
						to += w.at()
						n += 1.0
		if n > 0.0: b.cam.position = b.cam.position.lerp(to / n + Vector2(0, 10), 0.14 if b.cam.position.distance_to(to / n) < 400 else 1.0)


func _both_play() -> void:
	b.admirals = [Admiral.new(b.sim, 0, "normal", 9), Admiral.new(b.sim, 1, "normal", 11)]


func _skip(seconds: int) -> void:
	for i in seconds * Sim.TPS:
		for a: Admiral in b.admirals: a.step()
		b.sim.step()
		b.sim.events.clear()


## The whole sea at once, from just before a big exchange.
func _map() -> void:
	_both_play()
	var asm := 0
	while asm < 25 and b.sim.tick < 12000:
		_skip(1)
		asm = b.sim.missiles.filter(func(m: Sim.Missile) -> bool: return m.kind == 0).size()
	b.reveal = true
	look(50, 30)


func _battle() -> void:
	_both_play()
	var asm := 0
	while (asm < 45 or b.sim.tick < 5000) and b.sim.tick < 16000:
		_skip(1)
		asm = b.sim.missiles.filter(func(m: Sim.Missile) -> bool: return m.kind == 0).size()
	follow = func() -> void:
		look(b.me.carrier.x / float(Sim.U) + 7, b.me.carrier.y / float(Sim.U))


func _empty() -> void:
	b.sim.zones.clear()
	for f in b.sim.fleets: f.planes.clear()
	b.sim.planes.clear()
	b.hud.visible = false
	b.reveal = true


## Tomcats and Hornets shoot at Su-33s from far away. The Su-33s turn sideways, dive to the waves and throw chaff.
func _notch() -> void:
	_empty()
	var prey: Array = []
	var wave := func(type: String, missile: String, far: float, works: bool) -> void:
		for p in b.sim.planes: p.alive = false
		prey.clear()
		for i in 3:
			var p := _solo("su33", 0, 44, 27.5 + i * 2.6, 0)
			p.aams.clear()
			prey.append(p)
			var h := _solo(type, 1, 44 + far, 27.5 + i * 2.6, 512)
			h.aams = [[missile, 1, 300000, 9]]
			h.next_shot = b.sim.tick + 6 + i * 9
		set_meta("works", works)
	at(0.2, func() -> void: wave.call("f14b", "phoenix", 15.0, true))
	at(8.6, func() -> void: wave.call("fa18c", "amraam", 11.5, true))
	at(16.0, func() -> void: wave.call("fa18c", "amraam", 11.5, false))
	var eye := [Vector2(47, 30)]
	follow = func() -> void:
		for p in b.sim.planes: p.seen = b.sim.tick; p.role = Sim.Role.SCOUT
		for m in b.sim.missiles: m.shake = 200 if get_meta("works") or m.id % 3 == 0 else -50
		var sum := Vector2.ZERO
		var n := 0
		for p in prey:
			if p.alive: sum += b.at(p, b.alpha) / Battle.PX; n += 1
		if n: eye[0] = eye[0].lerp(sum / n + Vector2(2.2, -0.4), 0.05)
		b.cam.position = eye[0] * Battle.PX


## Close up: every aircraft dives, levels out over the waves and climbs back. Fighters roll into the dive.
func _rolls() -> void:
	_empty()
	var show := [["su33", 1, 7.5], ["f14b", 0, 7.5], ["fa18c", 0, 7.5], ["tu22m3", 1, 5.0], ["e2c", 0, 4.5]]
	var who := [null]
	var when := 0.1
	for i in show.size():
		var s: Array = show[i]
		at(when, func() -> void:
			for p in b.sim.planes: p.alive = false
			who[0] = _solo(s[0], s[1], 47, 30, 0)
			who[0].aams.clear()
			b.cam.zoom = Vector2.ONE * (3.0 if i < 3 else 2.0)
			b.cam.position = b.at(who[0], b.alpha) - Vector2(0, 90))
		at(when + 1.2, func() -> void:
			if i < 3:
				who[0].notch_dir = 190 if i % 2 == 0 else 834
				who[0].notch_until = b.sim.tick + 55
			else:
				who[0].gy = who[0].y + (40 if i == 3 else -40) * Sim.U)
		if i < 3:
			at(when + 5.4, func() -> void:
				who[0].gy = who[0].y
				who[0].dodge = b.sim.tick + 26)
		when += s[2]
	follow = func() -> void:
		if not who[0]: return
		who[0].role = Sim.Role.SCOUT
		b.cam.position = b.cam.position.lerp(b.over_sea(who[0]) + Vector2(0, 10), 0.12)


## What a hit looks like on every kind of aircraft.
func _crash() -> void:
	_empty()
	b.hud.visible = false
	b.cam.position = Vector2(50, 30) * Battle.PX
	var H := Wrecks.How
	Engine.time_scale = 0.8
	var show := [["su33", 1, H.WING, 4.0], ["f14b", 0, H.BACK, 4.0], ["fa18c", 0, H.BURST, 4.0], ["su33", 1, H.BACK, 4.0], ["f14b", 0, H.WING, 4.0], ["e2c", 0, H.BURST, 4.6], ["ka31", 1, H.BACK, 3.4],
		["b52h", 0, H.WING, 5.6], ["tu22m3", 1, H.BACK, 5.2]]
	var now := [null]
	var when := 0.1
	for i in show.size():
		var s: Array = show[i]
		at(when, func() -> void:
			b.sim.planes.clear()
			for f in b.sim.fleets: f.planes.clear()
			b.wrecks.all.clear()
			b.cam.zoom = Vector2.ONE * (3.2 if i < 7 else 2.1)
			now[0] = _solo(s[0], s[1], 47, 31 if s[1] == 0 else 30, 30 if s[1] == 0 else 980))
		at(when + 0.8, func() -> void:
			var p: Sim.Jet = now[0]
			now[0] = null
			p.alive = false
			b._jet_down(p, s[2]))
		when += s[3]
	at(when, func() -> void:          # This one struggles on for a while.
		b.wrecks.all.clear()
		now[0] = _solo("b52h", 0, 49, 30.5, 0))
	at(when + 0.8, func() -> void:
		var p: Sim.Jet = now[0]
		p.wound = Sim.W_.FIRE
		p.limp = b.sim.tick + 2 * Sim.TPS
		p.speed = p.speed * 6 / 10
		p.asm_n = 0
		b.sim.events.append(["burning", p, "", "sidewinder"]))
	follow = func() -> void:
		var to := Vector2.ZERO
		var n := 0.0
		if now[0] and now[0].alive:
			now[0].seen = b.sim.tick
			now[0].role = Sim.Role.SCOUT
			to = b.over_sea(now[0])
			n = 1.0
		else:
			for w in b.wrecks.all:
				var k := 3.0 if w.part in ["", "hull", "back", "core"] else 1.0
				to += w.at() * k
				n += k
		if n > 0.0: b.cam.position = b.cam.position.lerp(to / n + Vector2(0, 16), 0.14 if b.cam.position.distance_to(to / n) < 400 else 1.0)


## Out of missiles and right on top of each other.
func _guns() -> void:
	_empty()
	var all: Array = []
	for i in 2:
		all.append(_solo("f14b", 0, 48.6, 28.7 + i * 2.4, 40))
		all.append(_solo("su33", 1, 50.6 + i * 0.5, 29.5 + i * 2.2, 100))
	for p: Sim.Jet in all:
		for a: Array in p.aams: a[1] = 0
		p.gun = 9
	follow = func() -> void:
		var sum := Vector2.ZERO
		var n := 0
		for p: Sim.Jet in all:
			p.seen = b.sim.tick
			if not p.alive: continue
			sum += b.at(p, b.alpha); n += 1
		if n: b.cam.position = b.cam.position.lerp(sum / n, 0.06 if t > 0.2 else 1.0)


## Destroyers within sight of each other, everything else already fired.
func _shipguns() -> void:
	place(0, 43, 30)
	place(1, 57, 30)
	for f in b.sim.fleets:
		f.stance = 1
		f.planes.clear()
		for s in f.ships:
			s.asm_n = 0
			s.reload = -999999
			if s.slot >= 0:
				s.x = int((50 - 2.1 * f.face + (s.slot - 1) * 0.5) * Sim.U); s.y = int((26.8 + s.slot * 2.7) * Sim.U); s.px = s.x; s.py = s.y
				s.dir = 256 if f.team == 0 else 768
	b.sim.planes.clear()
	look(50, 30)
	follow = func() -> void:
		for f in b.sim.fleets: f.mx = f.carrier.x; f.my = f.carrier.y


## Everybody at their own height: radar plane and bombers high up, fighters in the middle, the strike just over the waves.
func _altitude() -> void:
	_empty()
	place(1, 72, 30)
	var lead := _solo("f14b", 0, 37, 30.0, 0)
	lead.aams.clear()
	_solo("f14b", 0, 36, 31.4, 0).aams.clear()
	for i in 2: _solo("b52h", 0, 35.0 - i * 2.4, 26.6 + i * 2.2, 0)
	_solo("e2c", 0, 39, 33.8, 0)
	_solo("tu22m3", 1, 59, 28.0, 512); _solo("tu22m3", 1, 61.5, 29.8, 512)
	for i in 4:
		var p := _solo("fa18c", 0, 37.5 - i % 2, 35.0 + i * 0.95, 0)
		p.on_strike = true
		p.target = b.sim.fleets[1].carrier
		p.fire_at = 0
		p.role = Sim.Role.STRIKE
		b.sim._arm(p)
	at(13.0, func() -> void:
		var a := _solo("su33", 1, 66.0, 31.0, 512)
		a.aams.clear()
		lead.aams = [["phoenix", 1, 300000, 9]]
		lead.next_shot = b.sim.tick + 8)
	follow = func() -> void:
		know(0)
		for p in b.sim.planes: p.seen = b.sim.tick; p.role = Sim.Role.SCOUT
		look(40.0 + t * 0.85, 31.6)


func _settings(m: Control) -> void:
	var was: Dictionary = Sfx.level.duplicate()
	var top := CanvasLayer.new()
	top.layer = 9
	add_child(top)
	var dot := Node2D.new()
	dot.draw.connect(func() -> void:
		dot.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(0, 30), Vector2(8, 23), Vector2(21, 22)]), Color.WHITE)
		dot.draw_polyline(PackedVector2Array([Vector2.ZERO, Vector2(0, 30), Vector2(8, 23), Vector2(21, 22), Vector2.ZERO]), Color.BLACK, 2.0))
	top.add_child(dot)
	var part := [m._sliders]
	var aim := func(row: int, v: float) -> void:
		var s: Sliders = part[0]
		var bar := s._bar(row)
		s._drag = row
		dot.position = dot.position.lerp(s.get_global_transform() * Vector2(bar.position.x + bar.size.x * v, bar.position.y + 5), 0.12)
		s._move((s.get_global_transform().affine_inverse() * dot.position).x)
	dot.position = Vector2(700, 600)
	follow = func() -> void:
		if t < 1.0: pass
		elif t < 2.4: aim.call(0, 0.9)
		elif t < 3.8: aim.call(1, 0.5)
		elif t < 5.0: aim.call(2, 0.8)
		elif t > 6.6 and t < 8.4: aim.call(0, 0.35)
		elif t >= 8.4 and t < 10.0: aim.call(2, 0.0)
		elif t > 11.8: Sfx.level = was
	at(5.4, func() -> void:
		m.queue_free()
		Battle.config = {"nation": "usa", "level": "normal", "seed": 11, "mood": "day"}
		b = load("res://game/battle.tscn").instantiate()
		add_child(b)
		b.frozen_hud = true
		b.hud.menu = true
		b.paused = true
		part[0] = b.hud._sliders)


## A new player: from the menu through the six first steps. The pointer does what the line says, some seconds after it says so.
func _first(m: Control) -> void:
	var top := CanvasLayer.new()
	top.layer = 9
	add_child(top)
	var dot := pointer()
	top.add_child(dot)
	dot.position = Vector2(1300, 620)
	var goal := [dot.position]
	var todo := [[], 0.0, Callable()]      # The step and whether it was done before, when, what.
	at(0.8, func() -> void: goal[0] = m._hot[5][0].get_center())
	at(2.6, func() -> void:
		m.queue_free()
		Battle.config = {"nation": "usa", "level": "easy", "seed": 3, "first": true}
		b = load("res://game/battle.tscn").instantiate()
		add_child(b)
		b.frozen_hud = true
		goal[0] = Vector2(1180, 560))
	var hot := func(tip: String, what: int) -> void:
		for h: Array in b.hud._hot:
			if h[3].contains(tip) and h[0].position.y > b.hud.size.y - Battle.BOTTOM:
				goal[0] = h[0].get_center()
				todo[2] = h[what]
				return
	follow = func() -> void:
		dot.position = dot.position.lerp(goal[0], 0.08)
		if not b: return
		b.hud.mouse = dot.position
		var g := b.hud.guide
		if todo[2].is_valid():
			if t < todo[1]: return
			todo[2].call()
			todo[2] = Callable()
			goal[0] = Vector2(1180, 560)
			return
		b.speed = 2 if g.done.has(Guide.BUY) and not g.done.has(Guide.FIND) or g.done.has(Guide.STRIKE) and not g.done.has(Guide.WATCH) and g.now != Guide.WATCH else 0
		if g.done.has(Guide.BUY) and not g.done.has(Guide.FIND): b._process(1.0 / 60.0)      # The search takes a minute and a half.
		if g.done.has(Guide.WATCH) and not g.done.has(Guide.REPAIR) and t > todo[1] + 7.0 and not b.hurt():
			_strike_at(b.me.ships[1], "granit", 4, 1)
		if g.done.size() == 6 and t > todo[1] + 5.0: b.picked = null
		if g.now == Guide.STRIKE and b.planning and not b.has_meta("lab_go") and t > todo[1]:
			b.set_meta("lab_go", true)      # The plan is open: read it, then carry it out.
			todo[1] = t + 2.4
			hot.call("Carries out the plan", 1)
		if g.now < 0 or g._end > 0.0 or [g.now, g.done.has(g.now)] == todo[0] or g.now == Guide.BUY and g.done.has(g.now): return
		todo[0] = [g.now, g.done.has(g.now)]
		todo[1] = t + 2.4
		match g.now:
			Guide.SAIL:
				var z := g.nearest_zone()
				goal[0] = b.hud._to_map(z)
				todo[2] = b.set_marker.bind(z)
			Guide.BUY: hot.call("Strike fighter", 1)
			Guide.STRIKE: hot.call("Plans a strike with all", 1)
			Guide.WATCH: hot.call("Click: look there", 1)
			Guide.REPAIR: todo[2] = b._key.bind(KEY_H)


## From the menu through every step of the tutorial. Waiting is played faster, the rest as a player would see it.
func _tutorial(m: Control) -> void:
	var top := CanvasLayer.new()
	top.layer = 9
	add_child(top)
	var dot := pointer()
	top.add_child(dot)
	dot.position = Vector2(1300, 560)
	var goal := [dot.position]
	var todo := [-1, 0.0, Callable(), ""]      # The step, when to act, what, which button.
	at(0.8, func() -> void: goal[0] = m._hot[6][0].get_center())
	at(2.8, func() -> void:
		m.queue_free()
		Battle.config = {"nation": "usa", "level": "tutorial", "seed": 7, "mood": "day", "tutorial": true}
		b = load("res://game/battle.tscn").instantiate()
		add_child(b)
		b.frozen_hud = true
		goal[0] = Vector2(1180, 520))
	var hot := func(tip: String) -> void:
		todo[3] = tip      # Found once the HUD has drawn it.
	var fast := func(n: int) -> void:
		for i in n: b._process(1.0 / 60.0)
	follow = func() -> void:
		dot.position = dot.position.lerp(goal[0], 0.08)
		if not b: return
		b.hud.mouse = dot.position
		var g := b.hud.guide as Tutorial
		match g.at:      # What takes long by itself.
			Tutorial.T.FIND: fast.call(3)
			Tutorial.T.DEFEND: fast.call(0 if b.inbound > 0 else 3)
			Tutorial.T.WIN: fast.call(0 if b.sim.missiles.any(func(x: Sim.Missile) -> bool: return x.team == 0) else 3)
		if todo[3] != "":
			for h: Array in b.hud._hot:
				if h[3].contains(todo[3]):
					goal[0] = h[0].get_center()
					todo[2] = h[1]
					todo[3] = ""
					break
		if g.at == Tutorial.T.LOOK and t > todo[1]:
			b.cam.position += Vector2(9, -3)
			b.cam.zoom *= 0.997
		if todo[2].is_valid() and t >= todo[1]:
			todo[2].call()
			todo[2] = Callable()
			goal[0] = Vector2(1180, 520)
		if g.at == Tutorial.T.STRIKE and b.planning and not todo[2].is_valid() and todo[3] == "" and not b.has_meta("lab_go"):
			b.set_meta("lab_go", true)      # The plan is open: read it, then carry it out.
			todo[1] = t + 3.4
			hot.call("Carries out the plan")
		if g.at == todo[0]: return
		todo[0] = g.at
		todo[1] = t + 3.4      # Time to read.
		match g.at:
			Tutorial.T.HELLO: hot.call("Starts the battle")
			Tutorial.T.SAIL:
				var z := g.nearest_zone()
				goal[0] = b.hud._to_map(z)
				todo[2] = b.set_marker.bind(z)
			Tutorial.T.SPEED: todo[2] = b._key.bind(KEY_TAB)
			Tutorial.T.AIR: hot.call("Many scouts")
			Tutorial.T.REPAIR: todo[2] = b._key.bind(KEY_H)
			Tutorial.T.BUY: hot.call("Heavy bomber")
			Tutorial.T.STRIKE: hot.call("Plans a strike with all")
			Tutorial.T.WATCH: hot.call("Click: look there")
			Tutorial.T.WIN: todo[2] = func() -> void: b.picked = null


## Multiplayer: the open games of others on the list and the quick match, then a 4 against 4 of our own:
## the places start open, some get computers, one is closed.
## The games are made up; nothing goes to the real server.
func _lobby(m: Control) -> void:
	process_priority = 100      # After the lobby: the pointer is its mouse.
	var top := CanvasLayer.new()
	top.layer = 9
	add_child(top)
	var dot := pointer()
	top.add_child(dot)
	dot.position = Vector2(1100, 700)
	var goal := [dot.position]
	var lob: Array = [null]
	var made_up := [["K7QMX", 1, 2, false, "Nordmann"], ["4HT2B", 3, 8, false, "Kapitan Vlad"], ["Z2RWD", 2, 4, false, "Ensign Kim"], ["WQ9PZ", 0, 4, true, "Sea Dog"]]
	Seek.open_games = 3
	var hot_of := func(c: Control, f: Callable) -> Rect2:
		for h: Array in c._hot:
			if h[1] == f: return h[0]
		return Rect2(goal[0], Vector2.ZERO)
	at(0.5, func() -> void: goal[0] = hot_of.call(m, m.lobby).get_center())
	at(2.0, func() -> void:
		m.lobby()
		lob[0] = m.get_child(-1))
	at(2.6, func() -> void: goal[0] = Vector2(1330, 275))
	at(3.6, func() -> void: goal[0] = Vector2(1330, 327))
	at(4.6, func() -> void: goal[0] = Vector2(1330, 431))
	at(5.6, func() -> void: goal[0] = Vector2(lob[0].size.x / 2 - 700 + 28 + 180, 150 + 560 - 73))
	at(6.6, func() -> void:
		lob[0].host()
		(Net.link.line as Relay).code = "R8VEN")
	follow = func() -> void:
		Seek.games = made_up
		Seek.games_at = Time.get_ticks_msec()
		var l: Lobby = lob[0]
		if l and Net.link and t > 7.0:
			var x: float = l.size.x / 2 - 700
			var rows: int = Net.link.seats.size() / 2
			var y: float = 140 + 120 + rows * 92 + 20
			var seat := func(i: int) -> Vector2: return Vector2(x + (i % 2) * 720 + 22 + 200, 140 + 104 + i / 2 * 92 + 41)
			if t < 8.0: goal[0] = Vector2(x + 720 + 28 + 3 * 158 + 75, y + 46)
			elif t < 8.1: Net.link.resize(4)
			elif t < 9.2: goal[0] = seat.call(5) if t > 8.6 else goal[0]
			elif t < 9.3: l._pick = 5
			elif t < 10.4: goal[0] = seat.call(5) + Vector2(-40, 41 + 4 + 3 * 42 + 20)
			elif t < 10.5:
				Net.link.set_seat(5, Match.Who.CPU, "hard")
				l._pick = -1
			elif t < 11.6: goal[0] = seat.call(3)
			elif t < 11.7: l._pick = 3
			elif t < 12.8: goal[0] = seat.call(3) + Vector2(-40, 41 + 4 + 4 * 42 + 20)
			elif t < 12.9:
				Net.link.set_seat(3, Match.Who.CLOSED)
				l._pick = -1
			elif t < 14.0: goal[0] = seat.call(6)
			elif t < 14.1: l._pick = 6
			elif t < 15.2: goal[0] = seat.call(6) + Vector2(-40, 41 + 4 + 1 * 42 + 20)
			elif t < 15.3:
				Net.link.set_seat(6, Match.Who.CPU, "easy")
				l._pick = -1
			else: goal[0] = Vector2(x + 720 + 28 + 150, y + 252)
		dot.position = dot.position.lerp(goal[0], 0.1)
		if l: l.mouse = dot.position


## The page with the licenses, from the link in the corner of the menu.
func _licenses(m: Control) -> void:
	var top := CanvasLayer.new()
	top.layer = 9
	add_child(top)
	var dot := pointer()
	top.add_child(dot)
	dot.position = Vector2(900, 700)
	var goal := [dot.position]
	at(0.6, func() -> void: goal[0] = m._hot[-1][0].get_center())
	at(2.2, func() -> void: m.licenses())
	at(3.0, func() -> void: goal[0] = Vector2(900, 600))
	follow = func() -> void:
		dot.position = dot.position.lerp(goal[0], 0.08)
		var page: Licenses = m.get_child(-1) if m.get_child(-1) is Licenses else null
		if page and t > 4.0 and t < 10.0: page._box.scroll_vertical += 14
		if page and t > 10.0: goal[0] = page._close().get_center()
		if page and t > 11.6: page.done.call()


## A carrier takes hits on one side and leans more and more. The crew gets her back up, then she is hit again and goes down.
func _lean(nation := 0) -> void:
	_deckfire(nation)
	cue.clear()
	var c := b.me.carrier
	c.dir = 30 if nation == 0 else 960
	b.sim.fleets[0].hx = -99 * Sim.U
	b.sim.fleets[1].hx = 199 * Sim.U
	var blast := func(cell: int, weapon: String) -> void:
		_strike_at(c, weapon, cell, 1 if nation == 0 else -1)
		c.by_what = ["tu22m3" if nation == 0 else "fa18c", weapon]
		b.sim._deck_blast(c, b.sim._deck_x(c, cell), 16 if nation == 0 else -18, (10 if nation == 0 else 16) + int(Data.WEAPONS[weapon].dmg) / 10, c.by_what)
	var full := [0]
	var way := 1 if nation == 0 else -1
	at(2.0, func() -> void: blast.call(6 if nation == 0 else 4, "harpoon"); full[0] = 34)
	at(8.0, func() -> void: blast.call(9, "harpoon"); full[0] = 66)
	if nation == 0:
		at(14.0, func() -> void: blast.call(4, "harpoon"); full[0] = 100)
		at(32.0, func() -> void: full[0] = 25)
		at(48.0, func() -> void: blast.call(8, "granit"); full[0] = 80)
	at(54.0 if nation == 0 else 24.0, func() -> void:
		c.hull.fate = Hull.Fate.SUNK
		b.sim._fate(c))
	for i in 130:
		at(1.0 + i * 0.5, func() -> void:
			if c.alive and full[0]: flood(c, 5, 9, way, full[0]))
	cue.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	follow = func() -> void:
		b.hud.over = minf(b.hud.over, 3.0)
		b.cam.position = b.pos(c.x, c.y) if c.alive else b.cam.position


func _lean_rus() -> void:
	_lean(1)


## Every type at normal zoom, more and more water on one side, down by the bow or the stern. One of each stays dry to compare.
func _low() -> void:
	_empty()
	b.reveal = true
	b.hud.visible = false
	var held: Array = []
	for f in b.sim.fleets:
		f.subs.clear()
		for s in f.ships: s.y = 2 * Sim.U
	b.sim.subs.clear()
	var types := ["burke", "ticonderoga", "sovremenny", "slava", "kirov", "nimitz", "kuznetsov"]
	for i in types.size():
		for k in 2:
			var type: String = types[i]
			var team := 0 if type in ["burke", "ticonderoga", "nimitz"] else 1
			var x := 47 + (k * 7.6 - 3.8 if i < 5 else (k * 7.6 - 3.8))
			var y := 25.6 + i * 1.45 + (0.5 if i == 5 else (1.5 if i == 6 else 0.0))
			var s := b.sim._add_ship(b.sim.fleets[team], type, int(x * Sim.U), int(y * Sim.U), 5 if i < 5 else -1)
			var q := [s, s.x, s.y, [0, 60, 500, 20, 1000, 8, 530][i]]
			held.append(q)
			s.sams.clear()
			s.gun = []
			s.ciws = 0
			s.asm_n = 0
			if k == 1:
				at(1.0, func() -> void: _strike_at(s, "harpoon", 4, 1 if i % 2 else -1))
				for n in 80:
					at(1.5 + n * 0.5, func() -> void: flood(s, 1 if i % 3 else s.hull.n / 2, s.hull.n / 2 if i % 3 else s.hull.n - 2, 1 if i % 2 else -1, mini(95, 4 + n)))
	cue.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	follow = func() -> void:
		look(47, 31.2)
		for h: Array in held:
			h[0].x = h[1]; h[0].y = h[2]; h[0].px = h[1]; h[0].py = h[2]
			h[0].dir = h[3]
			h[0].speed = 0


## A fleet under way, and a submarine of theirs and one of ours have to come up in the middle of it.
func _surfaced() -> void:
	place(0, 34, 30)
	place(1, 92, 30)
	b.reveal = true
	b.hud.visible = false
	b.sim.zones.clear()
	b.order({"t": "air", "scout": 0, "defend": 0})
	for f in b.sim.fleets:
		f.planes.clear()
		f.subs.clear()
		for s in f.ships:
			s.ciws = 0
			s.gun = []
			s.rbu = ""
			s.rocket = ""
	b.sim.planes.clear()
	b.sim.subs.clear()
	b.me.hx = 8 * Sim.U
	var c := b.me.carrier
	b.order({"t": "marker", "x": 64 * Sim.U, "y": 30 * Sim.U})
	var wet: Array = []
	var comes := func(team: int, type: String, x: float, y: float, dir: int) -> void:
		var s := b.sim._add_sub(b.sim.fleets[team], type, c.x + int(x * Sim.U), c.y + int(y * Sim.U))
		s.dir = dir
		s.torps = 0
		s.seen = b.sim.tick
		wet.append(s)
	at(0.5, func() -> void: comes.call(0, "losangeles", 9.0, 0.6, 500))
	at(0.6, func() -> void: comes.call(1, "oscar", 5.2, -1.5, 300))
	at(22.0, func() -> void: comes.call(0, "losangeles", 0.3, 0.2, 200))
	for i in 110:
		at(4.0 + i * 0.5, func() -> void:
			for s: Sim.Sub in wet:
				s.hull.hands = 0
				for k in s.hull.n: s.hull.water[k] = Hull.FULL * s.hull.sinks / 100 * 45 / 100)
	cue.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	eye = Vector2(37, 30)
	follow = func() -> void:
		eye = eye.lerp(Vector2(c.x, c.y) / Sim.U + Vector2(3.0, 0.5), 0.02)
		b.cam.position = eye * Battle.PX


## A battle won against Hard: the debrief opens on the promotion, then the badge in the menu and the whole career.
## The ladder of quick matches in the main menu, made up, and a new name. Nothing of the player's is read or written.
func _ladder() -> void:
	Net.keep = false
	Career.reset("user://lab_career.json")
	Career.data.merge({"xp": 9300, "battles": 14, "wins": 9}, true)
	Net.name_ = "Hex"
	var fill := func() -> void:
		Seek.top = [[1312, 41, 33, "Kestrel"], [1268, 37, 27, "Vasily K"], [1197, 22, 16, "Tomcat Tom"], [1150, 30, 19, "Hex"], [1104, 12, 8, "Nordwind"],
			[1061, 18, 10, "Admiral 412"], [1032, 9, 5, "Sea Dart"], [1011, 6, 3, "Granit Gary"], [990, 14, 6, "Ivanka"], [974, 5, 2, "Bluewater"]]
		Seek.top_at = 1
		Seek.place = 4
		Seek.rating = 1150
		Seek.change = 14
		Seek.rated_games = 30
		Seek.ladder_name = Net.name_
	fill.call()
	var m: Control = load("res://game/menu.tscn").instantiate()
	add_child(m)
	var top := CanvasLayer.new()
	top.layer = 9
	add_child(top)
	var dot := pointer()
	top.add_child(dot)
	var size := get_viewport().get_visible_rect().size
	var goal := [size * Vector2(0.5, 0.5)]
	dot.position = goal[0]
	follow = func() -> void:
		dot.position = dot.position.lerp(goal[0], 0.08)
		Seek.top_at = maxi(Seek.top_at, 1)
	at(1.0, func() -> void: goal[0] = Vector2(size.x - 220, 200))
	at(4.0, func() -> void: goal[0] = Vector2(80, 136))
	at(5.5, func() -> void: m.rename())
	for i in 6:
		at(6.6 + i * 0.22, func() -> void: m._edit.text = "Hex the Bold".left(i * 2 + 2))
	at(7.0, func() -> void: goal[0] = size / 2 + Vector2(-115, 70))
	at(9.4, func() -> void:
		m._named(true)
		for e: Array in Seek.top:
			if e[3] == "Hex": e[3] = Net.name_
		Seek.ladder_name = Net.name_)
	at(10.2, func() -> void: goal[0] = Vector2(size.x - 220, 150))


func _career() -> void:
	Career.reset("user://lab_career.json")      # Made up, never the player's.
	Career.data.merge({"xp": 9300, "battles": 14, "wins": 9, "sunk": 31, "down": 122, "stopped": 410, "medals": {"graduate": "2026-12-01", "first_win": "2026-12-01", "first_blood": "2026-12-02"}}, true)
	var s := Sim.new([{"team": 0, "nation": "usa"}, {"team": 1, "nation": "russia"}], 507)
	var ai := [Admiral.new(s, 0, "hard", 9), Admiral.new(s, 1, "normal", 507)]
	var j := Journal.new(s, 0, "hard", 507)
	while s.winner < 0 and s.tick < 30000:
		for x: Admiral in ai: x.step()
		s.step()
		j.take()
		s.events.clear()
	j.finish()
	s.dispose()
	var d := Debrief.open(j, self, Career.award(j, 0, "hard"))
	d.buttons = [["Main menu", func() -> void: pass], ["Fight again", func() -> void: pass]]
	d.frozen = true
	var top := CanvasLayer.new()
	top.layer = 9
	add_child(top)
	var dot := pointer()
	top.add_child(dot)
	var size := get_viewport().get_visible_rect().size
	var goal := [size * Vector2(0.3, 0.5)]
	dot.position = goal[0]
	var menu: Array = [null]
	follow = func() -> void:
		dot.position = dot.position.lerp(goal[0], 0.08)
		if is_instance_valid(d): d.mouse = dot.position
	var to := func(time: float, x: float, y: float) -> void: at(time, func() -> void: goal[0] = size * Vector2(x, y))
	to.call(4.5, 0.6, 0.35)
	to.call(6.0, 0.72, 0.35)
	to.call(7.5, 0.84, 0.55)
	to.call(9.0, 0.95, 0.06)
	at(10.6, func() -> void:
		d.queue_free()
		var m: Control = load("res://game/menu.tscn").instantiate()
		add_child(m)
		move_child(m, 0)
		menu[0] = m)
	at(11.0, func() -> void: goal[0] = Vector2(200, 70))
	at(14.0, func() -> void: menu[0].career())
	to.call(15.5, 0.2, 0.5)
	to.call(18.0, 0.42, 0.45)
	to.call(20.5, 0.65, 0.3)
	to.call(23.0, 0.85, 0.55)
	cue.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
