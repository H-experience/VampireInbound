extends Node
## Sound, music and the settings for both. A salvo may ask for a hundred launches; each sound only plays a few at a time.

const GAP := {"asm": 70, "sam": 60, "pop": 70, "fox": 60, "fox2": 60, "phoenix": 120, "flare": 120, "chaff": 160, "hit": 60, "ciws": 260, "gun": 70, "fireball": 90, "splash": 90, "snap": 110, "jet": 500, "radio": 900, "contact": 400, "ping": 300, "deep": 120, "torp": 200}
const FILE := "user://settings.cfg"
const VOLUME := {"music": 0.45, "sfx": 0.55}      ## What a new player starts with, and what the lab records.
var level := {"music": VOLUME.music, "sfx": VOLUME.sfx, "shake": 0.5,      ## 0 to 1. Half is the normal amount of shaking.
	"names": 0.0, "log_kill": 1.0, "log_damage": 0.0, "log_stop": 0.0, "log_ours": 1.0, "log_theirs": 1.0, "first": 1.0, "window": 1.0}      # Only on or off.
var last := {"side": "usa", "level": "easy"}      ## What was played last. A new player starts with the easy level.
var keep := true           ## Off in the lab and the tests: they must not touch the settings of the player.
var _sounds := {}
var _last := {}
var _pool: Array[AudioStreamPlayer] = []
var _tracks := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: String in ["music", "sfx"]:
		AudioServer.bus_count += 1      # add_bus() would put it before Master in the browser, and nothing is heard.
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	var top := AudioEffectHardLimiter.new()      # Ten explosions at once stay clean.
	top.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, top)
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		for k: String in level:
			level[k] = clampf(float(cfg.get_value("settings", k, level[k])), 0.0, 1.0)
		var side: String = str(cfg.get_value("last", "side", last.side))
		var hard: String = str(cfg.get_value("last", "level", last.level))
		if Data.NATIONS.has(side): last.side = side
		if Admiral.LEVELS.has(hard): last.level = hard
	_apply()
	for n: String in ["asm_1", "asm_2", "asm_3", "sam_1", "sam_2", "sam_3", "pop_1", "pop_2", "pop_3", "hit_1", "hit_2", "hit_3", "sunk",
			"fox_1", "fox_2", "fox_3", "fox2_1", "fox2_2", "phoenix", "flare_1", "flare_2", "chaff_1", "chaff_2", "ciws", "jet", "gun_1", "gun_2", "fireball_1", "fireball_2", "splash_1", "splash_2", "snap_1", "snap_2",
			"ping", "torp", "torpedo", "deep_1", "deep_2", "thunder_1", "thunder_2", "vampire", "contact", "radio", "click", "deny", "buy", "strike", "defcon"]:
		var key := n.get_slice("_", 0)
		if not _sounds.has(key):
			_sounds[key] = []
		_sounds[key].append(load("res://assets/sounds/%s.wav" % n))
	for i in 28:
		var p := AudioStreamPlayer.new()
		p.bus = "sfx"
		add_child(p)
		_pool.append(p)
	for n: String in ["menu", "calm", "hot"]:
		var p := AudioStreamPlayer.new()
		p.bus = "music"
		p.stream = load("res://assets/music/%s.ogg" % n)
		p.stream.loop = true
		p.volume_db = -60.0
		add_child(p)
		_tracks[n] = p


func set_level(key: String, v: float) -> void:
	level[key] = clampf(v, 0.0, 1.0)
	_apply()


func save() -> void:
	if not keep:
		return
	var cfg := ConfigFile.new()
	for k: String in level:
		cfg.set_value("settings", k, level[k])
	for k: String in last: cfg.set_value("last", k, last[k])
	cfg.save(FILE)


func _apply() -> void:
	for bus: String in ["music", "sfx"]:
		var i := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_mute(i, level[bus] <= 0.0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.001, level[bus] * level[bus])) + 3.0)


## The theme of the main menu.
func menu_music() -> void:
	_tracks.calm.stop()
	_tracks.hot.stop()
	if not _tracks.menu.playing:
		_tracks.menu.volume_db = 0.0
		_tracks.menu.play()


## Two layers that run in step: the quiet one always, the hot one on top when there is fighting.
func battle(mood: float) -> void:
	if not _tracks.calm.playing:
		_tracks.menu.stop()
		_tracks.calm.play()
		_tracks.hot.play()
	_tracks.calm.volume_db = -2.0 * mood
	_tracks.hot.volume_db = linear_to_db(maxf(0.001, mood))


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
