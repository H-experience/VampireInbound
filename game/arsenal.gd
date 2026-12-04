class_name Arsenal
extends Control
## Every ship, aircraft and missile with its picture, what it did for real and what it does here.

const FACTS := {
	"nimitz": "Over 330 metres long, driven by two nuclear reactors, with about 5000 people on board. Four catapults throw a jet off the deck every few seconds.",
	"ticonderoga": "Built around the Aegis system, which follows more than a hundred targets at once. Its 122 launch cells carry the SM-2 umbrella of the whole group.",
	"burke": "Aegis in a smaller, tougher hull. The sloping bridge makes it harder to see on radar. More than seventy have been built.",
	"kuznetsov": "Officially an aircraft-carrying cruiser. It has no catapults, so jets leave over the ski jump, and twelve Granits hide under hatches in the flight deck.",
	"kirov": "The largest surface warship since the Second World War that is not a carrier. Twenty Granits stand tilted under the foredeck, behind them S-300 launchers.",
	"slava": "Sixteen huge launch tubes stand in pairs along both sides of the bridge, each with a Bazalt almost twelve metres long. Nicknamed the carrier killer.",
	"sovremenny": "Made for one job: getting close and killing ships. Four Moskit tubes sit on each side of the bridge.",
	"losangeles": "Sixty-two were built, more than of any other nuclear submarine. Very quiet, fast and full of sonar. Here it carries Harpoons for your strikes and Mk 48s for everybody who comes close.",
	"oscar": "As long as a destroyer and twice as heavy, built for one job: killing carriers. Twenty-four Granits lie in tubes along both sides, between the two hulls. A second hull means a small torpedo may not be enough. Loud for a submarine.",
	"sh60": "Hovers low, lets a sonar down into the sea on a cable and listens. Three of them hear a submarine from three sides. Carries two light torpedoes.",
	"ka27": "Two rotors on one mast and no long tail, so it fits on every Russian ship. Lowers its sonar into the water and drops torpedoes on what it hears.",
	"mk48": "Over one and a half tonnes, steered through a wire until it hears the target itself. Goes off under the keel and can break a destroyer in two.",
	"type65": "Follows the wake of a ship like a dog follows a trail. Seven metres long, with a warhead of 300 kilos.",
	"mk46": "The light torpedo of the West. Dropped by helicopters and carried by the VL-ASROC, which brings it there by rocket and lets it down on a parachute. Sinks most submarines, but a big one may get home.",
	"umgt": "The light torpedo of the Ka-27 and of the Vodopad rocket. Swims in circles until it hears something.",
	"f14b": "Two crew, swinging wings and a radar that could guide six Phoenix missiles at six targets at once. Retired in 2006, still everybody's favourite.",
	"fa18c": "Fights its way in, drops its weapons and fights its way out. Here it carries four Harpoons on a strike, or six AMRAAMs when it defends.",
	"e2c": "The flying radar station. From high up it sees ships and low missiles long before any ship does. Lose it and you are half blind.",
	"su33": "The naval Su-27: huge, agile and able to carry twelve air-to-air missiles. It has to take off from a ski jump.",
	"ka31": "A helicopter with a six-metre radar that unfolds under its belly. Slower and lower than a Hawkeye, but it fits on a carrier without catapults.",
	"tu22m3": "A supersonic bomber flying from land. A regiment of these, each with Kh-22s, was the attack the US Navy trained for every week of the Cold War. Too big to dodge, so it throws out clouds of chaff.",
	"b52h": "Eight engines, 56 metres of wing, built in the early sixties and still flying. The last version, with stronger and wider fan engines. Since the nineties nobody sits at tail guns any more, and eight to twelve Harpoons fit under the wings. Cannot dodge anything, but now and then one limps home burning.",
	"bazalt": "The older brother of the Granit: almost five tonnes, two and a half times the speed of sound. One missile of a salvo flies high and tells the others where to go.",
	"granit": "Seven tonnes, two and a half times the speed of sound and a warhead of 750 kilos. A salvo flies together and shares out its targets.",
	"moskit": "Three times the speed of sound, a few metres above the waves. Once it is over the horizon a ship has less than half a minute left.",
	"kh22": "Dropped by bombers, climbs to the edge of space and dives at four times the speed of sound with a tonne of explosives.",
	"harpoon": "Slow and small, but it skims the sea and comes in large numbers. Spotted late, and there is always one more.",
	"sm2": "The long arm of Aegis. Ships fire it far beyond the horizon of anything else, and it is good against missiles.",
	"sparrow": "The carrier's own last belt of missiles, based on the air-to-air Sparrow.",
	"s300f": "The naval version of the S-300, fired upwards from revolving drums. Very fast and deadly to aircraft.",
	"uragan": "Medium range, one missile on a swinging arm at a time. The daily bread of Russian destroyers.",
	"kinzhal": "Short range and quick to react. Jumps out of its cell, tips over and goes for whatever got through.",
	"phoenix": "Half a tonne, and the longest reach of any air-to-air missile of its time. Climbs high and comes down from above, except when the target is already close. Made to stop bombers before they can fire.",
	"amraam": "Has its own radar: fire it, turn away and it finds the target by itself. Leaves almost no smoke, so few see it coming. The hardest radar missile to notch.",
	"aim7": "Follows the echo of the jet's radar. The jet has to keep its nose on the target until it hits. Shoot down the jet and the missile is lost.",
	"sidewinder": "Follows the heat of the engines. Short range, but very hard to shake off. Only flares and a hard turn help.",
	"r27": "Long range and a big warhead, but the Su-33 has to keep its radar on the target until it hits.",
	"r27t": "The same missile with a heat seeker. Needs no radar at all, so nothing warns the target. Flares fool it.",
	"r73": "Steers with its own exhaust and can be fired far off the nose, where the pilot looks. The best dogfight missile of the nineties.",
}
const BACK_AT := Rect2(40, 34, 150, 46)

