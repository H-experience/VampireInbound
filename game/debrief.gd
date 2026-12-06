class_name Debrief
extends Control
## The report after a battle, or of an older one from the main menu. Shows what the Journal has written down; the truth of both sides.
## Every button registers the area it was drawn in. Drawn again only when the mouse moves or something is pressed.

const TABS := ["Overview", "Timeline", "Strikes", "Weapons", "Ships", "Aircraft", "Full log"]
const BACK := Color(0.02, 0.06, 0.085)
const PANEL := Color(0.04, 0.085, 0.108)
const LINE := Color(1, 1, 1, 0.1)
const DIM := Color(0.6, 0.71, 0.75)
const INK := Hud.INK
const GOLD := Hud.GOLD
const LOW := 17                          ## The smallest text. At 1600 x 900 that is 14 pixels on the screen.
## What became of a missile. Checked for colour blindness; a hit is the brightest, what nobody stopped is grey.
const TINT := {"hit": Color("f2f7f8"), "fighters": Color("9085e9"), "long": Color("199e70"), "short": Color("c98500"), "guns": Color("d55181"), "chaff": Color("1795b8"),
	"stop": Color("199e70"), "fooled": Color("1795b8"), "miss": Color("62737b"), "spent": Color("46545b"), "air": Color("2f3b41")}

var t: Tally
var j: Journal
var buttons: Array = []                  ## [label, what it does], from the right.
var esc := Callable()
var tab := 0
var mouse := Vector2(-99, -99)
var frozen := false                      ## For pictures: ignore the real mouse.
var strike := 0                          ## Picked on their pages.
var ship := 0
var at := -1                             ## Picked row of the log.
var only := {}                           ## Groups shown in the log, all if empty.
var only_side := -1
var only_big := false
var me := 0
var _hot: Array = []
var _tip: Array = []                     ## [text, colour] for the box at the mouse.
var _roll := {}                          ## How far every list is scrolled down.
var _lists := {}                         ## Their areas in this frame: [rect, rows, rows that fit, bar]
var _pull := ""                          ## The list whose bar is being dragged.
var _rows: Array = []                    ## What the log shows.
var _rows_of := ""
var _age := 0.0
var _seen := Vector2.ZERO
var _stories := {}
var _career_from := -1.0                ## When the career page was first shown, for its bar that fills up.
var award := {}                         ## What the battle did for the career, see Career.award(). Empty for older battles.


static func open(journal: Journal, where: Node, award := {}) -> Debrief:
	var d := Debrief.new()
	d.j = journal
	d.award = award
	d.t = Tally.new(journal)
	d.me = journal.head.side
	Art.nations(journal.head.players)
	var most := -1
	for s: Dictionary in d.t.strikes:      # Start with what is worth looking at.
		if s.hits.size() > most:
			most = s.hits.size()
			d.strike = s.n
	d.ship = d.t.carrier(1 - int(journal.head.winner) if journal.head.winner >= 0 else d.me)
	if award.get("promoted", false) or award.get("medals", []): d.tab = d.tabs().size() - 1      # Good news first.
	where.add_child(d)
	return d


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	modulate.a = 0.0


func _process(delta: float) -> void:
	_age += delta
	modulate.a = clampf(_age * 1.6, 0.0, 1.0)
	if not frozen:
		mouse = get_local_mouse_position()
	if mouse != _seen or _age < 1.0 or award and tabs()[tab].begins_with("Career") and _age - _career_from < 4.0:
		queue_redraw()
	_seen = mouse


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_pull = ""
			if e.pressed:
				_click(e.position)
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			for k: String in _lists:
				if _lists[k][0].has_point(e.position):
					_scroll(k, -3 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 3)
	elif e is InputEventMouseMotion and _pull:
		_drag(e.position)
	queue_redraw()
	accept_event()


func _click(p: Vector2) -> void:
	for k: String in _lists:
		if _lists[k][3].has_point(p):
			_pull = k
			_drag(p)
			return
	for i in range(_hot.size() - 1, -1, -1):
		if _hot[i][0].has_point(p):
			Sfx.play("click", -4.0, 0.0)
			_hot[i][1].call()
			return


func _scroll(k: String, by: int) -> void:
	_roll[k] = clampi(_roll.get(k, 0) + by, 0, maxi(0, _lists[k][1] - _lists[k][2]))


func _drag(p: Vector2) -> void:
	var l: Array = _lists.get(_pull, [])
	if l:
		_roll[_pull] = clampi(roundi((p.y - l[3].position.y) / l[3].size.y * l[1] - l[2] / 2.0), 0, maxi(0, l[1] - l[2]))


## The battle under it must not hear any key.
func _input(e: InputEvent) -> void:
	if not e is InputEventKey or e.keycode == KEY_F11:
		return
	get_viewport().set_input_as_handled()
	queue_redraw()
	if not e.pressed:
		return
	var long: String = {2: "strikes", 4: "story", 6: "log"}.get(tab, "")
	match e.keycode:
		KEY_ESCAPE:
			if esc.is_valid() and not e.echo and _age > 1.0: esc.call()
		KEY_RIGHT, KEY_TAB: _go((tab + 1) % tabs().size())
		KEY_LEFT: _go((tab + tabs().size() - 1) % tabs().size())
		KEY_DOWN, KEY_UP, KEY_PAGEDOWN, KEY_PAGEUP, KEY_HOME, KEY_END:
			if _lists.has(long):
				_scroll(long, {KEY_DOWN: 1, KEY_UP: -1, KEY_PAGEDOWN: _lists[long][2] - 1, KEY_PAGEUP: 1 - _lists[long][2], KEY_HOME: -999999, KEY_END: 999999}[e.keycode])


func tabs() -> Array:
	var all: Array = TABS + ["Fleets"] if t.teams() else TABS.duplicate()
	if award: all.append("Career +%d XP" % award.xp)
	return all


func _go(to: int) -> void:
	tab = to
	_lists.clear()
	queue_redraw()


## Opens the log at this tick.
func _look_up(tick: int) -> void:
	_go(6)
	only.clear()
	only_side = -1
	_filter()
	at = -1
	for i in _rows.size():
		if int(_rows[i].t) >= tick:
			_roll["log"] = maxi(0, i - 3)
			return


# ---------------------------------------------------------------- pieces

func _wide(s: String, sz: int, f: Font = Hud.FONT) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x


## how: 0 left, 1 in the middle, 2 right of the width w. Text that is too long for w loses its end.
func _t(p: Vector2, s: String, sz := 18, c := INK, f: Font = Hud.FONT, how := 0, w := 0.0) -> void:
	if w > 0.0 and _wide(s, sz, f) > w:
		while s.length() > 1 and _wide(s + "...", sz, f) > w:
			s = s.left(-1)
		s = s.strip_edges() + "..."
	var x := p.x
	if how:
		x += (w - _wide(s, sz, f)) * (0.5 if how == 1 else 1.0)
	draw_string(f, Vector2(x, p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)


## Text over several lines. Gives back how high it is.
func _para(p: Vector2, s: String, w: float, sz := 18, c := INK, most := -1) -> float:
	draw_multiline_string(Hud.FONT, p + Vector2(0, Hud.FONT.get_ascent(sz)), s, HORIZONTAL_ALIGNMENT_LEFT, w, sz, most, c)
	return Hud.FONT.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, sz, most).y


func _panel(r: Rect2, title := "", note := "") -> void:
	draw_rect(r, PANEL)
	draw_rect(r, LINE, false, 1.0)
	if title:
		_t(r.position + Vector2(20, 32), title, 19, GOLD, Hud.BOLD)
	if note:
		_t(r.position + Vector2(20, 32), note, LOW, DIM, Hud.FONT, 2, r.size.x - 40)


func _btn(r: Rect2, label: String, on: bool, f: Callable, c := Color(0.35, 0.75, 0.72), sz := 19) -> void:
	var hot := r.has_point(mouse)
	draw_rect(r, c.darkened(0.62) if on else (Color(0.12, 0.2, 0.235) if hot else Color(0.06, 0.115, 0.14)))
	draw_rect(r, c if on else Color(1, 1, 1, 0.3 if hot else 0.14), false, 2.0)
	_t(r.position + Vector2(0, r.size.y / 2 + sz * 0.36), label, sz, Color.WHITE if on or hot else INK, Hud.BOLD, 1, r.size.x)
	_hot.append([r, f])


func _flag(p: Vector2, s: int, h := 16.0) -> void:
	draw_rect(Rect2(p - Vector2(0, h), Vector2(6, h)), Art.paint(s))


func _icon(id: String, s: int, r: Rect2) -> void:
	if Data.SHIPS.has(id) or Data.PLANES.has(id) or (Data.WEAPONS.has(id) and not Data.WEAPONS[id].kind in ["rocket", "rbu"]):
		Art.draw_icon(self, id, s, r)


