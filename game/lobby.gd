class_name Lobby
extends Control
## Play with other people: host a game or find one, then choose places and wait for everybody. Opened from the main menu,
## and again after a battle together.

const SIZES := ["1 against 1", "2 against 2", "3 against 3", "4 against 4"]
const CPU := {"easy": "Computer, easy", "normal": "Computer, normal", "hard": "Computer, hard"}

var done: Callable
var side := "usa"
var mouse := Vector2(-99, -99)
var _hot: Array = []             ## [rect, what it does]
var _name: LineEdit
var _where: LineEdit
var _chat: LineEdit
var _note := ""                  ## What went wrong.
var _ear: Line                   ## Listens for games in the same network.
var _found := {}                 ## address: [name, free places, places, under way, when]
var _ask_at := 0
var _joined := 0                 ## Since when we knock on the door.
var _copied := 0
var _pick := -1                  ## The host chooses who sits at this place: a small list under it.
var _picked := -1                ## The place whose list was open before this click.


## A text field in the style of the game.
static func entry(hint: String, most: int, sz := 20) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = hint
	e.max_length = most
	e.context_menu_enabled = false
	e.add_theme_font_override("font", Hud.FONT)
	e.add_theme_font_size_override("font_size", sz)
	e.add_theme_color_override("font_color", Color.WHITE)
	e.add_theme_color_override("font_placeholder_color", Color(0.6, 0.71, 0.75, 0.8))
	for n: String in ["normal", "focus"]:
		var b := StyleBoxFlat.new()
		b.bg_color = Color(0.02, 0.045, 0.06, 0.95)
		b.border_color = Hud.GREEN if n == "focus" else Color(1, 1, 1, 0.25)
		b.set_border_width_all(2)
		b.content_margin_left = 12
		b.content_margin_right = 12
		b.draw_center = n == "normal"
		e.add_theme_stylebox_override(n, b)
	return e


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_name = entry("Your name", 20)
	_name.text = Net.name_
	_name.text_changed.connect(func(t: String) -> void: Net.name_ = Orders.text(t, 20))
	_where = entry("Code or address of the host" if Relay.where() else "Address, for example 192.168.1.20", 80)
	_where.text = Net.last
	_where.text_submitted.connect(func(_t: String) -> void: join(_where.text))
	_chat = entry("Message, Enter sends it", 120)
	_chat.text_submitted.connect(func(t: String) -> void:
		if Net.link and t.strip_edges(): Net.link.ask({"t": "say", "text": t})
		_chat.text = ""
		_chat.grab_focus())
	for e: LineEdit in [_name, _where, _chat]:
		e.visible = false
		add_child(e)
	if direct(): _ear = Line.reach("")


func _exit_tree() -> void:
	if _ear: _ear.close()


## Browsers know neither UDP nor waiting for others. They need the relay.
static func direct() -> bool:
	return not OS.has_feature("web")


static func can_play() -> bool:
	return direct() or Relay.where() != ""


# ---------------------------------------------------------------- what happens

func host() -> void:
	var line: Line = Line.serve() if direct() else null
	if Relay.where(): line = Relay.hosting(line)
	if line.error:
		_note = line.error
		return
	_note = ""
	Net.link = Match.open(line, _my_name(), side)
	Net.link.public = Net.public
	Net.link.told.connect(_said)
	Net.save()


func join(where: String) -> void:
	where = where.strip_edges()
	if not where:
		_note = "Write the %s of the host into the field first" % ("code" if Relay.where() else "address")
		return
	var line: Line = Relay.joining(where) if Relay.where() and (Relay.is_code(where) or not direct()) else Line.reach(where)
	if line.error:
		_note = line.error
		return
	_note = ""
	Net.last = where
	var old := Net.old_token(line.host)
	Net.link = Match.join(line, _my_name())
	Net.link.old_token = old
	Net.link.told.connect(_said)
	_joined = Time.get_ticks_msec()


func _my_name() -> String:
	return Net.name_ if Net.name_ else "Admiral"


func _said(from: String, _text: String) -> void:
	Sfx.play("radio" if from else "pop", -10.0)


func back() -> void:
	if Net.link: Net.leave()
	else: done.call()


