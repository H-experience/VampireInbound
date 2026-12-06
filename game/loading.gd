class_name Loading
extends CanvasLayer
## Between the menu and the battle. Loads the pictures in threads and lets the driver get ready for one shader after the other,
## while the menu still stands there as a picture. Only if that takes longer than WAIT there is a page to look at.
## Not needed for a battle to work: tests, the lab and "Fight again" start battles without it.

const WAIT := 300                ## Milliseconds.
const SLOW := 60                 ## One step that takes longer means that the rest will too.
const BUDGET := 20               ## Work in one frame, once there is something to look at.
const MARK := "user://shaders.txt"      ## Which shaders this driver has been ready for before. After that it is quick.
const TIPS := ["With radars off the enemy sees you at half the distance. If you are found, they come on by themselves.",
	"A strike that arrives all at once is the hardest to stop. Press T to plan one.",
	"Sea zones bring points. Right-click a circle on the small map to sail there.",
	"Press H to look after a damaged ship. Her crew then works three times as fast.",
	"Right-click a picture in REINFORCE to keep buying it.",
	"At home launchers reload four times as fast and ships are repaired. Press C to sail there.",
	"Parked jets burn when the carrier is hit. Press I to get more of them into the air."]
const OWN := {"usa": ["Harpoons are small, it takes many at once to get through. Put your F/A-18Cs into STRIKE to bring more of them."],
	"russia": ["Su-33s carry no anti-ship missiles. Your ships, submarines and Tu-22M3 bombers do the striking."]}

static var _warm := false        ## The models of sinking ships have been drawn since the game started.
static var _tip := -1
static var stops: Array = []     ## Milliseconds of every step of the last time, for measuring.

var battle: Battle
var _page := Control.new()
var _still: Texture2D            ## What was on the screen.
var _shown := false
var _part := 0.0
var _text := ""
var _what := ""                  ## What takes so long.
var _begun := Time.get_ticks_msec()
var _worst := 0
var _stage: Sinking
var _parts: Array = []           ## What is hidden in the new battle until it has had its turn.


## Goes from the current scene to a new battle, see Battle.config.
static func open(tree: SceneTree) -> void:
	if tree.root.get_children().any(func(n: Node) -> bool: return n is Loading and not n.is_queued_for_deletion()):
		return
	tree.root.add_child(Loading.new())


func _ready() -> void:
	layer = 100
	process_mode = PROCESS_MODE_ALWAYS
	var i := get_viewport().get_texture().get_image() if DisplayServer.get_name() != "headless" else null
	if i: _still = ImageTexture.create_from_image(i)
	var tips: Array = TIPS + OWN[Battle.config.nation]
	if _tip < 0 and Sfx.level.first > 0.0: _tip = 1      # The sea zones, the first thing to do.
	_tip = randi() % tips.size() if _tip < 0 else (_tip + 1) % tips.size()
	_text = tips[_tip]
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.mouse_filter = Control.MOUSE_FILTER_STOP
	_page.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_page.draw.connect(_draw_page)
	add_child(_page)
	stops.clear()
	_run()


func _input(e: InputEvent) -> void:
	if battle == null or battle.process_mode == PROCESS_MODE_DISABLED:
		if e is InputEventKey: get_viewport().set_input_as_handled()


