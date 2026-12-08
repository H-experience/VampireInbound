class_name Deep
extends RefCounted
## Submarines, torpedoes and everything that hunts them. Works on the battle it is given and keeps nothing itself.
## Submarines are ships with their own list: no radar, gun or anti-ship missile can touch them.

const U := Sim.U
const TPS := Sim.TPS
const PRESS := 700            ## Percent of the normal force of the water on a submerged boat.
const LOST := 40 * TPS         ## How long everybody keeps searching where a submarine was last heard.
const WAIT := 8                ## Seconds a boat that has to come up waits at most until nobody is above it.
const ARMS := 3 * U            ## Decoys work against a torpedo that is closer than this.
const POSTS := [[8, -5], [8, 5], [-4, 0]]


# ---------------------------------------------------------------- every tick

static func step(sim: Sim) -> void:
	for s: Sim.Sub in sim.subs:
		_step_sub(sim, s)
	_listen(sim)
	if sim.tick % 10 == 0:
		for s in sim.ships:
			if s.alive:
				_defend(sim, s)
	var fell := false
	for e: Array in sim.drops:
		if sim.tick >= e[0]:
			fell = true
			_torpedo(sim, e[1], e[2], e[3], e[4], e[5], e[6])
	if fell:
		sim.drops = sim.drops.filter(func(e: Array) -> bool: return sim.tick < e[0])
	for t in sim.torps:
		_step_torp(sim, t)


## Once a second: tubes are loaded again from the racks, at home everything goes faster.
static func second(sim: Sim, s: Sim.Sub) -> void:
	var f := s.fleet
	var home := absi(s.x - f.hx) < 12 * U
	var work := sim.heat() * (4 if home else 1)
	s.reload += work
	if s.reload >= 8000:
		s.reload -= 8000
		if s.asm_n < s.asm_max and s.asm_queue.is_empty():
			s.asm_n += 1
	s.load += work
	if s.load >= 5500:
		s.load -= 5500
		s.torps = mini(s.torps + 1, s.tubes)
	_care(sim, s, home)


## Once a second: water, fire and the crew. A boat that takes too much water blows its tanks and comes up.
static func _care(sim: Sim, s: Sim.Sub, home: bool) -> void:
	var f := s.fleet
	var h := s.hull
	var mine := f.care == s.id
	h.press = 100 if s.up or home else (PRESS / 2 if s.rise else PRESS)
	h.step(sim, (Data.FOCUS if mine else 100) * (2 if home else 1), f.care_cell if mine else -1, home and sim.defcon() > 1)
	if h.fate == Hull.Fate.ABANDONED and not s.up:      # Nobody gets out down there.
		h.fate = Hull.Fate.AFLOAT
		h.hopeless = 0
	if h.fate != Hull.Fate.AFLOAT:
		lost(sim, s)
		return
	if not s.up and not home and (h.flooded() > 30 or h.reason) and not h.parts.any(func(p: Hull.Part) -> bool: return p.kind == "tanks" and p.wreck):
		s.rise += 1
		if s.rise > WAIT or Helm.room(sim, s):      # Not into the keel of somebody.
			s.up = true
			s.rise = 0
			s.course = s.dir
			s.asm_queue.clear()
			sim.events.append(["sub_up", s])
	elif s.up and h.flooded() < 12 and h.works("control") > 0:
		s.up = false
		s.veer = 0
		s.push_x = 0
		s.push_y = 0
		s.brake = false
		s.tight = false
		sim.events.append(["sub_down", s])
	elif s.rise:         # The crew has stopped the water after all.
		s.rise = 0
		s.push_x = 0
		s.push_y = 0
		s.tight = false
	if not s.wound and (s.up or h.flooded() > 14 or (h.wrecks() > 0 and sim.defcon() > 1) or h.works("tubes") + h.works("asm") == 0):
		s.wound = true
		sim.events.append(["sub_home", s])
	elif s.wound and not s.up and (h.sound() or (sim.defcon() == 1 and h.flooded() < 10 and h.works("tubes") + h.works("asm") > 0)):
		s.wound = false
		sim.events.append(["sub_fixed", s])


