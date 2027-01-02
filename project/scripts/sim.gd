class_name Sim
extends RefCounted
## The rules of a match. The host runs step(); friends receive pack() and run follow().

## move: metres a second. turn: how fast the mouse turns you, compared with the pistol.
const GUNS: Array[Dictionary] = [
	{name = "Sniper", about = "Far and slow", speed = 75.0, range = 80.0, move = 3.0, turn = 0.65, length = 0.85, climb = 1.1},
	{name = "Rifle", about = "Balanced", speed = 52.0, range = 30.0, move = 4.0, turn = 0.7, length = 0.6, climb = 0.8},
	{name = "Pistol", about = "Short and fast", speed = 38.0, range = 15.0, move = 5.6, turn = 1.0, length = 0.3, climb = 0.6}]
## How good the computer players are. wait: seconds to react, miss: how far off they aim, lead: how well they aim ahead
## of someone running, view: how far to each side they notice you (radians), hear: metres at which they hear you unless
## you crouch, tricks: how often they sidestep, crouch and stay away from guarded darts.
const LEVELS: Array[Dictionary] = [
	{name = "Easy", wait = [0.8, 1.6], miss = 0.06, lead = 0.1, view = 1.2, hear = 3.0, reach = 0.95, turn = 4.0, tricks = 0.0},
	{name = "Normal", wait = [0.55, 1.15], miss = 0.045, lead = 0.35, view = 1.5, hear = 5.0, reach = 1.1, turn = 5.0, tricks = 0.4},
	{name = "Hard", wait = [0.42, 0.85], miss = 0.033, lead = 0.6, view = 1.8, hear = 7.0, reach = 1.1, turn = 6.5, tricks = 0.75}]
const TEAMS := ["Front yard", "Backyard"]
const EYE := 1.6
const WIN := 3           # rounds needed to win the match
const ROUND_TIME := 200.0
const COUNTDOWN := 7.0      # seconds to choose a blaster before each round
const COUNT := 10
const MAX_PITCH := 1.3
const SPRINT_SPEED := 1.5   # times normal speed
const SPRINT_TIME := 3.0    # seconds of sprint in a full burst
const SPRINT_REST := 10.0   # seconds for an empty burst to come back
const CROUCH_SPEED := 0.5
const CROUCH_DROP := 0.5    # how far eyes, blaster and the top of the head come down, in metres
# input layout: move x, move z, yaw, pitch, shots pressed, gate presses, blaster choice, climb presses,
# keys held (1 = sprint, 2 = crouch)
enum {MX, MZ, YAW, PITCH, FIRE, USE, GUN, CLIMB, HELD, INPUTS}

class Body:
	var i := 0
	var team := 0
	var gun := 1
	var pick := 1
	var pos := Vector2.ZERO
	var yaw := 0.0
	var pitch := 0.0
	var out := false
	var kills := 0             # for the whole match
	var tags := 0              # this round
	var deaths := 0
	var ammo := 1
	var lift := 0.0
	var sprinting := false
	var energy := 1.0          # how much sprint is left
	var tired := false         # ran out with sprint still held: see step()
	var crouching := false
	var duck := 0.0            # 0 standing, 1 fully crouched
	var climbing := false
	var ct := 0.0
	var c0 := Vector2.ZERO
	var c1 := Vector2.ZERO
	var seen := PackedInt32Array([-1, -1, -1]) # last fire, use and climb counts; -1 = not heard from yet
	var path := PackedVector2Array()
	var seen_at := 0.0
	var err := Vector2.ZERO
	var think := 0.0
	var vel := Vector2.ZERO    # how fast they are moving, for aiming ahead
	var was := Vector2.ZERO
	var side := 0.0            # computer players: sidestepping left or right, and for how much longer
	var side_t := 0.0
	var sneak := false         # computer players: crouching for this shot
	var net_pos := Vector2.ZERO
	var net_yaw := 0.0

class Dart:
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var far := 0.0
	var reach := 0.0
	var by := 0

