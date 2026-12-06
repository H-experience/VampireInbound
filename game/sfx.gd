extends Node
## Sound, music and the settings for both.
##
## play() is for the interface: always in the middle, always heard. at() is for whatever happens at a place on the map:
## the further away it is, the quieter, duller and later it arrives, and the height of the camera counts as well.
## A hundred things may happen at once, so every kind has a rank and a limit. The big ones push the small ones down.
## Nothing here needs effects on a bus: the browser has none. Far sounds are files of their own, loudness is set for each voice.

const TOP := 3             ## The rank of what ends a ship. 2 are hits, 1 is what the player should notice, 0 is everything else.
const MUSIC := 4
## How many variations there are, how many of them from far away, its rank, how many play at once, and how many milliseconds lie between two.
const KINDS := {
	"magazine": [2, 2, 3, 2, 500], "sunk": [2, 1, 3, 2, 400], "keel": [2, 2, 2, 2, 250], "rip": [2, 1, 2, 2, 900],
	"granit": [3, 2, 2, 4, 110], "moskit": [3, 2, 2, 4, 100], "hit": [4, 3, 2, 4, 90], "slam": [2, 1, 2, 2, 300],
	"second": [3, 2, 1, 3, 160], "cook": [3, 1, 1, 2, 900], "fuel": [2, 1, 1, 2, 350], "fireball": [3, 2, 1, 3, 110], "deep": [3, 2, 1, 3, 140],
	"groan": [4, 0, 1, 2, 2200], "snap": [3, 0, 0, 3, 130], "splash": [3, 1, 0, 3, 110], "blow": [1, 0, 1, 2, 500],
	"monster": [2, 1, 1, 3, 190], "roar": [2, 1, 1, 3, 160], "asm": [2, 1, 1, 3, 130], "sam": [3, 2, 0, 3, 110], "cold": [2, 1, 0, 3, 130], "rail": [2, 1, 0, 3, 110],
	"pop": [4, 3, 0, 4, 75], "gun": [3, 2, 0, 3, 90], "ciws": [2, 1, 0, 3, 420], "ak": [2, 1, 0, 3, 420], "m61": [1, 0, 0, 2, 300], "gsh": [1, 0, 0, 2, 300],
	"fox": [3, 0, 0, 3, 90], "fox2": [2, 0, 0, 3, 90], "phoenix": [2, 0, 0, 3, 140], "flare": [2, 0, 0, 2, 180], "chaff": [2, 0, 0, 2, 220], "torp": [1, 0, 1, 2, 250],
	"jet": [3, 0, 0, 2, 1600], "scream": [3, 1, 1, 3, 240], "whistle": [2, 0, 0, 2, 600], "cat": [1, 0, 0, 2, 1700], "ski": [1, 0, 0, 2, 1700], "trap": [2, 0, 0, 2, 1500],
	"bell_usa": [1, 0, 1, 1, 9000], "bell_rus": [1, 0, 1, 1, 9000], "thunder": [3, 0, 1, 2, 900], "ping": [1, 0, 0, 2, 300],
	"radio": [3, 0, 9, 1, 900], "contact": [1, 0, 9, 1, 400], "vampire": [1, 0, 9, 1, 900], "torpedo": [1, 0, 9, 1, 900],
	"click": [1, 0, 9, 2, 20], "deny": [1, 0, 9, 1, 20], "buy": [1, 0, 9, 1, 20], "strike": [1, 0, 9, 1, 20], "defcon": [1, 0, 9, 1, 20],
}
const DRONES := ["sea", "wind", "gale", "rain", "fire", "rotor"]      ## Without end.
## What a weapon sounds like when it leaves the ship, and when it arrives.
const LAUNCH := {"harpoon": "asm", "moskit": "roar", "kh22": "roar", "granit": "monster", "bazalt": "monster",
	"sm2": "sam", "asroc": "sam", "s300f": "cold", "kinzhal": "cold", "rpk6": "cold", "uragan": "rail", "sparrow": "rail", "phoenix": "phoenix"}