## Parts of a whole side by side. parts: [[number, colour, label], ...]
func _stack(r: Rect2, parts: Array) -> void:
	var all := 0
	var n := 0
	for p: Array in parts:
		all += p[0]
		n += int(p[0] > 0)
	if all == 0:
		draw_rect(r, Color(1, 1, 1, 0.05))
		return
	var x := r.position.x
	var room := r.size.x - 2.0 * (n - 1)
	for p: Array in parts:
		if p[0] == 0:
			continue
		var q := Rect2(x, r.position.y, room * p[0] / all, r.size.y)
		draw_rect(q, p[1])
		if q.grow_individual(0, 6, 0, 6).has_point(mouse):
			_tip = [["%s: %d of %d (%d%%)" % [p[2], p[0], all, roundi(p[0] * 100.0 / all)], INK]]
		x += q.size.x + 2


## A list that scrolls: gives back the first row to draw. Draws the bar at its right end.
func _list(key: String, r: Rect2, n: int, high: float) -> int:
	var fit := int(r.size.y / high)
	var bar := Rect2()
	_roll[key] = clampi(_roll.get(key, 0), 0, maxi(0, n - fit))
	if n > fit:
		bar = Rect2(r.end.x - 12, r.position.y, 12, r.size.y)
		draw_rect(bar, Color(0, 0, 0, 0.35))
		var l := maxf(30.0, bar.size.y * fit / n)
		var y: float = (bar.size.y - l) * _roll[key] / float(n - fit)
		draw_rect(Rect2(bar.position.x + 2, bar.position.y + y, 8, l), Color(0.5, 0.72, 0.75) if _pull == key or bar.has_point(mouse) else Color(0.34, 0.48, 0.52))
	_lists[key] = [r, n, fit, bar.grow_individual(8, 0, 0, 0) if n > fit else bar]
	return _roll[key]


func _draw() -> void:
	_hot.clear()
	_tip = []
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	var w := minf(size.x - 60, 1860)
	var x := (size.x - w) / 2
	var h: Dictionary = j.head
	var won: bool = h.winner == me
	_t(Vector2(x, 66), "DEBRIEF" if h.winner < 0 else ("VICTORY" if won else "DEFEAT"), 50, INK if h.winner < 0 else (Hud.GREEN if won else Color(1, 0.45, 0.36)), Hud.BOLD)
	var tx := x + _wide("DEBRIEF" if h.winner < 0 else ("VICTORY" if won else "DEFEAT"), 50, Hud.BOLD) + 28
	_t(Vector2(tx, 44), "%s against %s, %s" % [t.nation(me), t.nation(1 - me), Battles.level(h).to_lower()], 22, INK, Hud.BOLD)
	var gave: int = h.get("surrender", -1)
	_t(Vector2(tx, 70), "%s %s.   %s   Battle %d" % ["You left after" if h.winner < 0 else ("The enemy surrendered at" if won else "Your side surrendered at") if gave >= 0 else (("The last enemy carrier was lost at" if won else "Your side lost its last carrier at") if t.teams() else ("The enemy carrier was lost at" if won else "Your carrier was lost at")), Tally.clock(h.tick), str(h.date).left(16), h.seed], LOW, DIM)
	var bx := x + w
	for b: Array in buttons:
		bx -= 190
		_btn(Rect2(bx, 24, 180, 50), b[0], false, b[1])
	var tw := (w - (tabs().size() - 1) * 8) / tabs().size()
	for i in tabs().size():
		_btn(Rect2(x + i * (tw + 8), 94, tw, 44), tabs()[i], tab == i, _go.bind(i))
	var r := Rect2(x, 152, w, size.y - 152 - 24)
	match tab:
		0: _overview(r)
		1: _timeline(r)
		2: _strikes(r)
		3: _weapons(r)
		4: _ships(r)
		5: _aircraft(r)
		6: _log(r)
		7: _fleets(r) if t.teams() else _career(r)
		8: _career(r)
	_draw_tip()


func _draw_tip() -> void:
	if _tip.is_empty():
		return
	var w := 0.0
	for l: Array in _tip:
		w = maxf(w, _wide(l[0], 18) + (14 if l.size() > 2 else 0))
	var r := Rect2(mouse + Vector2(22, 18), Vector2(w + 28, _tip.size() * 25 + 16))
	if r.end.x > size.x - 10: r.position.x = mouse.x - r.size.x - 18
	r.position.y = clampf(r.position.y, 8, size.y - r.size.y - 8)
	draw_rect(r, Color(0.01, 0.03, 0.045, 0.97))
	draw_rect(r, Color(0.45, 0.65, 0.68), false, 1.5)
	for i in _tip.size():
		var l: Array = _tip[i]
		var at_ := r.position + Vector2(14, 27 + i * 25)
		if l.size() > 2 and l[2] >= 0:
			_flag(at_ + Vector2(0, 2), l[2])
			at_.x += 14
		_t(at_, l[0], 18, l[1])


# ---------------------------------------------------------------- overview

func _overview(r: Rect2) -> void:
	var lw := r.size.x * 0.52 - 8
	if not _stories.has("main"):
		_stories.main = t.story()
		_stories.honours = t.honours()
	var y := r.position.y + 52
	for s: String in _stories.main:
		y += Hud.FONT.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, lw - 40, 20).y + 8
	_panel(Rect2(r.position, Vector2(lw, y - r.position.y + 8)), "HOW IT WAS DECIDED")
	y = r.position.y + 48
	for s: String in _stories.main:
		y += _para(Vector2(r.position.x + 20, y), s, lw - 40, 20) + 8
	_numbers(Rect2(r.position.x, y + 24, lw, r.end.y - y - 24))
	var rx := r.position.x + lw + 16
	var rw := r.size.x - lw - 16
	_panel(Rect2(rx, r.position.y, rw, r.size.y), "WHO STOOD OUT", "click for the whole story")
	var ch := minf((r.size.y - 60) / 3.0, 300.0)
	for i in _stories.honours.size():
		var o: Dictionary = _stories.honours[i]
		var q := Rect2(rx + 16 + (i % 2) * (rw - 24) / 2, r.position.y + 50 + (i / 2) * ch, (rw - 40) / 2, ch - 10)
		draw_rect(q, Color(0.09, 0.17, 0.205) if q.has_point(mouse) else Color(0.055, 0.11, 0.138))
		draw_rect(Rect2(q.position, Vector2(5, q.size.y)), Art.paint(o.s))
		_t(q.position + Vector2(20, 28), o.title, 18, GOLD, Hud.BOLD)
		var ih := q.size.y - 144
		_icon(o.icon, o.s, Rect2(q.position + Vector2(20, 42), Vector2(q.size.x - 40, ih - 8)))
		_t(q.position + Vector2(20, ih + 60), o.name, 20, Color.WHITE, Hud.BOLD, 0, q.size.x - 36)
		_para(q.position + Vector2(20, ih + 68), o.text, q.size.x - 36, LOW, INK, 3)
		_hot.append([q, func() -> void:
			if o.has("strike"):
				strike = o.strike
				_go(2)
			elif j.units[o.id].kind == "jet":
				_go(5)
			else:
				ship = o.id
				_go(4)])


# ---------------------------------------------------------------- career