func _process(_d: float) -> void:
	mouse = get_local_mouse_position()
	queue_redraw()
	var now := Time.get_ticks_msec()
	var m: Match = Net.link
	var inside := m != null and m.you >= 0
	_name.visible = m == null and can_play()
	_where.visible = m == null and can_play()
	_chat.visible = inside
	if m:
		if not m.told.is_connected(_said): m.told.connect(_said)
		if m.error:
			_note = m.error
			Net.leave()
		elif m.you < 0 and now - _joined > 12000 and _joined:
			_note = "Nobody answers at %s. Is the game open there, and the port free?" % Net.last
			Net.leave()
		elif m.called_up(): _go()
		return
	if can_play() and Relay.where(): Seek.look_at_games()
	if _ear and now > _ask_at:
		_ask_at = now + 1000
		var b := PackedByteArray([86, 73, 0])
		b.append_array(var_to_bytes(["find"]))
		_ear.shout(b)
	if _ear:
		for p: Array in _ear.poll():
			var v: Variant = Match._read(p[1])
			if v is Array and v.size() == 6 and v[0] is String and v[0] == "here" and v[3] is int and v[4] is int and v[5] is bool:
				_found[p[0]] = [Orders.text(v[2], 20), v[3], v[4], v[5], now]
	for k: String in _found.keys():
		if now - int(_found[k][4]) > 4000: _found.erase(k)


func start() -> void:
	if Net.link.can_start():
		Net.link.start()
		_go()


func _go() -> void:
	set_process(false)
	var m: Match = Net.link
	m.told.disconnect(_said)
	m.played = 0
	Net.save()
	Battle.config = {"nation": m.seats[m.you].nation, "level": "online", "seed": m.seed_}
	Loading.open(get_tree())


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for x: LineEdit in [_name, _where, _chat]: x.release_focus()
		_picked = _pick
		_pick = -1
		for h: Array in _hot:
			if h[0].has_point(e.position):
				Sfx.play("click", -4.0, 0.0)
				h[1].call()
				break
	accept_event()


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE and is_processing():
		get_viewport().set_input_as_handled()
		back()


# ---------------------------------------------------------------- the pages

func _t(p: Vector2, s: String, sz: int, c := Hud.INK, f: Font = Hud.FONT, w := 0.0) -> void:
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_CENTER if w else HORIZONTAL_ALIGNMENT_LEFT, w if w else -1.0, sz, c)


func _button(r: Rect2, s: String, f: Callable, c := Color(0.16, 0.25, 0.28), can := true, sz := 20) -> void:
	draw_rect(r, (c.lightened(0.12) if r.has_point(mouse) else c) if can else Color(0.06, 0.09, 0.105))
	draw_rect(r, Color(1, 1, 1, 0.28 if can else 0.1), false, 2)
	_t(r.position + Vector2(0, r.size.y / 2 + sz * 0.36), s, sz, Color.WHITE if can else Debrief.DIM, Hud.BOLD, r.size.x)
	if can: _hot.append([r, f])


func _panel(r: Rect2, title: String) -> void:
	draw_rect(r, Debrief.PANEL)
	_t(r.position + Vector2(28, 42), title, 19, Hud.GOLD, Hud.BOLD)


func _draw() -> void:
	_hot.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Debrief.BACK)
	var x := size.x / 2 - 700
	_t(Vector2(x, 98), "MULTIPLAYER", 46, Color.WHITE, Hud.BOLD)
	if Net.link and Net.link.you >= 0: _lobby(x)
	elif Net.link: _knock(x)
	else: _door(x)


func _foot(x: float, y: float) -> void:
	if _note: _t(Vector2(x, y), _note + ".", 20, Color(1, 0.62, 0.45))