# ---------------------------------------------------------------- submarines

static func _step_sub(sim: Sim, s: Sim.Sub) -> void:
	s.px = s.x
	s.py = s.y
	if not s.alive:
		return
	if sim.tick % 10 == s.id % 10:
		_think(sim, s)
	var dx := s.gx - s.x
	var dy := s.gy - s.y
	var want := 0
	if absi(dx) + absi(dy) > U / 2:
		want = s.pace * s.hull.works("engine") / 100 * (60 if s.up or s.hull.flooded() > 25 else 100) / 100
		s.want = want
		var a := (IMath.angle(dx, dy) + s.veer) & 1023       # Only at the surface there is something to go around.
		s.course = a
		if s.hull.works("rudder") > 0:
			s.dir = IMath.turn(s.dir, a, 1 if s.up and s.tight else 4)
			if s.brake:
				want /= 3
		else:
			s.dir = (s.dir + int(sim.tick % 3 == 0)) & 1023
			want = 0 if s.brake else want / 2
		if absi(((a - s.dir + 512) & 1023) - 512) > 128:
			want /= 2
	else:
		s.want = 0
	s.speed += clampi(want - s.speed, -3, 3)
	s.x = clampi(s.x + IMath.COS[s.dir] * s.speed / IMath.ONE + s.push_x, U, Sim.W - U)
	s.y = clampi(s.y + IMath.SIN[s.dir] * s.speed / IMath.ONE + s.push_y, U, Sim.H - U)
	# Its part of a strike. Everybody can see where the missiles come from.
	while not s.asm_queue.is_empty() and s.asm_queue[0][0] <= sim.tick and s.hull.works("asm") > 0:
		var q: Array = s.asm_queue.pop_front()
		if s.asm_n > 0 and sim._launch_asm(s, q[1], q[2], q[3], s.dir):
			s.asm_n -= 1
			s.loud_until = sim.tick + 8 * TPS
			_heard(sim, s, "missiles")


static func _think(sim: Sim, s: Sim.Sub) -> void:
	var f := s.fleet
	s.pace = 190
	if s.torps == 0 and s.asm_n == 0:
		s.empty = true
	elif s.torps == s.tubes and s.asm_n >= s.asm_max / 4:
		s.empty = false
	if s.wound or s.empty:
		var y := clampi(f.hy + (s.id % 5 - 2) * 4 * U, 3 * U, Sim.H - 3 * U)
		if s.up:
			Helm.berth(sim, s, f.hx, y)
		else:
			s.gx = f.hx
			s.gy = y
		return
	if sim.tick < s.away_until:
		return
	var foe := _prey(sim, s, false)
	var c := f.carrier
	if not f.hunt:
		var post: Array = POSTS[f.subs.find(s) % POSTS.size()]
		s.gx = clampi((c.x if c.alive else f.mx) + post[0] * U * f.face, 2 * U, Sim.W - 2 * U)
		s.gy = clampi((c.y if c.alive else f.my) + post[1] * U, 2 * U, Sim.H - 2 * U)
	elif foe:
		s.gx = foe.lx
		s.gy = foe.ly
		if IMath.dist(foe.lx - s.x, foe.ly - s.y) < 14 * U:
			s.pace = 125            # The last part is silent.
	elif sim.tick >= s.search or absi(s.gx - s.x) + absi(s.gy - s.y) < 2 * U:
		s.search = sim.tick + 90 * TPS
		s.gx = clampi(Sim.W / 2 + (6 + sim.rnd(34)) * U * f.face, 3 * U, Sim.W - 3 * U)
		s.gy = (6 + sim.rnd(48)) * U
	if s.torps == 0 or sim.tick < s.fire_at or s.hull.works("tubes") == 0:
		return
	foe = _prey(sim, s, true)
	if not foe:
		return
	var n := 1 if foe is Sim.Sub else mini(s.torps, 2)
	for i in n:
		var t := _torpedo(sim, s.torp, s.x, s.y, foe, f, s.name)
		t.dir = (t.dir + (i * 2 - n + 1) * 22) & 1023
	s.torps -= n
	s.fire_at = sim.tick + 12 * TPS
	s.loud_until = maxi(s.loud_until, sim.tick + 3 * TPS)
	sim.events.append(["torps", s, foe, n])
	# Fires and gets away from there.
	if f.hunt:
		s.away_until = sim.tick + 26 * TPS
		var a := (IMath.angle(s.x - foe.lx, s.y - foe.ly) + (110 if s.id % 2 else -110)) & 1023
		s.gx = clampi(s.x + IMath.COS[a] * (9 * U) / IMath.ONE, 3 * U, Sim.W - 3 * U)
		s.gy = clampi(s.y + IMath.SIN[a] * (9 * U) / IMath.ONE, 3 * U, Sim.H - 3 * U)


