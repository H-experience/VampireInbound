class_name Orders
## What may come in over the network. Everything is copied field by field, so that nobody can send something
## the battle stumbles over. Whatever is wrong comes back as {}.

const MOST := 12             ## Entries in a list.
const ID := 1 << 40


static func num(o: Dictionary, k: String, a: int, b: int) -> int:
	var v: Variant = o.get(k, 0)
	return clampi(v, a, b) if v is int else a


static func yes(o: Dictionary, k: String) -> bool:
	var v: Variant = o.get(k, false)
	return v if v is bool else false


static func word(v: Variant, most := 24) -> String:
	return str(v).left(most) if v is String or v is StringName else ""


static func clean(v: Variant) -> Dictionary:
	if not v is Dictionary: return {}
	var o: Dictionary = v
	var t := word(o.get("t"))
	match t:
		"marker": return {"t": t, "x": num(o, "x", 0, Sim.W), "y": num(o, "y", 0, Sim.H)}
		"stance": return {"t": t, "v": num(o, "v", 0, 2)}
		"air": return {"t": t, "scout": num(o, "scout", 0, 100), "defend": num(o, "defend", 0, 100)}
		"subs": return {"t": t, "hunt": yes(o, "hunt")}
		"buy", "repeat":
			var item := word(o.get("item"))
			if not Data.SHIPS.has(item) and not Data.PLANES.has(item): return {}
			return {"t": t, "item": item} if t == "buy" else {"t": t, "item": item, "on": yes(o, "on")}
		"care":
			var c := {"t": t, "ship": num(o, "ship", -1, ID)}
			if o.has("cell"): c.cell = num(o, "cell", -1, 30)
			return c
		"spares": return {"t": t, "ship": num(o, "ship", -1, ID)}
		"recall", "now", "surrender": return {"t": t}
		"strike": return {"t": t, "target": num(o, "target", -1, ID), "pct": num(o, "pct", 1, 100), "together": yes(o, "together")}
		"salvo":
			if not o.get("aim") is Array or not o.get("fire") is Dictionary: return {}
			var aim := []
			for a: Variant in o.aim.slice(0, MOST):
				if a is Array and a.size() == 2 and a[0] is int and a[1] is int:
					aim.append([a[0], clampi(a[1], 1, 9)])
			var fire := {}
			for k: Variant in o.fire:
				if k is String and o.fire[k] is int and (Data.WEAPONS.has(k) or Data.SHIPS.has(k) or Data.PLANES.has(k)):
					fire[k] = clampi(o.fire[k], 0, 999)
			return {"t": t, "aim": aim, "fire": fire, "together": yes(o, "together"), "escort": yes(o, "escort")}
	return {}


## Names and messages: one line without control characters.
static func text(v: Variant, most: int) -> String:
	var out := ""
	for c in word(v, most * 2):
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127: out += c
	return out.strip_edges().left(most)
