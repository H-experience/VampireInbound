class_name Shapes
## Simple outlines of every ship and aircraft, pointing right, drawn with code. Finished sprites replace them in phase 2.

const TEAM := [Color(0.25, 0.55, 1.0), Color(0.95, 0.22, 0.16)]


static func _p(ci: CanvasItem, l: float, pts: Array, c: Color) -> void:
	var a := PackedVector2Array()
	for i in range(0, pts.size(), 2):
		a.append(Vector2(pts[i], pts[i + 1]) * l)
	ci.draw_colored_polygon(a, c)


static func _outline(ci: CanvasItem, l: float, pts: Array, c: Color, w: float) -> void:
	var a := PackedVector2Array()
	for i in range(0, pts.size(), 2):
		a.append(Vector2(pts[i], pts[i + 1]) * l)
	a.append(a[0])
	ci.draw_polyline(a, c, w)


static func _box(ci: CanvasItem, l: float, x: float, y: float, w: float, h: float, c: Color) -> void:
	ci.draw_rect(Rect2((x - w / 2) * l, (y - h / 2) * l, w * l, h * l), c)
	ci.draw_rect(Rect2((x - w / 2) * l, (y - h / 2) * l, w * l, h * l * 0.28), c.lightened(0.18))


static func _tubes(ci: CanvasItem, l: float, x: float, y: float, nx: int, ny: int, s: float) -> void:
	for i in nx:
		for j in ny:
			ci.draw_rect(Rect2((x + (i - nx / 2.0) * s) * l, (y + (j - ny / 2.0) * s) * l, s * l * 0.7, s * l * 0.7), Color(0.13, 0.15, 0.17))


static func hull(type: String) -> Array:
	match type:
		"nimitz": return [-.5, -.045, -.46, -.062, -.2, -.07, .12, -.11, .2, -.085, .46, -.045, .5, -.03, .5, .035, .47, .05, .2, .085, -.36, .095, -.46, .08, -.5, .055]
		"kuznetsov": return [-.5, -.05, -.46, -.066, -.18, -.074, .06, -.112, .2, -.09, .42, -.05, .5, -.026, .5, .03, .42, .055, .2, .098, -.34, .1, -.46, .08, -.5, .06]
		"kirov": return [-.5, -.045, -.47, -.055, .1, -.057, .3, -.042, .42, -.022, .5, 0, .42, .022, .3, .042, .1, .057, -.47, .055, -.5, .045]
		"slava": return [-.5, -.05, -.46, -.058, .12, -.06, .32, -.042, .43, -.02, .5, 0, .43, .02, .32, .042, .12, .06, -.46, .058, -.5, .05]
		"sovremenny": return [-.5, -.045, -.46, -.056, .12, -.058, .32, -.04, .43, -.02, .5, 0, .43, .02, .32, .04, .12, .058, -.46, .056, -.5, .045]
		"burke": return [-.5, -.052, -.46, -.064, .08, -.066, .28, -.05, .41, -.026, .5, 0, .41, .026, .28, .05, .08, .066, -.46, .064, -.5, .052]
	return [-.5, -.044, -.46, -.053, .12, -.055, .32, -.04, .43, -.02, .5, 0, .43, .02, .32, .04, .12, .055, -.46, .053, -.5, .044]