func _career(r: Rect2) -> void:
	if _career_from < 0: _career_from = _age
	var age := _age - _career_from
	var nation: String = j.head.players[int(j.head.get("you", 0))].nation
	var lw := r.size.x * 0.5 - 8
	_panel(Rect2(r.position, Vector2(lw, r.size.y)), "YOUR CAREER", "only for your pride: ranks and medals make no ship stronger")
	var fill := smoothstep(0.6, 2.4, age)
	var now_xp := roundi(lerpf(award.before, award.after, fill))
	var rk := Career.rank_of(now_xp)
	var ins := Rect2(r.position + Vector2(28, 64), Vector2(110, 170))
	Career.insignia(self, rk, ins, nation)
	var tx := ins.end.x + 28
	var up: bool = award.promoted and rk > Career.rank_of(award.before)
	if up:
		var glow := 0.6 + 0.4 * sin(age * 5.0)
		_t(Vector2(tx, ins.position.y + 30), "PROMOTED", 26, Color(GOLD, glow), Hud.BOLD)
	_t(Vector2(tx, ins.position.y + (70 if up else 44)), Career.title(rk, nation), 30, Color.WHITE, Hud.BOLD, 0, r.position.x + lw - tx - 20)
	var bar := Rect2(tx, ins.position.y + (100 if up else 74), r.position.x + lw - tx - 28, 18)
	draw_rect(bar, Color(1, 1, 1, 0.08))
	var p0 := Career.progress(award.before) if Career.rank_of(award.before) == rk else 0.0
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * p0, bar.size.y)), Color(GOLD, 0.45))
	draw_rect(Rect2(bar.position + Vector2(bar.size.x * p0, 0), Vector2(bar.size.x * maxf(0.0, Career.progress(now_xp) - p0), bar.size.y)), GOLD)
	var top := rk == Career.RANKS.size() - 1
	_t(bar.position + Vector2(0, 44), "%d XP" % now_xp + ("" if top else "   ·   %d to %s" % [Career.RANKS[rk + 1][0] - now_xp, Career.title(rk + 1, nation)]), LOW, DIM)
	var y := ins.end.y + 50
	for l: Array in award.lines:
		_t(Vector2(r.position.x + 28, y), l[0], 20, INK)
		_t(Vector2(r.position.x + lw - 168, y), "%+d XP" % l[1], 20, Color.WHITE if l[1] >= 0 else DIM, Hud.BOLD, 2, 140)
		y += 34
	draw_line(Vector2(r.position.x + 28, y - 18), Vector2(r.position.x + lw - 28, y - 18), LINE, 1.0)
	_t(Vector2(r.position.x + 28, y + 10), "This battle", 22, GOLD, Hud.BOLD)
	_t(Vector2(r.position.x + lw - 168, y + 10), "%+d XP" % award.xp, 22, GOLD, Hud.BOLD, 2, 140)
	var rx := r.position.x + lw + 16
	var rw := r.size.x - lw - 16
	_panel(Rect2(rx, r.position.y, rw, r.size.y), "MEDALS", "%d of %d" % [Career.data.medals.size(), Career.MEDALS.size()])
	var ids := Career.MEDALS.keys()
	var cw := (rw - 40) / 4.0
	var ch := minf((r.size.y - 70) / 3.0, 230.0)
	for i in ids.size():
		var id: String = ids[i]
		var q := Rect2(rx + 20 + (i % 4) * cw, r.position.y + 56 + (i / 4) * ch, cw - 12, ch - 12)
		var new: bool = id in award.medals
		var has: bool = Career.data.medals.has(id)
		if new: draw_rect(q, Color(GOLD, 0.1 + 0.06 * sin(age * 4.0)))
		if q.has_point(mouse): _tip = [[Career.MEDALS[id][1], INK]]
		Career.medal(self, id, Rect2(q.position + Vector2(q.size.x / 2 - 34, 12), Vector2(68, ch - 96)), has)
		_t(Vector2(q.position.x, q.end.y - 50), Career.MEDALS[id][0], 18, Color.WHITE if has else Color(DIM, 0.6), Hud.BOLD, 1, q.size.x)
		_t(Vector2(q.position.x, q.end.y - 24), "NEW" if new else (Career.data.medals[id] if has else Career.MEDALS[id][1]), LOW if not new else 18, GOLD if new else Color(DIM, 0.8 if has else 0.5), Hud.BOLD if new else Hud.FONT, 1, q.size.x)


func _side(s: int) -> String:
	return "%s, %s" % [("YOUR SIDE" if t.teams() else "YOU") if s == me else "ENEMY", t.nation(s)]


func _numbers(r: Rect2) -> void:
	_panel(r)
	var air := [0, 0]
	var sorties := [0, 0]
	var sam := [0, 0]
	var zones := [0, 0]
	var gone := [j.head.lost[1][1], j.head.lost[0][1]]      # Also those that burnt in the hangar or went down with the carrier.
	for m: Dictionary in t.marks:
		if m.k == "zone": zones[m.s] += 1
	for s in 2:
		for w: String in t.weapons[s]:
			if Data.WEAPONS.has(w):
				air[s] += t.weapons[s][w].fired if Data.WEAPONS[w].kind == "aam" else 0
				sam[s] += t.weapons[s][w].fired if Data.WEAPONS[w].kind == "sam" else 0
		for id: String in t.types[s]:
			sorties[s] += t.types[s][id].sorties
	var of := func(k: String) -> Array: return [t.side[0][k], t.side[1][k]]
	var rows := [["Strikes", of.call("strikes")], ["Anti-ship missiles fired", of.call("asm")], ["Hits on ships", of.call("hits")], ["Ships and submarines sunk", of.call("ships")], ["Missiles and torpedoes stopped", of.call("stopped")],
		["Air defence missiles fired", sam], ["Aircraft destroyed", gone], ["Aircraft sorties", sorties], ["Air-to-air missiles fired", air], ["Sea zones taken", zones]]
	var mid := 300.0
	var side := (r.size.x - 40 - mid) / 2 - 64
	var cx := r.get_center().x
	_t(r.position + Vector2(20, 32), _side(me), 19, Art.paint(me).lightened(0.45), Hud.BOLD, 2, 64 + side)
	_t(Vector2(cx + mid / 2, r.position.y + 32), _side(1 - me), 19, Art.paint(1 - me).lightened(0.45), Hud.BOLD)
	var step := minf(52.0, (r.size.y - 52) / rows.size())
	for i in rows.size():
		var y := r.position.y + 46 + step * (i + 0.5)
		var a: int = rows[i][1][me]
		var b: int = rows[i][1][1 - me]
		var top := maxf(1.0, maxi(a, b))
		_t(Vector2(cx - mid / 2, y + 6), rows[i][0], 18, INK, Hud.FONT, 1, mid)
		var la := side * a / top
		var lb := side * b / top
		draw_rect(Rect2(cx - mid / 2 - la, y - 7, la, 14), Art.paint(me))
		draw_rect(Rect2(cx + mid / 2, y - 7, lb, 14), Art.paint(1 - me))
		_t(Vector2(cx - mid / 2 - la - 64, y + 7), str(a), 20, Color.WHITE, Hud.BOLD, 2, 56)
		_t(Vector2(cx + mid / 2 + lb + 8, y + 7), str(b), 20, Color.WHITE, Hud.BOLD)


# ---------------------------------------------------------------- timeline

func _timeline(r: Rect2) -> void:
	_panel(r)
	var end := maxi(int(j.head.tick), 1)
	var plot := Rect2(r.position.x + 86, r.position.y + 56, r.size.x - 86 - 130, r.size.y * 0.5)
	var lanes := Rect2(plot.position.x, plot.end.y + 14, plot.size.x, 84)
	var low := Rect2(plot.position.x, lanes.end.y + 56, plot.size.x, r.end.y - 40 - lanes.end.y - 56)
	var tx := func(tick: float) -> float: return plot.position.x + plot.size.x * tick / end
	_t(r.position + Vector2(20, 32), "STRENGTH", 19, GOLD, Hud.BOLD)
	_t(r.position + Vector2(130, 32), "what all ships and aircraft that are left would cost, in points", LOW, DIM)
	_legend(Vector2(r.end.x - 20, r.position.y + 32))
	_t(Vector2(r.position.x + 20, low.position.y - 16), "ANTI-SHIP MISSILES IN THE AIR", 19, GOLD, Hud.BOLD)
	# Minutes and DEFCON.
	var gap := 1 if end < 10 * 1200 else 2
	for m in range(0, end / 1200 + 1, gap):
		var x: float = tx.call(m * 1200)
		for q: Rect2 in [plot, low]:
			draw_line(Vector2(x, q.position.y), Vector2(x, q.end.y), Color(1, 1, 1, 0.06))
		_t(Vector2(x - 40, low.end.y + 24), "%d:00" % m, LOW, DIM, Hud.FONT, 1, 80)
	for k in range(1, 5):
		var d := int(Data.DEFCON_EVERY * Sim.TPS) * k
		if d < end:
			var x: float = tx.call(d)
			draw_line(Vector2(x, plot.position.y), Vector2(x, plot.end.y), Color(1.0, 0.82, 0.38, 0.35))
			_t(Vector2(x + 6, plot.position.y + 16), "DEFCON %d" % (5 - k), LOW, Color(1.0, 0.82, 0.38, 0.8))
	_curve(plot, 1, end)
	_curve(low, 4, end)
	# Who did what: one lane for each side.
	for i in 2:
		var s := me if i == 0 else 1 - me
		var y := lanes.position.y + 22 + i * 42
		draw_rect(Rect2(lanes.position.x, y - 18, lanes.size.x, 36), Color(1, 1, 1, 0.03))
		_t(Vector2(r.position.x + 10, y + 6), t.nation(s), LOW, INK, Hud.BOLD, 2, 68)
		for m: Dictionary in t.marks:
			if m.s != s:
				continue
			var p := Vector2(tx.call(m.t), y)
			_mark(p, m.k, s)
	# The line under the mouse.
	var all := Rect2(plot.position, Vector2(plot.size.x, low.end.y - plot.position.y))
	if not all.grow(8).has_point(mouse):
		return
	var now := clampi(int((mouse.x - plot.position.x) / plot.size.x * end), 0, end)
	var x: float = tx.call(now)
	draw_line(Vector2(x, plot.position.y), Vector2(x, low.end.y), Color(1, 1, 1, 0.4))
	var near: Array = j.samples[clampi(roundi(now / float(Journal.EVERY)), 0, j.samples.size() - 1)]
	_tip = [[Tally.clock(now), GOLD]]
	for s: int in [me, 1 - me]:
		_tip.append(["%s: %s, %s, %d aircraft, %s in the air" % [t.nation(s), Tally.many(near[1 + s * 4], "point"), Tally.many(near[2 + s * 4], "ship"), near[3 + s * 4], Tally.many(near[4 + s * 4], "missile")], Color.WHITE, s])
	var close: Array = t.marks.filter(func(m: Dictionary) -> bool: return absf(tx.call(m.t) - mouse.x) < 11.0)
	var lane := -1
	if lanes.has_point(mouse):
		lane = me if mouse.y < lanes.get_center().y else 1 - me
		close = close.filter(func(m: Dictionary) -> bool: return m.s == lane)
	for m: Dictionary in close.slice(0, 9):
		_tip.append(["%s  %s" % [Tally.clock(m.t), _mark_text(m)], INK, m.s])
	if close.size() > 9:
		_tip.append(["and %d more" % (close.size() - 9), DIM])
	_tip.append(["Click: %s" % ("open this strike" if lane >= 0 and close and close[0].k == "strike" else ("open this ship" if lane >= 0 and close and close[0].k == "sunk" else "open the log here")), DIM])
	var first: Dictionary = close[0] if lane >= 0 and close else {}
	_hot.append([all, func() -> void:
		if first and first.k == "strike":
			strike = first.i
			_go(2)
		elif first and first.k == "sunk":
			ship = first.i
			_go(4)
		else:
			_look_up(now)])


