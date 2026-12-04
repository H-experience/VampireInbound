class_name Reel
extends CanvasLayer
## The best moments of a battle that is over. It is played again from the seed and the orders, without pictures up to each
## moment, then the film camera (Director) shows it. What was on the screen before is put aside and comes back afterwards.
## Battles from another version of the game would go another way, so only those of this version can be shown.

const MOST := 6
const BEFORE := 8 * Sim.TPS
const AFTER := 9 * Sim.TPS
const ROLL := 2.0              ## Seconds that are played behind the black, so that smoke and trails are there.
const BUDGET := 40             ## Milliseconds in one frame while there is nothing to see.
const HITS := {"granit": 9.0, "kh22": 9.0, "bazalt": 8.0}

static var on: Reel

var j: Journal
var all: Array = []            ## [{t0, t1, text, star: the number of whom to look at, score}]
var sim: Sim
var book: Journal              ## The same journal once more. It knows the shots that are under way.
var battle: Battle
var _home: Node                ## The scene from before.
var _config := {}
var _todo: Array = []
var _next := 0                 ## Of _todo.
var _n := -1                   ## Of all.
var _dark := 1.0
var _wait := 0.0
var _age := 0.0
var _from := 0
var _page := Control.new()


## The moments worth seeing, in the order they happened.
static func moments(t: Tally) -> Array:
	var big := t.carriers(0) + t.carriers(1)
	var got: Array = []            # [tick, how good, row, whom to look at]
	for r: Dictionary in t.j.rows:
		match r.k:
			"hit": got.append([r.t, HITS.get(r.w, 4.0), r, r.at])
			"sunk": got.append([r.t, (40.0 if r.at in big else 16.0) + (10.0 if r.how == Hull.Fate.EXPLODED else 0.0), r, r.at])
			"deck": if r.how in ["lost", "boom"]: got.append([r.t, 4.0, r, r.on])
			"down": got.append([r.t, 1.5, r, 0])
			"stop":
				var shot: Dictionary = t.shots.get(r.m, {})
				if shot and Data.WEAPONS[shot.w].kind == "asm": got.append([r.t, 0.35, r, shot.at])
	var out: Array = []
	while out.size() < MOST:
		var best := {}
		var z := 0
		var sum := 0.0
		for i in got.size():                  # A window that starts with each of them in turn.
			while z < got.size() and got[z][0] - got[i][0] <= AFTER:
				sum += got[z][1]
				z += 1
			var t0: int = maxi(0, got[i][0] - BEFORE)
			var t1: int = maxi(got[z - 1][0] + 5 * Sim.TPS, t0 + 13 * Sim.TPS)
			if sum > best.get("score", 6.0) and not out.any(func(o: Dictionary) -> bool: return t0 < o.t1 + 4 * Sim.TPS and o.t0 < t1 + 10 * Sim.TPS):
				best = {"score": sum, "t0": t0, "t1": t1, "a": i, "z": z}
			sum -= got[i][1]
		if best.is_empty(): break
		var top: Array = got[best.a]
		for i in range(best.a, best.z):
			if got[i][1] > top[1]: top = got[i]
		best.star = top[3]
		if top[2].k == "sunk": best.t1 = maxi(best.t1, top[0] + (13 if top[3] in big else 10) * Sim.TPS)      # She needs some time.
		best.text = t.say(top[2]).get_slice(". ", 0).get_slice(" (section", 0).trim_suffix(".")
		var n := range(best.a, best.z).filter(func(i: int) -> bool: return got[i][2].k == "hit" and got[i][3] == top[3]).size()
		if n > 1 and " is hit" in best.text: best.text = "%s takes %d hits" % [best.text.get_slice(" is hit", 0), n]
		elif top[2].k == "sunk":
			n = t.u[top[3]].hits.filter(func(r: Dictionary) -> bool: return r.t <= top[0]).size()
			if n > 1 and not " because " in best.text: best.text += " after %d hits" % n
		out.append(best)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.t0 < y.t0)
	return out


static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version"))


## The button for the debrief, if there is something to show.
static func button(d: Debrief) -> Array:
	if d.j.head.get("game", "") != version() or moments(d.t).is_empty(): return []
	return [["Best moments", func() -> void: start(d.get_tree(), d.t)]]


static func start(tree: SceneTree, t: Tally) -> void:
	if on: return
	on = Reel.new()
	on.j = t.j
	on.all = moments(t)
	tree.root.add_child(on)