func _run() -> void:
	await get_tree().process_frame
	var files: Array = []
	for d: String in ["units", "icons", "jets", "fx"]:
		for f in ResourceLoader.list_directory("res://assets/%s" % d):
			if f.get_extension() in ["png", "glb"]: files.append("res://assets/%s/%s" % [d, f])
	for f: String in files: ResourceLoader.load_threaded_request(f)
	var kept: Array = []         # As long as somebody holds them, loading them again costs nothing.
	while kept.size() < files.size():
		if ResourceLoader.load_threaded_get_status(files[kept.size()]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_part = 0.3 * kept.size() / files.size()
			await _breathe()
		else:
			kept.append(ResourceLoader.load_threaded_get(files[kept.size()]))
	var steps: Array[Callable] = [func() -> void: if Art.meta.is_empty(): Art._load()]
	var d: Dictionary = Data.NATIONS[Battle.config.nation]
	for n: String in [d.carrier] + d.escorts + d.shop.map(func(i: Dictionary) -> String: return i.id):
		steps.append(Command.crop.bind(n, Art.side(int(Battle.config.nation == "russia"))))      # Looks at all of their pixels.
	var mark := ""
	if not _warm and _still:
		_warm = true
		mark = RenderingServer.get_video_adapter_api_version()
		for f in ResourceLoader.list_directory("res://shaders"):
			if f.ends_with(".gdshader"): mark += " %d" % load("res://shaders/" + f).code.hash()
		if FileAccess.get_file_as_string(MARK) != mark:
			_worst = SLOW + 1        # The first time ever takes seconds, so the page comes at once.
			await _breathe()
			await _breathe()
		else:
			mark = ""
		steps.append_array(_models())
	await _work(steps, 0.3, 0.55)
	if Net.link and Net.link.on and not Net.link.hosting: await _catch_up()
	if Battle.config.level == "online" and (not Net.link or not Net.link.on):      # The host has called it off meanwhile.
		Battle.past = []
		if battle: battle.free()
		get_tree().change_scene_to_file("res://game/menu.tscn")
		queue_free()
		return
	await _work([_put_up], 0.55, 0.6)
	if _still:
		await _work(_parts.map(func(n: CanvasItem) -> Callable: return _show.bind(n)), 0.6, 1.0)
	battle.process_mode = PROCESS_MODE_INHERIT
	if _still: battle.screen.visible = false
	if mark:
		var f := FileAccess.open(MARK, FileAccess.WRITE)
		if f: f.store_string(mark)
	if _shown:
		var t := create_tween()
		t.tween_property(_page, "modulate:a", 0.0, 0.2)
		await t.finished
	queue_free()


## Does as much as fits into each frame.
func _work(steps: Array, from: float, to: float) -> void:
	var t := Time.get_ticks_msec()
	for i in steps.size():
		var at := Time.get_ticks_msec()
		steps[i].call()
		stops.append(Time.get_ticks_msec() - at)
		_worst = maxi(_worst, stops[-1])
		_part = lerpf(from, to, (i + 1.0) / steps.size())
		if Time.get_ticks_msec() - t > (BUDGET if _shown else WAIT / 3):
			await _breathe()
			t = Time.get_ticks_msec()


## One frame for the screen. From some moment on it shows the page.
func _breathe() -> void:
	if not _shown and (Time.get_ticks_msec() - _begun > WAIT or _worst > SLOW):
		_shown = true
	_page.queue_redraw()
	await get_tree().process_frame


## Everything a sinking ship is drawn with, one by one, see Sinking.warm().
func _models() -> Array[Callable]:
	var out: Array[Callable] = [func() -> void:
		_stage = Sinking.new()
		_stage._view(64)
		_page.add_child(_stage)
		_stage._pic.visible = false
		RenderingServer.force_draw(false)]
	for a: Array in [["", Sinking.PAINT], ["", Sinking.DEPTH], ["", Sinking.SOLID], ["", Sinking.SHADE], ["", Sinking.FOAM], ["f14b", Sinking.JET], ["f14b", Sinking.SPOT]]:
		out.append(func() -> void:
			var x := MeshInstance3D.new()
			x.mesh = Sinking.jet(a[0]).whole[0] if a[0] else Sinking.mesh("burke")
			x.material_override = ShaderMaterial.new()
			x.material_override.shader = a[1]
			x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if a[1] == Sinking.SOLID else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_stage._ship.add_child(x)
			RenderingServer.force_draw(false))
	out.append(func() -> void: _stage.queue_free())
	return out


## The battle has already begun, or this computer had to leave it. Everything that happened since is played without pictures.
func _catch_up() -> void:
	var m: Match = Net.link
	m.played = 0
	if m.stream.size() < 100 and m.total < 100: return
	_what = "Catching up with the battle"
	_worst = SLOW + 1
	var sim := Sim.new(m.players(), m.seed_)
	var j := Battle.new_journal(sim, m)
	_new_battle()
	battle.sim = sim
	battle.me = sim.fleets[m.fleet(m.you)]
	while sim.winner < 0 and m.on and not m.error and (m.store() > Sim.TPS or m.stream.size() < m.total - Sim.TPS):
		var t := Time.get_ticks_msec()
		while m.store() > 0 and sim.winner < 0 and Time.get_ticks_msec() - t < 40:
			if m.next(sim):
				sim.step()
				if sim.winner < 0: m.stepped(sim)
			else: sim.order_now()
			j.take()
			battle.now = sim.tick / float(Sim.TPS)
			for e: Array in sim.events: battle.note(e)
			sim.events.clear()
		_part = 0.55 * m.played / maxf(1.0, m.total)
		await _breathe()
	Battle.past = [sim, j]


func _new_battle() -> void:
	battle = load("res://game/battle.tscn").instantiate()
	battle.process_mode = PROCESS_MODE_DISABLED


## The battle takes the place of the menu. It stands still, and nothing of it is drawn yet.
func _put_up() -> void:
	var tree := get_tree()
	tree.unload_current_scene()
	if not battle: _new_battle()
	tree.root.add_child(battle)
	tree.root.move_child(self, -1)
	tree.current_scene = battle
	battle._process(0.0)
	for n: Node in battle.get_children():
		for c: Node in (n.get_children() if n is CanvasLayer else [n]):
			if c is CanvasItem and (c.visible or c == battle.screen):
				c.visible = false
				_parts.append(c)


func _show(n: CanvasItem) -> void:
	n.visible = true
	RenderingServer.force_draw(false)


# ---------------------------------------------------------------- the page

func _t(p: Vector2, s: String, sz: int, c: Color, f: Font = Hud.FONT, w := 0.0) -> void:
	_page.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_CENTER if w else HORIZONTAL_ALIGNMENT_LEFT, w if w else -1.0, sz, c)


