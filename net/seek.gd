extends CanvasLayer
## Quick match: the server (tools/relay.py) finds a stranger for a 1v1. Players search from the main menu, from the debrief and
## in the middle of a battle against the computer, and players of such battles are asked whether they want to.
## When somebody is found both have to say yes, then the server makes the game and both go into it without a lobby.
## Draws its own bits on top of whatever scene is open.

enum S {OFF, WAIT, FOUND, YES, GO}
const ANSWER := 20000            ## Milliseconds to say yes, as on the server.
const ARRIVE := 30000            ## The opponent has to be in the game by then.
var ask_at := 10000               ## So long into a battle against the computer, it asks whenever somebody searches.
const ASK_FOR := 22000
const QUIET := 60000             ## After "Not now" or no answer it waits so long before it asks again.

var state := S.OFF
var searching := 0               ## Others who search right now, with this version.
var playing := 0                 ## People in quick matches.
var newer := ""                  ## A newer version that others play.
var open_games := 0              ## Public games of this version that wait for players, see Lobby.
var games: Array = []            ## The public games: [code, free places, places, under way, host], while somebody looks.
var games_at := 0                ## When the list came.
var _list_until := 0             ## The lobby looks at the list until then.
var _list_at := 0
var foe := ""
var foe_rating := 0              ## 0: unknown.
## The ladder of quick matches, from the server.
var rating := 0                  ## 0: not heard yet.
var rated_games := 0
var rated_wins := 0
var place := 0                   ## On the ladder. 0: no rated match yet.
var change := 0                  ## The last match.
var ladder_name := ""            ## The name on the ladder, which is not this player's if somebody else had it first.
var top: Array = []              ## The best: [rating, games, wins, name].
var top_at := 0                  ## When it came. 0: never.
var duel_code := ""              ## The quick match that counts, until its result is told.
var _reports: Array[String] = [] ## Results for the server, until they are out.
var _told_name := ""
var _name_at := 0
var nation := ""
var note := ""                   ## For a few seconds: what has just happened.
var asking := false              ## The question in a battle against the computer is on the screen.
var never := false               ## "Never ask again": until the game is closed.
var url := ""
var _ws: WebSocketPeer
var _open := false
var _again := 0
var _tries := 0
var _hi := 0
var _since := 0
var _found_at := 0
var _go_at := 0
var _note_at := 0
var _ask_at := 0
var _set := false
var _quiet_until := 0
var _seen: Battle
var _seen_at := 0
var _ui := Control.new()
var _hot: Array = []             ## [rect, what it does]
var _cover: Array[Rect2] = []    ## Clicks there are for this and nothing below it.
var _mouse := Vector2.ZERO


func _ready() -> void:
	layer = 90
	process_mode = PROCESS_MODE_ALWAYS
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ui.draw.connect(_draw)
	add_child(_ui)
	url = Relay.where()
	if DisplayServer.get_name() == "headless" and not OS.has_environment(Relay.ENV): url = ""      # Tests stay at home.


## Can there be quick matches at all?
func can() -> bool:
	return url != ""


func _now() -> int:
	return Time.get_ticks_msec()


## Always with the side chosen in the main menu: a wish the server keeps if the other wants the other one, else it draws.
func search() -> void:
	if not can() or Net.link or state != S.OFF: return
	nation = Sfx.last.side if Sfx.last.side in Data.NATIONS else "any"
	state = S.WAIT
	_since = _now()
	_seek()


func cancel() -> void:
	if state == S.GO: return
	if state != S.OFF: _say("stop")
	state = S.OFF


func accept() -> void:
	if state != S.FOUND: return
	state = S.YES
	_say("yes")


func decline() -> void:
	if state != S.FOUND: return
	state = S.OFF
	_say("no")
	_tell("You said no and stopped searching")


## The lobby shows the public games: ask the server for them every two seconds for a while.
func look_at_games() -> void:
	_list_until = _now() + 1500