func _mark(p: Vector2, k: String, s: int) -> void:
	var c: Color = Art.paint(s)
	match k:
		"strike":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-9, 9), p + Vector2(0, -10), p + Vector2(9, 9)]), PANEL)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 7.5), p + Vector2(0, -8), p + Vector2(7, 7.5)]), c)
		"sunk":
			for d: Vector2 in [Vector2(7, 7), Vector2(7, -7)]:
				draw_line(p - d, p + d, PANEL, 8)
			for d: Vector2 in [Vector2(7, 7), Vector2(7, -7)]:
				draw_line(p - d, p + d, Color.WHITE, 4)
		"zone":
			draw_rect(Rect2(p - Vector2(7, 7), Vector2(14, 14)), PANEL)
			draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), c, false, 2.5)


func _mark_text(m: Dictionary) -> String:
	if m.k == "strike":
		var s: Dictionary = t.strikes[m.i - 1]
		return "Strike %d%s: %s, %s" % [s.n, " of " + t.admiral(s.f) if t.teams() and s.has("f") else "", Tally.many(s.shots.size(), "missile"), Tally.many(s.hits.size(), "hit")]
	if m.k == "sunk":
		return "%s%s lost" % [t.who(m.i), " (%s)" % t.of(m.i) if t.of(m.i) else ""]
	return "%s takes the sea zone in %s" % [t.the_side(m.s), Tally.where(m)]


## From the right.
func _legend(p: Vector2) -> void:
	for k: Array in [["zone", "sea zone taken"], ["sunk", "ship lost"], ["strike", "strike ordered"]]:
		p.x -= _wide(k[1], LOW)
		_t(p, k[1], LOW, INK)
		p.x -= 18
		_mark(p - Vector2(0, 6), k[0], me)
		p.x -= 28
	for s: int in [1 - me, me]:
		p.x -= _wide(t.nation(s), LOW)
		_t(p, t.nation(s), LOW, INK)
		p.x -= 34
		draw_line(p - Vector2(0, 6), p + Vector2(26, -6), Art.paint(s), 4)
		p.x -= 24


## Two lines with a light fill, from column c of the samples and the same for the other side.
func _curve(r: Rect2, c: int, end: int) -> void:
	var top := 1.0
	for a: Array in j.samples:
		top = maxf(top, maxi(a[c], a[c + 4]))
	var unit := pow(10.0, floorf(log(top) / log(10.0)))
	for k: float in [0.2, 0.5, 1.0, 2.0]:
		if top / (unit * k) <= 6.0:
			unit = maxf(1.0, unit * k)
			break
	top = ceilf(top / unit) * unit
	var v := 0.0
	while v <= top:
		var y := r.end.y - r.size.y * v / top
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(1, 1, 1, 0.2 if v == 0.0 else 0.08))
		_t(Vector2(r.position.x - 74, y + 6), str(int(v)), LOW, DIM, Hud.FONT, 2, 64)
		v += unit
	var ends := []
	for s: int in [1 - me, me]:
		var line := PackedVector2Array()
		for a: Array in j.samples:
			line.append(Vector2(r.position.x + r.size.x * a[0] / end, r.end.y - r.size.y * a[c + s * 4] / top))
		if line.size() < 2:
			continue
		var fill := PackedVector2Array()
		var three := PackedInt32Array()
		for p in line:
			fill.append_array([p, Vector2(p.x, r.end.y)])
		for i in range(0, fill.size() - 2, 2):
			three.append_array([i, i + 1, i + 2, i + 1, i + 3, i + 2])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), three, fill, PackedColorArray([Color(Art.paint(s), 0.1)]))
		draw_polyline(line, Art.paint(s), 3.0, true)
		draw_circle(line[-1], 8, PANEL)
		draw_circle(line[-1], 5.5, Art.paint(s))
		ends.append([line[-1].y, s, j.samples[-1][c + s * 4]])
	if ends.size() == 2 and absf(ends[0][0] - ends[1][0]) < 22:      # The numbers at the end keep out of each other's way.
		var mid: float = (ends[0][0] + ends[1][0]) / 2
		var up := 0 if ends[0][0] <= ends[1][0] else 1
		ends[up][0] = mid - 11
		ends[1 - up][0] = mid + 11
	var low := 0.0               # And out of the way of the minutes.
	for e: Array in ends: low = maxf(low, e[0] - r.end.y + 8)
	for e: Array in ends: e[0] -= low
	for e: Array in ends:
		_t(Vector2(r.end.x + 14, e[0] + 6), "%d  %s" % [e[2], t.nation(e[1])], LOW, INK, Hud.BOLD)


# ---------------------------------------------------------------- strikes

func _layers(s: Dictionary) -> Array:
	return Tally.LAYERS.map(func(l: Array) -> Array: return [s.layers[l[0]], TINT[l[0]], l[1]])


func _strikes(r: Rect2) -> void:
	var lw := 700.0
	var left := Rect2(r.position, Vector2(lw, r.size.y))
	_panel(left, "ALL STRIKES")
	if t.strikes.is_empty():
		_t(left.position + Vector2(20, 80), "Nobody ordered a strike.", 18, DIM)
		return
	var cols := [20, 84, 148, 428, 640]
	for i in 5:
		if i: _t(Vector2(left.position.x + cols[i], left.position.y + 62), ["", "Time", "Missiles fired", "What became of them", "Hits"][i], LOW, DIM)
	var area := Rect2(left.position + Vector2(4, 72), Vector2(lw - 8, left.size.y - 80))
	var from := _list("strikes", area, t.strikes.size(), 40)
	for k in mini(int(area.size.y / 40), t.strikes.size() - from):
		var s: Dictionary = t.strikes[from + k]
		var q := Rect2(area.position + Vector2(0, k * 40), Vector2(area.size.x - 14, 38))
		if s.n == strike: draw_rect(q, Color(0.13, 0.27, 0.33))
		elif q.has_point(mouse): draw_rect(q, Color(1, 1, 1, 0.06))
		var y := q.position.y + 26
		_flag(Vector2(left.position.x + 12, y + 4), s.s, 22)
		_t(Vector2(left.position.x + 28, y), str(s.n), 19, Color.WHITE, Hud.BOLD)
		_t(Vector2(left.position.x + cols[1], y), Tally.clock(s.t), 18)
		var by := {}
		for f: Dictionary in s.shots: by[f.w] = by.get(f.w, 0) + 1
		_t(Vector2(left.position.x + cols[2], y), ", ".join(by.keys().map(func(w: String) -> String: return "%d %s" % [by[w], _short(w, by[w])])) if by else "none", 18, INK if by else DIM, Hud.FONT, 0, 272)
		_stack(Rect2(left.position.x + cols[3], y - 13, 196, 16), _layers(s))
		_t(Vector2(left.position.x + cols[4], y), str(s.hits.size()), 19, Color.WHITE if s.hits else DIM, Hud.BOLD, 2, 32)
		_hot.append([q, func() -> void:
			strike = s.n
			_roll["effects"] = 0])
	_strike(Rect2(r.position.x + lw + 16, r.position.y, r.size.x - lw - 16, r.size.y), t.strikes[clampi(strike, 1, t.strikes.size()) - 1])


## Short enough for a table: the last word of the name, or all of it.
static func _short(w: String, n := 1) -> String:
	var name := Tally.weapon(w)
	if Tally.GUNS.has(w):
		return name.to_lower()
	return Tally.plural(name.get_slice(" ", 1) if w in ["granit", "bazalt", "moskit", "phoenix", "amraam", "sidewinder"] else name, n)