var side := "usa"
var pick := "f14b"
var done: Callable
var _hot: Array = []


static func units(n: String) -> Array:
	return [["SHIPS AND SUBMARINES", ["nimitz", "ticonderoga", "burke", "losangeles"]], ["AIRCRAFT", ["f14b", "fa18c", "b52h", "e2c", "sh60"]], ["ANTI-SHIP MISSILES", ["harpoon"]], ["TORPEDOES", ["mk48", "mk46"]], ["AIR-TO-AIR MISSILES", ["phoenix", "amraam", "aim7", "sidewinder"]], ["AIR DEFENCE MISSILES", ["sm2", "sparrow"]]] if n == "usa" \
		else [["SHIPS AND SUBMARINES", ["kuznetsov", "kirov", "slava", "sovremenny", "oscar"]], ["AIRCRAFT", ["su33", "tu22m3", "ka31", "ka27"]], ["ANTI-SHIP MISSILES", ["granit", "bazalt", "moskit", "kh22"]], ["AIR-TO-AIR MISSILES", ["r27", "r27t", "r73"]], ["TORPEDOES", ["type65", "umgt"]], ["AIR DEFENCE MISSILES", ["s300f", "uragan", "kinzhal"]]]


## Ships that bring a light torpedo to a submarine with a rocket: {torpedo: [rocket, ...]}
const BY_ROCKET := {"mk46": "asroc", "umgt": "rpk6"}


static var _texts := {}


## [[weapon, how many], ...]
static func loadout(id: String) -> Array:
	var d: Dictionary = Data.SHIPS[id] if Data.SHIPS.has(id) else Data.PLANES[id]
	var a: Array = [d.asm.duplicate()] if d.asm else []
	for w: Array in d.get("sam", d.get("aam", [])):
		a.append([w[0], w[1]])
	for k: String in ["tubes", "torp"]:
		if d.has(k): a.append(d[k].duplicate())
	return a


static func load_text(id: String) -> String:
	if not _texts.has(id):
		var a: Array = loadout(id).map(func(w: Array) -> String: return "%d %s" % [w[1], Data.WEAPONS[w[0]].name])
		_texts[id] = "Carries %s." % ", ".join(a) if a else "Unarmed, but sees far."
	return _texts[id]


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(_d: float) -> void:
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for h: Array in _hot:
			if h[0].has_point(e.position):
				Sfx.play("click", -4.0, 0.0)
				h[1].call()
				break
		accept_event()


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		done.call()


func _t(p: Vector2, s: String, sz: int, c := Hud.INK, f: Font = Hud.FONT) -> void:
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)


func _bar(p: Vector2, label: String, v: float, text: String, c: Color) -> void:
	_t(p + Vector2(0, 15), label, 17, Hud.DIM)
	draw_rect(Rect2(p + Vector2(190, 2), Vector2(330, 14)), Color(0, 0, 0, 0.45))
	draw_rect(Rect2(p + Vector2(190, 2), Vector2(330 * clampf(v, 0.015, 1.0), 14)), c)
	_t(p + Vector2(536, 16), text, 17)