## Tells the server how a quick match that counts has ended: on the line of the battle, and again on this one.
## "win" when the opponent has left without a word, too.
func report(code: String, won: bool) -> void:
	if not code or not Net.key(): return
	var t := "result %s %s %s" % [code, Net.key(), "win" if won else "loss"]
	if Net.link and Net.link.line is Relay: Net.link.line.say(t)
	_reports.append(t)
	duel_code = ""


func _seek() -> void:
	_say("seek %d %s %s %s" % [Match.build(), _version(), nation, Net.name_ if Net.name_ else "Admiral"])


func _version() -> String:
	return str(ProjectSettings.get_setting("application/config/version"))


func _tell(t: String) -> void:
	note = t
	_note_at = _now()


func _say(t: String) -> void:
	if _ws and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN: _ws.send_text(t)


# ---------------------------------------------------------------- the line to the server

func _process(_d: float) -> void:
	var now := _now()
	_line(now)
	_battle(now)
	if state == S.GO: _going(now)
	elif state == S.FOUND and now - _found_at > ANSWER + 3000:      # The server has not said "out", but it is over.
		state = S.OFF
		_tell("You didn't answer in time")
	elif state != S.OFF and Net.link:      # Hosts or joins a game of friends meanwhile.
		cancel()
	if note and now - _note_at > 6000: note = ""
	_mouse = _ui.get_local_mouse_position()
	_ui.queue_redraw()


func _line(now: int) -> void:
	var want := can() and (not Net.link or state == S.GO)
	if not want:
		if _ws:
			_ws.close()
			_ws = null
		return
	if not _ws:
		if now < _again: return
		_again = now + mini(1000 << mini(_tries, 4), 15000)
		_tries += 1
		_ws = WebSocketPeer.new()
		if "heartbeat_interval" in _ws: _ws.set("heartbeat_interval", 20.0)
		_open = false
		if _ws.connect_to_url(url) != OK: _ws = null
		return
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _open:
			_open = true
			_say("watch %d %s" % [Match.build(), _version()])
			if state in [S.FOUND, S.YES]: state = S.WAIT      # The server has forgotten all of it.
			if state == S.WAIT: _seek()
			_hi = now
			_told_name = ""
		elif now - _hi > 25000:
			_hi = now
			_say("watch %d %s" % [Match.build(), _version()])
		if Net.name_ != _told_name and now - _name_at > 1500:      # Not for every letter typed.
			_told_name = Net.name_
			_name_at = now
			_say("me %s %s" % [Net.key(), _name()])
		for r in _reports: _say(r)
		_reports.clear()
		if now < _list_until and now >= _list_at:
			_list_at = now + 2000
			_say("list %d" % Match.build())
		while _ws.get_available_packet_count() > 0:
			var b := _ws.get_packet()
			if not _ws.was_string_packet(): continue
			var t := b.get_string_from_utf8()
			if t.begins_with("games"): _games(t)
			elif t.begins_with("top"): _top_list(t)
			else: _word(t.split(" ", false))
	elif st == WebSocketPeer.STATE_CLOSED:
		_ws = null
		_open = false