func _strike(r: Rect2, s: Dictionary) -> void:
	_panel(r)
	var x := r.position.x + 24
	var w := r.size.x - 48
	var y := r.position.y + 40
	_flag(Vector2(x, y + 4), s.s, 28)
	_t(Vector2(x + 16, y), "Strike %d, %s, ordered at %s" % [s.n, t.admiral(s.f) if t.teams() and s.has("f") else t.nation(s.s), Tally.clock(s.t)], 26, Color.WHITE, Hud.BOLD)
	_btn(Rect2(r.end.x - 180, r.position.y + 12, 160, 38), "In the log", false, _look_up.bind(s.t), Color(0.35, 0.75, 0.72), 18)
	var line := _strike_line(s)
	y += 18 + _para(Vector2(x, y + 16), line, w, 18) + 14
	# From whom.
	var from := {}
	for f: Dictionary in s.shots:
		var n: Dictionary = j.units.get(f.by, {})
		var key: Variant = f.by if n and n.kind != "jet" else n.get("type", "")
		if not from.has(key): from[key] = {"n": 0, "who": {}, "w": f.w, "u": n}
		from[key].n += 1
		from[key].who[f.by] = true
	if from:
		var cw := minf(250.0, (w + 10) / from.size())
		var i := 0
		for key: Variant in from:
			var o: Dictionary = from[key]
			var q := Rect2(x + i * cw, y, cw - 10, 112)
			draw_rect(q, Color(0.055, 0.11, 0.138))
			_icon(o.u.type, s.s, Rect2(q.position + Vector2(8, 4), Vector2(q.size.x - 16, 54)))
			_t(q.position + Vector2(0, 78), o.u.name if o.u.kind != "jet" else "%d x %s" % [o.who.size(), Data.PLANES[o.u.type].name.get_slice(" ", 0)], LOW, Color.WHITE, Hud.BOLD, 1, q.size.x)
			_t(q.position + Vector2(0, 102), "%d %s" % [o.n, _short(o.w, o.n)], LOW, INK, Hud.FONT, 1, q.size.x)
			i += 1
		y += 132
	# What became of them.
	_t(Vector2(x, y + 14), "WHAT BECAME OF THEM", 18, GOLD, Hud.BOLD)
	y += 28
	_stack(Rect2(x, y, w, 26), _layers(s))
	y += 44
	for l: Array in Tally.LAYERS:
		if s.layers[l[0]] == 0:
			continue
		draw_rect(Rect2(x, y - 1, 16, 16), TINT[l[0]])
		_t(Vector2(x + 26, y + 13), l[1], 18, Color.WHITE if l[0] == "hit" else INK, Hud.BOLD if l[0] == "hit" else Hud.FONT)
		_t(Vector2(x + 240, y + 13), str(s.layers[l[0]]), 19, Color.WHITE, Hud.BOLD, 2, 50)
		_t(Vector2(x + 296, y + 13), "%d%%" % roundi(s.layers[l[0]] * 100.0 / s.shots.size()), 18, DIM, Hud.FONT, 2, 60)
		_t(Vector2(x + 380, y + 13), _doers(s, l[0]), LOW, DIM, Hud.FONT, 0, w - 380)
		y += 27
	y += 22
	var rest := Rect2(x - 8, y + 22, w + 16, r.end.y - y - 30)
	_t(Vector2(x, y + 10), "WHAT THE HITS DID, AND WHAT IT COST", 18, GOLD, Hud.BOLD)
	var key := "strike%d" % s.n
	if not _stories.has(key):
		_stories[key] = _effects(s)
	_story("effects", rest, _stories[key])


func _strike_line(s: Dictionary) -> String:
	var plan := []
	if s.ships: plan.append(Tally.many(s.ships, "ship"))
	if s.jets: plan.append(Tally.many(s.jets, "aircraft", "aircraft"))
	var line := "Planned: %s from %s%s." % [Tally.many(s.plan, "missile"), Tally.list(plan) if plan else "ships", ", with %s" % Tally.many(s.escorts, "escort") if s.escorts else ""]
	if s.shots:
		line += " Fired: %d, the first at %s, the last one ended at %s." % [s.shots.size(), Tally.clock(s.first), Tally.clock(s.last if s.last > 0 else int(j.head.tick))]
	if s.plan > s.shots.size():
		var early: int = s.lost.filter(func(r: Dictionary) -> bool: return r.left > 0).size()
		line += " %s never fired%s." % [Tally.many(s.plan - s.shots.size(), "missile was", "missiles were"), ": %s shot down with missiles on board" % Tally.many(early, "aircraft was", "aircraft were") if early else ""]
	return line


## With what, and who did most of it.
func _doers(s: Dictionary, l: String) -> String:
	var by := {}
	for f: Dictionary in s.shots:
		if Tally.layer(f) != l:
			continue
		var k := ""
		match l:
			"hit", "chaff": k = t.who(f.at)
			"spent", "air": continue
			_: k = "%s with %s" % [_doer(f.sb), _short(f.sw)] if l != "guns" else _doer(f.sb)
		by[k] = by.get(k, 0) + 1
	var a := by.keys()
	a.sort_custom(func(p: String, q: String) -> bool: return by[p] > by[q])
	return ", ".join(a.map(func(k: String) -> String: return "%d %s" % [by[k], k]))


func _doer(id: int) -> String:
	if not j.units.has(id): return "somebody"
	return j.units[id].name if j.units[id].kind != "jet" else Data.PLANES[j.units[id].type].name.get_slice(" ", 0)


## Lines for _story(): [tick, side, text]
func _effects(s: Dictionary) -> Array:
	var out := []
	for r: Dictionary in s.hits + s.sunk + s.lost + s.kills:
		out.append([r.t, r.s, t.say(r)])
	for id: int in t.wrecked(s):
		out.append([j.units[id].end, s.s, "%s is lost later: %d of the %d hits on her came from this strike." % [t.who(id), s.hits.filter(func(r: Dictionary) -> bool: return r.at == id).size(), t.u[id].hits.size()]])
	if out.is_empty():
		out.append([-1, -1, "No hits, and nobody was lost."])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out


## A list of events that may need several lines each.
func _story(key: String, r: Rect2, lines: Array) -> void:
	var w := r.size.x - 120
	var rows := []               # One entry for every line on the screen: [entry, text]
	var k := "%s %d %d" % [key, lines.hash(), int(w)]
	if _stories.get(key + "_of") != k:
		for e: Array in lines:
			var rest: String = e[2]
			var first := true
			while rest:
				var cut := rest.length()
				while _wide(rest.left(cut), 18) > w:
					cut = rest.rfind(" ", cut - 1)
					if cut < 1:
						cut = rest.length()
						break
				rows.append([e if first else [], rest.left(cut)])
				rest = rest.substr(cut).strip_edges()
				first = false
		_stories[key + "_of"] = k
		_stories[key + "_rows"] = rows
	rows = _stories[key + "_rows"]
	var from := _list(key, r, rows.size(), 26)
	for i in mini(int(r.size.y / 26), rows.size() - from):
		var o: Array = rows[from + i]
		var y := r.position.y + i * 26 + 19
		if o[0]:
			if o[0][0] >= 0: _t(Vector2(r.position.x + 22, y), Tally.clock(o[0][0]), LOW, DIM)
			if o[0][1] >= 0: _flag(Vector2(r.position.x + 8, y + 2), o[0][1])
		_t(Vector2(r.position.x + 84, y), o[1], 18)


# ---------------------------------------------------------------- weapons

func _weapons(r: Rect2) -> void:
	var w := (r.size.x - 16) / 2
	for i in 2:
		_arms(Rect2(r.position.x + i * (w + 16), r.position.y, w, r.size.y), me if i == 0 else 1 - me)