func _ready() -> void:
	layer = 90
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.draw.connect(_draw_page)
	add_child(_page)
	_config = Battle.config
	_home = get_tree().current_scene
	get_tree().current_scene = null
	get_tree().root.remove_child.call_deferred(_home)
	sim = Sim.new(j.head.players, j.head.seed)
	book = Journal.new(sim, j.head.side, j.head.level, j.head.seed)
	book.watched()
	_todo = j.rows.filter(func(r: Dictionary) -> bool: return r.k == "order")
	_forward()


## What was ordered in this battle at the same moment. Before every step.
func feed() -> void:
	while _next < _todo.size() and int(_todo[_next].t) <= sim.tick + 1:
		sim.order(_todo[_next].f, _todo[_next].o)
		_next += 1


func _forward() -> void:
	if battle: battle.queue_free()
	battle = null
	_n += 1
	_dark = 1.0
	_wait = 0.0
	_age = 0.0
	_from = sim.tick
	if _n >= all.size(): _close()


func _process(delta: float) -> void:
	_age += delta
	_page.queue_redraw()
	var m: Dictionary = all[_n]
	if not battle:
		var until := int(m.t0 - ROLL * Sim.TPS)
		var at := Time.get_ticks_msec()
		while sim.tick < until and Time.get_ticks_msec() - at < BUDGET:
			feed()
			sim.step()
			book.take()
			sim.events.clear()
		if sim.tick >= until and _age > 1.6: _put_up(m)
		return
	if battle.paused: return
	_wait += delta
	var over: bool = sim.tick >= m.t1
	if _wait > ROLL: _dark = move_toward(_dark, float(over), delta * (1.1 if over else 1.6))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("sfx"), linear_to_db(maxf(0.001, Sfx.level.sfx * Sfx.level.sfx * (1.0 - _dark))) + 3.0)
	if over and _dark >= 1.0: _forward()


func _put_up(m: Dictionary) -> void:
	Battle.config = {"nation": j.head.players[0].nation, "level": "hard", "seed": j.head.seed, "watch": true, "mood": j.head.get("mood", Mood.pick(j.head.seed))}
	Battle.past = [sim, book]
	battle = load("res://game/battle.tscn").instantiate()
	battle.reel = self
	battle.now = sim.tick / float(Sim.TPS)
	get_tree().root.add_child(battle)
	get_tree().root.move_child(self, -1)
	battle.director.star = m.star
	_wait = 0.0


func _close() -> void:
	set_process(false)
	if battle: battle.queue_free()
	battle = null
	on = null
	Battle.past = []
	Battle.config = _config
	get_tree().root.add_child(_home)
	get_tree().current_scene = _home
	var cam: Variant = _home.get("cam")
	if cam is Camera2D: cam.make_current()
	if not _home is Battle: Sfx.menu_music()
	Sfx._apply()
	sim.dispose.call_deferred()
	queue_free()


## Everything but the pause is for the reel.
func _input(e: InputEvent) -> void:
	if not e is InputEventKey or e.keycode == KEY_F11 or not is_processing(): return
	if battle and e.keycode == KEY_SPACE and _dark < 0.5: return
	get_viewport().set_input_as_handled()
	if not e.pressed or e.echo: return
	match e.keycode:
		KEY_ESCAPE: _close()
		KEY_RIGHT, KEY_ENTER, KEY_N: if battle and _wait > ROLL: _forward()


func _draw_page() -> void:
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE if _dark < 0.5 else Control.MOUSE_FILTER_STOP
	if _n >= all.size(): return
	var s := _page.size
	var m: Dictionary = all[_n]
	_page.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, _dark))
	if sim.tick >= m.t1: return
	var a := _dark * smoothstep(0.0, 0.4, _age)
	_page.draw_string(Hud.BOLD, Vector2(0, s.y / 2 - 50), Tally.clock(m.t0 + BEFORE), HORIZONTAL_ALIGNMENT_CENTER, s.x, 26, Color(Hud.GOLD, a))
	_page.draw_string(Hud.BOLD, Vector2(60, s.y / 2 + 6), m.text, HORIZONTAL_ALIGNMENT_CENTER, s.x - 120, 36, Color(1, 1, 1, a))
	_page.draw_string(Hud.FONT, Vector2(0, s.y / 2 + 56), "%d of %d" % [_n + 1, all.size()], HORIZONTAL_ALIGNMENT_CENTER, s.x, 20, Color(Hud.INK, a * 0.8))
	var todo: float = m.t0 - _from
	if todo > 600.0:
		var bar := Rect2(s.x / 2 - 160, s.y / 2 + 92, 320, 3)
		_page.draw_rect(bar, Color(1, 1, 1, 0.15 * a))
		_page.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf((sim.tick - _from) / todo, 0.0, 1.0), 3)), Color(0.4, 0.8, 0.7, a))