static func ship(ci: CanvasItem, type: String, l: float, team: int) -> void:
	var us := team == 0
	if Data.SHIPS.has(type):
		us = type in ["nimitz", "ticonderoga", "burke"]
	var grey := Color(0.6, 0.655, 0.69) if us else Color(0.54, 0.61, 0.63)
	var deck := Color(0.46, 0.51, 0.545) if us else Color(0.55, 0.35, 0.28)
	var h := hull(type)
	var tc: Color = TEAM[team]
	_p(ci, l, h, grey.darkened(0.25))
	var inner: Array = []
	for i in range(0, h.size(), 2):
		inner.append_array([h[i] * 0.985, h[i + 1] * 0.86])
	_p(ci, l, inner, deck)
	_outline(ci, l, h, Color(0.07, 0.09, 0.11), maxf(1.5, l * 0.008))
	match type:
		"nimitz", "kuznetsov":
			var tar := Color(0.31, 0.34, 0.36)
			_p(ci, l, inner, tar)
			var white := Color(0.85, 0.87, 0.85, 0.75)
			ci.draw_line(Vector2(-.47, .045) * l, Vector2(.11, -.085) * l, white, l * .004)
			ci.draw_line(Vector2(-.47, -.04) * l, Vector2(.1, -.1) * l, white, l * .004)
			ci.draw_dashed_line(Vector2(-.47, .005) * l, Vector2(.1, -.092) * l, Color(1, .82, .25, .85), l * .005, l * .02)
			for i in 4:
				ci.draw_line(Vector2(-.36 + i * .022, -.055) * l, Vector2(-.345 + i * .022, .03) * l, Color(.1, .1, .1, .8), l * .003)
			if type == "nimitz":
				for y: float in [-.018, .018]:
					ci.draw_line(Vector2(.2, y) * l, Vector2(.49, y * .8) * l, Color(.12, .13, .14), l * .007)
				for e: Array in [[.2, .07], [.03, .078], [-.28, .082], [-.22, -.068]]:
					_box(ci, l, e[0], e[1], .055, .03, Color(.32, .35, .37))
				_box(ci, l, -.1, .07, .1, .035, grey)
				_box(ci, l, -.09, .07, .05, .022, grey.lightened(.2))
				ci.draw_circle(Vector2(-.125, .07) * l, l * .009, Color(.9, .92, .9))
				ci.draw_line(Vector2(.36, -.012) * l, Vector2(.36, .012) * l, white, l * .012)
			else:
				_p(ci, l, [.36, -.06, .5, -.028, .5, .03, .36, .055], Color(.35, .38, .4))
				_p(ci, l, [.44, -.04, .5, -.028, .5, .03, .44, .042], Color(.46, .5, .52))
				_tubes(ci, l, .25, .0, 6, 2, .02)
				_box(ci, l, -.02, .072, .17, .045, grey)
				_box(ci, l, .0, .072, .09, .03, grey.lightened(.18))
				ci.draw_circle(Vector2(.0, .072) * l, l * .013, Color(.8, .83, .84))
				for e: Array in [[.12, .078], [-.16, .08]]:
					_box(ci, l, e[0], e[1], .055, .03, Color(.32, .35, .37))
			_p(ci, l, [-.5, -.045, -.48, -.05, -.48, .06, -.5, .055], tc)
		"ticonderoga", "burke":
			var w := .07 if type == "ticonderoga" else .085
			_tubes(ci, l, .25, 0, 6, 4, .013)
			_box(ci, l, .36, 0, .035, .024, grey.lightened(.15))
			ci.draw_line(Vector2(.36, 0) * l, Vector2(.415, 0) * l, grey.darkened(.5), l * .008)
			_box(ci, l, .12, 0, .16, w, grey)
			_box(ci, l, .15, 0, .06, w * .8, grey.lightened(.22))
			_box(ci, l, .05, 0, .05, w * .55, Color(.2, .22, .24))
			_box(ci, l, -.12, 0, .13, w * .9, grey)
			_box(ci, l, -.1, 0, .05, w * .55, Color(.2, .22, .24))
			if type == "ticonderoga":
				_box(ci, l, -.17, 0, .05, w * .75, grey.lightened(.22))
			_tubes(ci, l, -.24, 0, 5, 4, .013)
			_box(ci, l, -.38, 0, .16, .08, Color(.27, .3, .32))
			ci.draw_arc(Vector2(-.38, 0) * l, l * .026, 0, TAU, 20, Color(.9, .92, .9, .7), l * .005)
			ci.draw_circle(Vector2(.09, 0) * l, l * .01, Color(.9, .92, .9))
			_p(ci, l, [-.5, -.05, -.47, -.055, -.47, .055, -.5, .05], tc)
		"kirov":
			_tubes(ci, l, .25, 0, 5, 4, .021)
			_tubes(ci, l, .375, 0, 4, 3, .014)
			_box(ci, l, .06, 0, .18, .075, grey)
			_box(ci, l, .09, 0, .08, .06, grey.lightened(.2))
			ci.draw_circle(Vector2(.07, 0) * l, l * .02, Color(.78, .82, .83))
			_box(ci, l, -.07, 0, .06, .05, Color(.22, .24, .26))
			_box(ci, l, -.17, 0, .1, .07, grey)
			ci.draw_circle(Vector2(-.17, 0) * l, l * .014, Color(.78, .82, .83))
			for y: float in [-.04, .04]:
				_box(ci, l, -.02, y, .03, .018, grey.lightened(.25))
				_box(ci, l, -.24, y, .03, .018, grey.lightened(.25))
			_box(ci, l, -.3, 0, .04, .03, grey.lightened(.15))
			_box(ci, l, -.42, 0, .12, .075, Color(.27, .3, .32))
			ci.draw_arc(Vector2(-.42, 0) * l, l * .024, 0, TAU, 20, Color(.9, .92, .9, .7), l * .005)
			_p(ci, l, [-.5, -.044, -.485, -.05, -.485, .05, -.5, .044], tc)
		_:
			_box(ci, l, .33, 0, .045, .03, grey.lightened(.15))
			ci.draw_line(Vector2(.34, 0) * l, Vector2(.4, 0) * l, grey.darkened(.5), l * .009)
			_box(ci, l, .12, 0, .15, .08, grey)
			_box(ci, l, .13, 0, .07, .06, grey.lightened(.2))
			for y: float in [-.05, .05]:   # The big missile boxes beside the bridge.
				_box(ci, l, .17, y, .1, .024, Color(.3, .42, .38))
			ci.draw_circle(Vector2(.1, 0) * l, l * .016, Color(.78, .82, .83))
			_box(ci, l, -.04, 0, .08, .06, Color(.22, .24, .26))
			_box(ci, l, -.18, 0, .1, .07, Color(.3, .33, .35))
			_box(ci, l, -.31, 0, .04, .03, grey.lightened(.15))
			_box(ci, l, -.4, 0, .045, .03, grey.lightened(.15))
			_p(ci, l, [-.5, -.044, -.47, -.054, -.47, .054, -.5, .044], tc)