var map: GameMap
var levels := [1, 1]             # how good each team's computer players are
var bodies: Array[Body] = []
var darts: Array[Dart] = []
var drops: Array[Vector2] = []
var names: Array = []              # one per body, "" for a computer player
var gates := 0                     # bit mask of open gates
var round_no := 1
var score := [0, 0]
var clock := 0.0
var pause := 0.0
var winner := -1
var note := ""
var hero := -1                     # who tagged the whole other team this round, or -1
var spawn_t := 0.0
var new_round := false             # set when a fresh round has just begun


func _init(m: GameMap) -> void:
	map = m
	for i in COUNT:
		var b := Body.new()
		b.i = i
		b.team = 0 if i < 5 else 1
		b.gun = i % 3
		b.pick = b.gun
		bodies.append(b)
		names.append("")
	spawn()


func who(i: int) -> String:
	return names[i] if names[i] != "" else "Computer %d" % (i + 1)


## The chosen level is for the computer players you are up against. Ones on your own side stay Normal,
## unless there are people on both teams: then everyone gets the same.
func set_level(level: int, slots: Array) -> void:
	levels = [level, level]
	var people := [0, 0]
	for i in slots.size():
		if slots[i] != 0:
			people[bodies[i].team] += 1
	for t in 2:
		if people[t] > 0 and people[1 - t] == 0:
			levels[t] = 1


func alive(team: int) -> int:
	return bodies.reduce(func(n, b): return n + (1 if b.team == team and not b.out else 0), 0)


func spawn() -> void:
	for b in bodies:
		var s := -1.0 if b.team else 1.0
		b.pos = Vector2([-14, -7, 0, 7, 14][b.i % 5] * s, s * 29.5)
		b.yaw = PI if b.team else 0.0
		b.pitch = 0.0
		b.out = false
		b.tags = 0
		b.climbing = false
		b.lift = 0.0
		b.ammo = 1
		b.sprinting = false
		b.energy = 1.0
		b.tired = false
		b.crouching = false
		b.duck = 0.0
		b.path = PackedVector2Array()
		b.seen_at = 0.0
		b.think = 0.0
		b.vel = Vector2.ZERO
		b.was = b.pos
		b.side = 0.0
		b.sneak = false
		b.gun = b.pick
		b.net_pos = b.pos
		b.net_yaw = b.yaw
	hero = -1
	darts.clear()
	drops = map.spots.duplicate()
	gates = 0
	clock = 0.0
	spawn_t = 0.0
	new_round = true