func _word(w: PackedStringArray) -> void:
	if w.is_empty(): return
	_tries = 0
	match w[0]:
		"count":
			if w.size() >= 3:
				searching = int(w[1])
				playing = int(w[2])
				newer = Orders.text(w[3], 16) if w.size() > 3 else ""
		"open":
			if w.size() >= 2: open_games = clampi(int(w[1]), 0, 999)
		"me":
			if w.size() >= 7:
				rating = clampi(int(w[1]), 1, 9999)
				rated_games = maxi(int(w[2]), 0)
				rated_wins = maxi(int(w[3]), 0)
				place = maxi(int(w[4]), 0)
				change = clampi(int(w[5]), -999, 999)
				ladder_name = Orders.text(" ".join(w.slice(6)), 20)
		"taken":
			_tell("%s is already on the ladder. There you stay %s" % [Orders.text(" ".join(w.slice(1)), 20), ladder_name if ladder_name else "as before"])
		"foe":
			if w.size() >= 2: foe_rating = clampi(int(w[1]), 0, 9999)
		"found":
			if state == S.WAIT and w.size() >= 3 and w[1] in Data.NATIONS:
				state = S.FOUND
				foe_rating = 0
				nation = w[1]
				foe = Orders.text(" ".join(w.slice(2)), 20)
				_found_at = _now()
				Sfx.play("defcon", -2.0, 0.0)
				DisplayServer.window_request_attention()
		"back":
			if state in [S.FOUND, S.YES]:
				_tell("%s said no. Searching again" % foe)
				state = S.WAIT
		"out":
			if state == S.FOUND:
				state = S.OFF
				_tell("You didn't answer in time")
		"lead":
			if state == S.YES and w.size() >= 4 and w[3] in Data.NATIONS:
				duel_code = w[1] if w.size() > 4 and w[4] == "rated" else ""
				_into(Match.open(Relay.leading(w[1], w[2], url), _name(), w[3]))
		"follow":
			if state == S.YES and w.size() >= 3:
				duel_code = w[1] if w.size() > 3 and w[3] == "rated" else ""
				_into(Match.join(Relay.joining(w[1], url), _name()))


func _games(t: String) -> void:
	games.clear()
	games_at = _now()
	for l in t.split("\n").slice(1, 41):
		var w := l.split(" ", false)
		if w.size() >= 5 and Relay.is_code(w[0]):
			games.append([w[0], clampi(int(w[1]), 0, 8), clampi(int(w[2]), 2, 8), w[3] == "1", Orders.text(" ".join(w.slice(4)), 20)])


func _top_list(t: String) -> void:
	top.clear()
	top_at = _now()
	for l in t.split("\n").slice(1, 11):
		var w := l.split(" ", false)
		if w.size() >= 4: top.append([clampi(int(w[0]), 0, 9999), maxi(int(w[1]), 0), maxi(int(w[2]), 0), Orders.text(" ".join(w.slice(3)), 20)])


func _name() -> String:
	return Net.name_ if Net.name_ else "Admiral"


# ---------------------------------------------------------------- into the battle

func _into(m: Match) -> void:
	Net.leave()
	m.duel = true
	Net.link = m
	state = S.GO
	_go_at = _now()
	_set = false


func _going(now: int) -> void:
	var m: Match = Net.link
	if not m:
		state = S.OFF
		return
	if m.error or now - _go_at > ARRIVE:
		Net.leave()
		state = S.OFF
		search()
		_tell("%s didn't arrive. Searching again" % foe)
		return
	if m.hosting:
		if m.can_start():
			m.start()
			_enter(m)
	else:
		if m.you >= 0 and not _set:
			_set = true
			m.ask({"t": "set", "on": true})
		if m.called_up(): _enter(m)


func _enter(m: Match) -> void:
	state = S.OFF
	asking = false
	m.played = 0
	Net.save()
	Battle.config = {"nation": m.seats[m.you].nation, "level": "online", "seed": m.seed_, "duel": true, "rated": duel_code}
	Loading.open(get_tree())


# ---------------------------------------------------------------- in a battle against the computer

## A battle against the computer, where it may search or ask.
func solo() -> Battle:
	var b := get_tree().current_scene as Battle
	if not b or b.link or b.reel or Battle.test or Battle.config.get("tutorial", false) or Battle.config.get("watch", false) or Battle.config.level == "online": return null
	return b