## What it goes for: the carrier if anybody knows where it is. On guard only what comes close.
## now: only what it can fire at from here.
static func _prey(sim: Sim, s: Sim.Sub, now: bool) -> Sim.Ship:
	var reach := int(sim._weapon[s.torp].range) * 85 / 100
	var best: Sim.Ship = null
	var bd := 1 << 40
	for o in sim.ships:
		if o.team == s.team or not sim.known(o):
			continue
		var d := IMath.dist(o.lx - s.x, o.ly - s.y)
		if not s.fleet.hunt and d > 12 * U or now and (d > reach or sim.tick - o.seen > 12 * TPS):
			continue
		if o.slot < 0:
			d -= 25 * U
		if d < bd:
			bd = d
			best = o
	for o: Sim.Sub in sim.subs:
		if o.team == s.team or not o.alive or sim.tick - o.seen > 5 * TPS:
			continue
		var d := IMath.dist(o.lx - s.x, o.ly - s.y)
		if d < (mini(reach, 8 * U) if now else 8 * U) and d - 25 * U < bd:
			bd = d - 25 * U
			best = o
	return best


## Percent of the normal range at which it can be heard.
static func noise(sim: Sim, s: Sim.Sub) -> int:
	var n := s.noise
	if s.speed > 150:
		n = n * 130 / 100
	n += s.hull.trouble() / 2 + (40 if s.wound else 0)          # Broken machines rattle, pumps run.
	if sim.tick < s.loud_until:
		n = n * 2
	return n


static func _heard(sim: Sim, s: Sim.Sub, how: String) -> void:
	if sim.tick - s.seen > 25 * TPS:
		sim.events.append(["sub_found", 1 - s.team, s, how])
	s.seen = sim.tick
	s.lx = s.x
	s.ly = s.y


static func _near(x: int, y: int, o, r: int) -> bool:
	var dx: int = o.x - x
	var dy: int = o.y - y
	return dx * dx + dy * dy <= r * r


static func _listen(sim: Sim) -> void:
	for s: Sim.Sub in sim.subs:
		if not s.alive or sim.tick % 10 != s.id % 10:
			continue
		var n := noise(sim, s)
		var how := "radar" if s.up and sim._seen_by(1 - s.team, s.x, s.y, 2, 120) else ""
		for all: Array[Sim.Ship] in [sim.ships, sim.subs]:
			for o in all:
				if how != "":
					break
				if o.team != s.team and _near(s.x, s.y, o, o.sonar * n / 100) and o.alive and o.hull.works("power") > 0 and (o.hull.works("sonar") > 0 or _near(s.x, s.y, o, o.sonar * n / 400)):
					how = o.name
		if how == "":      # A sonar in the water sends out its own sound: being quiet helps less.
			for p in sim.planes:
				if p.team != s.team and p.alive and p.dip > sim.tick and p.st == Sim.P.AIR and _near(s.x, s.y, p, p.sonar * maxi(n, 85) / 100):
					how = p.type
					break
		if how != "":
			_heard(sim, s, how)