func _door(x: float) -> void:
	_button(Rect2(x + 1250, 60, 150, 46), "Back", back)
	var r := Rect2(x, 150, 680, 560)
	if not can_play():
		_panel(Rect2(x, 150, 1400, 200), "NOT IN THE BROWSER")
		_t(Vector2(x + 28, 240), "Multiplayer works in the version you download. A browser is not allowed to connect two players directly.", 20)
		return
	_panel(r, "HOST A GAME")
	_t(r.position + Vector2(28, 82), "Others join you. You choose the sides and start the battle.", 18, Debrief.DIM)
	_t(r.position + Vector2(28, 142), "Your name", 18)
	_name.position = r.position + Vector2(28, 156)
	_name.size = Vector2(360, 44)
	if Relay.where():
		_t(r.position + Vector2(28, 250), "Who can join", 18)
		_button(Rect2(r.position + Vector2(28, 264), Vector2(300, 44)), "Everybody: on the list", func() -> void: _public(true), Color(0.12, 0.36, 0.33) if Net.public else Color(0.09, 0.15, 0.18), true, 18)
		_button(Rect2(r.position + Vector2(340, 264), Vector2(300, 44)), "Only with the code", func() -> void: _public(false), Color(0.09, 0.15, 0.18) if Net.public else Color(0.12, 0.36, 0.33), true, 18)
		_t(r.position + Vector2(28, 340), "Everybody sees your game and your name in their list." if Net.public else "Only who has the code finds your game.", 17, Debrief.DIM)
	_button(Rect2(r.position + Vector2(28, r.size.y - 110), Vector2(360, 74)), "HOST A GAME", host, Color(0.68, 0.18, 0.12), true, 26)
	r.position.x += 720
	_panel(r, "JOIN A GAME")
	var rows := _open_games()
	_t(r.position + Vector2(28, 82), "Open games. Click one to join." if rows else "No open games right now.", 18, Debrief.DIM)
	var y := r.position.y + 100
	for g: Array in rows.slice(0, 6):
		var q := Rect2(r.position.x + 28, y, r.size.x - 56, 46)
		_button(q, "", join.bind(g[0]), Color(0.07, 0.22, 0.2), g[1] > 0 and not g[3] or Net.old_token(g[0]) != "")
		_t(q.position + Vector2(16, 30), "%s's game" % g[4], 20, Color.WHITE, Hud.BOLD)
		_t(q.position + Vector2(300, 30), "1 against 1" if g[2] == 2 else "%d fleets" % g[2], 18, Hud.INK)
		_t(q.position + Vector2(420, 30), "battle under way" if g[3] else ("%d of %d free" % [g[1], g[2]] if g[1] else "full"), 18, Hud.GOLD if g[1] and not g[3] else Debrief.DIM)
		if not g[5]: _t(q.position + Vector2(q.size.x - 60, 30), "LAN", 15, Debrief.DIM, Hud.BOLD)
		y += 52
	if rows.is_empty():
		var why := "Host one, and others find it here"
		if Seek.can(): why += ", or try the quick match: %s" % ("%d searching" % Seek.searching if Seek.searching else "a 1v1 against the next one who searches")
		_t(Vector2(r.position.x + 28, y + 30), why + ".", 18)
		if direct() and not Relay.where(): _t(Vector2(r.position.x + 28, y + 64), "Searching" + ".".repeat(1 + Time.get_ticks_msec() / 500 % 3), 20, Debrief.DIM)
	_t(r.position + Vector2(28, r.size.y - 96), "Or join with the code your friend sees" if Relay.where() else "Or join by address, also over the internet", 18)
	_where.position = r.position + Vector2(28, r.size.y - 80)
	_where.size = Vector2(450, 44)
	_button(Rect2(r.position + Vector2(492, r.size.y - 80), Vector2(160, 44)), "Join", func() -> void: join(_where.text))
	var y2 := r.end.y + 24
	if Seek.can():      # The other way to play against people, as under SET SAIL in the main menu.
		var qm := Rect2(x, y2, 1400, 54)
		var on := Seek.state != Seek.S.OFF
		draw_rect(qm, Color(0.3, 0.22, 0.06) if qm.has_point(mouse) else Color(0.16, 0.12, 0.04, 0.94))
		draw_rect(qm, Color(Hud.GOLD, 0.9 if on else 0.6), false, 2)
		var n := "%d searching" % Seek.searching if Seek.searching else ("%d in 1v1 battles" % Seek.playing if Seek.playing else "the next one who searches")
		_t(qm.position + Vector2(0, 35), "CANCEL THE SEARCH" if on else "QUICK MATCH 1V1  ·  against %s" % n if not Seek.searching and not Seek.playing else "QUICK MATCH 1V1  ·  " + n, 20, Hud.GOLD, Hud.BOLD, qm.size.x)
		_hot.append([qm, _quick])
		y2 += 54
	_foot(x, y2 + 40)


