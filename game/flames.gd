class_name Flames
extends MultiMeshInstance2D
## A layer of things that burn and shine in one draw call. They are put down anew for every frame, so they can go wherever they like.

enum { FIRE, SMALL, GLOW, SHEEN, SHARD, CHAFF, BURNER, VAPOUR, HOSE }      ## As in shaders/flames.gdshader.
const SIZE := 16               ## Numbers for each.

var n := 0                     ## How many there are so far.
var _cap := 0
var _buf := PackedFloat32Array()
var _drawn := -1


func setup(shader: Shader, capacity := 128) -> Flames:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	multimesh.mesh = q
	material = ShaderMaterial.new()
	material.shader = shader
	_room(capacity)
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, Rect2(-1e5, -1e5, 2e5, 2e5))
	return self


func _room(c: int) -> void:
	_cap = c
	_buf.resize(c * SIZE)
	multimesh.instance_count = c
	_drawn = -1


func clear() -> void:
	n = 0


## x and y: half of what the shader draws reaches this far to each side, so they are whole widths and heights. more: see the shader.
func put(kind: float, p: Vector2, x: Vector2, y: Vector2, c: Color, strength: float, seed_: float, more := 0.0) -> void:
	if n == _cap: _room(_cap * 2)
	var i := n * SIZE
	n += 1
	_buf[i] = x.x
	_buf[i + 1] = y.x
	_buf[i + 3] = p.x
	_buf[i + 4] = x.y
	_buf[i + 5] = y.y
	_buf[i + 7] = p.y
	_buf[i + 8] = c.r
	_buf[i + 9] = c.g
	_buf[i + 10] = c.b
	_buf[i + 11] = c.a
	_buf[i + 12] = kind
	_buf[i + 13] = strength
	_buf[i + 14] = seed_
	_buf[i + 15] = more


## A fire that stands on p. fps: how fast its film runs.
func fire(kind: int, p: Vector2, size: float, hot: float, seed_: float, a := 1.0, fps := 20.0) -> void:
	put(kind, p, Vector2(size, 0), Vector2(0, size), Color(1, 1, 1, a), hot, seed_, fps)


func glow(p: Vector2, r: float, c: Color, wavers := 0.3, seed_ := 0.0, core := 0.0) -> void:
	put(GLOW, p, Vector2(r * 2.0, 0), Vector2(0, r * 2.0), c, wavers, seed_, core)


func flush() -> void:
	if n > 0: multimesh.buffer = _buf
	if n != _drawn:
		multimesh.visible_instance_count = n
		visible = n > 0
		_drawn = n