# ---------------------------------------------------------------- torpedoes

const LOST_RUN := 8 * TPS        ## How long a torpedo runs on after its target went down, at most to the end of its run.
const SEARCH := 2 * U            ## How far ahead it finds another target then.
const SEARCH_CONE := 707         ## Only inside its seeker's cone: cosine x 1000 of 45 degrees off the nose.

static func _torpedo(sim: Sim, type: String, x: int, y: int, target: Sim.Ship, f: Sim.Fleet, src: String) -> Sim.Torpedo:
	var w: Dictionary = sim._weapon[type]
	var t := Sim.Torpedo.new()
	t.id = sim._next_id
	sim._next_id += 1
	t.type = type
	t.team = f.team
	t.fleet = f
	t.src = src
	t.target = target
	t.x = x; t.y = y; t.px = x; t.py = y
	t.dir = IMath.angle(target.x - x, target.y - y)
	t.speed = w.speed
	t.dies = sim.tick + int(w.range) * 13 / 10 / int(w.speed)
	sim.torps.append(t)
	return t


static func _step_torp(sim: Sim, t: Sim.Torpedo) -> void:
	t.px = t.x
	t.py = t.y
	if not t.alive:
		return
	if sim.tick >= t.dies:
		t.alive = false
		sim.events.append(["torp_end", t])
		return
	if not t.target.alive and not t.fooled:      # Sunk by something else first: it does not vanish, it runs on.
		var next := _another(sim, t)
		if next:
			t.target = next
			t.tried = false
			t.seen = false
			t.lost = false
		elif not t.lost:
			t.lost = true
			t.dies = mini(t.dies, sim.tick + LOST_RUN)
	if t.lost:
		t.x += IMath.COS[t.dir] * t.speed / IMath.ONE
		t.y += IMath.SIN[t.dir] * t.speed / IMath.ONE
		return
	var o := t.target
	var dx := o.x - t.x
	var dy := o.y - t.y
	var d := IMath.dist(dx, dy)
	if not t.fooled:
		t.dir = IMath.turn(t.dir, IMath.angle(dx, dy), 12)
	t.x += IMath.COS[t.dir] * t.speed / IMath.ONE
	t.y += IMath.SIN[t.dir] * t.speed / IMath.ONE
	if t.fooled:
		return
	if not t.seen and d < 6 * U:
		t.seen = true
		sim.events.append(["torpedo", o.team, t])
	if d < ARMS and not t.tried:
		t.tried = true
		if sim.rnd(100) < (100 - int(sim._weapon[t.type].pk_msl) if o is Sim.Sub else o.towed):
			t.fooled = true
			t.dies = mini(t.dies, sim.tick + 4 * TPS)
			sim.events.append(["torp_fooled", t])
			return
	if d < U / 2:
		t.alive = false
		if o is Sim.Sub:
			_hurt_sub(sim, o, t.fleet, t.src, t.type, int(sim._weapon[t.type].dmg) * 8, t.dir)
		else:
			_hurt_ship(sim, o, t)


## An enemy close ahead of a torpedo whose target is gone, inside its seeker's cone, as a homing torpedo searches again.
## Never a friend (a choice of the game). Null if there is none.
static func _another(sim: Sim, t: Sim.Torpedo) -> Sim.Ship:
	var best: Sim.Ship = null
	var near := SEARCH
	for o: Sim.Ship in sim.ships + sim.subs:
		if not o.alive or o.team == t.team: continue
		var dx := o.x - t.x
		var dy := o.y - t.y
		var d := IMath.dist(dx, dy)
		if d < near and (dx * IMath.COS[t.dir] + dy * IMath.SIN[t.dir]) * 1000 > d * IMath.ONE * SEARCH_CONE:
			near = d
			best = o
	return best