func _battle(now: int) -> void:
	var b := solo()
	if b != _seen:
		_seen = b
		_seen_at = now
		asking = false
		if b and can() and state == S.OFF and Sfx.level.get("seek", 0.0) > 0.0: search()
	if not b or not can():
		asking = false
		return
	if asking and (state != S.OFF or searching == 0 or b.sim.winner >= 0): asking = false
	if asking and now - _ask_at > ASK_FOR:
		asking = false
		_quiet_until = now + QUIET
	if not asking and not never and searching > 0 and state == S.OFF and now > _quiet_until and now - _seen_at > ask_at and b.sim.winner < 0 and not b.paused:
		asking = true
		_ask_at = now
		Sfx.play("radio", -8.0)


func _yes() -> void:
	asking = false
	search()


func _always() -> void:
	Sfx.set_level("seek", 1.0)
	Sfx.save()
	_yes()


func _not_now() -> void:
	asking = false
	_quiet_until = _now() + QUIET


func _never() -> void:
	asking = false
	never = true
	_tell("No more questions until you close the game. The Quick match button is in the main menu")


# ---------------------------------------------------------------- pictures

func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			for h: Array in _hot:
				if h[0].has_point(e.position):
					get_viewport().set_input_as_handled()
					Sfx.play("click", -4.0, 0.0)
					h[1].call()
					return
		if _cover.any(func(r: Rect2) -> bool: return r.has_point(e.position)): get_viewport().set_input_as_handled()
	if e is InputEventKey and e.pressed and not e.echo and state == S.FOUND:
		if e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			get_viewport().set_input_as_handled()
			accept()


func _t(p: Vector2, s: String, sz: int, c := Hud.INK, f: Font = Hud.FONT, w := 0.0) -> void:
	_ui.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_CENTER if w else HORIZONTAL_ALIGNMENT_LEFT, w if w else -1.0, sz, c)


func _wide(s: String, sz: int, f: Font = Hud.FONT) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x


func _button(r: Rect2, s: String, f: Callable, c: Color, sz := 19) -> void:
	var on := r.has_point(_mouse)
	_ui.draw_rect(r, c.lightened(0.15) if on else c)
	_ui.draw_rect(r, Color(1, 1, 1, 0.5 if on else 0.25), false, 2)
	_t(r.position + Vector2(0, r.size.y / 2 + sz * 0.36), s, sz, Color.WHITE, Hud.BOLD, r.size.x)
	_hot.append([r, f])


func _plate(r: Rect2, edge: Color) -> void:
	_cover.append(r)
	_ui.draw_rect(r, Color(0.02, 0.05, 0.065, 0.95))
	_ui.draw_rect(r, edge, false, 2)


## Where the little bar goes: below the clock in a battle, else at the top.
func _top() -> float:
	var b := get_tree().current_scene as Battle
	if b and b.hud and b.hud.debrief: return _ui.size.y - 56
	return 52.0 if b else 10.0