## l is the length in pixels. A shadow is the same shape in one colour.
static func jet(ci: CanvasItem, type: String, l: float, team: int, flat := Color(0, 0, 0, 0)) -> void:
	var c := {"f14b": Color(.66, .69, .7), "fa18c": Color(.6, .66, .7), "e2c": Color(.78, .8, .8), "su33": Color(.36, .56, .7), "ka31": Color(.55, .62, .64), "tu22m3": Color(.76, .78, .79)}[type] as Color
	var d := c.darkened(.28)
	var tc: Color = TEAM[team]
	var body: Array = []
	var wings: Array = []
	var tail: Array = []
	match type:
		"f14b":
			wings = [.12, 0, .02, -.16, -.14, -.46, -.2, -.46, -.17, -.16, -.22, 0, -.17, .16, -.2, .46, -.14, .46, .02, .16]
			tail = [-.22, 0, -.34, -.24, -.46, -.25, -.4, 0, -.46, .25, -.34, .24]
			body = [.5, 0, .32, -.04, .14, -.06, .1, -.12, -.42, -.12, -.42, -.035, -.3, 0, -.42, .035, -.42, .12, .1, .12, .14, .06, .32, .04]
		"fa18c":
			wings = [.22, -.05, -.02, -.12, -.12, -.36, -.22, -.36, -.22, 0, -.22, .36, -.12, .36, -.02, .12, .22, .05]
			tail = [-.3, 0, -.38, -.22, -.48, -.22, -.44, 0, -.48, .22, -.38, .22]
			body = [.5, 0, .34, -.04, .2, -.05, .0, -.1, -.44, -.08, -.46, 0, -.44, .08, .0, .1, .2, .05, .34, .04]
		"su33":
			wings = [.2, -.05, .06, -.12, -.16, -.4, -.26, -.4, -.24, 0, -.26, .4, -.16, .4, .06, .12, .2, .05]
			tail = [-.28, 0, -.36, -.25, -.47, -.25, -.4, 0, -.47, .25, -.36, .25]
			body = [.5, 0, .34, -.035, .2, -.05, .1, -.12, -.4, -.12, -.4, -.04, -.5, 0, -.4, .04, -.4, .12, .1, .12, .2, .05, .34, .035]
		"e2c":
			wings = [.13, 0, .1, -.5, -.02, -.5, -.06, 0, -.02, .5, .1, .5]
			tail = [-.34, 0, -.36, -.18, -.45, -.18, -.45, .18, -.36, .18]
			body = [.36, 0, .32, -.06, .0, -.07, -.44, -.03, -.44, .03, .0, .07, .32, .06]
		"ka31":
			wings = [.1, -.07, .1, -.16, -.12, -.16, -.12, .16, .1, .16, .1, .07]
			tail = [-.34, 0, -.34, -.16, -.46, -.16, -.46, .16, -.34, .16]
			body = [.32, 0, .24, -.1, -.1, -.1, -.4, -.03, -.4, .03, -.1, .1, .24, .1]
		"tu22m3":
			wings = [.12, -.05, .0, -.16, -.16, -.46, -.23, -.46, -.18, -.1, -.18, .1, -.23, .46, -.16, .46, .0, .16, .12, .05]
			tail = [-.34, 0, -.42, -.2, -.5, -.2, -.46, 0, -.5, .2, -.42, .2]
			body = [.5, 0, .4, -.03, .1, -.045, .06, -.085, -.44, -.07, -.5, 0, -.44, .07, .06, .085, .1, .045, .4, .03]
	if flat.a > 0.0:
		for s: Array in [wings, tail, body]:
			_p(ci, l, s, flat)
		return
	_p(ci, l, tail, d)
	_p(ci, l, wings, d.lightened(.12))
	_p(ci, l, body, c)
	_outline(ci, l, wings, Color(.08, .1, .12, .7), 1.0)
	match type:
		"e2c":
			ci.draw_circle(Vector2(-.05, 0) * l, l * .2, Color(.5, .53, .55))
			ci.draw_circle(Vector2(-.05, 0) * l, l * .17, Color(.88, .9, .9))
			ci.draw_line(Vector2(-.05, -.17) * l, Vector2(-.05, .17) * l, tc, l * .05)
		"ka31":
			ci.draw_arc(Vector2(0, 0), l * .48, 0, TAU, 24, Color(.1, .12, .13, .45), l * .05)
			for i in 3:
				ci.draw_line(Vector2.ZERO, Vector2.from_angle(i * TAU / 3) * l * .5, Color(.1, .12, .13), l * .035)
			ci.draw_circle(Vector2(-.02, 0) * l, l * .07, tc)
		_:
			_p(ci, l, [.34, 0, .26, -.025, .16, -.02, .16, .02, .26, .025], Color(.1, .16, .22))
			for y: float in [-1.0, 1.0]:
				ci.draw_line(Vector2(-.3, y * .09) * l, Vector2(-.44, y * .11) * l, tc, l * .045)
				ci.draw_circle(Vector2(-.1, y * .25) * l, l * .035, tc)