## Goes off under the keel. A destroyer may break in two, bigger ships flood.
static func _hurt_ship(sim: Sim, o: Sim.Ship, t: Sim.Torpedo) -> void:
	var h := o.hull
	var off := ((t.dir - o.dir + 512) & 1023) - 512
	var from := -1 if off > 0 else 1
	var cell := (sim.rnd(h.n) + sim.rnd(h.n)) / 2
	if absi(off) < 90:
		cell = h.n - 1 - sim.rnd(h.n / 3)
	var power := int(sim._weapon[t.type].dmg) * 1000 / int(Data.SHIPS[o.type].stand)
	o.by = t.fleet
	o.by_what = [t.src, t.type]
	t.fleet.stat.hits += 1
	h.hit(sim, cell, power, true, from)
	var snaps := power > 350 and sim.rnd(100) < 30
	if snaps and h.fate == Hull.Fate.AFLOAT:
		h.fate = Hull.Fate.SUNK
	sim.events.append(["torp_hit", o, cell, from, t.type, t.src, snaps])
	if o.slot < 0:
		sim._deck_blast(o, sim._deck_x(o, cell), from * 30, 12, o.by_what)
	sim._fate(o)


## Opens the hull and breaks what is near. A big torpedo crushes any boat at once.
static func _hurt_sub(sim: Sim, s: Sim.Sub, f: Sim.Fleet, src: String, with: String, power: int, dir := 0) -> void:
	if not s.alive:
		return
	var h := s.hull
	var off := ((dir - s.dir + 512) & 1023) - 512
	var cell := sim.rnd(h.n) if absi(off) > 110 else h.n - 1 - sim.rnd(3)
	s.by = f
	s.by_what = [src, with]
	f.stat.hits += 1
	s.asm_queue.clear()
	_heard(sim, s, src)
	if power > 1000:
		h.fate = Hull.Fate.EXPLODED
	else:
		h.crush(sim, cell, power, s.skin, -1 if off > 0 else 1)
	sim.events.append(["sub_hurt", s, src, with, cell, -1 if off > 0 else 1])
	lost(sim, s)


## Gone? At the surface the crew gets out first.
static func lost(sim: Sim, s: Sim.Sub) -> void:
	if not s.alive or s.hull.fate == Hull.Fate.AFLOAT:
		return
	s.alive = false
	s.asm_queue.clear()
	var by := s.by if s.by else sim._enemy(s.team)
	by.stat.ships += 1
	by.points += Data.worth(s.type) * 200
	sim.events.append(["sub_lost", s, s.by_what[0], s.by_what[1], s.up])


# ---------------------------------------------------------------- ships against submarines

