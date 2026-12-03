class_name IMath
## Whole-number maths, so that a battle plays out the same on every machine.
## Angles run from 0 to 1023 for a full circle, 0 is right, 256 is down.

const ONE := 16384
static var COS := PackedInt64Array()
static var SIN := PackedInt64Array()
static var ATAN := PackedInt64Array()


static func _static_init() -> void:
	for i in 1024:
		COS.append(roundi(cos(i * TAU / 1024.0) * ONE))
		SIN.append(roundi(sin(i * TAU / 1024.0) * ONE))
	for i in 257:
		ATAN.append(roundi(atan(i / 256.0) * 1024.0 / TAU))


static func angle(dx: int, dy: int) -> int:
	var ax := absi(dx)
	var ay := absi(dy)
	if ax == 0 and ay == 0:
		return 0
	var a: int = ATAN[ay * 256 / ax] if ax >= ay else 256 - ATAN[ax * 256 / ay]
	if dx < 0:
		a = 512 - a
	return (1024 - a) & 1023 if dy < 0 else a & 1023


## Square roots are rounded the same way everywhere, so this one float is safe.
static func dist(dx: int, dy: int) -> int:
	return int(sqrt(float(dx * dx + dy * dy)))


static func turn(from: int, to: int, most: int) -> int:
	var d := ((to - from + 512) & 1023) - 512
	return (from + clampi(d, -most, most)) & 1023
