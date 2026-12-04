class_name Peek
extends TextureRect
## A small window that shows the action while the admiral looks somewhere else. A click goes there.
## It is a second camera in the same sea, so it costs little more than its pixels. Sfx.level.window turns it off.

const SIZE := Vector2i(496, 279)
const AT := Vector2(10, 10)
const ENOUGH := 44.0           ## How good it has to be to open. See Director.shots().

var b: Battle
var shot := {}
var rect := Rect2()            ## What it shows of the sea, for those who only draw what is in sight.
var _view := SubViewport.new()
var _cam := Camera2D.new()
var _look := 0.0
var _low := 0.0
var _open := 0.0


func _init(battle: Battle) -> void:
	b = battle
	position = AT
	size = SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	_view.size = SIZE
	_view.canvas_cull_mask = 1
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.add_child(_cam)
	add_child(_view)
	for n: CanvasItem in [b.over, b.ground, b.zones]: n.visibility_layer = 2      # What is written on the map belongs to the large picture.


func _ready() -> void:
	_view.world_2d = get_viewport().world_2d
	_cam.make_current()
	texture = _view.get_texture()


func step(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.25
		_choose()
	_open = move_toward(_open, float(not shot.is_empty()), delta * 5.0)
	visible = _open > 0.0
	modulate.a = _open
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	if not visible:
		rect = Rect2()
		return
	if shot:
		var z: Vector2 = Vector2.ONE * shot.zoom * 0.55
		if _cam.position.distance_to(shot.p) > 900.0 or _open < 0.1:
			_cam.position = shot.p
			_cam.zoom = z
		_cam.position = _cam.position.lerp(shot.p, 1.0 - exp(-delta * 2.5))
		_cam.zoom = _cam.zoom.lerp(z, 1.0 - exp(-delta * 1.2))
	rect = Rect2(_cam.position - Vector2(SIZE) / _cam.zoom.x / 2.0, Vector2(SIZE) / _cam.zoom.x).grow(150)


func _choose() -> void:
	if Sfx.level.window <= 0.0 or b.director.on or b.hud.menu or b.hud.over >= 0.0:
		shot = {}
		return
	var best := {}
	var same := {}
	for s in b.director.shots():
		if b.cam.zoom.x > 0.42 and b.in_view(s.p): continue      # It is right there.
		if shot and s.key == shot.key: same = s
		if best.is_empty() or s.score > best.score: best = s
	if same and (best.score < same.score * 1.6 or same.score > 70.0): best = same
	if best and (best.score >= ENOUGH or same and best.key == same.key and best.score > 16.0):
		shot = best
		_low = 0.0
		return
	_low += 0.25
	if _low > 1.5: shot = {}


func go() -> void:
	if shot.is_empty(): return
	b.cam.zoom = Vector2.ONE * maxf(b.cam.zoom.x, 0.9)
	b.look_at_map(shot.p)


func close() -> void:
	Sfx.set_level("window", 0.0)
	Sfx.save()
	b.say("The action window is off. The menu brings it back.")
	shot = {}


## The frame, drawn by the Hud so that clicks and labels know about it.
func frame(h: Hud) -> void:
	if not visible or shot.is_empty(): return
	var r := Rect2(AT, SIZE)
	h._cover.append(r)
	h._hot.append([r, go, Callable(), "Click: look there"])
	var strip := Rect2(r.position + Vector2(0, r.size.y - 30), Vector2(r.size.x, 30))
	h.draw_rect(strip, Color(0.02, 0.05, 0.06, 0.72))
	h.txt(strip.position + Vector2(10, 21), shot.text, 17, Color.WHITE, Hud.BOLD)
	h.draw_rect(r, Color(0.35, 0.6, 0.62), false, 2.0)
	var off := Rect2(r.end.x - 28, r.position.y + 5, 23, 23)
	h.button("peek", off, Color(0.5, 0.7, 0.75), false, true, close, Callable(), "No more action window. The menu brings it back.")
	h.txt(off.position + Vector2(0, 17), "X", Hud.LOW, Hud.INK, Hud.BOLD, 1, 23)
