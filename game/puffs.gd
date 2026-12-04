class_name Puffs
extends MultiMeshInstance2D
## Thousands of particles in one draw call. Adding one is cheap and nothing is updated afterwards.

enum { SMOKE, FIRE, RING, GLOW }
const PLUME := 0.3             ## Smoke that the wind takes along.
const WRAP := 32.0
const LONGEST := 14.0

var cap: int
var now := 0.0
var _head := 0
var _tail := 0
var _used := 0
var _born := PackedFloat32Array()


func setup(capacity: int, additive := false) -> Puffs:
	cap = capacity
	_born.resize(cap)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	multimesh.mesh = q
	multimesh.instance_count = cap
	for i in cap:
		multimesh.set_instance_color(i, Color(0, 0, 0, 0))
	material = ShaderMaterial.new()
	material.shader = preload("res://shaders/puff_add.gdshader") if additive else preload("res://shaders/puff_mix.gdshader")
	# The whole sea is always drawn, whatever the culling thinks.
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, Rect2(-1e5, -1e5, 2e5, 2e5))
	return self


func add(pos: Vector2, size: float, life: float, kind: float, tint: Color, stretch := Vector2.ONE, rot := 0.0) -> void:
	var i := _head
	_head = (_head + 1) % cap
	if _used == cap:
		_tail = (_tail + 1) % cap
	else:
		_used += 1
	_born[i] = now
	multimesh.set_instance_transform_2d(i, Transform2D(rot, stretch * size, 0.0, pos))
	multimesh.set_instance_color(i, tint)
	multimesh.set_instance_custom_data(i, Color(fmod(now, WRAP), minf(life, LONGEST), kind, randf()))


func advance(t: float) -> void:
	now = t
	material.set_shader_parameter("now", fmod(now, WRAP))
	while _used > 0 and now - _born[_tail] > LONGEST:
		multimesh.set_instance_color(_tail, Color(0, 0, 0, 0))
		_tail = (_tail + 1) % cap
		_used -= 1
