class_name Zones
extends Node2D
## The sea zones on the map. Each is drawn when something about it changes and then only turned: a ring has many pieces.

const DASHES := 48
const R := Sim.ZONE_R * Battle.K

var b: Battle
var _all: Array[Zone] = []


class Zone extends Node2D:
	var ring := Node2D.new()      ## Below the text.
	var was: Array = []           ## What it looked like when it was drawn.


func _init(battle: Battle) -> void:
	b = battle


func step() -> void:
	while _all.size() < b.sim.zones.size():
		var o := Zone.new()
		o.draw.connect(_draw_zone.bind(_all.size()))
		o.ring.draw.connect(_draw_ring.bind(_all.size()))
		o.ring.show_behind_parent = true
		o.use_parent_material = true
		o.ring.use_parent_material = true
		o.add_child(o.ring)
		add_child(o)
		_all.append(o)
	for i in _all.size():
		var o := _all[i]
		o.visible = i < b.sim.zones.size()
		if not o.visible:
			continue
		var z: Dictionary = b.sim.zones[i]
		o.position = b.pos(z.x, z.y)
		o.ring.rotation = b.now * 0.02
		var new := [z.owner, z.by, z.t, b.cam.zoom.x]
		if new != o.was:
			o.was = new
			o.queue_redraw()
			o.ring.queue_redraw()


func _colour(z: Dictionary) -> Color:
	return Color(0.7, 0.8, 0.8) if z.owner < 0 else Art.paint(z.owner)


func _draw_zone(i: int) -> void:
	var z: Dictionary = b.sim.zones[i]
	if z.t > 0 and z.by >= 0:
		_all[i].draw_arc(Vector2.ZERO, R * 0.94, -PI / 2, -PI / 2 + TAU * z.t / 8.0, 48, Color(Art.paint(z.by), 0.9), 6.0 / b.cam.zoom.x)
	b._text(_all[i], Vector2.ZERO, "SEA ZONE" if z.owner < 0 else ("SECURED" if z.owner == b.me.team else "ENEMY HELD"), 22, Color(_colour(z), 0.5))


## The dashes are one shape, and each has three straight pieces.
func _draw_ring(i: int) -> void:
	var c := _colour(b.sim.zones[i])
	var ring := _all[i].ring
	ring.draw_circle(Vector2.ZERO, R, Color(c, 0.045))
	var half := 1.25 / b.cam.zoom.x
	var step_ := 0.55 * TAU / DASHES / 3.0
	var pts := PackedVector2Array()
	var order := PackedInt32Array()
	for k in DASHES:
		for j in 4:
			var a := k * TAU / DASHES + j * step_
			var out := Vector2.from_angle(a + step_ * [0.5, 0.0, 0.0, -0.5][j]) * half
			pts.append(Vector2.from_angle(a) * R + out)
			pts.append(Vector2.from_angle(a) * R - out)
			if j < 3:
				var n := pts.size()
				order.append_array([n - 2, n - 1, n, n - 1, n, n + 1])
	RenderingServer.canvas_item_add_triangle_array(ring.get_canvas_item(), order, pts, [Color(c, 0.55)])