func _draw_page() -> void:
	var size := _page.size
	if not _shown:
		if _still: _page.draw_texture_rect(_still, Rect2(Vector2.ZERO, size), false)
		return
	_page.draw_rect(Rect2(Vector2.ZERO, size), Debrief.BACK)
	var me: String = Battle.config.nation
	var foe := "russia" if me == "usa" else "usa"
	var w := 1200.0
	var x := (size.x - w) / 2
	var y := size.y / 2 - 390
	var tone: Color = Art.TEAM[int(me == "russia")]
	_t(Vector2(0, y + 60), "%s AGAINST %s" % [Data.NATIONS[me].name.to_upper(), Data.NATIONS[foe].name.to_upper()], 52, Color.WHITE, Hud.BOLD, size.x)
	_t(Vector2(0, y + 100), "Find the enemy carrier and sink her. Keep yours afloat.", 22, Hud.INK, Hud.FONT, size.x)
	# The own fleet.
	var r := Rect2(x, y + 140, w, 440)
	_page.draw_rect(r, Debrief.PANEL)
	_page.draw_rect(Rect2(r.position, Vector2(6, r.size.y)), tone)
	_t(r.position + Vector2(30, 40), "YOUR FLEET", 19, Hud.GOLD, Hud.BOLD)
	var d: Dictionary = Data.NATIONS[me]
	_unit(d.carrier, me, Rect2(r.position + Vector2(40, 30), Vector2(w - 80, 220)), 1)
	var row: Array = []
	for n: String in d.escorts + d.subs:
		if not n in row: row.append(n)
	var cw := (w - 40) / row.size()
	for i in row.size():
		_unit(row[i], me, Rect2(r.position + Vector2(20 + i * cw, 285), Vector2(cw, 100)), (d.escorts + d.subs).count(row[i]))
	if _what: _t(Vector2(0, y + 628), _what, 20, Hud.GOLD, Hud.BOLD, size.x)
	var what: String = {"online": " against ".join([0, 1].map(func(team: int) -> String: return ", ".join(range(Net.link.seats.size()).filter(func(i: int) -> bool: return Net.link.seats[i].team == team and Net.link.seats[i].who != Match.Who.CLOSED).map(Net.link.called)))) if Net.link else "", "tutorial": "Step by step through everything an admiral does.", "easy": "For your first battles. The enemy is slow and holds back.", "normal": "The enemy strikes when it can and spends what it has.", "hard": "The enemy reacts at once and spends every point at once."}[Battle.config.level]
	var lw := Hud.BOLD.get_string_size(str(Battle.config.level).capitalize(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	_t(Vector2(x, r.end.y + 46), str(Battle.config.level).capitalize(), 20, Hud.GOLD, Hud.BOLD)
	_t(Vector2(x + lw + 14, r.end.y + 46), what, 20, Hud.INK)
	_t(Vector2(x, r.end.y + 92), "Tip", 20, Hud.GREEN, Hud.BOLD)
	_t(Vector2(x + 48, r.end.y + 92), _text, 20, Color(0.82, 1, 0.9))
	var bar := Rect2(x, r.end.y + 130, w, 10)
	_page.draw_rect(bar, Color(0, 0, 0, 0.5))
	_page.draw_rect(Rect2(bar.position, Vector2(w * _part, 10)), Color(0.25, 0.72, 0.55))


## A picture with its class below it. The number of the nation, whichever side it plays on.
func _unit(n: String, nation: String, r: Rect2, count: int) -> void:
	Command.pic(_page, n, Art.side(int(nation == "russia")), r)
	_t(Vector2(r.position.x, r.end.y + 26), ("%d x " % count if count > 1 else "") + Data.label(n), 19, Hud.INK, Hud.FONT, r.size.x)