func _arms(r: Rect2, s: int) -> void:
	_panel(r)
	_flag(r.position + Vector2(20, 36), s, 22)
	_t(r.position + Vector2(36, 34), _side(s), 20, Color.WHITE, Hud.BOLD)
	var order := {"asm": 0, "torp": 1, "rocket": 2, "rbu": 3, "sam": 4, "aam": 6}
	var rank := func(id: String) -> int: return order[Data.WEAPONS[id].kind] if Data.WEAPONS.has(id) else {"guns": 3, "close-in guns": 5}.get(id, 7)
	var ids: Array = t.weapons[s].keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return rank.call(a) < rank.call(b) if rank.call(a) != rank.call(b) else t.weapons[s][a].fired > t.weapons[s][b].fired)
	if ids.is_empty():
		_t(r.position + Vector2(20, 80), "Nothing was fired.", 18, DIM)
		return
	var heads := [["Fired", ""], ["Hit", "hit"], ["Hit %", ""], ["Stopped", "stop"], ["Fooled", "fooled"], ["Missed", "miss"], ["Astray", "spent"], ["Flying", "air"]]
	var x0 := r.position.x + 300
	var cw := (r.size.x - 316) / heads.size()
	for i in heads.size():
		_t(Vector2(x0 + i * cw, r.position.y + 62), heads[i][0], LOW, DIM, Hud.FONT, 2, cw - 6)
		if heads[i][1]: draw_rect(Rect2(x0 + (i + 1) * cw - 30, r.position.y + 68, 24, 5), TINT[heads[i][1]])
	var area := Rect2(r.position + Vector2(8, 80), Vector2(r.size.x - 16, r.size.y - 88))
	var step := clampf(area.size.y / maxi(t.weapons[0].size(), t.weapons[1].size()), 48.0, 62.0)
	var from := _list("arms%d" % s, area, ids.size(), step)
	for i in mini(int(area.size.y / step), ids.size() - from):
		var id: String = ids[from + i]
		var d: Dictionary = t.weapons[s][id]
		var y := area.position.y + i * step
		var q := Rect2(area.position.x, y, area.size.x, step - 2)
		if q.has_point(mouse):
			draw_rect(q, Color(1, 1, 1, 0.05))
			_tip = _arm_tip(s, id, d)
		_icon(id, s, Rect2(q.position.x + 6, y + 4, 84, step - 12))
		_t(Vector2(q.position.x + 98, y + step / 2 + 2), Tally.weapon(id), 18, Color.WHITE, Hud.BOLD, 0, 196)
		var values := [d.fired, d.hit, 0, d.stop, d.fooled, d.miss, d.spent, d.air]
		for k in values.size():
			var v: int = values[k]
			var text := str(v) if k != 2 else ("%d%%" % roundi(d.hit * 100.0 / maxi(1, d.fired - d.air)))
			_t(Vector2(x0 + k * cw, y + step / 2 + 2), text, 19 if k < 3 else 18, Color.WHITE if k < 3 else (INK if v else Color(DIM, 0.5)), Hud.BOLD if k < 3 else Hud.FONT, 2, cw - 6)
		_stack(Rect2(q.position.x + 98, y + step - 13, q.size.x - 112, 6), ["hit", "stop", "fooled", "miss", "spent", "air"].map(func(k: String) -> Array: return [d[k], TINT[k], {"hit": "Hit", "stop": "Stopped", "fooled": "Fooled", "miss": "Missed", "spent": "Astray, found no target", "air": "Still in the air"}[k]]))


func _arm_tip(s: int, id: String, d: Dictionary) -> Array:
	var out := [[Tally.weapon(id), GOLD]]
	if not _stories.has("arms"):
		# [missiles, aircraft down, aircraft damaged, ships hit] for every weapon of both sides, and what stopped it.
		var a := [{}, {}]
		for r: Dictionary in j.rows:
			if r.k in ["stop", "down", "wound", "hit"]:
				if not a[r.s].has(r.w): a[r.s][r.w] = [0, 0, 0, 0, {}]
				a[r.s][r.w][["stop", "down", "wound", "hit"].find(r.k)] += 1
			elif r.k == "fire" and r.fate == "stop":
				if not a[r.s].has(r.w): a[r.s][r.w] = [0, 0, 0, 0, {}]
				a[r.s][r.w][4][r.sw] = a[r.s][r.w][4].get(r.sw, 0) + 1
		_stories.arms = a
	var n: Array = _stories.arms[s].get(id, [0, 0, 0, 0, {}])
	var did := []
	if n[3]: did.append(Tally.many(n[3], "hit on ships", "hits on ships"))
	if n[0]: did.append("%s stopped" % Tally.many(n[0], "missile or torpedo", "missiles and torpedoes"))
	if n[1]: did.append("%s shot down" % Tally.many(n[1], "aircraft", "aircraft"))
	if n[2]: did.append("%s damaged" % Tally.many(n[2], "aircraft", "aircraft"))
	if did: out.append([", ".join(did), INK])
	if n[4]: out.append(["Stopped by " + Tally.counts(n[4]), INK])
	if d.air: out.append(["The percentage leaves out what was still in the air.", DIM])
	if id in ["asroc", "rpk6"]: out.append(["Counts the torpedo it brings. That one is also in its own line.", DIM])
	if id == "close-in guns": out.append(["Counted in bursts, five in a second.", DIM])
	if id in ["guns", "gun"]: out.append(["Counted in %s." % ("shells" if id == "guns" else "bursts"), DIM])
	return out


# ---------------------------------------------------------------- ships

func _ships(r: Rect2) -> void:
	var lw := 410.0
	for i in 2:
		var s := me if i == 0 else 1 - me
		var q := Rect2(r.position.x + i * (lw + 10), r.position.y, lw, r.size.y)
		_panel(q)
		_flag(q.position + Vector2(16, 34), s, 22)
		_t(q.position + Vector2(32, 32), t.nation(s), 20, Color.WHITE, Hud.BOLD)
		_t(q.position + Vector2(0, 32), "hits taken", LOW, DIM, Hud.FONT, 2, lw - 24)
		var ids: Array = j.units.keys().filter(func(id: int) -> bool: return j.units[id].side == s and j.units[id].kind != "jet")
		if t.teams(): ids.sort_custom(func(p: int, o: int) -> bool: return p < o if j.units[p].get("f") == j.units[o].get("f") else j.units[p].get("f", 0) < j.units[o].get("f", 0))
		var area := Rect2(q.position + Vector2(4, 46), Vector2(lw - 8, q.size.y - 52))
		var from := _list("ships%d" % s, area, ids.size(), 52)
		for k in mini(int(area.size.y / 52), ids.size() - from):
			var id: int = ids[from + k]
			var o: Dictionary = j.units[id]
			var c := Rect2(area.position + Vector2(0, k * 52), Vector2(area.size.x - 14, 50))
			if id == ship: draw_rect(c, Color(0.13, 0.27, 0.33))
			elif c.has_point(mouse): draw_rect(c, Color(1, 1, 1, 0.06))
			_icon(o.type, s, Rect2(c.position + Vector2(6, 4), Vector2(92, 42)))
			_t(c.position + Vector2(106, 21), o.name, 18, Color.WHITE if o.fate == "" else DIM, Hud.BOLD, 0, c.size.x - 160)
			_t(c.position + Vector2(106, 43), ("%s, " % t.of(id) if t.of(id) else "") + ("lost at %s" % Tally.clock(o.end) if o.fate else (_state(o) if not t.teams() else _state(o).get_slice(", ", 1))), LOW, Color(1, 0.6, 0.5) if o.fate else (GOLD if o.state.out or o.state.water else Hud.GREEN), Hud.FONT, 0, c.size.x - 150)
			_t(c.position + Vector2(0, 33), str(t.u[id].hits.size()), 20, Color.WHITE if t.u[id].hits else Color(DIM, 0.5), Hud.BOLD, 2, c.size.x - 14)
			_hot.append([c, func() -> void:
				ship = id
				_roll["story"] = 0])
	if j.units.has(ship):
		_ship(Rect2(r.position.x + 2 * (lw + 10) + 6, r.position.y, r.size.x - 2 * (lw + 10) - 6, r.size.y), j.units[ship], t.u[ship])


func _state(o: Dictionary) -> String:
	if o.state.out.is_empty() and o.state.water == 0 and o.state.fire == 0: return "afloat, sound"
	return "afloat, damaged"