func _draw() -> void:
	_hot.clear()
	_cover.clear()
	if get_tree().root.get_children().any(func(n: Node) -> bool: return n is Loading): return
	var w := _ui.size.x
	var y := _top()
	var t := (_now() - _since) / 1000
	match state:
		S.WAIT:
			var s := "SEARCHING 1V1   %d:%02d   %s" % [t / 60, t % 60, "%d other%s searching" % [searching, "" if searching == 1 else "s"] if searching else "nobody else yet"]
			var bw := _wide(s, 18, Hud.BOLD) + 28 + 96
			var r := Rect2((w - bw) / 2, y, bw, 40)
			_plate(r, Color(Hud.GOLD, 0.5 + 0.3 * sin(_now() * 0.004)))
			_t(r.position + Vector2(14, 27), s, 18, Hud.GOLD, Hud.BOLD)
			_button(Rect2(r.end.x - 90, r.position.y + 5, 84, 30), "Cancel", cancel, Color(0.16, 0.22, 0.25), 16)
			var below := r.end.y + 22
			if not get_tree().current_scene is Battle:      # Waiting needn't be boring.
				var hint := "Start a battle against the computer meanwhile: the search goes on, and you decide when somebody is found"
				var hw := _wide(hint, 17) + 32
				_ui.draw_rect(Rect2((w - hw) / 2, below - 20, hw, 28), Color(0.02, 0.05, 0.065, 0.85))
				_t(Vector2(0, below), hint, 17, Hud.GREEN, Hud.FONT, w)
				below += 30
			if newer: _t(Vector2(0, below), "Version %s is out. Players who have it can't meet you" % newer, 16, Color(1, 0.7, 0.5), Hud.FONT, w)
		S.FOUND, S.YES, S.GO:
			var r := Rect2(w / 2 - 300, maxf(y, 52.0) + 50, 600, 182)
			_plate(r, Hud.GOLD)
			_t(r.position + Vector2(0, 42), "OPPONENT FOUND", 30, Hud.GOLD, Hud.BOLD, r.size.x)
			_t(r.position + Vector2(0, 76), "%s%s.  You play %s" % [foe, "  (%d)" % foe_rating if foe_rating else "", Data.NATIONS[nation].name], 20, Hud.INK, Hud.FONT, r.size.x)
			if state == S.FOUND:
				var left := clampf(1.0 - (_now() - _found_at) / float(ANSWER), 0.0, 1.0)
				_ui.draw_rect(Rect2(r.position + Vector2(30, 94), Vector2((r.size.x - 60) * left, 5)), Hud.GOLD)
				_button(Rect2(r.position + Vector2(60, 114), Vector2(270, 50)), "ACCEPT  (Enter)", accept, Color(0.12, 0.42, 0.24), 20)
				_button(Rect2(r.position + Vector2(350, 114), Vector2(190, 50)), "Decline", decline, Color(0.3, 0.12, 0.1), 20)
			else:
				_t(r.position + Vector2(0, 148), "Waiting for %s..." % foe if state == S.YES else "Into the battle...", 20, Hud.DIM, Hud.FONT, r.size.x)
	if asking and state == S.OFF:
		var r := Rect2(w / 2 - 330, maxf(y, 52.0) + 50, 660, 200)
		var left := clampf(1.0 - (_now() - _ask_at) / float(ASK_FOR), 0.0, 1.0)
		_plate(r, Color(Hud.GOLD, 0.8))
		_t(r.position + Vector2(0, 40), "A HUMAN OPPONENT IS WAITING", 26, Hud.GOLD, Hud.BOLD, r.size.x)
		_t(r.position + Vector2(0, 72), "%d player%s searching for a 1v1 right now. Search, and you decide when one is found." % [searching, " is" if searching == 1 else "s are"], 18, Hud.INK, Hud.FONT, r.size.x)
		_t(r.position + Vector2(0, 98), "This battle goes on until then", 17, Hud.GREEN, Hud.FONT, r.size.x)
		_ui.draw_rect(Rect2(r.position + Vector2(30, 112), Vector2((r.size.x - 60) * left, 3)), Color(Hud.GOLD, 0.6))
		_button(Rect2(r.position + Vector2(20, 128), Vector2(146, 50)), "Search", _yes, Color(0.12, 0.42, 0.24), 19)
		_button(Rect2(r.position + Vector2(176, 128), Vector2(146, 50)), "Every battle", _always, Color(0.12, 0.3, 0.34), 19)
		_button(Rect2(r.position + Vector2(332, 128), Vector2(146, 50)), "Not now", _not_now, Color(0.18, 0.2, 0.22), 19)
		_button(Rect2(r.position + Vector2(488, 128), Vector2(152, 50)), "Never ask again", _never, Color(0.22, 0.14, 0.12), 17)
	if note and state != S.FOUND:
		var bw := _wide(note, 18) + 36
		var ny := y + (78 if state == S.WAIT and not get_tree().current_scene is Battle else 48 if state == S.WAIT else 0)
		var r := Rect2((w - bw) / 2, ny, bw, 38)
		_plate(r, Color(1, 1, 1, 0.3))
		_t(r.position + Vector2(18, 26), note, 18)