## A 1v1 against a stranger, without a lobby: see Seek. The side is the one from the main menu.
func _quick() -> void:
	if Seek.state != Seek.S.OFF: Seek.cancel()
	else: Seek.search()


func _public(on: bool) -> void:
	Net.public = on
	Net.save()


## The games to join: public ones from the server and those in the home network.
## [where: code or address, free places, places, under way, host, public]. A public game is only shown once.
func _open_games() -> Array:
	var out: Array = []
	if Relay.where() and Time.get_ticks_msec() - Seek.games_at < 8000:
		for g: Array in Seek.games: out.append(g + [true])
	for k: String in _found.keys():
		var f: Array = _found[k]
		if not out.any(func(o: Array) -> bool: return o[5] and o[4] == f[0] and o[2] == f[2]): out.append([k, f[1], f[2], f[3], f[0], false])
	return out


func _knock(x: float) -> void:
	_t(Vector2(0, size.y / 2 - 30), "Connecting to %s" % Net.last + ".".repeat(1 + Time.get_ticks_msec() / 500 % 3), 28, Color.WHITE, Hud.BOLD, size.x)
	_button(Rect2(size.x / 2 - 90, size.y / 2 + 20, 180, 50), "Cancel", back)


func _lobby(x: float) -> void:
	var m: Match = Net.link
	_button(Rect2(x + 1220, 60, 180, 46), "Leave", back)
	var rows := m.seats.size() / 2
	var h := 120.0 + rows * 92
	for team in 2:
		var r := Rect2(x + team * 720, 140, 680, h)
		var nation: String = m.seats[team].nation
		var flag := int(nation == "russia")
		draw_rect(r, Debrief.PANEL)
		draw_rect(Rect2(r.position, Vector2(6, r.size.y)), Art.TEAM[flag])
		Command.pic(self, Data.NATIONS[nation].carrier, flag, Rect2(r.position + Vector2(300, 14), Vector2(360, 80)))
		_t(r.position + Vector2(28, 64), Data.NATIONS[nation].name.to_upper(), 34, Color.WHITE, Hud.BOLD)
		for k in rows: _seat(m, k * 2 + team, Rect2(r.position + Vector2(22, 104 + k * 92), Vector2(636, 82)))
	var y := 140 + h + 20
	var c := Rect2(x, y, 680, size.y - y - 40)
	_panel(c, "MESSAGES")
	_chat.position = Vector2(c.position.x + 22, c.end.y - 62)
	_chat.size = Vector2(636, 44)
	var ly := c.end.y - 80
	for i in range(m.log.size() - 1, -1, -1):
		if ly < c.position.y + 70: break
		var l: Array = m.log[i]
		if l[1]:
			_t(Vector2(c.position.x + 28, ly), l[1] + ":", 18, Hud.GOLD, Hud.BOLD)
			_t(Vector2(c.position.x + 36 + Hud.BOLD.get_string_size(l[1] + ":", HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, ly), l[2], 18, Color.WHITE)
		else: _t(Vector2(c.position.x + 28, ly), l[2], 18, Debrief.DIM)
		ly -= 28
	var g := Rect2(x + 720, y, 680, c.size.y)
	draw_rect(g, Debrief.PANEL)
	if m.hosting: _host_panel(m, g)
	else: _guest_panel(m, g)
	if _pick >= 0 and _pick < m.seats.size() and m.hosting and m.seats[_pick].who != Match.Who.HUMAN:      # Last: on top of all.
		_choices(m, _pick, Rect2(Vector2(x + (_pick % 2) * 720 + 22, 140 + 104 + _pick / 2 * 92 + 82), Vector2(636, 0)))


func _host_panel(m: Match, g: Rect2) -> void:
	for i in SIZES.size():
		var q := Rect2(g.position + Vector2(28 + i * 158, 24), Vector2(150, 44))
		_button(q, SIZES[i], m.resize.bind(i + 1), Color(0.12, 0.36, 0.33) if m.seats.size() == (i + 1) * 2 else Color(0.09, 0.15, 0.18), true, 18)
	_t(g.position + Vector2(28, 110), "Click a place: open for a player, a computer, or closed.", 18, Debrief.DIM)
	_button(Rect2(g.position + Vector2(502, 84), Vector2(150, 40)), "Swap sides", func() -> void: m.ask({"t": "nation", "v": Match.other(m.seats[m.you].nation)}), Color(0.09, 0.15, 0.18), true, 18)
	var l := m.line as Relay
	if l and l.url:
		_t(g.position + Vector2(28, 170), "Your friends join with the code", 20)
		_t(g.position + Vector2(330, 178), l.code if l.code else "...", 44, Hud.GOLD, Hud.BOLD)
		if l.code: _button(Rect2(g.position + Vector2(502, 142), Vector2(150, 40)), "Copied" if Time.get_ticks_msec() < _copied else "Copy", _copy.bind(l.code), Color(0.09, 0.15, 0.18), true, 18)
		_t(g.position + Vector2(28, 214), "In the same network your game also shows up by itself.", 18, Debrief.DIM)
		if not m.duel:
			_button(Rect2(g.position + Vector2(28, 232), Vector2(300, 40)), "On the public list" if m.public else "Only with the code", func() -> void:
				m.public = not m.public
				_public(m.public), Color(0.12, 0.36, 0.33) if m.public else Color(0.09, 0.15, 0.18), true, 18)
			_t(g.position + Vector2(342, 258), "click to change", 16, Debrief.DIM)
		_start_button(m, g)
		return
	_t(g.position + Vector2(28, 152), "How others find you", 18, Hud.GOLD, Hud.BOLD)
	_t(g.position + Vector2(28, 182), "In the same network your game shows up by itself.", 18)
	var mine := home_address()
	if mine: _t(g.position + Vector2(28, 210), "Address there: %s" % mine, 18)
	_t(g.position + Vector2(28, 248), Net.door_text(), 18, Debrief.DIM)
	if Net.door == Net.Door.SHUT or Net.door == Net.Door.STUCK:
		_button(Rect2(g.position + Vector2(28, 262), Vector2(300, 44)), "Open for the internet", Net.open_door)
	elif Net.door == Net.Door.OPEN:
		_button(Rect2(g.position + Vector2(28, 262), Vector2(300, 44)), "Copied" if Time.get_ticks_msec() < _copied else "Copy the address", _copy.bind(Net.outside))
	_start_button(m, g)


## Who sits at this place: open for a player, or a computer of some level. Above everything else, clicks go here first.
func _choices(m: Match, i: int, under: Rect2) -> void:
	var s: Dictionary = m.seats[i]
	var now: String = {Match.Who.OPEN: "open", Match.Who.CLOSED: "closed"}.get(s.who, s.level)
	var opts := [["open", "Open: waits for a player", Match.Who.OPEN, "normal"], ["easy", CPU.easy, Match.Who.CPU, "easy"], ["normal", CPU.normal, Match.Who.CPU, "normal"], ["hard", CPU.hard, Match.Who.CPU, "hard"], ["closed", "Closed: no fleet here", Match.Who.CLOSED, "normal"]]
	var box := Rect2(under.position + Vector2(0, 2), Vector2(320, opts.size() * 42 + 8))
	if box.end.y > size.y - 8: box.position.y = under.position.y - 82 - box.size.y - 2      # The last row: above it.
	draw_rect(box, Color(0.03, 0.06, 0.075, 0.98))
	draw_rect(box, Color(1, 1, 1, 0.3), false, 2)
	var hot: Array = []
	for n in opts.size():
		var o: Array = opts[n]
		var q := Rect2(box.position + Vector2(4, 4 + n * 42), Vector2(box.size.x - 8, 40))
		if q.has_point(mouse) or o[0] == now: draw_rect(q, Color(0.12, 0.36, 0.33) if q.has_point(mouse) else Color(0.08, 0.17, 0.19))
		_t(q.position + Vector2(14, 27), o[1], 19, Hud.GOLD if o[0] == "open" else (Debrief.DIM if o[0] == "closed" else Color.WHITE), Hud.BOLD if o[0] == now else Hud.FONT)
		hot.append([q, m.set_seat.bind(i, o[2], o[3])])
	hot.append([box, func() -> void: _pick = i])      # Between the rows: stays open.
	_hot = hot + _hot


func _copy(t: String) -> void:
	DisplayServer.clipboard_set(t)
	_copied = Time.get_ticks_msec() + 1500


func _start_button(m: Match, g: Rect2) -> void:
	var can := m.can_start()
	var why := "START THE BATTLE" if can else ("Each side needs a fleet" if not m.both_sides() else ("Waiting for players" if m.seats.any(func(s: Dictionary) -> bool: return s.who == Match.Who.OPEN) else "Not everybody is ready"))
	_button(Rect2(g.position.x + 28, g.end.y - 96, g.size.x - 56, 70), why, start, Color(0.68, 0.18, 0.12), can, 26)


func _guest_panel(m: Match, g: Rect2) -> void:
	var me: Dictionary = m.seats[m.you]
	_t(g.position + Vector2(28, 52), "%s hosts this game" % m.seats[0].name if m.seats[0].who == Match.Who.HUMAN else "Connected", 20, Color.WHITE, Hud.BOLD)
	_t(g.position + Vector2(28, 86), "Click a free place to take it.", 18, Debrief.DIM)
	if m.lost_at: _t(g.position + Vector2(28, 126), "The host does not answer.", 18, Color(1, 0.62, 0.45))
	elif m.on: _t(g.position + Vector2(28, 126), "The host is still in the battle. The next one starts after it.", 18, Hud.GOLD)
	_button(Rect2(g.position.x + 28, g.end.y - 96, g.size.x - 56, 70), "READY. Waiting for the host" if me.set else "I AM READY", func() -> void: m.ask({"t": "set", "on": not me.set}), Color(0.12, 0.36, 0.33) if me.set else Color(0.68, 0.18, 0.12), not m.on, 26)


func _seat(m: Match, i: int, r: Rect2) -> void:
	var s: Dictionary = m.seats[i]
	var human: bool = s.who == Match.Who.HUMAN
	var f := Callable()
	if m.hosting and not human and not m.on:      # Like Warcraft III: a list with an open place and the computers.
		f = func() -> void: _pick = -1 if _picked == i else i
	elif not m.hosting and not human and s.who != Match.Who.CLOSED and not m.on: f = func() -> void: m.ask({"t": "seat", "v": i})
	draw_rect(r, Color(0.1, 0.19, 0.22) if f.is_valid() and r.has_point(mouse) else (Color(0.075, 0.14, 0.165) if human else Color(0.05, 0.095, 0.115)))
	if i == m.you: draw_rect(r, Color(Hud.GREEN, 0.7), false, 2)
	var shut: bool = s.who == Match.Who.CLOSED
	var t: String = s.name if human else (CPU[s.level] if s.who == Match.Who.CPU else ("Closed" if shut else "Open"))
	var tx := 20.0
	if human:      # The rank, see Career.
		Career.insignia(self, s.get("rank", 0), Rect2(r.position + Vector2(14, 12), Vector2(30, r.size.y - 24)), s.nation)
		tx = 58.0
	_t(r.position + Vector2(tx, 36), t, 22, Color.WHITE if human else (Hud.INK if s.who == Match.Who.CPU else (Debrief.DIM if shut else Hud.GOLD)), Hud.BOLD)
	var sub := ""
	if i == m.you: sub = "You"
	elif human: sub = "No connection" if s.away else ("%d ms away" % s.ping if s.ping else "Connected")
	elif s.who == Match.Who.OPEN: sub = "Waits for a player"
	elif shut: sub = "No fleet here"
	if human: sub = Career.title(s.get("rank", 0), s.nation) + "  ·  " + sub
	_t(r.position + Vector2(tx, 64), sub, 17, Color(1, 0.62, 0.45) if s.away else Debrief.DIM)
	if human: _t(Vector2(r.end.x - 150, r.position.y + 48), "Ready" if s.set else "Not ready", 19, Hud.GREEN if s.set else Debrief.DIM, Hud.BOLD, 140)
	var out := Rect2(r.end.x - 244, r.position.y + 22, 90, 38)
	if m.hosting and human and i != m.you: _button(out, "Remove", m.set_seat.bind(i, Match.Who.OPEN), Color(0.16, 0.25, 0.28), true, 17)
	if f.is_valid(): _hot.append([r, f])


## The address of this computer at home.
static func home_address() -> String:
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or a.get_slice(".", 0) == "172" and int(a.get_slice(".", 1)) in range(16, 32): return a
	return ""