## humans maps a body number to that player's latest input.
func step(dt: float, humans: Dictionary) -> void:
	if winner >= 0:
		return
	if pause > 0.0:
		pause = maxf(0.0, pause - dt)
		if pause <= 0.0:
			if score[0] >= WIN or score[1] >= WIN:
				winner = 0 if score[0] > score[1] else 1
				return
			round_no += 1
			note = ""
			spawn()
		return
	clock += dt
	spawn_t += dt
	for b in bodies:
		b.sprinting = false
		var inp: Variant = humans.get(b.i)
		if inp == null:
			b.seen.fill(-1)
			b.crouching = false
			if b.climbing:
				_climbing(b, dt)
			elif not b.out and clock >= COUNTDOWN:
				_bot(b, dt)
			continue
		if inp[GUN] >= 0 and inp[GUN] < 3:
			b.pick = int(inp[GUN])
			if clock < COUNTDOWN and not b.out: # still choosing
				b.gun = b.pick
		var pressed := [false, false, false]
		for k in 3:
			var n := int(inp[[FIRE, USE, CLIMB][k]])
			pressed[k] = b.seen[k] >= 0 and b.seen[k] != n
			b.seen[k] = n
		if b.out:
			b.climbing = false
			b.crouching = false
			b.lift = 0.0
			continue
		b.yaw = inp[YAW]
		b.pitch = clampf(inp[PITCH], -MAX_PITCH, MAX_PITCH)
		b.crouching = int(inp[HELD]) & 2 != 0 and not b.climbing
		if b.climbing: # climbing takes both hands, so no shooting until you land
			_climbing(b, dt)
			continue
		if clock >= COUNTDOWN:
			b.sprinting = can_sprint(b, inp)
			b.pos = move(b.pos, b.gun, inp[MX], inp[MZ], b.yaw, dt * pace(b.sprinting, b.crouching))
		if pressed[0]:
			_shoot(b)
		if pressed[1]:
			_use_gate(b)
		if pressed[2]:
			_climb(b)
	for b in bodies:
		if b.sprinting:
			b.energy = maxf(0.0, b.energy - dt / SPRINT_TIME)
			b.tired = b.energy == 0.0
		else:
			b.energy = minf(1.0, b.energy + dt / SPRINT_REST)
			# let go of sprint and press it again to use whatever has come back; holding it waits for a little more
			var held: bool = humans.has(b.i) and int(humans[b.i][HELD]) & 1 != 0
			b.tired = b.tired and b.energy < 0.3 and (held or not humans.has(b.i))
		b.duck = move_toward(b.duck, 1.0 if b.crouching else 0.0, dt / 0.16)
		b.vel = b.vel.lerp(((b.pos - b.was) / maxf(dt, 0.001)).limit_length(9.0), minf(1.0, dt * 10.0))
		b.was = b.pos
	for i in 3:
		_fly(dt / 3.0)
	for b in bodies:
		if not b.out and not b.ammo:
			for k in drops.size():
				if drops[k].distance_to(b.pos) < 0.9:
					drops.remove_at(k)
					b.ammo = 1
					break
	if spawn_t > 8.0:
		spawn_t = 0.0
		var free := map.spots.filter(func(s): return not drops.any(func(d): return d.distance_to(s) < 1.0))
		if not free.is_empty():
			drops.append(free.pick_random())
	var a := [alive(0), alive(1)]
	if a[0] == 0 or a[1] == 0 or clock > COUNTDOWN + ROUND_TIME:
		var w := -1 if a[0] == a[1] else (0 if a[0] > a[1] else 1)
		if w >= 0:
			score[w] += 1
		note = "Round drawn" if w < 0 else "%s takes round %d" % [TEAMS[w], round_no]
		pause = 4.0


## Sprinting only works running forward, standing up, with some of the burst left.
func can_sprint(b: Body, inp: PackedFloat32Array) -> bool:
	return int(inp[HELD]) & 1 != 0 and int(inp[HELD]) & 2 == 0 and inp[MZ] > 0.1 and not b.tired and b.energy > 0.0


func pace(sprinting: bool, crouching: bool) -> float:
	return CROUCH_SPEED if crouching else (SPRINT_SPEED if sprinting else 1.0)


func move(p: Vector2, gun: int, mx: float, mz: float, yaw: float, dt: float) -> Vector2:
	var v := Vector2(clampf(mx, -1, 1), clampf(mz, -1, 1)).limit_length()
	if v == Vector2.ZERO:
		return p
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	return map.walk(p, (fwd * v.y + right * v.x) * GUNS[gun].move * dt, gates)


func gate_near(p: Vector2, reach := 2.2) -> int:
	var best := -1
	for g in map.gates.size():
		var d := p.distance_to(Vector2(map.gates[g].x, map.gates[g].z))
		if d < reach:
			reach = d
			best = g
	return best


func _use_gate(b: Body) -> void:
	var g := gate_near(b.pos)
	if g < 0:
		return
	var at := Vector2(map.gates[g].x, map.gates[g].z)
	if gates & (1 << g) and bodies.any(func(o): return not o.out and absf(o.pos.x - at.x) < 1.35 and absf(o.pos.y - at.y) < 0.55):
		return # someone is standing in it
	gates ^= 1 << g


func _climb(b: Body) -> void:
	if b.out or b.climbing or clock < COUNTDOWN:
		return
	var o := map.window_by(b.pos)
	if not o.is_empty():
		b.climbing = true
		b.ct = 0.0
		b.c0 = b.pos
		b.c1 = o.to


func _climbing(b: Body, dt: float) -> void:
	b.ct = minf(1.0, b.ct + dt / GUNS[b.gun].climb)
	b.pos = b.c0.lerp(b.c1, b.ct)
	b.lift = 0.36 * pow(maxf(0.0, sin(PI * b.ct)), 0.6)
	if b.ct >= 1.0:
		b.climbing = false
		b.lift = 0.0