const BLARE := {"monster": 1.5, "roar": 0.5, "asm": -3.0}      ## How loud the ones against ships are.
const IMPACT := {"moskit": "moskit", "granit": "granit", "kh22": "granit", "bazalt": "granit"}
## By rank of what comes: how many dB it takes from the ranks below, from the music, and for how many seconds.
const DUCK := [[[], 0.0, 0.0], [[2.0], 0.0, 0.1], [[7.0, 3.0], 1.5, 0.3], [[17.0, 12.0, 7.0], 8.0, 1.3]]

## By rank: how many dB a kind loses with each time, how many at most, and how far one that still plays steps back for the next.
const TIRED := [[1.5, 7.0, 4.0], [0.8, 4.0, 3.0], [0.7, 2.5, 2.0], [0.0, 0.0, 0.0], [], [], [], [], [], [0.0, 0.0, 0.0]]

const NEAR := 900.0        ## Pixels. Up to here everything is at its full strength; the camera is that high at a zoom of 1.
const FILE := "user://settings.cfg"
const VOLUME := {"music": 0.45, "sfx": 0.55}      ## What a new player starts with, and what the lab records.
var level := {"music": VOLUME.music, "sfx": VOLUME.sfx, "shake": 0.5,      ## 0 to 1. Half is the normal amount of shaking.
	"names": 1.0, "log_kill": 1.0, "log_damage": 0.0, "log_stop": 0.0, "log_ours": 1.0, "log_theirs": 1.0, "first": 1.0, "window": 1.0, "seek": 0.0}      # Only on or off.
const SETTINGS := 2        ## Version of the saved settings. 2: nameplates are on by default, also for those who saved before.
var last := {"side": "usa", "level": "easy"}      ## What was played last. A new player starts with the easy level.
var start := {"scouts": 2, "strike": 0, "hunt": false}      ## How the own fleet starts a battle, see Battle.opening().
const MOST := {"scouts": 8, "strike": 12}
var keep := true           ## Off in the lab and the tests: they must not touch the settings of the player.
var voices: Array[Voice] = []
var _sounds := {}          ## Both "hit" and "far_hit".
var _last := {}            ## When a kind was started, and how loud.
var _tired := {}
var _was := {}             ## Which variation was the last.
var _pool: Array[AudioStreamPlayer] = []      ## For the interface.
var _drones := {}          ## name: [player, how loud now, how loud it should be, seconds since somebody wanted it, pan]
var _tracks := {}
var _now := 0.0            ## Seconds, also right while a movie is recorded.
var _ear := Vector2.ZERO   ## Where the camera looks,
var _high := NEAR          ## how high it is,
var _half := 960.0         ## and how many pixels it sees to each side.
var _rate := 1.0           ## How fast the battle runs. Zero while it is paused.
var _deaf := 99.0          ## Seconds since the last word from a battle.
var _open := 1.0           ## The battle fades out when it is paused.
var _bend := 1.0           ## Slow motion is lower.
var _low := [0.0, 0.0, 0.0, 0.0, 0.0]      ## How many dB each rank is pushed down, the last one is the music.
var _push := [0.0, 0.0, 0.0, 0.0, 0.0]     ## Where that is going,
var _hold := [0.0, 0.0, 0.0, 0.0, 0.0]     ## and how long it stays.
var _room := 0.0           ## The same for the sum of everything, so it never gets close to clipping.
var _loud := 0.0           ## What the slider does to all of them, in dB.
var _todo: Array = []      ## The browser turns sounds into samples when they are first played. Done bit by bit instead.


