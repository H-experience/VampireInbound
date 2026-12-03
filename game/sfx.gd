extends Node
## Shared pool of sound players. A salvo may ask for a hundred launches; each sound only plays a few at a time.

const GAP := {"asm": 70, "sam": 60, "pop": 70, "fox": 60, "fox2": 60, "phoenix": 120, "flare": 120, "chaff": 160, "hit": 60, "ciws": 260, "gun": 120, "jet": 500, "radio": 900, "contact": 400}
var _sounds := {}
var _last := {}
var _pool: Array[AudioStreamPlayer] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n: String in ["asm_1", "asm_2", "asm_3", "sam_1", "sam_2", "sam_3", "pop_1", "pop_2", "pop_3", "hit_1", "hit_2", "hit_3", "sunk",
			"fox_1", "fox_2", "fox_3", "fox2_1", "fox2_2", "phoenix", "flare_1", "flare_2", "chaff_1", "chaff_2", "ciws", "jet", "gun", "vampire", "contact", "radio", "click", "deny", "buy", "strike", "defcon"]:
		var key := n.get_slice("_", 0)
		if not _sounds.has(key):
			_sounds[key] = []
		_sounds[key].append(load("res://assets/sounds/%s.wav" % n))
	for i in 28:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)


func play(key: String, volume := 0.0, pitch := 0.08) -> void:
	var t := Time.get_ticks_msec()
	if volume < -34.0 or t - _last.get(key, -9999) < GAP.get(key, 20):
		return
	for p in _pool:
		if not p.playing:
			_last[key] = t
			p.stream = _sounds[key].pick_random()
			p.volume_db = volume
			p.pitch_scale = randf_range(1.0 - pitch, 1.0 + pitch) if pitch > 0.0 else 1.0
			p.play()
			return