func _shoot(b: Body) -> void:
	if b.out or b.climbing or not b.ammo or clock < COUNTDOWN:
		return
	b.ammo = 0
	var d := Dart.new()
	d.p = Vector3(b.pos.x, EYE - 0.06 - b.duck * CROUCH_DROP, b.pos.y)
	d.v = Vector3(-sin(b.yaw) * cos(b.pitch), sin(b.pitch), -cos(b.yaw) * cos(b.pitch)) * GUNS[b.gun].speed
	d.reach = GUNS[b.gun].range
	d.by = b.i
	darts.append(d)


func _drop(p: Vector2) -> void:
	if map.stuck(p.x, p.y, -1):
		for o in [Vector2(0.7, 0), Vector2(-0.7, 0), Vector2(0, 0.7), Vector2(0, -0.7)]:
			if not map.stuck(p.x + o.x, p.y + o.y, -1):
				p += o
				break
	drops.append(p)
	if drops.size() > 30:
		drops.pop_front()


func _fly(dt: float) -> void:
	for k in range(darts.size() - 1, -1, -1):
		var d := darts[k]
		var a := d.p
		d.v.y -= (28.0 if d.far > d.reach else 0.6) * dt
		d.p += d.v * dt
		d.far += d.v.length() * dt
		if d.far > d.reach:
			d.v.x *= 1.0 - 2.5 * dt
			d.v.z *= 1.0 - 2.5 * dt
		var t := map.ray(a, d.p, gates)
		var hit: Body = null
		var a2 := Vector2(a.x, a.z)
		var step2 := Vector2(d.p.x, d.p.z) - a2
		for b in bodies:
			if b.out or b.team == bodies[d.by].team:
				continue
			var u := clampf((b.pos - a2).dot(step2) / maxf(step2.length_squared(), 0.000001), 0.0, 1.0)
			var y := lerpf(a.y, d.p.y, u)
			if u < t and y > b.lift * 2.6 and y < 1.85 + b.lift - b.duck * CROUCH_DROP and (a2 + step2 * u).distance_to(b.pos) < 0.36:
				t = u
				hit = b
		if hit:
			hit.out = true
			hit.deaths += 1
			bodies[d.by].kills += 1
			bodies[d.by].tags += 1
			if bodies[d.by].tags == COUNT / 2:
				hero = d.by
			if hit.ammo:
				_drop(hit.pos)
			bodies[d.by].ammo = 1 # a tag gives you your dart back
			note = "%s tagged %s" % [who(d.by), who(hit.i)]
			darts.remove_at(k)
		elif t <= 1.0 or d.p.y < 0.05:
			_drop(a2 + step2 * (maxf(0.0, t - 0.05) if t <= 1.0 else 1.0))
			darts.remove_at(k)


## Whether a computer player has spotted someone who is in plain sight. Crouching lets you sneak up from behind.
func _notices(b: Body, o: Body, skill: Dictionary) -> bool:
	if b.seen_at != 0.0:
		return true
	var to := o.pos - b.pos
	if to.length() < (1.2 if o.crouching else skill.hear):
		return true
	return absf(angle_difference(b.yaw, atan2(-to.x, -to.y))) < skill.view


## Whether someone on the other team with a dart could hit a person standing here.
func _guarded(p: Vector2, team: int) -> bool:
	return bodies.any(func(o): return not o.out and o.team != team and o.ammo and o.pos.distance_to(p) < GUNS[o.gun].range and map.sees(o.pos, p, gates))