## One sound in the battle.
class Voice:
	var p := AudioStreamPlayer2D.new()
	var key := ""
	var busy := false
	var halted := false
	var wait := 0.0        ## Seconds until it gets here.
	var age := 0.0
	var long := 0.0
	var rank := 0
	var db := 0.0
	var pitch := 1.0
	var pan := 0.0
	var below := 0.0       ## How many dB it has made room for newer ones of its kind,
	var sink := 0.0        ## and how many it shall.

	## How much would be missed without it.
	func worth() -> float:
		return rank * 11.0 + db - sink - 16.0 * age / long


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
		if Data.NATIONS.has(side) or side == "random": last.side = side
		if Admiral.LEVELS.has(hard): last.level = hard
		if int(cfg.get_value("settings", "version", 1)) < 2: level.names = 1.0
		for k: String in MOST: start[k] = clampi(int(cfg.get_value("start", k, start[k])), 0, MOST[k])
		start.hunt = bool(cfg.get_value("start", "hunt", false))
	_apply()
	for key: String in KINDS:
		_sounds[key] = _load(key, KINDS[key][0])
		if KINDS[key][1]: _sounds["far_" + key] = _load("far_" + key, KINDS[key][1])
	var ear := AudioListener2D.new()      # The voices stand around it, from left to right on the screen.
	add_child(ear)
	ear.make_current()
	for i in 24:
		var v := Voice.new()
		_place(v.p)
		voices.append(v)
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "sfx"
		add_child(p)
		_pool.append(p)
	for n: String in DRONES:
		var p := AudioStreamPlayer2D.new()
		p.stream = load("res://assets/sounds/%s.wav" % n)
		_place(p)
		_drones[n] = [p, 0.0, 0.0, 99.0, 0.0]
	for n: String in ["menu", "calm", "hot"]:
		var p := AudioStreamPlayer.new()
		p.bus = "music"
		p.stream = load("res://assets/music/%s.ogg" % n)
		p.stream.loop = true
		p.volume_db = -60.0
		add_child(p)
		_tracks[n] = p
	if OS.has_feature("web"):
		for a: Array in _sounds.values(): _todo.append_array(a)


func _load(key: String, n: int) -> Array:
	return range(1, n + 1).map(func(i: int) -> AudioStream: return load("res://assets/sounds/%s%s.wav" % [key, "_%d" % i if KINDS[key.trim_prefix("far_")][0] > 1 else ""]))


func _place(p: AudioStreamPlayer2D) -> void:
	p.bus = "sfx"
	p.max_distance = 1e6
	p.attenuation = 0.0      # How loud they are is worked out here.
	p.panning_strength = 2.0
	p.area_mask = 0
	add_child(p)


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
	for k: String in start: cfg.set_value("start", k, start[k])
	cfg.set_value("settings", "version", SETTINGS)
	cfg.save(FILE)


func _apply() -> void:
	for bus: String in ["music", "sfx"]:
		var i := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_mute(i, level[bus] <= 0.0)
		_loud = linear_to_db(maxf(0.001, level[bus] * level[bus])) + 3.0      # The last one is sfx.
		AudioServer.set_bus_volume_db(i, _loud)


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
	_tracks.calm.volume_db = -2.0 * mood - _low[MUSIC]
	_tracks.hot.volume_db = linear_to_db(maxf(0.001, mood)) - _low[MUSIC]


# ---------------------------------------------------------------- what there is to hear

## The interface, and what has no place.
func play(key: String, volume := 0.0, pitch := 0.08) -> void:
	if KINDS[key][2] < 9 and _deaf < 0.3 and _rate > 0.0:
		_start(key, "", volume, 0.0, 0.0, pitch)
		return
	if volume < -34.0 or _now - _last.get(key, [-9.0])[0] < KINDS[key][4] * 0.001:
		return
	for p in _pool:
		if not p.playing:
			_last[key] = [_now, volume]
			p.stream = _pick(key)
			p.volume_db = volume
			p.pitch_scale = randf_range(1.0 - pitch, 1.0 + pitch) if pitch > 0.0 else 1.0
			p.play()
			return


## Once a frame, from the battle: where the camera looks, its zoom, how much it sees, and how fast time goes.
func hear(from: Vector2, zoom: float, view: Vector2, rate: float) -> void:
	_ear = from
	_high = NEAR / zoom
	_half = view.x / zoom * 0.5
	_rate = rate
	_deaf = 0.0


## How far away a place on the map is for the ear, in pixels.
func far(p: Vector2) -> float:
	return Vector2(p.distance_to(_ear), _high).length()