static func _defend(sim: Sim, s: Sim.Ship) -> void:
	if s.hull.works("power") == 0:
		return
	if s.rbu != "" and sim.tick >= s.rbu_at:
		# Rocket launchers stop torpedoes that come close, or blast the water above a submarine.
		for t in sim.torps:
			if t.team != s.team and t.alive and not t.fooled and t.seen and _near(t.x, t.y, s, 2 * U):
				s.rbu_at = sim.tick + 5 * TPS
				sim.events.append(["rbu", s, t.x, t.y, s.rbu])
				if sim.rnd(100) < int(sim._weapon[s.rbu].pk_msl):
					t.alive = false
					s.fleet.stat.stopped += 1
					sim.events.append(["torp_stopped", t, s.name, s.rbu])
				return
	for o: Sim.Sub in sim.subs:
		if o.team == s.team or not o.alive or sim.tick - o.seen > Sim.VIS:
			continue
		var d := IMath.dist(o.x - s.x, o.y - s.y)
		if s.rbu != "" and sim.tick >= s.rbu_at and d < int(sim._weapon[s.rbu].range):
			s.rbu_at = sim.tick + 7 * TPS
			sim.events.append(["rbu", s, o.x, o.y, s.rbu])
			if sim.rnd(100) < 25:
				_hurt_sub(sim, o, s.fleet, s.name, s.rbu, 180, sim.rnd(1024))
			return
		if s.rocket != "" and sim.tick >= s.rocket_at and d < int(sim._weapon[s.rocket].range) and d > U and chasing(sim, o) < 2:
			var fly := 20 + d / int(sim._weapon[s.rocket].speed)
			var x := o.x + (sim.rnd(15) - 7) * U / 10
			var y := o.y + (sim.rnd(15) - 7) * U / 10
			s.rocket_at = sim.tick + 12 * TPS
			s.loud_until = maxi(s.loud_until, sim.tick + 3 * TPS)
			sim.drops.append([sim.tick + fly, "mk46" if s.rocket == "asroc" else "umgt", x, y, o, s.fleet, s.name])
			sim.events.append(["asroc", s, s.rocket, x, y, fly])
			return


## Torpedoes on their way to it, those under a parachute as well.
static func chasing(sim: Sim, o: Sim.Sub) -> int:
	var n := 0
	for t in sim.torps:
		n += int(t.target == o and t.alive and not t.fooled)
	for e: Array in sim.drops:
		n += int(e[4] == o)
	return n


# ---------------------------------------------------------------- helicopters

## Flies from place to place ahead of the fleet and lowers its sonar. Where something was heard, everybody comes.
static func fly(sim: Sim, p: Sim.Jet) -> void:
	if p.torps == 0:
		p.st = Sim.P.HOME
		return
	var o := _contact(sim, p)
	if p.dip > sim.tick:
		if not o or not sim.visible(o):
			return
		p.dip = 0             # Got it: up and over it.
	if o:
		if sim.visible(o):
			p.gx = o.lx
			p.gy = o.ly
			if IMath.dist(o.lx - p.x, o.ly - p.y) < 3 * U / 2 and sim.tick >= p.next_shot and chasing(sim, o) < 2:
				p.next_shot = sim.tick + 7 * TPS
				p.torps -= 1
				var t := _torpedo(sim, p.torp, p.x, p.y, o, p.fleet, p.type)
				t.dir = p.dir
				sim.events.append(["drop", p, t])
			return
		# Lost it. Listen around there, each on its own side.
		var a := (p.id * 377) & 1023
		var r := mini(6 * U, U + (sim.tick - o.seen) * 120)
		p.gx = clampi(o.lx + IMath.COS[a] * r / IMath.ONE, U, Sim.W - U)
		p.gy = clampi(o.ly + IMath.SIN[a] * r / IMath.ONE, U, Sim.H - U)
		if absi(p.gx - p.x) + absi(p.gy - p.y) < U:
			p.dip = sim.tick + 5 * TPS
		return
	if p.timer > 0 and absi(p.gx - p.x) + absi(p.gy - p.y) < U:
		p.timer = 0
		p.dip = sim.tick + 7 * TPS
		return
	if p.timer == 0:
		var c := p.fleet.carrier
		p.timer = 1
		p.gx = clampi(c.x + (sim.rnd(14) - 4) * U * p.fleet.face, 2 * U, Sim.W - 2 * U)
		p.gy = clampi(c.y + (sim.rnd(21) - 10) * U, 2 * U, Sim.H - 2 * U)


static func _contact(sim: Sim, p: Sim.Jet) -> Sim.Sub:
	var best: Sim.Sub = null
	var bd := 22 * U
	for o: Sim.Sub in sim.subs:
		if o.team != p.team and o.alive and sim.tick - o.seen < LOST:
			var d := IMath.dist(o.lx - p.x, o.ly - p.y)
			if d < bd:
				bd = d
				best = o
	return best