func _draw() -> void:
	_hot.clear()
	var m := get_local_mouse_position()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.06, 0.085))
	var x0 := maxf(40.0, size.x / 2 - 840)
	var team := 0 if side == "usa" else 1
	_t(Vector2(x0, 88), "ARSENAL", 46, Color.WHITE, Hud.BOLD)
	for i in 2:
		var n: String = ["usa", "russia"][i]
		var r := Rect2(x0 + 270 + i * 160, 50, 150, 46)
		var c: Color = Art.paint(i)
		draw_rect(r, c.darkened(0.6) if side == n else Color(0.05, 0.1, 0.13))
		draw_rect(r, c if side == n else Color(1, 1, 1, 0.25 if r.has_point(m) else 0.1), false, 2)
		_t(r.position + Vector2(75 - Hud.BOLD.get_string_size(Data.NATIONS[n].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x / 2, 31), Data.NATIONS[n].name, 20, Color.WHITE, Hud.BOLD)
		_hot.append([r, func() -> void:
			side = n
			pick = "f14b" if n == "usa" else "su33"])
	var back := Rect2(x0 + 1530, 50, 150, 46)
	draw_rect(back, Color(0.16, 0.25, 0.28) if back.has_point(m) else Color(0.09, 0.15, 0.18))
	draw_rect(back, Color(1, 1, 1, 0.25), false, 2)
	_t(back.position + Vector2(52, 31), "Back", 20, Color.WHITE, Hud.BOLD)
	_hot.append([back, func() -> void: done.call()])
	var y := 128.0
	var at := 0      # Five cards in a row. A group that still fits goes beside the one before.
	for g: Array in units(side):
		if at + g[1].size() > 5:
			y += 162
			at = 0
		_t(Vector2(x0 + at * 168, y + 15), g[0], 17 if Hud.BOLD.get_string_size(g[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x < g[1].size() * 168 else 15, Hud.GREEN, Hud.BOLD)
		for id: String in g[1]:
			_card(id, Rect2(x0 + at * 168, y + 25, 162, 118), team, m)
			at += 1
	_detail(Rect2(x0 + 850, 128, 830, 820), team, m)


func _card(id: String, r: Rect2, team: int, m: Vector2) -> void:
	var on := id == pick
	draw_rect(r, Color(0.13, 0.27, 0.33) if on else (Color(0.085, 0.16, 0.2) if r.has_point(m) else Color(0.055, 0.11, 0.14)))
	draw_rect(r, Hud.GREEN if on else Color(1, 1, 1, 0.12), false, 2)
	Art.draw_icon(self, id, team, Rect2(r.position + Vector2(8, 2), Vector2(r.size.x - 16, 90)))
	var n: String = (Data.WEAPONS[id] if Data.WEAPONS.has(id) else (Data.SHIPS[id] if Data.SHIPS.has(id) else Data.PLANES[id])).name
	var sz := 17
	while sz > 14 and Hud.FONT.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > r.size.x - 8: sz -= 1
	_t(r.position + Vector2((r.size.x - Hud.FONT.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x) / 2, 110), n, sz, Color.WHITE if on else Hud.INK)
	_hot.append([r, func() -> void: pick = id])


func _detail(r: Rect2, team: int, m: Vector2) -> void:
	draw_rect(r, Color(0.04, 0.085, 0.108))
	draw_rect(r, Color(1, 1, 1, 0.12), false, 2)
	var pic := Rect2(r.position + Vector2(24, 24), Vector2(r.size.x - 48, 270))
	draw_rect(pic, Color(0.07, 0.24, 0.32))
	draw_rect(Rect2(pic.position, Vector2(pic.size.x, 110)), Color(1, 1, 1, 0.05))
	Art.draw_icon(self, pick, team, pic.grow(-6))
	var p := r.position + Vector2(32, 344)
	var weapon := Data.WEAPONS.has(pick)
	var d: Dictionary = Data.WEAPONS[pick] if weapon else (Data.SHIPS[pick] if Data.SHIPS.has(pick) else Data.PLANES[pick])
	_t(p, d.name, 34, Color.WHITE, Hud.BOLD)
	var role := ""
	if weapon:
		role = {"asm": "Anti-ship missile", "sam": "Air defence missile", "aam": "Air-to-air missile", "torp": "Light torpedo against submarines" if BY_ROCKET.has(pick) else "Torpedo against ships and submarines"}[d.kind]
		if d.kind == "aam":
			role += ", follows heat. Flares fool it." if d.get("ir", false) else (", guided by the jet's radar. Notching shakes it off, chaff helps." if d.get("led", false) else ", has its own radar. Chaff fools it.")
		elif d.kind == "asm":
			role += ", skims the sea" if d.skim else ", flies high"
	else:
		role = d.role
	_t(p + Vector2(0, 30), role, 19, Hud.GOLD)
	draw_multiline_string(Hud.FONT, p + Vector2(0, 68), FACTS[pick], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 64, 20, -1, Hud.INK)
	p.y += 162
	var blue := Color(0.4, 0.75, 1.0)
	var red := Color(1.0, 0.5, 0.35)
	if weapon:
		_bar(p, "Range", sqrt(d.range / 60.0), "%.1f screens" % (d.range / 20.0), blue)
		_bar(p + Vector2(0, 30), "Speed", d.speed / 3.4, "a screen in %d s" % roundi(20.0 / d.speed), Color(0.5, 0.95, 0.65))
		if d.kind == "torp":
			_bar(p + Vector2(0, 60), "Damage", d.dmg / 600.0, "%d" % d.dmg, red)
			_bar(p + Vector2(0, 90), "Catches a submarine", d.pk_msl / 100.0, "%d%%" % d.pk_msl, Hud.GOLD)
		elif d.kind == "asm":
			_bar(p + Vector2(0, 60), "Damage", d.dmg / 180.0, str(d.dmg), red)
			_bar(p + Vector2(0, 90), "Slips past defences", d.evade / 100.0, "%d%%" % d.evade, Hud.GOLD)
		else:
			_bar(p + Vector2(0, 60), "Catches a fighter", 1.0 - d.shake / 100.0, "%d%%, then it is dead" % (100 - d.shake), red)
			_bar(p + Vector2(0, 90), "Hits missiles", d.pk_msl / 100.0, "%d%%" % d.pk_msl, Hud.GOLD)
		_t(p + Vector2(0, 144), "Carried by", 17, Hud.DIM)
		var x := p.x + 190
		for id: String in Data.SHIPS.keys() + Data.PLANES.keys():
			if loadout(id).any(func(w: Array) -> bool: return w[0] == pick) or Data.SHIPS.has(id) and Data.SHIPS[id].get("rocket", "") == BY_ROCKET.get(pick, "-"):
				_small(id, Rect2(x, p.y + 122, 150, 96), team, m, "")
				x += 156
	else:
		if Data.SHIPS.has(pick):
			_bar(p, "Size", sqrt(d.tons / 97000.0), "%d tonnes, %d sections" % [d.tons, d.cells], Color(0.5, 0.95, 0.65))
			if d.has("sub"):
				_bar(p + Vector2(0, 30), "Noise", d.noise / 100.0, ("quiet, " if d.noise < 70 else "loud, ") + "%d%% of the average" % d.noise, Hud.GOLD)
				_bar(p + Vector2(0, 60), "Sonar", d.sonar / 7.0, "%.1f screens" % (d.sonar / 20.0), blue)
			else:
				_bar(p + Vector2(0, 30), "Guns against missiles", d.ciws / 10.0, "%d%% a burst" % d.ciws, Hud.GOLD)
				var arms: Array = [d.get("rocket", ""), d.get("rbu", "")].filter(func(x: String) -> bool: return x != "").map(func(x: String) -> String: return Data.WEAPONS[x].name)
				_bar(p + Vector2(0, 90), "Sonar", d.sonar / 7.0, "%.1f screens%s" % [d.sonar / 20.0, ", " + " and ".join(arms) if arms else ""], blue)
			if d.has("gun"):
				_bar(p + Vector2(0, 60), "Guns against ships", d.gun[1] * d.gun[2] / d.gun[3] / 40.0, "reach %.1f screens" % (d.gun[0] / 20.0), red)
			if d.has("deck"):
				_bar(p + Vector2(0, 60), "Aircraft", d.deck / 42.0, str(d.deck), blue)
		else:
			_bar(p, "Speed", d.speed / 1.35, "a screen in %d s" % roundi(20.0 / d.speed), Color(0.5, 0.95, 0.65))
			_bar(p + Vector2(0, 30), "Sees aircraft at", d.see[1] / 32.0, "%.1f screens" % (d.see[1] / 20.0), blue)
			_bar(p + Vector2(0, 60), "Flares and chaff", (d.cm[0] + d.cm[1]) / 14.0, "%d and %d salvos" % [d.cm[0], d.cm[1]], Hud.GOLD)
		_t(p + Vector2(0, 146), "Carries", 17, Hud.DIM)
		var x := p.x
		for w: Array in loadout(pick):
			_small(w[0], Rect2(x, p.y + 158, 180, 110), team, m, "%d x " % w[1])
			x += 190
		if loadout(pick).is_empty():
			_t(p + Vector2(190, 146), "Only a radar", 17)


func _small(id: String, r: Rect2, team: int, m: Vector2, before: String) -> void:
	draw_rect(r, Color(0.1, 0.19, 0.235) if r.has_point(m) else Color(0.06, 0.12, 0.15))
	Art.draw_icon(self, id, team, Rect2(r.position + Vector2(20, 2), Vector2(r.size.x - 40, r.size.y - 30)))
	var n: String = before + (Data.WEAPONS[id] if Data.WEAPONS.has(id) else (Data.SHIPS[id] if Data.SHIPS.has(id) else Data.PLANES[id])).name
	_t(r.position + Vector2(r.size.x / 2 - Hud.FONT.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x / 2, r.size.y - 10), n, 16)
	_hot.append([r, func() -> void: pick = id])
