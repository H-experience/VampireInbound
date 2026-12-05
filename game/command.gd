class_name Command
extends RefCounted
## The command bar at the bottom: FLEET, AIR, REINFORCE and STRIKE.
## It draws on the Hud and registers its buttons there. What the admiral changes goes out through Battle.order().

const SEA := Color(0.3, 0.85, 0.8)
const BLUE := Color(0.6, 0.85, 1.0)
const RED := Color(1.0, 0.45, 0.35)
const CARD := Color(0.09, 0.16, 0.2)
const FINE := Color(0.36, 0.5, 0.5)     ## A section of a ship without damage.
const LANES := ["SCOUT", "DEFEND", "STRIKE"]
const JOBS := ["find the enemy", "guard the fleet", "wait for orders"]
const DUTY := ["Scouts search the sea for enemy ships and keep away from their missiles.",
	"Defenders circle ahead of the fleet and shoot down jets and missiles.",
	"Strike jets wait armed on deck until you fire in STRIKE. Bombers wait in the air behind your carrier."]
## Name, shares for scout, defend and strike, key, what it is for.
const PLANS := [["FIND", [45, 40, 15], "U", "Many scouts. For when you don't know where they are."],
	["PROTECT", [10, 70, 20], "I", "Many defenders. For when missiles and jets are coming."],
	["ALL OUT", [10, 15, 75], "O", "Nearly everybody loads for the strike. The fleet has little cover meanwhile."],
	["MIXED", [30, 35, 35], "P", "Some of everything, as at the start."]]
const LOW := Hud.LOW
const PAIR := 2                ## Jets that change jobs with one click.
enum S { FLYING, READY, REARM, REPAIR }
const STATE := ["flying", "ready", "loading", "repair"]
const STATE_C := [Color(0.45, 0.8, 1.0), Color(0.4, 1.0, 0.55), Color(1.0, 0.8, 0.3), Color(1.0, 0.42, 0.32)]
const GROUND := [Color(0.12, 0.42, 0.66), Color(0.2, 0.29, 0.27), Color(0.27, 0.22, 0.1), Color(0.36, 0.1, 0.07)]

var h: Hud
var b: Battle
var _want: Array = []          ## The air plan that was ordered last, until the battle has taken it over.
var _idea: Array = []          ## What the button under the mouse would make of it.
var _next: Array = []
var _drag := -1                ## The lane a pair of jets is being dragged out of.
var _lanes: Array[Rect2] = [Rect2(), Rect2(), Rect2()]
static var _crop := {}
static var _wide := {}         ## How wide texts are, by size. Negative: bold.


func _init(hud: Hud) -> void:
	h = hud
	b = hud.b


func draw(x: float, y: float, w: float, high: float) -> void:
	_idea = _next
	_next = []
	var ws := [0.303, 0.285, 0.238, 0.174]
	var panels := [_fleet, _air, _shop, _strike]
	if not b.me.alive and b.sim.winner < 0:      # The battle goes on without the own carrier.
		ws = [0.303, 0.531, 0.174] if b.leads() else [1.0]
		panels = [_fleet, _friends, _strike] if b.leads() else [_friends]
	for i in panels.size():
		var pw: float = (w - 24 if panels.size() > 1 else w) * ws[i]
		var r := Rect2(x, y, pw, high)
		h.draw_rect(r.grow(2), Color(0, 0, 0, 0.45))
		h.plate(r, Color(0.05, 0.083, 0.1))
		panels[i].call(r.grow(-9))
		x += pw + 8


# ---------------------------------------------------------------- pieces

## A picture without the empty space around it.
static func pic(ci: CanvasItem, n: String, team: int, r: Rect2, tint := Color.WHITE) -> void:
	var src := crop(n, team)
	var size := src.size * minf(r.size.x / src.size.x, r.size.y / src.size.y)
	ci.draw_texture_rect_region(Art.icon(n, team), Rect2(r.get_center() - size / 2, size), src, tint)


static func crop(n: String, team: int) -> Rect2:
	var k := "%s_%d" % [n, Art.side(team)]
	if not _crop.has(k):
		var i := Art.icon(n, team).get_image()
		if i.is_compressed(): i.decompress()
		_crop[k] = Rect2(i.get_used_rect())
	return _crop[k]


func wide(s: String, sz: int, f: Font = Hud.FONT) -> float:
	var k := sz if f == Hud.FONT else -sz
	if not _wide.has(k):
		_wide[k] = {}
	var known: Dictionary = _wide[k]
	if not known.has(s):
		if known.size() > 400:      # Numbers that change all the time.
			known.clear()
		known[s] = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	return known[s]


## Text that gets a little smaller if it has to, then thinner and narrower, but never smaller than LOW.
func fit(p: Vector2, s: String, sz: int, c: Color, f: Font, w: float, align := 0) -> void:
	var low := maxi(LOW, sz - 2)
	while sz > low and wide(s, sz, f) > w:
		sz -= 1
	if wide(s, sz, f) > w:
		f = Hud.FONT
	var k := minf(1.0, w / wide(s, sz, f))
	h.draw_set_transform(p, 0.0, Vector2(k, 1.0))
	h.txt(Vector2.ZERO, s, sz, c, f, align, w / k)
	h.draw_set_transform(Vector2.ZERO)