func _ship(r: Rect2, o: Dictionary, d: Dictionary) -> void:
	_panel(r)
	var x := r.position.x + 24
	var w := r.size.x - 48
	_icon(o.type, o.side, Rect2(x, r.position.y + 12, 300, 130))
	_t(Vector2(x + 324, r.position.y + 46), o.name, 28, Color.WHITE, Hud.BOLD, 0, w - 324)
	_t(Vector2(x + 324, r.position.y + 74), "%s, %s" % [Data.SHIPS[o.type].name, Data.SHIPS[o.type].role.to_lower()], 18, DIM)
	_t(Vector2(x + 324, r.position.y + 100), ("From the start" if o.t == 0 else "Bought at %s" % Tally.clock(o.t)) + (", led by %s" % t.of(o.id) if t.of(o.id) else ""), 18)
	var end := ""
	if o.fate:
		for q: Dictionary in d.story:
			if q.k == "sunk" and q.at == o.id: end = "Lost at %s: %s%s." % [Tally.clock(q.t), Tally.FATE[q.how].trim_prefix("was "), " because %s" % Tally.WHY.get(q.why, q.why) if q.how == 1 and q.why else ""]
	else:
		var n: Array = o.state.out
		var bits := []
		if o.state.water: bits.append("%d%% of the water she can bear" % o.state.water)
		if o.state.fire: bits.append("fire in %s" % Tally.many(o.state.fire, "section"))
		if n: bits.append("out of order: %s" % Tally.list(n if n.size() < 4 else n.slice(0, 3) + ["%d more" % (n.size() - 3)]))
		end = "Afloat at the end, " + ("with " + ", ".join(bits) if bits else "nothing broken") + "."
	_para(Vector2(x + 324, r.position.y + 110), end, w - 324, 18, Color(1, 0.65, 0.55) if o.fate else Hud.GREEN, 2)
	var y := r.position.y + 180
	var kills := {}
	for q: Dictionary in d.kills:
		var n: String = Data.PLANES[j.units[q.at].type].name.get_slice(" ", 0)
		kills[n] = kills.get(n, 0) + 1
	var facts := [["Hit by", Tally.counts(t.hits_by_weapon(d.hits)) if d.hits else "nothing"],
		["Stopped", "%s with %s" % [Tally.many(t.sum(d.stopped), "missile or torpedo", "missiles and torpedoes"), Tally.counts(d.stopped)] if d.stopped else "nothing"],
		["Shot down", "%s: %s" % [Tally.many(d.kills.size(), "aircraft", "aircraft"), Tally.counts(kills)] if kills else "nothing"],
		["Fired", Tally.counts(d.fired) if d.fired else "nothing"],
		["Hit and sank", "%s with %s%s" % [Tally.many(d.made.size(), "hit"), Tally.counts(t.hits_by_weapon(d.made)), "; sank %s" % Tally.list(d.sunk.map(func(q: Dictionary) -> String: return t.who(q.at))) if d.sunk else ""] if d.made or d.sunk else "nobody"]]
	for f: Array in facts:
		_t(Vector2(x, y), f[0], 18, GOLD)
		y += maxf(28, _para(Vector2(x + 140, y - Hud.FONT.get_ascent(18)), f[1], w - 140, 18, INK if f[1] != "nothing" and f[1] != "nobody" else DIM) + 5)
	y += 8
	draw_line(Vector2(x, y - 14), Vector2(x + w, y - 14), LINE)
	_t(Vector2(x, y + 12), "HER STORY", 18, GOLD, Hud.BOLD)
	var key := "ship%d" % o.id
	if not _stories.has(key):
		var out := []
		for q: Dictionary in d.story:
			if q.k in ["hit", "sunk", "broken", "fixed", "fire_on", "fire_out", "water", "dry", "mags", "doubt", "spares", "spotted", "found", "heard", "torpedo", "sub_up", "sub_down", "sub_home", "sub_fixed", "aboard"] or (q.k == "deck" and q.on == o.id and q.how != "fire") or (q.k == "burst" and q.w == "guns"):
				out.append([q.t, q.s, t.say(q)])
		if out.is_empty(): out.append([-1, -1, "Nothing ever happened to her."])
		_stories[key] = out
	_story("story", Rect2(x - 8, y + 24, w + 16, r.end.y - y - 32), _stories[key])


# ---------------------------------------------------------------- aircraft

func _aircraft(r: Rect2) -> void:
	var h := [0.0, 0.0]
	for i in 2: h[i] = 92.0 + 78.0 * t.types[me if i == 0 else 1 - me].size()
	var k := minf(1.0, (r.size.y - 12) / (h[0] + h[1]))
	var y := r.position.y
	for i in 2:
		_wing(Rect2(r.position.x, y, r.size.x, h[i] * k), me if i == 0 else 1 - me)
		y += h[i] * k + 12


const LOST := [["down", "Shot down"], ["deck", "Burnt on deck"], ["hangar", "Burnt in the hangar"], ["ship", "Went down with the carrier"]]
const LOST_TINT := [Color("9fb2ba"), Color("c98500"), Color("d55181"), Color("56666e")]


func _wing(r: Rect2, s: int) -> void:
	_panel(r)
	_flag(r.position + Vector2(20, 36), s, 22)
	_t(r.position + Vector2(36, 34), _side(s), 20, Color.WHITE, Hud.BOLD)
	var heads := ["All", "of them\nbought", "Sorties", "Aircraft\nshot down", "Missiles\nstopped", "Missiles at\nships", "Hits on\nships", "Lost"]
	var x0 := r.position.x + 390
	var cw := 98.0
	var rx := x0 + heads.size() * cw + 30
	for i in heads.size():
		var l: PackedStringArray = heads[i].split("\n")
		for k in l.size():
			_t(Vector2(x0 + i * cw, r.position.y + (34 if l.size() == 1 else 22) + k * 22), l[k], LOW, DIM, Hud.FONT, 2, cw - 8)
	var lx := rx
	for i in LOST.size():
		draw_rect(Rect2(lx, r.position.y + 21, 14, 14), LOST_TINT[i])
		var name: String = ["shot down", "burnt on deck", "in the hangar", "with the carrier"][i]
		_t(Vector2(lx + 20, r.position.y + 34), name, LOW, DIM)
		lx += _wide(name, LOW) + 42
	var ids: Array = t.types[s].keys()
	var step := (r.size.y - 62) / (ids.size() + 0.4)
	var sums := [0, 0, 0, 0, 0, 0, 0, 0]
	for i in ids.size():
		var id: String = ids[i]
		var d: Dictionary = t.types[s][id]
		var y := r.position.y + 54 + i * step
		draw_line(Vector2(r.position.x + 16, y), Vector2(r.end.x - 16, y), Color(1, 1, 1, 0.07))
		_icon(id, s, Rect2(r.position.x + 20, y + 5, 130, step - 10))
		_t(Vector2(r.position.x + 164, y + step / 2 - 3), Data.PLANES[id].name, 19, Color.WHITE, Hud.BOLD, 0, 230)
		_t(Vector2(r.position.x + 164, y + step / 2 + 20), Data.PLANES[id].role, LOW, DIM, Hud.FONT, 0, 230)
		var lost := t.sum(d.lost)
		var v := [d.had, d.bought, d.sorties, d.kills, d.missiles, d.fired, d.hits, lost]
		for k in v.size():
			sums[k] += v[k]
			_t(Vector2(x0 + k * cw, y + step / 2 + 7), str(v[k]), 21, (Color.WHITE if k in [0, 3, 7] else INK) if v[k] else Color(DIM, 0.45), Hud.BOLD if k in [0, 3, 7] else Hud.FONT, 2, cw - 8)
		var parts := []
		for k in LOST.size(): parts.append([d.lost.get(LOST[k][0], 0), LOST_TINT[k], LOST[k][1]])
		parts.append([d.had - lost, Color(1, 1, 1, 0.09), "Not lost"])
		_stack(Rect2(rx, y + step / 2 - 19, r.end.x - rx - 24, 12), parts)
		var why := []
		if d.by: why.append(", ".join(_most(d.by)))
		if d.lost.get("deck", 0) + d.lost.get("hangar", 0): why.append("%d on the carrier" % (d.lost.get("deck", 0) + d.lost.get("hangar", 0)))
		if d.lost.get("ship", 0): why.append("%d with the ship" % d.lost.ship)
		if d.left: why.append("%d went home" % d.left)
		_t(Vector2(rx, y + step / 2 + 16), ("; ".join(why)) if why else "none", LOW, INK if why else DIM, Hud.FONT, 0, r.end.x - rx - 24)
	var y := r.end.y - 16
	_t(Vector2(r.position.x + 164, y), "Together", 18, GOLD, Hud.BOLD)
	for k in sums.size():
		_t(Vector2(x0 + k * cw, y), str(sums[k]), 20, GOLD, Hud.BOLD, 2, cw - 8)


## The three most common ones.
func _most(d: Dictionary) -> Array:
	var a := d.keys()
	a.sort_custom(func(p: String, q: String) -> bool: return d[p] > d[q])
	var out := a.slice(0, 3).map(func(k: String) -> String: return "%d %s" % [d[k], _short(k, d[k])])
	var rest := 0
	for k: String in a.slice(3): rest += d[k]
	if rest: out.append(Tally.many(rest, "other"))
	return out


# ---------------------------------------------------------------- fleets