## How much quieter it is from there, in dB. The big ones carry further. What is not on the screen matters less.
func fade(p: Vector2, rank := 1) -> float:
	return [-5.5, -4.2, -2.8, -2.2][rank] * maxf(0.0, log(far(p) / NEAR) / log(2.0)) - 11.0 * maxf(0.0, p.distance_to(_ear) / _half - 0.85)


## Something happens at a place on the map.
func at(key: String, p: Vector2, volume := 0.0) -> void:
	if _deaf > 0.3:
		return
	var d := far(p)
	var db := volume + fade(p, KINDS[key][2])
	var pan := clampf((p.x - _ear.x) / _half, -1.0, 1.0) * 0.42
	var late := clampf((d - NEAR) / 9000.0, 0.0, 0.5) / maxf(1.0, _rate)
	# From near the file with the crack, from afar the dull one. Big ones are a mixture of both on the way.
	var dull := smoothstep(1300.0, 3300.0, d) if KINDS[key][1] else 0.0
	if KINDS[key][2] < 2: dull = float(dull > 0.5)
	if dull <= 0.0: _start(key, "", db, pan, late)
	elif dull >= 1.0: _start(key, "far_", db, pan, late)
	elif _start(key, "", db + linear_to_db(sqrt(1.0 - dull)), pan, late): _start(key, "far_", db + linear_to_db(sqrt(dull)), pan, late, 0.06, true)


## A sound without end: fire, wind, rotors. Has to be asked for again and again, else it fades away.
func drone(key: String, volume: float, pan := 0.0) -> void:
	var d: Array = _drones[key]
	d[2] = db_to_linear(volume) if volume > -45.0 else 0.0
	d[3] = 0.0
	d[4] = clampf(pan, -1.0, 1.0) * 0.42


func _pick(file: String) -> AudioStream:
	var n: int = _sounds[file].size()
	_was[file] = (int(_was.get(file, 0)) + (randi_range(1, n - 1) if n > 1 else 0)) % n
	return _sounds[file][_was[file]]


## also: the second half of a sound that was let in already.
func _start(key: String, how: String, db: float, pan: float, late: float, pitch := 0.06, also := false) -> bool:
	if db < -30.0:
		return false
	var kind: Array = KINDS[key]
	var rank: int = kind[2]
	var rush := clampf(_rate, 1.0, 4.0)      # A battle at four times the speed has four times as much to hear. It is not four times as loud.
	if not also:
		var was: Array = _last.get(key, [-99.0, 0.0])
		# The first missile of a salvo is an event, the tenth is not: whatever repeats itself becomes quieter, until it was silent for a while.
		var tired: float = maxf(0.0, _tired.get(key, 0.0) - (_now - was[0]) * 2.2)
		db -= tired
		if _now - was[0] < kind[4] * 0.001 * rush and db < was[1] + 5.0: return false      # What is much nearer still gets through.
		var same := voices.filter(func(v: Voice) -> bool: return v.busy and v.key == key)
		if same.size() >= maxi(1, roundi(kind[3] * (1.0 if rush < 3.0 else 0.6))):
			same.sort_custom(func(a: Voice, b: Voice) -> bool: return a.worth() < b.worth())
			if same[0].worth() > rank * 11.0 + db - 1.0: return false
			_free(same[0])
		for o: Voice in same: o.sink += TIRED[rank][2]      # And every new one stands out from those that still play.
		_last[key] = [_now, db]
		_tired[key] = minf(tired + TIRED[rank][0], TIRED[rank][1])
	var v: Voice
	for o in voices:
		if not o.busy:
			v = o
			break
		if not v or o.worth() < v.worth(): v = o
	if v.busy:
		if v.worth() > rank * 11.0 + db - 2.0: return false
		_free(v)
	if rank == TOP: late = maxf(late, 0.14 / rush)      # Everything else holds its breath for a moment.
	v.busy = true
	v.key = key
	v.wait = maxf(late, 0.0001)      # Plays with the next frame.
	v.age = 0.0
	v.below = 0.0
	v.sink = 0.0
	v.rank = rank
	v.db = db - (1.2 * (rush - 1.0) if rank == 0 else 0.0)
	v.pan = pan
	v.pitch = randf_range(1.0 - pitch, 1.0 + pitch) if pitch > 0.0 else 1.0
	v.p.stream = _pick(how + key)
	v.long = maxf(0.1, v.p.stream.get_length())
	if rank > 0 and not also:
		var much := clampf(1.0 + (db + 2.0) / 16.0, 0.0, 1.0)      # Far away it does not push anything aside.
		var duck: Array = DUCK[rank]
		for i: int in duck[0].size(): _duck(i, duck[0][i] * much, duck[2] + late)
		_duck(MUSIC, duck[1] * much, duck[2] + late)
	return true


