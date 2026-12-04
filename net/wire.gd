class_name Wire
extends Line
## A network in memory that is as bad as one likes. For tests.

var net: Dictionary               ## Shared: {lines: {name: Wire}, rng, delay, jitter: ms, loss, twice: 0 to 1}
var me: String
var dead := false                 ## The cable is out.
var bytes := 0
var most := 0
var _in: Array = []               ## [when, from, bytes]
var _now := 0


static func make(net_: Dictionary, name: String, host_ := "") -> Wire:
	var w := Wire.new()
	w.net = net_
	w.me = name
	w.host = host_
	net_.lines[name] = w
	return w


func send(to: String, b: PackedByteArray) -> void:
	if dead: return
	bytes += b.size()
	most = maxi(most, b.size())
	var w: Wire = net.lines.get(to if to else host)
	if not w or w.dead: return
	var rng: RandomNumberGenerator = net.rng
	for i in 2 if rng.randf() < net.twice else 1:
		if rng.randf() >= net.loss:
			w._in.append([_now + int(net.delay + rng.randf() * net.jitter), me, b])


func shout(_b: PackedByteArray, _port := PORT) -> void:
	pass


func poll(now := 0) -> Array:
	_now = now
	var due := _in.filter(func(p: Array) -> bool: return p[0] <= now)
	_in = _in.filter(func(p: Array) -> bool: return p[0] > now)
	due.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return due.map(func(p: Array) -> Array: return [p[1], p[2]])


func close() -> void:
	dead = true