## Who did what, if there were several on each side.
func _fleets(r: Rect2) -> void:
	if not _stories.has("fleets"): _stories.fleets = t.fleets()
	var all: Array = _stories.fleets
	var heads := ["Strikes", "Missiles\nat ships", "Hits on\nships", "Ships\nsunk", "Aircraft\nshot down", "Missiles\nstopped", "Worth of it\nin points", "Ships\nlost", "Aircraft\nlost"]
	var keys := ["strikes", "asm", "hits", "sunk", "down", "stopped", "worth", "ships", "jets"]
	var n := all.size() / 2
	var high := minf(64.0 + n * 104.0, (r.size.y - 48) / 2)
	var step := (high - 64) / n
	var x0 := r.position.x + 640
	var cw := (r.end.x - 24 - x0) / heads.size()
	for i in 2:
		var s := me if i == 0 else 1 - me
		var q := Rect2(r.position.x, r.position.y + i * (high + 12), r.size.x, high)
		_panel(q)
		_flag(q.position + Vector2(20, 36), s, 22)
		_t(q.position + Vector2(36, 34), _side(s), 20, Color.WHITE, Hud.BOLD)
		for k in heads.size():
			var l: PackedStringArray = heads[k].split("\n")
			for m in l.size(): _t(Vector2(x0 + k * cw, q.position.y + (38 if l.size() == 1 else 24) + m * 21), l[m], LOW, DIM, Hud.FONT, 2, cw)
		var y := q.position.y + 58
		for k in all.size():
			var o: Dictionary = all[k]
			if o.side != s: continue
			var c: Dictionary = j.units[o.carrier]
			var you := k == int(j.head.get("you", -1))
			var row := Rect2(q.position.x + 8, y, q.size.x - 16, step - 4)
			draw_rect(row, Color(0.13, 0.27, 0.33) if you else (Color(0.09, 0.17, 0.205) if row.has_point(mouse) else Color(0.055, 0.11, 0.138)))
			_icon(c.type, s, Rect2(row.position + Vector2(10, 4), Vector2(170, row.size.y - 8)))
			_t(row.position + Vector2(196, row.size.y / 2 - 5), o.name, 22, Color.WHITE, Hud.BOLD, 0, 420)
			_t(row.position + Vector2(196, row.size.y / 2 + 21), "%s, %s" % [c.name, "lost at %s" % Tally.clock(c.end) if c.fate else "afloat"], LOW, Color(1, 0.6, 0.5) if c.fate else Hud.GREEN, Hud.FONT, 0, 420)
			for m in keys.size():
				var v: int = o[keys[m]]
				var most: int = all.map(func(a: Dictionary) -> int: return a[keys[m]]).max()
				var text := str(v) if m < 7 else "%d of %d" % [v, o.had if m == 7 else o.wing]
				_t(Vector2(x0 + m * cw, row.position.y + row.size.y / 2 + 8), text, 22 if m < 7 else 18, GOLD if v and v == most and m < 7 else (INK if v else Color(DIM, 0.45)), Hud.BOLD if m < 7 else Hud.FONT, 2, cw)
			_hot.append([row, func() -> void:
				ship = o.carrier
				_go(4)])
			y += step
	_t(Vector2(r.position.x + 20, r.position.y + 2 * high + 38), "Gold: the most of all. Aircraft count for the fleet that had them first. Click a fleet to see its carrier.", LOW, DIM)


# ---------------------------------------------------------------- the whole log

func _filter() -> void:
	var key := str([only, only_side, only_big])
	if key == _rows_of:
		return
	_rows_of = key
	at = -1
	_rows = j.rows.filter(func(r: Dictionary) -> bool: return (only_side < 0 or r.s == only_side or r.s < 0) and (not only_big or r.k in Tally.BIG) and (only.is_empty() or only.has(t.group(r))))


func _log(r: Rect2) -> void:
	_filter()
	var x := r.position.x
	var y := r.position.y
	for i in 3:
		var s: int = [-1, me, 1 - me][i]
		var bw := 90.0
		_btn(Rect2(x, y, bw, 38), "Both" if s < 0 else t.nation(s), only_side == s, func() -> void: only_side = s, Color(0.35, 0.75, 0.72) if s < 0 else Art.paint(s), LOW)
		x += bw + 6
	x += 14
	_btn(Rect2(x, y, 120, 38), "Everything", only.is_empty() and not only_big, func() -> void:
		only.clear()
		only_big = false, Color(0.35, 0.75, 0.72), LOW)
	x += 126
	_btn(Rect2(x, y, 120, 38), "Highlights", only_big, func() -> void: only_big = not only_big, GOLD, LOW)
	x += 140
	var gw := (r.end.x - x + 6) / Tally.GROUPS.size()
	for g: Array in Tally.GROUPS:
		_btn(Rect2(x, y, gw - 6, 38), g[1], only.has(g[0]), func() -> void:
			if only.has(g[0]): only.erase(g[0])
			else: only[g[0]] = true, Color(0.35, 0.75, 0.72), LOW)
		x += gw
	var side := 456.0
	var box := Rect2(r.position.x, y + 48, r.size.x - side - 16, r.size.y - 48)
	_panel(box)
	var area := box.grow_individual(-4, -6, -4, -6)
	var from := _list("log", area, _rows.size(), 28)
	var looked: Dictionary = _rows[at] if at >= 0 and at < _rows.size() else {}
	for i in mini(int(area.size.y / 28), _rows.size() - from):
		var o: Dictionary = _rows[from + i]
		var q := Rect2(area.position + Vector2(0, i * 28), Vector2(area.size.x - 16, 27))
		if q.has_point(mouse):
			draw_rect(q, Color(1, 1, 1, 0.07))
			if at < 0: looked = o
		if from + i == at: draw_rect(q, Color(0.13, 0.27, 0.33))
		var n := from + i
		_hot.append([q, func() -> void: at = -1 if at == n else n])
		if o.s >= 0: _flag(q.position + Vector2(8, 22), o.s)
		_t(q.position + Vector2(22, 20), Tally.clock(o.t), LOW, DIM)
		_t(q.position + Vector2(82, 20), Tally.where(o), LOW, DIM)
		_t(q.position + Vector2(120, 20), t.say(o), 18, Color.WHITE if o.k in Tally.BIG and not only_big else INK, Hud.FONT, 0, q.size.x - 124)
	if _rows.is_empty():
		_t(area.position + Vector2(20, 40), "Nothing like that happened.", 18, DIM)
	var m := Rect2(r.end.x - side, y + 48, side, r.size.y - 48)
	_panel(m, "WHERE", "%d events" % _rows.size())
	_map(Rect2(m.position + Vector2(34, 72), Vector2(side - 50, (side - 50) * 0.6)), looked)
	var ty := m.position.y + 72 + (side - 50) * 0.6 + 26
	if looked.is_empty():
		_para(Vector2(m.position.x + 20, ty), "Hold the mouse over an event to see where it was. Click it to keep it.", side - 40, 18, DIM)
		return
	_t(Vector2(m.position.x + 20, ty + 16), "%s   %s" % [Tally.clock(looked.t), Tally.where(looked)], 20, GOLD, Hud.BOLD)
	ty += 30
	ty += _para(Vector2(m.position.x + 20, ty), t.say(looked), side - 40, 18) + 14
	var f: Dictionary = looked if looked.k == "fire" else t.shots.get(looked.get("m", 0), {})
	if f:
		_para(Vector2(m.position.x + 20, ty), _shot(f), side - 40, 18, DIM)


## The whole life of one shot.
func _shot(f: Dictionary) -> String:
	var s := "%s, fired by %s at %s from %s%s.\n" % [Tally.weapon(f.w), t.who(f.by), Tally.clock(f.t), Tally.where(f), " in strike %d" % f.st if f.st else ""]
	var sec := (int(f.end) - int(f.t)) / float(Sim.TPS)
	match f.fate:
		"hit": return s + "Hit %s after %.0f seconds." % [t.who(f.at), sec]
		"stop": return s + "Stopped by %s with %s after %.0f seconds." % [t.who(f.sb), Tally.weapon(f.sw), sec]
		"fooled": return s + "Fooled after %.0f seconds." % sec
		"miss": return s + "Missed %s after %.0f seconds." % [t.who(f.at), sec]
		"spent": return s + "Found no target, gone after %.0f seconds." % sec
	return s + "Still in the air when the battle ended."


func _map(r: Rect2, o: Dictionary) -> void:
	draw_rect(r, Color(0.05, 0.17, 0.23))
	var k := r.size.x / 1000.0
	for i in 11:
		draw_line(r.position + Vector2(i * 100 * k, 0), r.position + Vector2(i * 100 * k, r.size.y), Color(1, 1, 1, 0.12))
		if i < 10: _t(r.position + Vector2(i * 100 * k, -8), "ABCDEFGHIJ"[i], LOW, DIM, Hud.FONT, 1, 100 * k)
		if i < 7: draw_line(r.position + Vector2(0, i * 100 * k), r.position + Vector2(r.size.x, i * 100 * k), Color(1, 1, 1, 0.12))
		if i < 6: _t(r.position + Vector2(-20, (i * 100 + 50) * k + 6), str(i + 1), LOW, DIM)
	for z: Array in Sim.ZONES:
		draw_arc(r.position + Vector2(z[0], z[1]) * 10 * k, Sim.ZONE_R / float(Sim.U) * 10 * k, 0, TAU, 32, Color(0.6, 0.9, 1.0, 0.3), 1.5, true)
	if not o.has("x"):
		return
	var to := r.position + (Vector2(o.x, o.y) * k).clamp(Vector2.ZERO, r.size)
	var f: Dictionary = t.shots.get(o.get("m", 0), {})
	if f:
		var p := r.position + (Vector2(f.x, f.y) * k).clamp(Vector2.ZERO, r.size)
		draw_line(p, to, Color(Art.paint(f.s).lightened(0.3), 0.8), 2.0, true)
		draw_circle(p, 4, Art.paint(f.s).lightened(0.3))
	draw_circle(to, 9, Color(0, 0, 0, 0.5))
	draw_circle(to, 6, Color.WHITE)