func _duck(i: int, db: float, long: float) -> void:
	if db < _push[i]: return
	_push[i] = db
	_hold[i] = long


func _process(delta: float) -> void:
	var dt := delta / maxf(0.01, Engine.time_scale)
	_now += dt
	_deaf += dt
	if _todo: AudioServer.register_stream_as_sample(_todo.pop_back())
	var gone := _deaf > 0.3
	_open = move_toward(_open, 0.0 if gone or _rate <= 0.0 else 1.0, dt * (1.5 if gone else 7.0))
	_bend = lerpf(_bend, 0.62 if _rate > 0.0 and _rate < 0.9 else 1.0, 1.0 - exp(-dt * 5.0))
	for i in _low.size():
		_hold[i] -= dt
		if _hold[i] < 0.0: _push[i] = maxf(0.0, _push[i] - 11.0 * dt)
		_low[i] = move_toward(_low[i], _push[i], dt * 130.0)
	var sum := 0.0
	for v in voices:
		if v.busy and v.wait <= 0.0: sum += pow(db_to_linear(v.db - v.below - _low[v.rank]) * (0.15 + 0.85 * exp(-v.age / (0.16 * v.long))), 2.0)
	var over := maxf(0.0, linear_to_db(sqrt(sum) + 1e-5) + _loud + 1.5)
	_room = over if over > _room else move_toward(_room, over, dt * 9.0)
	var wide := 1920.0
	if is_inside_tree(): wide = get_viewport().get_visible_rect().size.x
	for v in voices:
		if not v.busy: continue
		if v.wait > 0.0:
			if _rate > 0.0 or gone: v.wait -= dt
			if v.wait > 0.0: continue
			_tune(v, wide)
			v.p.play()
			continue
		_halt(v, _open <= 0.0)
		if v.halted: v.age += v.long * float(gone)
		else: v.age += dt * v.pitch * _bend
		if v.age > v.long + 0.1:
			_free(v)
			continue
		v.below = move_toward(v.below, v.sink, 45.0 * dt)
		_tune(v, wide)
	for d: Array in _drones.values():
		d[3] += dt
		var want: float = d[2] if d[3] < 0.3 and _rate > 0.0 else 0.0
		d[1] = lerpf(d[1], want, 1.0 - exp(-dt * (3.0 if want > 0.0 else 7.0)))
		var p: AudioStreamPlayer2D = d[0]
		if d[1] < 0.003:
			if p.playing and want <= 0.0: p.stop()
			if want <= 0.0: continue
		p.volume_db = linear_to_db(maxf(0.0001, d[1])) - _low[0] * 0.7 - _room * 0.5 + 6.0
		p.pitch_scale = _bend
		p.position.x = move_toward(p.position.x, d[4] * wide, wide * dt)
		if not p.playing: p.play()


## Only when it changes: in the browser each of these starts the sound anew.
func _halt(v: Voice, on: bool) -> void:
	if v.halted == on or on and (v.age > v.long - 0.1 or not v.p.playing): return
	v.halted = on
	v.p.stream_paused = on


func _free(v: Voice) -> void:
	v.p.stop()
	_halt(v, false)
	v.busy = false


func _tune(v: Voice, wide: float) -> void:
	v.p.volume_db = v.db - v.below - _low[v.rank] - _room * [1.5, 1.2, 0.9, 0.5][v.rank] + linear_to_db(maxf(0.0001, _open)) + 6.0      # Half of it goes to each side.
	v.p.pitch_scale = v.pitch * _bend
	v.p.position.x = v.pan * wide