## Text in as many lines as it needs.
func para(p: Vector2, s: String, sz: int, c: Color, w: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	h.draw_multiline_string(Hud.FONT, p, s, align, w, sz, 4, c)


## The key that does the same, drawn as a key. p is its top right corner.
func cap(p: Vector2, k: String, c := Hud.INK) -> void:
	var r := Rect2(p - Vector2(20, 0), Vector2(20, 20))
	h.draw_rect(r, Color(0.02, 0.04, 0.05, 0.75))
	h.draw_rect(r.grow(-0.5), Color(c, 0.55), false, 1.0)
	h.txt(r.position + Vector2(0, 16), k, LOW, c, Hud.BOLD, 1, 20)


func click() -> void:
	Sfx.play("click", -4.0, 0.0)


# ---------------------------------------------------------------- fleet

## What the fleet is doing, in one line.
func _doing() -> Array:
	var me := b.me
	if h.over >= 0.0:
		return ["The battle is won", Hud.GREEN] if b.sim.winner == me.team else ["Carrier lost", RED]
	if not me.alive:
		return ["Without a carrier", RED] if b.inbound == 0 else ["Under attack", RED]
	if b.inbound > 0:
		return ["Under attack, radars on" if me.stance == Sim.Stance.FIGHT or b.sim.tick < me.alert_until else "Under attack", RED]
	if me.stance == Sim.Stance.BACK:
		if absi(me.carrier.x - me.hx) < 14 * Sim.U:
			return ["At home, reloading" if b.sim.defcon() == 1 else "At home, reloading and repairing", Hud.GREEN]
		return ["Sailing home", Hud.GOLD]
	if me.stance == Sim.Stance.HUNT and b.sim.tick < me.alert_until:
		return ["Found! Radars are on for now", RED]
	if absi(me.mx - me.carrier.x) + absi(me.my - me.carrier.y) > 3 * Sim.U:
		return ["Sailing to your marker", Hud.INK]
	return ["Waiting. Right-click the sea to sail", Hud.GOLD]


func _fleet(r: Rect2) -> void:
	h.txt(r.position + Vector2(0, 15), "FLEET", LOW, Hud.GREEN, Hud.BOLD)
	var doing := _doing()
	h.txt(r.position + Vector2(0, 15), doing[0], LOW, doing[1], Hud.FONT, 2, r.size.x)
	var names := [["SILENT", "hard to find", "Z", Color(0.4, 0.75, 1.0), "Radars off. The enemy sees you at half the distance. If you are found, the radars come on by themselves."],
		["RADAR", "see far", "X", Color(1.0, 0.55, 0.35), "Radars on. You see far and stop missiles early, but you are easier to find."],
		["GO HOME", "reload, repair", "C", Color(0.95, 0.85, 0.45), "The fleet sails home, where launchers reload four times as fast and ships are repaired.\nNothing is repaired at DEFCON 1."]]
	var x := r.position.x
	for i in 3:
		var bw: float = (r.size.x - 8) * [0.333, 0.307, 0.36][i]
		var n: Array = names[i]
		var on: bool = b.me.stance == i
		var tone: Color = n[3]
		var q := Rect2(x, r.position.y + 23, bw, 50)
		x += bw + 4
		h.button("st%d" % i, q, tone, on, true, func() -> void:
			b.order({"t": "stance", "v": i})
			click(), Callable(), n[4])
		var c := tone if on else tone.lerp(Color(0.5, 0.58, 0.6), 0.35)
		if i == 2: _anchor(q.position + Vector2(23, 25), c)
		else: _dish(q.position + Vector2(19, 27), c, i == 1)
		fit(q.position + Vector2(43, 21), n[0], LOW, Color.WHITE if on else Hud.INK, Hud.BOLD, bw - 66)
		fit(q.position + Vector2(43, 42), n[1], LOW, c.lightened(0.35), Hud.FONT, bw - 46)
		cap(Vector2(q.end.x - 2, q.position.y + 2), n[2])
	_ships(Rect2(r.position.x, r.position.y + 78, r.size.x, r.size.y - 78 - 64))
	_subs(Rect2(r.position.x, r.end.y - 59, r.size.x, 59))


## What there is to see for somebody without a carrier: how the friends are doing. A click looks there.
func _friends(r: Rect2) -> void:
	h.txt(r.position + Vector2(0, 15), "YOUR FRIENDS FIGHT ON", LOW, Hud.GREEN, Hud.BOLD)
	var foes := b.sim.fleets.filter(func(f: Sim.Fleet) -> bool: return f.team != b.me.team)
	h.txt(r.position + Vector2(0, 15), "Enemy carriers left: %d of %d" % [foes.filter(func(f: Sim.Fleet) -> bool: return f.alive).size(), foes.size()], LOW, Hud.INK, Hud.FONT, 2, r.size.x)
	var all := b.friends()
	var cw := (r.size.x - 8 * (all.size() - 1)) / all.size()
	for i in all.size():
		var f: Sim.Fleet = all[i]
		var c := f.carrier
		var q := Rect2(r.position + Vector2(i * (cw + 8), 26), Vector2(cw, r.size.y - 50))
		h.draw_rect(q, CARD.lightened(0.09) if f.alive and q.has_point(h.mouse) else CARD)
		fit(q.position + Vector2(10, 22), b.who(f), 19, Color.WHITE if f.alive else Hud.DIM, Hud.BOLD, cw - 20)
		fit(q.position + Vector2(10, 43), short(c.name), LOW, Hud.GOLD if f.alive else Hud.DIM, Hud.FONT, cw - 20)
		pic(h, c.type, c.team, Rect2(q.position + Vector2(10, 50), Vector2(cw - 20, q.size.y - 124)), Color.WHITE if f.alive else Color(0.4, 0.4, 0.4, 0.5))
		var y := q.end.y - 66
		if not f.alive:
			h.txt(Vector2(q.position.x + 10, q.end.y - 12), "Carrier lost", LOW, RED)
			continue
		_strip(c.hull, Rect2(q.position.x + 10, y, cw - 20, 7))
		var n: int = b.theirs.get(f, [0])[0]
		var state := "%d missiles coming" % n if n else ("Going home" if f.stance == Sim.Stance.BACK else ("Damaged" if not c.hull.sound() else "All well"))
		h.txt(Vector2(q.position.x + 10, y + 30), state, LOW, RED if n else (Hud.GOLD if state != "All well" else Hud.GREEN), Hud.BOLD)
		fit(Vector2(q.position.x + 10, y + 53), "%s, %d aircraft" % [Tally.many(f.ships.size() + f.subs.size(), "ship"), f.planes.size()], LOW, Hud.INK, Hud.FONT, cw - 20)
		h._hot.append([q, b.watch.bind(f), Callable(), "%s, %s. Click: look there." % [b.who(f), c.name]])
	h.txt(Vector2(r.position.x, r.end.y - 4), "Without a carrier there are no jets and no points. The side loses with its last carrier." if b.leads() else "All your ships are lost. Click a friend to look there, F goes to the next one. The side loses with its last carrier.", LOW, Hud.DIM.lightened(0.15))


func _dish(p: Vector2, c: Color, on: bool) -> void:
	h.draw_line(p + Vector2(-6, 16), p + Vector2(6, 16), c, 3.0)
	h.draw_line(p + Vector2(0, 16), p + Vector2(0, 3), c, 3.0)
	var pts := PackedVector2Array()
	for i in 13:
		pts.append(p + Vector2(0, -3) + Vector2.from_angle(PI / 4 + i * PI / 12) * 12.0)
	h.draw_colored_polygon(pts, c)
	h.draw_line(p + Vector2(0, -3), p + Vector2(6, -9), c, 2.0)
	if on:
		for i in 3:
			var a := 0.35 + 0.65 * maxf(0.0, sin(b.now * 4.0 - i * 1.1))
			h.draw_arc(p + Vector2(4, -7), 6.0 + i * 4.5, -PI / 2 + 0.1, -0.1, 10, Color(c.lightened(0.3), a), 2.0)
	else:
		h.draw_line(p + Vector2(-14, -15), p + Vector2(14, 15), Color(0.03, 0.05, 0.06), 7.0)
		h.draw_line(p + Vector2(-14, -15), p + Vector2(14, 15), Color(1, 0.4, 0.35), 3.0)


func _anchor(p: Vector2, c: Color) -> void:
	h.draw_arc(p + Vector2(0, -12), 4.5, 0, TAU, 14, c, 2.5)
	h.draw_line(p + Vector2(0, -8), p + Vector2(0, 17), c, 3.5)
	h.draw_line(p + Vector2(-8, -3), p + Vector2(8, -3), c, 3.0)
	h.draw_arc(p + Vector2(0, 3), 14.0, 0.15, PI - 0.15, 16, c, 3.5)
	for k: float in [-1.0, 1.0]:
		h.draw_colored_polygon(PackedVector2Array([p + Vector2(k * 19, 8), p + Vector2(k * 15, -1), p + Vector2(k * 8, 6)]), c)


## The name of a ship as her crew says it.
static func short(s: String) -> String:
	for t: String in ["USS ", "Admiral ", "Marshal ", "Theodore ", "Abraham ", "Arleigh ", "Pyotr ", "Dwight D. ", "John C. ", "Harry S. ", "George ", "Carl ", "Curtis ", "Donald "]:
		s = s.trim_prefix(t)
	return s


## Up to four cards stand side by side. More of them lie in rows of three, so that every name can be read.
func _ships(r: Rect2) -> void:
	var n := b.me.ships.size()
	if n == 0:
		return
	var rows := 1 if n <= 4 else ceili(n / 3.0)
	var cols := 4 if n <= 4 else 3
	var cw := (r.size.x - 4 * (cols - 1)) / cols
	var ch := (r.size.y - 4 * (rows - 1)) / rows
	for i in n:
		_ship(b.me.ships[i], Rect2(r.position + Vector2(i % cols * (cw + 4), i / cols * (ch + 4)), Vector2(cw, ch)), rows > 1)


func _ship(s: Sim.Ship, q: Rect2, small: bool) -> void:
	var sam := 0
	var sam_max := 0
	for g: Array in s.sams:
		sam += g[1]
		sam_max += g[2]
	var tip := "%s\n%s, %s" % [s.name, Data.label(s.type), Data.SHIPS[s.type].role.to_lower()]
	if s.asm: tip += "\n%d of %d %s left to fire at ships." % [s.asm_n, s.asm_max, Data.WEAPONS[s.asm].name]
	if s.sams: tip += "\n%d of %d air defence missiles left." % [sam, sam_max]
	tip += "\nThe strip is the ship from stern to bow: blue is water, orange is fire, yellow is something broken.\nClick to look after her: her crew works three times as fast."
	_card(s, q, tip)
	var gold := Hud.GOLD if s.slot < 0 else Color.WHITE
	if small:
		var pw := clampf(q.size.x * 0.36, 46, 90)
		var y := q.get_center().y
		_hulk(s, Rect2(q.position.x + 3, y - 15, pw, 20))
		_strip(s.hull, Rect2(q.position.x + 3, y + 7, pw, 6))
		var x := q.position.x + pw + 7
		var room := q.end.x - x - 2
		fit(Vector2(x, y - 2), short(s.name), LOW, gold, Hud.FONT, room)
		var digits := (wide(str(s.asm_n), LOW, Hud.BOLD) if s.asm else 0.0) + wide(str(sam), LOW, Hud.BOLD)
		var iw := minf(24.0, (room - 8 - digits) / 2)
		if s.asm: x += _ammo(Vector2(x, y + 17), s.asm, s.asm_n, s.asm_max, iw) + 6
		if s.sams: _ammo(Vector2(x, y + 17), s.sams[0][0], sam, sam_max, iw)
		return
	var low := q.end.y - 2
	fit(q.position + Vector2(5, 17), short(s.name), LOW, gold, Hud.BOLD, q.size.x - 8)
	var lines := 2 if s.asm and s.sams else 1
	_hulk(s, Rect2(q.position + Vector2(5, 20), Vector2(q.size.x - 10, q.size.y - 32 - 18 * lines)))
	_strip(s.hull, Rect2(q.position.x + 5, low - 18 * lines - 8, q.size.x - 10, 6))
	if s.sams:
		_shots(Rect2(q.position.x + 5, low - 18, q.size.x - 10, 18), s.sams[0][0], sam, sam_max, BLUE)
		low -= 18
	if s.asm:
		_shots(Rect2(q.position.x + 5, low - 18, q.size.x - 10, 18), s.asm, s.asm_n, s.asm_max, Hud.ROLE[2])


## The plate of one ship. Its edge says whether something is wrong.
func _card(s: Sim.Ship, q: Rect2, tip: String) -> void:
	var bad := s.hull.burning() > 0 or s.hull.hopeless > 4 or s.hull.fate != Hull.Fate.AFLOAT
	h.draw_rect(q, CARD.lightened(0.09) if q.has_point(h.mouse) else CARD)
	if bad: h.draw_rect(q, Color(0.6, 0.12, 0.05, 0.4 + 0.15 * sin(b.now * 6.0)))
	if s == b.picked: h.draw_rect(q.grow(-1), Color.WHITE, false, 2.0)
	elif bad: h.draw_rect(q.grow(-1), Color(1, 0.4, 0.2), false, 2.0)
	elif not s.hull.sound(): h.draw_rect(q.grow(-1), Hud.GOLD, false, 1.5)
	h._hot.append([q, func() -> void:
		b.picked = s
		b.planning = false
		b.look_at_map(b.pos(s.x, s.y))
		click(), Callable(), tip])


## The picture of a ship, its damaged sections in the colour of the damage.
func _hulk(s: Sim.Ship, r: Rect2) -> void:
	var src := crop(s.type, s.team)
	var size := src.size * minf(r.size.x / src.size.x, r.size.y / src.size.y)
	var p := r.get_center() - size / 2
	var t := Art.icon(s.type, s.team)
	if s.hull.sound():
		h.draw_texture_rect_region(t, Rect2(p, size), src)
		return
	var n := s.hull.n
	for k in n:
		var c := cell_colour(s.hull, n - 1 - k)
		h.draw_texture_rect_region(t, Rect2(p.x + size.x * k / n, p.y, size.x / n, size.y),
			Rect2(src.position.x + src.size.x * k / n, src.position.y, src.size.x / n, src.size.y), Color.WHITE if c == FINE else c.lightened(0.15))


## The ship from stern to bow: grey is fine, blue is water, orange is fire, yellow is broken.
func _strip(hull: Hull, r: Rect2) -> void:
	h.draw_rect(r.grow(1), Color(0, 0, 0, 0.55))
	var cw := r.size.x / hull.n
	if hull.sound():
		for i in hull.n:
			h.draw_rect(Rect2(r.position.x + i * cw, r.position.y, cw - 1, r.size.y), FINE)
		return
	for i in hull.n:
		h.draw_rect(Rect2(r.position.x + (hull.n - 1 - i) * cw, r.position.y, cw - 1, r.size.y), cell_colour(hull, i))


func cell_colour(hull: Hull, i: int) -> Color:
	var c := FINE
	for p in hull.parts:
		if p.cell == i and p.broken > 0:
			c = Color(0.95, 0.8, 0.3) if not p.wreck else Color(0.75, 0.3, 0.25)
	if hull.water[i] > 6000:
		c = c.lerp(Color(0.2, 0.55, 1.0), clampf(hull.water[i] / 50000.0, 0.45, 1.0))
	if hull.fire[i] > 0:
		c = Color(1, 0.45 + 0.2 * sin(b.now * 9.0 + i), 0.12)
	return c


## A missile and how many are left. p is the bottom left corner. Returns how wide it is.
func _ammo(p: Vector2, weapon: String, n: int, most: int, w := 24.0) -> float:
	pic(h, weapon, b.me.team, Rect2(p.x, p.y - 17, w, 16), Color.WHITE if n else Color(1, 1, 1, 0.35))
	h.txt(p + Vector2(w + 1, -3), str(n), LOW, _left(n, most), Hud.BOLD)
	return w + 1 + wide(str(n), LOW, Hud.BOLD)


## The same with a bar.
func _shots(r: Rect2, weapon: String, n: int, most: int, c: Color) -> void:
	pic(h, weapon, b.me.team, Rect2(r.position, Vector2(26, r.size.y - 1)), Color.WHITE if n else Color(1, 1, 1, 0.35))
	var bar := Rect2(r.position.x + 30, r.get_center().y - 3, r.size.x - 30 - 36, 6)
	h.draw_rect(bar, Color(0, 0, 0, 0.6))
	h.draw_rect(Rect2(bar.position, Vector2(bar.size.x * n / maxf(1, most), bar.size.y)), c if n * 4 > most else RED)
	h.txt(r.position + Vector2(0, 15), str(n), LOW, _left(n, most), Hud.BOLD, 2, r.size.x)


func _left(n: int, most: int) -> Color:
	return Hud.DIM if n == 0 else (RED if n * 4 <= most else Color.WHITE)


# ---------------------------------------------------------------- submarines

func _subs(r: Rect2) -> void:
	var n := b.me.subs.size()
	h.draw_line(r.position - Vector2(0, 2), Vector2(r.end.x, r.position.y - 2), Color(SEA, 0.35), 1.0)
	h.txt(r.position + Vector2(0, 18), "SUBMARINES" if n == 0 else "SUBS", LOW, SEA.lightened(0.3), Hud.BOLD)
	if n == 0:
		h.txt(r.position + Vector2(0, 42), "None. You can buy them in REINFORCE." if b.me.alive else "None.", LOW, Hud.DIM.lightened(0.15))
		return
	cap(r.position + Vector2(20, 26), "G", SEA.lightened(0.3))
	var x := r.position.x + 49
	for i in 2:
		var q := Rect2(x, r.position.y + 2 + i * 29, 96, 28)
		var on: bool = b.me.hunt == (i == 0)
		h.button("sub%d" % i, q, SEA, on, true, b.hunt.bind(i == 0), Callable(), ["They leave on their own, look for the enemy and fire torpedoes, at the carrier if they find it.\nNobody sees them until they fire or somebody hears them.", "They stay around your carrier and fire at everything that comes close, also at submarines."][i])
		var c := Color.WHITE if on else SEA.darkened(0.15)
		var p := q.position + Vector2(15, 14)
		if i == 0:         # What you see through a periscope, or a shield.
			h.draw_arc(p, 7, 0, TAU, 20, c, 2.0)
			for a in 4: h.draw_line(p + Vector2.from_angle(a * PI / 2) * 3, p + Vector2.from_angle(a * PI / 2) * 11, c, 2.0)
		else:
			h.draw_colored_polygon(PackedVector2Array([p + Vector2(-9, -8), p + Vector2(0, -11), p + Vector2(9, -8), p + Vector2(8, 3), p + Vector2(0, 11), p + Vector2(-8, 3)]), c)
		h.txt(q.position + Vector2(29, 20), ["HUNT", "GUARD"][i], LOW, Color.WHITE if on else Hud.INK, Hud.BOLD)
	x += 98
	var cw := (r.end.x - x - 2 - 4 * (n - 1)) / n
	for i in n:
		_sub(b.me.subs[i] as Sim.Sub, Rect2(x + 2 + i * (cw + 4), r.position.y + 2, cw, r.size.y - 2))


func _sub(s: Sim.Sub, q: Rect2) -> void:
	var heard := b.sim.visible(s)
	var what := "hidden"
	if s.up: what = "surfaced!"
	elif s.wound: what = "going home" if s.hull.sound() else "damaged"
	elif heard: what = "heard!"
	elif b.sim.tick < s.away_until: what = "sneaks off"
	elif s.torps == 0: what = "reloading"
	_card(s, q, "%s, %s\n%s, %s\n%d of %d %s left, they are part of your strikes. Firing them shows everybody where it is.\n%d of %d torpedoes ready to fire.\nClick to look after it: the crew works three times as fast." % [s.name, what, Data.label(s.type), Data.SHIPS[s.type].role.to_lower(), s.asm_n, s.asm_max, Data.WEAPONS[s.asm].name, s.torps, s.tubes])
	var loud := heard or s.up or s.wound
	if loud and s != b.picked: h.draw_rect(q.grow(-1), Color(1, 0.5, 0.3), false, 2.0)
	var iw := 22.0 if q.size.x > 90 else 17.0
	if q.size.x > 190:
		var pw := minf(q.size.x - 130, 130.0)
		h.draw_rect(Rect2(q.position + Vector2(3, 3), Vector2(pw, 25)), Color(0.14, 0.36, 0.42))
		_hulk(s, Rect2(q.position + Vector2(5, 4), Vector2(pw - 4, 23)))
		_strip(s.hull, Rect2(q.position.x + 4, q.position.y + 30, pw - 2, 6))
		fit(Vector2(q.position.x + pw + 11, q.position.y + 21), short(s.name), LOW, Color.WHITE, Hud.BOLD, q.size.x - pw - 14)
		h.txt(Vector2(q.position.x + pw + 11, q.position.y + 45), what, LOW, Color(1, 0.6, 0.4) if loud else SEA.lightened(0.3))
	else:              # No room for a picture, they all look the same anyway.
		fit(q.position + Vector2(4, 17), short(s.name), LOW, Color.WHITE, Hud.FONT, q.size.x - 7)
		_strip(s.hull, Rect2(q.position.x + 4, q.position.y + 24, q.size.x - 8, 7))
	var at := Vector2(q.position.x + 4, q.end.y - 1)
	at.x += _ammo(at, s.asm, s.asm_n, s.asm_max, iw) + 5
	_ammo(at, s.torp, s.torps, s.tubes, iw)


# ---------------------------------------------------------------- the air plan

## The shares in percent: what was ordered last, or what the battle has.
func plan() -> Array:
	return _want if _want and b.waits("air") else b.me.air


## How many fighters share the jobs. Without any the plan still counts for those to come.
func _pool() -> int:
	var n := 0
	for p in b.me.planes:
		n += int(p.alive and not (p.aew or p.asw or p.raid))
	return n if n else 10


## Jets in each job, worked out as the battle does it.
static func split(air: Array, n: int) -> Array:
	var s: int = (n * int(air[0]) + 50) / 100
	var k: int = mini(n - s, (n * int(air[2]) + 50) / 100)
	return [s, n - s - k, k]


## The plan after a pair of jets has changed jobs. The shares are chosen so that really two jets move.
func shifted(from: int, to: int) -> Array:
	var air := plan()
	var n := _pool()
	var now := split(air, n)
	var k := mini(PAIR, now[from])
	var best := []
	var off := 9999.0
	for m in range(1, int(air[from]) + 1):
		for d: int in [0, 1, -1, 2, -2]:      # Sometimes the third job has to give a little, so that rounding is right for all.
			var a := air.duplicate()
			a[from] -= m
			a[to] += m + d
			a[3 - from - to] -= d
			if a[to] < 0 or a[3 - from - to] < 0: continue
			var c := split(a, n)
			var e: float = (absi(c[to] - now[to] - k) + absi(c[from] - now[from] + k)) * 100.0 + absf(m - 100.0 * k / n) + absi(d) * 3.0
			if e < off:
				off = e
				best = a
	return best if best and k > 0 else air


## Who gives or takes the jets when the buttons of a lane are used: defence, and for defence the strike.
func partner(lane: int, more: bool) -> int:
	var first := 2 if lane == 1 else 1
	if more and split(plan(), _pool())[first] == 0:
		return 3 - lane - first
	return first


func set_air(a: Array) -> void:
	if a == plan() or not b.me.alive:
		Sfx.play("deny", -6.0, 0.0)
		return
	_want = a.duplicate()
	b.order({"t": "air", "scout": a[0], "defend": a[1]})
	click()


func preset(i: int) -> void:
	set_air(PLANS[i][1])


func step(lane: int, more: bool) -> void:
	var o := partner(lane, more)
	set_air(shifted(o, lane) if more else shifted(lane, o))


## The mouse picks up a pair of jets, and the wheel moves one at once. True if it was meant for the lanes.
func press(p: Vector2, button: int) -> bool:
	for i in 3:
		if _lanes[i].has_point(p):
			if button == MOUSE_BUTTON_LEFT and split(plan(), _pool())[i] > 0: _drag = i
			elif button == MOUSE_BUTTON_WHEEL_UP: step(i, true)
			elif button == MOUSE_BUTTON_WHEEL_DOWN: step(i, false)
			return true
	return false


func drop(p: Vector2) -> void:
	var from := _drag
	_drag = -1
	for i in 3:
		if from >= 0 and i != from and _lanes[i].grow(2).has_point(p): set_air(shifted(from, i))


## The jets that hang at the mouse, drawn above everything else.
func ghost() -> void:
	if _drag < 0:
		return
	for p in b.me.planes:
		if p.role == _drag and not p.raid:
			for k in 2: pic(h, p.type, b.me.team, Rect2(h.mouse + Vector2(-30 + k * 22, -26 + k * 10), Vector2(42, 32)))
			return


func state(p: Sim.Jet) -> int:
	if p.mend or p.burns > 0:
		return S.REPAIR
	if p.st == Sim.P.AIR or p.st == Sim.P.HOME or p.st == Sim.P.CAT:
		return S.FLYING
	if p.st == Sim.P.READY or p.st == Sim.P.QUEUED:
		return S.READY
	return S.REPAIR if p.timer - b.sim.tick > _turn() + 2 else S.REARM


## Ticks the deck needs to load a jet again.
func _turn() -> float:
	return Data.SHIPS[b.me.carrier.type].rearm * Sim.TPS * 100.0 / b.sim.heat()


func _air(r: Rect2) -> void:
	h.txt(r.position + Vector2(0, 15), "AIR", LOW, Hud.GREEN, Hud.BOLD)
	# Who does what: for every job [what they are doing, type]: jets.
	var lanes: Array[Dictionary] = [{}, {}, {}, {}, {}]
	var count := [0, 0, 0, 0]
	var raid := 0
	for p in b.me.planes:
		if not p.alive: continue
		var key := [state(p), p.type]
		if not lanes[p.role].has(key): lanes[p.role][key] = []
		lanes[p.role][key].append(p)
		count[key[0]] += 1
		raid += int(p.raid)
	# The sum of it, which also explains the colours.
	var x := r.end.x
	for k: int in [S.REPAIR, S.REARM, S.READY, S.FLYING]:
		if k == S.REPAIR and count[k] == 0: continue
		var tone: Color = STATE_C[k]
		var s := "%d %s" % [count[k], STATE[k]]
		x -= wide(s, LOW)
		h.txt(Vector2(x, r.position.y + 15), s, LOW, tone.lightened(0.3) if count[k] else Hud.DIM)
		x -= 14
		h.draw_rect(Rect2(x, r.position.y + 4, 11, 11), tone if count[k] else tone.darkened(0.5))
		x -= 9
	var now := plan()
	var n := _pool()
	x = r.position.x
	var names := 0.0
	for t: Array in PLANS: names += wide(t[0], LOW, Hud.BOLD)
	for i in 4:
		var t: Array = PLANS[i]
		var bw: float = wide(t[0], LOW, Hud.BOLD) + (r.size.x - 12 - names) / 4
		var q := Rect2(x, r.position.y + 23, bw, 28)
		x += bw + 4
		var on: bool = now == t[1]
		var c := split(t[1], n)
		h.button("plan%d" % i, q, Color(0.45, 0.8, 0.85), on, b.me.alive, preset.bind(i), Callable(), "%s\nGives you %d scouts, %d defenders and %d strike jets." % [t[3], c[0], c[1], c[2]])
		h.txt(q.position + Vector2((bw - 22 - wide(t[0], LOW, Hud.BOLD)) / 2, 20), t[0], LOW, Color.WHITE if on else Hud.INK, Hud.BOLD)
		cap(q.position + Vector2(bw - 4, 4), t[2])
		if q.has_point(h.mouse): _next = t[1]
	var lh := (r.size.y - 55 - 35 - 8) / 3
	for i in 3:
		_lane(i, Rect2(r.position.x, r.position.y + 55 + i * (lh + 4), r.size.x, lh), lanes[i], n, raid if i == 2 else 0)
	# Those that need no orders.
	x = r.position.x
	for i in 2:
		var w: float = (r.size.x - 4) * [0.4, 0.6][i]
		var q := Rect2(x, r.end.y - 31, w, 31)
		var tone: Color = [Color(0.75, 0.8, 1.0), SEA.lightened(0.3)][i]
		h.draw_rect(q, Color(0.08, 0.13, 0.15))
		h._hot.append([q, func() -> void: pass, Callable(), ["Radar aircraft fly on their own and see very far.\nOne is up at a time, two if at least a fifth of your jets are scouts.", "Helicopters look for submarines around the fleet on their own, and attack them."][i]])
		var label: String = ["RADAR", "SUB HUNT"][i]
		var lw := wide(label, LOW, Hud.BOLD) + 12
		h.txt(q.position + Vector2(6, 21), label, LOW, tone, Hud.BOLD)
		_jets(Rect2(x + lw, q.position.y + 1, w - lw - 2, 29), lanes[3 + i], 1)
		x += w + 4


func _lane(i: int, r: Rect2, jets: Dictionary, n: int, raid: int) -> void:
	_lanes[i] = Rect2(r.position, r.size - Vector2(98, 0))
	var c: Color = Hud.ROLE[i]
	var over := _lanes[i].has_point(h.mouse)
	var now := split(plan(), n)
	h.draw_rect(r, c.darkened(0.78))
	h.draw_rect(Rect2(r.position, Vector2(5, r.size.y)), c)
	if over and _drag < 0: h.draw_rect(_lanes[i], Color(1, 1, 1, 0.05))
	h.txt(r.position + Vector2(11, r.size.y / 2 - 3), LANES[i], LOW, c.lightened(0.3), Hud.BOLD)
	h.txt(r.position + Vector2(11, r.size.y / 2 + 16), JOBS[i], LOW, Hud.INK)
	h._hot.append([_lanes[i], func() -> void: pass, Callable(), DUTY[i] + "\nDrag jets to another job, or turn the wheel, to change two at a time."])
	_jets(Rect2(r.position.x + 132, r.position.y + 2, r.size.x - 132 - 101, r.size.y - 4), jets, 2)
	if _drag >= 0 and _drag != i:
		h.draw_rect(_lanes[i].grow(-1), Color(c.lightened(0.4), 1.0 if over else 0.4), false, 2.5 if over else 1.5)
		if over: _next = shifted(_drag, i)
	# Fewer, how many, more. Bombers are counted, but always wait for the strike.
	var x := r.end.x - 97
	for k in 2:
		var more := k == 1
		var o := partner(i, more)
		var can: bool = b.leads() and (now[o] if more else now[i]) > 0
		var q := Rect2(x + k * 64, r.position.y + 3, 30, r.size.y - 6)
		h.button("air%d%d" % [i, k], q, c, false, can, step.bind(i, more), Callable(),
			("%s for %s, taken from %s." if more else "%s from %s to %s.") % [["One more jet", "Two more jets"][int(now[o] > 1)] if more else ["One jet", "Two jets"][int(now[i] > 1)], LANES[i], LANES[o]] + "\nJets on deck with the wrong weapons need 8 seconds to change them.")
		var m := q.get_center()
		var ink := Color.WHITE if can else Hud.DIM.darkened(0.3)
		h.draw_rect(Rect2(m - Vector2(8, 1.5), Vector2(16, 3)), ink)
		if more: h.draw_rect(Rect2(m - Vector2(1.5, 8), Vector2(3, 16)), ink)
		if can and q.has_point(h.mouse): _next = shifted(o, i) if more else shifted(i, o)
	var d: int = split(_idea, n)[i] - now[i] if _idea else 0
	h.txt(Vector2(x + 30, r.get_center().y + (7 if d == 0 else 0)), str(now[i] + raid), 20, Color.WHITE, Hud.BOLD, 1, 34)
	if d: h.txt(Vector2(x + 30, r.end.y - 5), "%+d" % d, LOW, Hud.GREEN if d > 0 else RED, Hud.BOLD, 1, 34)


## Aircraft as small pictures. Their ground says what they are doing. Those that don't fit become one with a number.
func _jets(r: Rect2, groups: Dictionary, most: int) -> void:
	var keys := groups.keys()
	keys.sort()
	var cells := 0
	for k: Array in keys: cells += groups[k].size()
	if cells == 0:
		h.txt(Vector2(r.position.x + 8, r.get_center().y + 5), "none", LOW, Hud.DIM)
		return
	var rows := most if cells * 28 > r.size.x else 1
	var size := Vector2(clampf(r.size.x / cells, 28, 46) if most == 2 and rows == 1 else 30.0, minf(r.size.y / rows, 34))
	var cols := int(r.size.x / size.x)
	var packed := {}
	while cells > cols * rows:
		var big := []
		for k: Array in keys:
			if not packed.has(k) and groups[k].size() > 2 and (big.is_empty() or groups[k].size() > groups[big].size()): big = k
		if big.is_empty(): break
		packed[big] = true
		cells -= groups[big].size() - 2
	if cells > cols * rows:
		cols = ceili(cells / float(rows))
	size.x = minf(size.x, r.size.x / cols)
	var i := 0
	var top := r.get_center().y - size.y * rows / 2
	for k: Array in keys:
		var list: Array = groups[k]
		var one := packed.has(k)
		for j in (1 if one else list.size()):
			var q := Rect2(r.position.x + i % cols * size.x, top + i / cols * size.y, size.x * (2 if one else 1), size.y)
			if q.end.x > r.end.x + 1 and one:      # Not across the end of the row.
				i += 1
				q.position = Vector2(r.position.x, top + i / cols * size.y)
			_jet(q.grow(-1), list[j], k[0], list.size() if one else 1, size.x - 2)
			i += 2 if one else 1


func _jet(q: Rect2, p: Sim.Jet, k: int, n: int, w: float) -> void:
	h.draw_rect(q, GROUND[k])
	pic(h, p.type, b.me.team, Rect2(q.position, Vector2(w, q.size.y - (0 if k == S.FLYING else 3))), Color.WHITE if k <= S.READY else Color(0.62, 0.6, 0.55))
	if k == S.REPAIR:        # A spanner.
		var m := q.position + Vector2(w - 8, 7)
		h.draw_line(m + Vector2(-4, 4), m + Vector2(2, -2), Color.WHITE, 2.5)
		h.draw_arc(m + Vector2(3, -3), 3.0, -PI * 0.1, PI * 1.6, 8, Color.WHITE, 2.0)
	if k != S.FLYING:
		var part := 1.0
		if n == 1 and p.st == Sim.P.REARM:
			part = clampf(1.0 - (p.timer - b.sim.tick) / (_turn() * (3.0 if k == S.REPAIR else 1.0)), 0.08, 1.0)
		h.draw_rect(Rect2(q.position.x, q.end.y - 3, q.size.x, 3), Color(0, 0, 0, 0.6))
		h.draw_rect(Rect2(q.position.x, q.end.y - 3, q.size.x * part, 3), STATE_C[k])
	if n > 1: h.txt(Vector2(q.position.x + w, q.get_center().y + 5), str(n), LOW, Color.WHITE, Hud.BOLD, 1, q.size.x - w)


# ---------------------------------------------------------------- reinforce

func _shop(r: Rect2) -> void:
	h.txt(r.position + Vector2(0, 15), "REINFORCE", LOW, Hud.GREEN, Hud.BOLD)
	h.txt(r.position + Vector2(0, 16), "%d" % (b.me.points / 1000), 19, Hud.GOLD, Hud.BOLD, 2, r.size.x - 58)
	h.txt(r.position + Vector2(0, 15), "+%.0f/s" % (b.me.earned / 1000.0), LOW, Hud.GOLD, Hud.FONT, 2, r.size.x)
	var shop: Array = Data.NATIONS[b.me.nation].shop
	var cols := ceili(shop.size() / 2.0)
	var bw := (r.size.x - 4 * (cols - 1)) / cols
	var bh := (r.size.y - 23 - 4 - 22) / 2
	for i in shop.size():
		var it: Dictionary = shop[i]
		var id: String = it.id
		var ship := Data.SHIPS.has(id)
		var why := b.sim.cant_buy(b.me, id)
		var rep: bool = b.me.repeat.has(id)
		var q := Rect2(r.position.x + i % cols * (bw + 4), r.position.y + 23 + i / cols * (bh + 4), bw, bh)
		var d: Dictionary = Data.SHIPS[id] if ship else Data.PLANES[id]
		var more := ""
		if d.get("raid", false): more = "\nFlies in from a land base and waits behind your carrier until you send it on a strike. Then it goes home."
		elif d.get("sub", false): more = "\nHunts on its own or guards the fleet, see FLEET. Its missiles are part of your strikes."
		elif d.get("asw", false): more = "\nLooks for submarines around the fleet on its own and attacks them."
		h.button("buy" + id, q, Hud.GOLD if rep else Color(0.35, 0.65, 0.75), rep, why == "", b.buy.bind(id), func() -> void:
			b.order({"t": "repeat", "item": id, "on": not rep})
			click(), "%s%s. %s.\n%s%s%s\nRight-click: keep buying it automatically." % ["%d x " % it.n if it.n > 1 else "", d.name, d.role, Arsenal.load_text(id), more, "\n%s." % b.why_not(id) if why else ""])
		# Units are shown in colour, like production icons.
		var box := Rect2(q.position + Vector2(3, 3), Vector2(bw - 6, bh - 41))
		h.draw_rect(box, Color(0.14, 0.36, 0.42) if d.get("sub", false) else (Color(0.08, 0.25, 0.35) if ship else Color(0.16, 0.36, 0.5)))
		h.draw_rect(Rect2(box.position, Vector2(box.size.x, box.size.y * 0.4)), Color(1, 1, 1, 0.06))
		pic(h, id, b.me.team, Rect2(box.position + Vector2(3, 12), box.size - Vector2(6, 14)))
		if why != "":
			h.draw_rect(box, Color(0.02, 0.04, 0.05, 0.35))
			if why == "Not enough points":
				h.draw_rect(Rect2(box.position.x, box.end.y - 4, box.size.x * clampf(b.me.points / 1000.0 / it.cost, 0, 1), 4), Hud.GOLD)
		cap(q.position + Vector2(22, 3), str(i + 1))
		h.txt(q.position + Vector2(0, 18), "AUTO" if rep else ("x%d" % it.n if it.n > 1 else ""), LOW, Hud.GOLD, Hud.BOLD, 2, bw - 6)
		fit(Vector2(q.position.x + 1, q.end.y - 22), brief(d.name), LOW, Hud.INK if why == "" else Hud.DIM.lightened(0.2), Hud.FONT, bw - 2, 1)
		h.txt(Vector2(q.position.x, q.end.y - 5), str(it.cost), LOW, Hud.GOLD if b.me.points >= it.cost * 1000 else Hud.DIM, Hud.BOLD, 1, bw)
	var z := 0
	for k: Dictionary in b.sim.zones:
		z += int(k.owner == b.me.team)
	h.txt(Vector2(r.position.x, r.end.y - 4), "Sea zones: %d of %d, each brings points" % [z, b.sim.zones.size()], LOW, Hud.DIM.lightened(0.15))


## The name of a class or an aircraft as everybody says it.
static func brief(s: String) -> String:
	s = s.trim_suffix(" class").trim_prefix("Arleigh ")
	return s if s in ["Los Angeles", "Oscar II"] else s.get_slice(" ", 0)


# ---------------------------------------------------------------- strike

func _strike(r: Rect2) -> void:
	h.txt(r.position + Vector2(0, 15), "STRIKE", LOW, Color(1, 0.5, 0.35), Hud.BOLD)
	var t := b.target
	if h.over >= 0.0:
		h.txt(r.position + Vector2(0, 130), "The battle is over", 18, Hud.INK, Hud.BOLD, 1, r.size.x)
		return
	if not t:
		h.draw_arc(Vector2(r.get_center().x, r.position.y + 72), 26, 0, TAU, 40, Hud.DIM, 2.0)
		h.draw_arc(Vector2(r.get_center().x, r.position.y + 72), 13, 0, TAU, 30, Color(Hud.DIM, 0.6), 1.5)
		h.draw_line(Vector2(r.get_center().x, r.position.y + 72), Vector2(r.get_center().x, r.position.y + 72) + Vector2.from_angle(b.now * 1.5) * 26, Hud.GREEN, 2.0)
		h.txt(r.position + Vector2(0, 130), "No enemy found yet", 18, Hud.INK, Hud.BOLD, 1, r.size.x)
		para(r.position + Vector2(0, 154), "Your scouts are searching.\nMore scouts find them faster.", LOW, Hud.DIM.lightened(0.15), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var q := Rect2(r.end.x - 108, r.position.y - 3, 108, 25)
	if h._waiting():
		h.button("recall", q, Hud.GOLD, false, true, func() -> void: b.order({"t": "recall"}), Callable(), "Calls off everything that has not been fired yet. Jets in the air come home, bombers go back to waiting.")
		h.txt(q.position + Vector2(0, 18), "CALL OFF", LOW, Hud.GOLD, Hud.BOLD, 1, q.size.x)
	else:
		h.button("plan", q, Color(1, 0.5, 0.35), b.planning, true, func() -> void: b.plan(not b.planning), Callable(), "Choose the targets, who fires how many missiles, and when they arrive.\nA click on an enemy opens this too.")
		h.txt(q.position + Vector2(9, 18), "PLAN IT", LOW, Hud.INK, Hud.BOLD)
		cap(Vector2(q.end.x - 4, q.position.y + 2.5), "T")
	# Whom.
	var seen := b.sim.visible(t)
	var card := Rect2(r.position + Vector2(0, 27), Vector2(r.size.x, 48))
	var foe := Art.paint(t.team)
	h.draw_rect(card, foe.darkened(0.8))
	h._hot.append([card, func() -> void: b.look_at_map(b.pos(t.lx, t.ly)), Callable(), "%s, %s\nClick: look there." % [t.name, Data.label(t.type)]])
	pic(h, t.type, t.team, Rect2(card.position + Vector2(4, 3), Vector2(82, 42)), Color.WHITE if seen else Color(0.65, 0.65, 0.65))
	fit(card.position + Vector2(92, 20), short(t.name), LOW, foe.lightened(0.7), Hud.BOLD, card.size.x - 94)
	var op: Dictionary = b.me.op
	var looks: String = b.ship_views[t.id].looks() if b.ship_views.has(t.id) and (seen or b.reveal) else ""
	if op and b.leads() and (b.sim.tick < op.hit or h.holding()):
		h.txt(card.position + Vector2(92, 41), "hits in %d s" % ((op.hit - b.sim.tick) / Sim.TPS) if op.hit - b.sim.tick >= Sim.TPS else "hits any moment", LOW, Hud.GOLD, Hud.BOLD)
	elif looks:
		fit(card.position + Vector2(92, 41), looks, LOW, Color(1, 0.7, 0.4), Hud.FONT, card.size.x - 94)
	else:
		h.txt(card.position + Vector2(92, 41), "in sight" if seen else "seen %d s ago" % ((b.sim.tick - t.seen) / Sim.TPS), LOW, Hud.GREEN if seen else Hud.GOLD)
	if h.holding():
		_progress(Rect2(r.position + Vector2(0, 82), r.size - Vector2(0, 82)))
		return
	var bh := (r.size.y - 80 - 8) / 3
	for i in 3:
		var pct: int = [100, 50, 25][i]
		var p: Dictionary = h._plans.get(pct, {"n": 0, "eta": 0})
		q = Rect2(r.position.x, r.position.y + 80 + i * (bh + 4), r.size.x, bh)
		var can: bool = p.n > 0
		var heat: float = [1.0, 0.75, 0.55][i]
		h.button("go%d" % i, q, Color(heat, 0.3 * heat, 0.18 * heat), can and i == 0, can, b.strike.bind(pct), Callable(),
			_when(p) + "Fires %s of everything that reaches the target. %s\nFiring gives your position away, and empty launchers take time to refill." % [["all", "half", "a quarter"][i],
			"Jets form up, ships fire as they fly past, and it all arrives together." if p.get("hold", false) else "Ships fire at once. Jets form up and follow as one big wave."])
		var y := bh * 0.5 + 6
		h.txt(q.position + Vector2(9, y + 1), "%d%%" % pct, 19, Color.WHITE if can else Hud.DIM, Hud.BOLD)
		cap(Vector2(q.end.x - 6, q.get_center().y - 10), ["R", "E", "Q"][i], Hud.INK if can else Hud.DIM)
		if can:
			pic(h, _weapon(p), b.me.team, Rect2(q.position + Vector2(66, bh / 2 - 10), Vector2(30, 20)))
			h.txt(q.position + Vector2(99, y), str(p.n), 18, Color.WHITE, Hud.BOLD)
			var first: int = (p.first + Sim.LATE) / Sim.TPS
			var last: int = (p.eta + Sim.LATE) / Sim.TPS
			fit(q.position + Vector2(138, y), "%d s" % last if absi(last - first) < 4 else "%d + %d s" % [first, last], LOW, Hud.GOLD, Hud.FONT, r.size.x - 138 - 32, 2)
		else:
			h.txt(q.position + Vector2(68, y), "strike under way" if h._busy() else "nothing in range", LOW, Hud.DIM.lightened(0.1))


## What the numbers on the button mean.
func _when(p: Dictionary) -> String:
	if p.n == 0:
		return ""
	var first: int = (p.first + Sim.LATE) / Sim.TPS
	var last: int = (p.eta + Sim.LATE) / Sim.TPS
	return "%d missiles, " % p.n + ("there in %d seconds.\n" % last if absi(last - first) < 4 else "the first there in %d seconds and the last in %d.\n" % [first, last])


## The anti-ship missile most of a salvo is made of.
func _weapon(p: Dictionary) -> String:
	var n := {}
	for s: Array in p.get("ships", []): n[s[0].asm] = n.get(s[0].asm, 0) + s[1]
	for j: Array in p.get("planes", []): n[j[0].asm] = n.get(j[0].asm, 0) + j[0].asm_n
	var best := "harpoon"
	for k: String in n:
		if n[k] > n.get(best, 0): best = k
	return best


## What the strike is doing right now and how long it still takes.
func _progress(r: Rect2) -> void:
	var op: Dictionary = b.me.op
	var o := b.sim.strike_state(b.me)
	var t := b.sim.tick
	var wait: int = maxi(0, op.fire - t) / Sim.TPS
	var what := "FIRING  %d of %d" % [o.fired, o.fired + o.left]
	var why := "Everybody fires so that it all arrives together."
	var held: bool = op.get("stack", false) and not op.get("now", false) and o.tubes > 0
	if o.fired == 0 and o.deck > 0:
		what = "TAKING OFF  %d of %d" % [op.jets - o.deck, op.jets]
		if held: why = "The ships hold %d missiles until the aircraft fly past them." % o.tubes
		else: why = "The ships hold %d missiles until the jets are in place." % o.tubes if o.tubes else "First missiles in %d s." % wait
	elif o.fired == 0:
		what = "FORMING UP  %d" % o.up if o.up else "SHIPS READY"
		if held: why = "Ships fire as the aircraft fly past them, so it all arrives as one wave."
		else: why = "First missiles in %d s, the slowest go first." % wait if wait else "Closing in until the target is in reach."
	elif held:
		why = "%d missiles wait on ships until the aircraft fly past." % o.tubes
	elif o.tubes == 0 and o.up + o.deck > 0:
		why = "%d aircraft still have to get in reach." % (o.up + o.deck)
	h.txt(r.position + Vector2(0, 14), what, LOW, Color.WHITE, Hud.BOLD)
	var bar := Rect2(r.position.x, r.position.y + 23, r.size.x, 14)
	var all := float(maxi(1, op.hit - op.from))
	var k := clampf((t - op.from) / all, 0.0, 1.0)
	var f := clampf((op.fire - op.from) / all, 0.0, 1.0)
	h.draw_rect(bar, Color(0, 0, 0, 0.6))
	h.draw_rect(Rect2(bar.position, Vector2(bar.size.x * minf(k, f), 14)), Color(0.3, 0.6, 0.8))
	if k > f:
		h.draw_rect(Rect2(bar.position.x + bar.size.x * f, bar.position.y, bar.size.x * (k - f), 14), Color(1, 0.5, 0.2))
	h.draw_rect(Rect2(bar.position.x + bar.size.x * f - 1, bar.position.y - 3, 3, 20), Color.WHITE)
	para(Vector2(r.position.x, bar.end.y + 19), why, LOW, Hud.INK, r.size.x)
	var q := Rect2(r.position.x, r.end.y - 46, r.size.x, 46)
	var going: bool = op.get("now", false)
	h.button("now", q, Color(1.0, 0.3, 0.18), not going, not going, func() -> void: b.order({"t": "now"}), Callable(), "Stop waiting for each other. Ships and aircraft in reach fire at once, the rest fires as soon as it gets there.\nThe enemy has an easier time with several small waves.")
	h.txt(q.position + Vector2(14, 30), "FIRING AS THEY COME" if going else "FIRE NOW", LOW if going else 20, Hud.DIM if going else Color.WHITE, Hud.BOLD)
	if not going and not b.planning: cap(Vector2(q.end.x - 8, q.get_center().y - 10), "R")
