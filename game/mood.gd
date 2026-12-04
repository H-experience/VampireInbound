class_name Mood
extends Node2D
## The time of day and the weather of a battle. Only light: it changes nothing anybody can do or see on radar.
## Everything lit by the sky is tinted. Fire, flashes and whatever is written on the map keep their brightness.

## light: what the sky gives. glint: the sun or the moon on the waves. rough: white horses and steeper waves, 0 to 1.
## cloud: how dense and which colour. lamps: lights on ships and aircraft. often: of a hundred battles.
const ALL := {
	"day": {"name": "Day", "light": Color(1, 1, 1), "glint": Color(0, 0, 0), "rough": 0.0, "cloud": [1.0, Color(1, 1, 1)], "lamps": 0.0, "often": 34},
	"dawn": {"name": "Dawn", "light": Color(1.0, 0.86, 0.8), "glint": Color(0.75, 0.4, 0.2), "rough": 0.0, "cloud": [1.1, Color(1.15, 0.88, 0.78)], "lamps": 0.25, "often": 18},
	"dusk": {"name": "Dusk", "light": Color(0.86, 0.66, 0.72), "glint": Color(0.75, 0.25, 0.14), "rough": 0.1, "cloud": [1.1, Color(1.05, 0.66, 0.62)], "lamps": 0.6, "often": 16},
	"night": {"name": "Night", "light": Color(0.56, 0.64, 0.86), "glint": Color(0.2, 0.27, 0.36), "rough": 0.0, "cloud": [0.7, Color(0.5, 0.58, 0.75)], "lamps": 1.0, "often": 16},
	"storm": {"name": "Storm", "light": Color(0.74, 0.8, 0.82), "glint": Color(0, 0, 0), "rough": 1.0, "cloud": [1.9, Color(0.62, 0.68, 0.72)], "lamps": 0.5, "often": 16},
}

var b: Battle
var kind := "day"
var now: Dictionary
var _rain: ColorRect
var _bolt := 8.0                 ## Seconds to the next lightning.
var _flare := 0.0
var _tint := CanvasModulate.new()


static func pick(seed_: int) -> String:
	var n := posmod(hash([seed_, "sky"]), 100)
	for k: String in ALL:
		n -= int(ALL[k].often)
		if n < 0: return k
	return "day"


func setup(battle: Battle, kind_: String) -> Mood:
	b = battle
	kind = kind_
	now = ALL[kind]
	var plain := CanvasItemMaterial.new()
	plain.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = plain
	z_index = 0
	for n: CanvasItem in [b.over, b.ground, b.zones]: n.material = plain
	for c in b.zones.find_children("*", "CanvasItem", true, false): c.use_parent_material = true
	add_child(_tint)
	_tint.color = now.light
	b.smoke.material.set_shader_parameter("light", now.light)
	b.foam.material.set_shader_parameter("light", now.light)
	b.water.material.set_shader_parameter("glint", now.glint)
	b.water.material.set_shader_parameter("rough", now.rough)
	b.clouds.material.set_shader_parameter("thick", now.cloud[0])
	b.clouds.material.set_shader_parameter("tone", now.cloud[1])
	if kind == "storm":
		_rain = ColorRect.new()
		_rain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_rain.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rain.material = ShaderMaterial.new()
		_rain.material.shader = preload("res://shaders/rain.gdshader")
		b.screen.add_sibling(_rain)
		var hiss := AudioStreamPlayer.new()
		hiss.bus = "sfx"
		hiss.stream = preload("res://assets/sounds/rain.wav").duplicate()
		hiss.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		hiss.stream.loop_end = int(hiss.stream.get_length() * hiss.stream.mix_rate)
		hiss.volume_db = -25.0
		add_child(hiss)
		hiss.play()
	return self


func step(delta: float) -> void:
	if _rain:
		_rain.material.set_shader_parameter("now", b.now)
		_rain.material.set_shader_parameter("eye", b.cam.get_screen_center_position())
		_rain.material.set_shader_parameter("zoom", b.cam.zoom.x)
		_rain.material.set_shader_parameter("size", _rain.size)
		_bolt -= delta
		if _bolt < 0.0:
			_bolt = randf_range(9.0, 26.0)
			_flare = 1.0
			var t := create_tween()
			t.tween_callback(Sfx.play.bind("thunder", randf_range(-13.0, -7.0))).set_delay(randf_range(0.7, 2.6))
		_flare = maxf(0.0, _flare - delta * 2.2)
		var f := _flare * (0.6 + 0.4 * sin(_flare * 40.0))
		_tint.color = (now.light as Color).lerp(Color(1.35, 1.42, 1.55), f * 0.5)
	if now.lamps > 0.0: queue_redraw()


## Ships show a lamp at the mast and at the stern, carriers the edges of their deck; aircraft red, green and a white flash.
func _draw() -> void:
	var far := 1.0 / maxf(0.45, b.cam.zoom.x)
	var a: float = now.lamps
	if b.cam.zoom.x >= 0.3:
		for v: ShipView in b.ship_views.values():
			if v.dying >= 0.0 or v.shown < 0.5 or v.s.hull.works("power") == 0 or v.s.team != b.me.team and v.s.hull.burning() > 3: continue
			var c := Color(1.0, 0.86, 0.6, a * v.shown)
			if v.s.slot < 0:
				for i in 13:
					for side: float in [-1.0, 1.0]:
						_lamp(v.position + v.along(0.44 - i * 0.073, side * (0.085 if i > 3 else 0.07)), 2.0, c if (i + int(b.now * 6.0)) % 13 else Color(1, 1, 1, a))
			else:
				_lamp(v.position + v.along(-0.46, 0.0), 2.2 * far, c)
				_lamp(v.position + v.along(0.08, 0.0) - Vector2(0, 12), 2.2 * far, Color(1, 1, 1, a * v.shown))
	for p in b.sim.planes:
		var l: Array = b.jet_looks.get(p.id, [])
		if not p.alive or l.is_empty() or l[2] <= 0.4 or p.st < Sim.P.AIR or p.st > Sim.P.HOME: continue
		var q := b._jet_at(p, l)
		var w := Vector2.from_angle(l[0]).orthogonal() * b._jet_size(p, l) * 0.34 * absf(cos(deg_to_rad(l[1])))
		_lamp(q - w, 1.7 * far, Color(1.0, 0.2, 0.15, a * l[2]))
		_lamp(q + w, 1.7 * far, Color(0.2, 1.0, 0.4, a * l[2]))
		if fmod(b.now + p.id * 0.37, 1.3) < 0.07: _lamp(q, 3.0 * far, Color(1, 1, 1, l[2]))


func _lamp(p: Vector2, r: float, c: Color) -> void:
	draw_circle(p, r * 3.2, Color(c, c.a * 0.16))
	draw_circle(p, r, c)