func _bot(b: Body, dt: float) -> void:
	var gun := GUNS[b.gun]
	var skill := LEVELS[levels[b.team]]
	b.think -= dt
	var foe: Body = null
	var d := minf(gun.range * skill.reach, 40.0)
	for o in bodies:
		if o.out or o.team == b.team:
			continue
		var q := o.pos.distance_to(b.pos)
		if q < d and _notices(b, o, skill) and map.sees(b.pos, o.pos, gates, 1.3 - o.duck * CROUCH_DROP):
			d = q
			foe = o
	if foe and b.ammo:
		if b.seen_at == 0.0:
			b.seen_at = clock + randf_range(skill.wait[0], skill.wait[1])
			b.err = Vector2(randf_range(-1, 1), randf_range(-0.66, 0.66)) * skill.miss
			b.sneak = randf() < skill.tricks * 0.5
			b.side = [-1.0, 1.0].pick_random() if randf() < skill.tricks else 0.0
			b.side_t = randf_range(0.3, 0.8)
			b.path.clear() # sidestepping leaves the old route
		if b.sneak: # only where the dart still clears what is in front
			b.crouching = map.ray(Vector3(b.pos.x, EYE - 0.1 - CROUCH_DROP, b.pos.y), Vector3(foe.pos.x, 1.2 - foe.duck * CROUCH_DROP, foe.pos.y), gates) > 1.0
		if b.side != 0.0:
			_sidestep(b, foe.pos, gun.move * 0.75 * pace(false, b.crouching) * dt, dt)
		var to: Vector2 = foe.pos + foe.vel * (d / gun.speed) * skill.lead - b.pos
		var yaw := atan2(-to.x, -to.y)
		var turn := angle_difference(b.yaw, yaw)
		b.yaw += clampf(turn, -skill.turn * dt, skill.turn * dt)
		b.pitch = atan2(1.2 - foe.duck * CROUCH_DROP - (EYE - b.duck * CROUCH_DROP), d) + b.err.y
		if clock > b.seen_at and absf(turn) < 0.08:
			b.yaw = yaw + b.err.x
			_shoot(b)
			b.seen_at = 0.0
		return
	b.seen_at = 0.0
	if b.think <= 0.0 or b.path.is_empty():
		b.think = randf_range(1.0, 2.0)
		var best := 1e9
		var goal := Vector2.INF
		var list: Array = drops
		if b.ammo:
			list = bodies.filter(func(o): return not o.out and o.team != b.team).map(func(o): return o.pos)
		for p: Vector2 in list:
			var q := p.distance_to(b.pos) * randf_range(0.8, 1.3)
			if not b.ammo and q < best and skill.tricks > 0.0 and _guarded(p, b.team):
				q *= 1.0 + 2.0 * skill.tricks
			if q < best:
				best = q
				goal = p
		b.path = map.route(b.pos, goal) if best < 1e9 else PackedVector2Array()
	if b.path.is_empty():
		return
	var n := b.path[0]
	var l := n.distance_to(b.pos)
	if l < 0.35:
		b.path.remove_at(0)
		return
	var o := map.window_by(b.pos)
	if not o.is_empty():
		var mine: float = (b.pos.y if o.axis == "x" else b.pos.x) - o.at
		var next: float = (n.y if o.axis == "x" else n.x) - o.at
		if mine * next < 0 and n.distance_to(o.to) < 1.0:
			b.yaw = atan2(b.pos.x - o.to.x, b.pos.y - o.to.y)
			b.pitch = 0.0
			_climb(b)
			return
	var dir := (n - b.pos) / l
	b.yaw = lerp_angle(b.yaw, atan2(-dir.x, -dir.y), minf(1.0, dt * 14.0))
	b.pitch = 0.0
	b.sprinting = not b.ammo and not b.tired # hurrying to a dart
	var s := minf(l, gun.move * 0.8 * dt * pace(b.sprinting, false))
	var was := b.pos
	b.pos = map.walk(b.pos, dir * s, gates)
	if b.pos.distance_to(was) < s * 0.3:
		var g := gate_near(b.pos, 1.6)
		if g >= 0 and not (gates & (1 << g)):
			gates |= 1 << g
		else:
			b.think = 0.0
			b.pos = map.walk(b.pos, Vector2(randf_range(-s, s), randf_range(-s, s)) * 2.0, gates)


func _sidestep(b: Body, foe: Vector2, far: float, dt: float) -> void:
	b.side_t -= dt
	var was := b.pos
	b.pos = map.walk(b.pos, (foe - b.pos).normalized().orthogonal() * b.side * far, gates)
	if b.side_t <= 0.0 or b.pos.distance_to(was) < far * 0.3: # time to change direction, or something is in the way
		b.side = -b.side
		b.side_t = randf_range(0.3, 0.8)


# ---- sending the match to friends ----

func pack() -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	s.put_u8(round_no)
	s.put_u8(score[0])
	s.put_u8(score[1])
	s.put_float(clock)
	s.put_u8(1 if pause > 0.0 else 0)
	s.put_u8(hero + 1)
	s.put_u8(gates)
	for b in bodies:
		s.put_u8((1 if b.out else 0) | (2 if b.ammo else 0) | (4 if b.climbing else 0) | (b.gun << 3) | (32 if b.sprinting else 0) | (64 if b.crouching else 0) | (128 if b.tired else 0))
		s.put_u8(roundi(b.energy * 255.0))
		for v in [b.pos.x, b.pos.y, wrapf(b.yaw, -PI, PI), b.pitch, b.lift]:
			s.put_16(int(roundf(v * 900.0))) # about a millimetre
		s.put_u8(mini(b.kills, 255))
		s.put_u8(mini(b.deaths, 255))
	s.put_u8(mini(darts.size(), 10))
	for d in darts.slice(0, 10):
		for v in [d.p.x, d.p.y, d.p.z]:
			s.put_16(int(roundf(v * 400.0)))
		for v in [d.v.x, d.v.y, d.v.z]:
			s.put_16(int(roundf(clampf(v, -300, 300) * 100.0)))
	s.put_u8(mini(drops.size(), 30))
	for p in drops.slice(0, 30):
		s.put_16(int(roundf(p.x * 400.0)))
		s.put_16(int(roundf(p.y * 400.0)))
	s.put_utf8_string(note.left(60))
	return s.data_array


func unpack(bytes: PackedByteArray) -> void:
	var s := StreamPeerBuffer.new()
	s.data_array = bytes
	if bytes.size() < 11 + COUNT * 14:
		return
	var r := s.get_u8()
	score = [s.get_u8(), s.get_u8()]
	clock = s.get_float()
	pause = float(s.get_u8())
	hero = clampi(s.get_u8(), 0, COUNT) - 1
	gates = s.get_u8()
	for b in bodies:
		var f := s.get_u8()
		b.out = f & 1
		b.ammo = 1 if f & 2 else 0
		b.climbing = f & 4
		b.gun = clampi((f >> 3) & 3, 0, 2)
		b.sprinting = f & 32
		b.crouching = f & 64
		b.tired = f & 128
		b.energy = s.get_u8() / 255.0
		b.net_pos = Vector2(s.get_16(), s.get_16()) / 900.0
		b.net_yaw = s.get_16() / 900.0
		b.pitch = s.get_16() / 900.0
		b.lift = clampf(s.get_16() / 900.0, 0.0, 0.4)
		b.kills = s.get_u8()
		b.deaths = s.get_u8()
	darts.clear()
	for i in mini(s.get_u8(), 10):
		var d := Dart.new()
		d.p = Vector3(s.get_16(), s.get_16(), s.get_16()) / 400.0
		d.v = Vector3(s.get_16(), s.get_16(), s.get_16()) / 100.0
		darts.append(d)
	drops.clear()
	for i in mini(s.get_u8(), 30):
		drops.append(Vector2(s.get_16(), s.get_16()) / 400.0)
	note = s.get_utf8_string().left(60)
	if r != round_no or clock < 0.2 and new_round:
		for b in bodies:
			b.pos = b.net_pos
			b.yaw = b.net_yaw
	if r != round_no:
		round_no = r
		new_round = true


## Smooths what arrived from the host between updates.
func follow(dt: float) -> void:
	var k := 1.0 - pow(0.000001, dt)
	for b in bodies:
		b.pos = b.net_pos if b.pos.distance_to(b.net_pos) > 3.0 else b.pos.lerp(b.net_pos, k)
		b.yaw = lerp_angle(b.yaw, b.net_yaw, k)
		b.duck = move_toward(b.duck, 1.0 if b.crouching else 0.0, dt / 0.16)
	for d in darts:
		d.p += d.v * dt
