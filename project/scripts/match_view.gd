class_name MatchView
extends Node3D
## Plays a match: reads the keyboard and mouse, runs or follows the rules, and moves everything you see.

signal finished(text: String)

var sim: Sim
var map: GameMap
var world: Node3D
var hud: Hud
var picker: Picker
var choosing := false          # the blaster cards are up
var camera := Camera3D.new()
var people: Array[Person] = []
var aim := Vector2.ZERO        # yaw, pitch
var my_pos := Vector2.ZERO     # where I am on my own screen; friends feel no delay when moving
var shots := 0
var uses := 0
var climbs := 0
var zoom := false
var paused := false            # the menu is open: keys do nothing, the match goes on
var _held: Node3D
var _held_key := ""
var _kick := 0.0
var _bob := 0.0
var _bob_amount := 0.0
var _sway := Vector2.ZERO
var _duck := 0.0               # my own crouch and sprint, felt at once
var _rush := 0.0
var _last := []                # last camera position, yaw and pitch
var _dart_pool: Array[Node3D] = []
var _drop_pool: Array[Node3D] = []
var _send_t := 0.0
var _last_state := PackedByteArray()
var _was_gates := 0
var _was_note := ""
var _was_hero := -1
var watching := -1             # the player I chose to watch once I am out
var _beep := 4
var _shot_sound := AudioStreamPlayer.new()
var _ui_sound := AudioStreamPlayer.new()
var _step_sound := AudioStreamPlayer.new()


func _init(w: Node3D, m: GameMap, h: Hud, c: Picker) -> void:
	world = w
	map = m
	hud = h
	picker = c


func _ready() -> void:
	sim = Sim.new(map)
	sim.names = Net.names.duplicate()
	add_child(camera)
	camera.rotation_order = EULER_ORDER_YXZ
	camera.near = 0.05
	camera.far = 300.0
	camera.make_current()
	for p in [_shot_sound, _ui_sound, _step_sound]:
		add_child(p)
	_step_sound.stream = Art.footsteps()
	_step_sound.max_polyphony = 3
	for i in 12:
		var d := Art.dart()
		var trail := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.004
		cone.bottom_radius = 0.03
		cone.height = 1.6
		cone.radial_segments = 8
		cone.material = _flat(Color(1, 1, 1, 0.3))
		trail.mesh = cone
		trail.position.z = 0.95
		trail.rotation.x = PI / 2
		d.add_child(trail)
		d.visible = false
		add_child(d)
		_dart_pool.append(d)
	for i in 32:
		var n := Node3D.new()
		var d := Art.dart()
		d.scale = Vector3.ONE * 1.5
		n.add_child(d)
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.262
		torus.outer_radius = 0.298
		torus.material = _flat(Color("#ffd21f"))
		ring.mesh = torus
		ring.position.y = -0.1
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(ring)
		n.visible = false
		add_child(n)
		_drop_pool.append(n)
	for b in sim.bodies:
		var p := Person.new(b.i, b.team)
		add_child(p)
		people.append(p)
	Net.roster_changed.connect(_roster)
	picker.picked.connect(_pick)
	_roster()
	if Net.is_host():
		for i in Sim.COUNT:
			if Net.slots[i] != 0 and Net.players.has(Net.slots[i]):
				sim.bodies[i].gun = Net.players[Net.slots[i]].gun
				sim.bodies[i].pick = sim.bodies[i].gun
	_face_forward()


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func me() -> Sim.Body:
	var k := Net.my_slot()
	return sim.bodies[k] if k >= 0 else null


func _roster() -> void:
	sim.names = Net.names.duplicate()
	sim.set_level(Net.level, Net.slots)
	var mine := me()
	for p in people:
		var i := people.find(p)
		p.tag.text = sim.who(i)
		p.tag.visible = mine != null and p.team == mine.team


func _face_forward() -> void:
	var b := me()
	if b:
		my_pos = b.pos
		aim = Vector2(b.yaw, 0.0)
	zoom = false


# ---- input ----

func _turn_speed() -> float: # bigger blasters turn slower
	var b := me()
	return Sim.GUNS[b.gun].turn if b and not b.out else 1.0


func _unhandled_input(e: InputEvent) -> void:
	if paused or Net.running == false:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s: float = (0.0009 if zoom else 0.0024) * _turn_speed() * Settings.data.mouse
		aim.x = wrapf(aim.x - e.relative.x * s, -PI, PI)
		aim.y = clampf(aim.y - e.relative.y * s, -Sim.MAX_PITCH, Sim.MAX_PITCH)
	elif _spectating() and (e.is_action_pressed("fire") or e.is_action_pressed("scope")):
		_watch_next(1 if e.is_action_pressed("fire") else -1)
	elif e.is_action_pressed("fire"):
		shots += 1
	elif e.is_action_pressed("use"):
		uses += 1
	elif e.is_action_pressed("climb"):
		climbs += 1
	elif e.is_action_pressed("scope"):
		zoom = not zoom
	else:
		for k in 3:
			if e.is_action_pressed("blaster_%d" % (k + 1)):
				if choosing:
					_pick(k)


func _pick(gun: int) -> void:
	Settings.put("gun", gun)
	Net.me.gun = gun
	picker.choose(gun)
	_ui("load")


## Shows or hides the blaster cards. The mouse is free while they are up.
func set_choosing(on: bool) -> void:
	if on == choosing:
		return
	choosing = on
	picker.visible = on
	if on:
		picker.choose(Net.me.gun)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func _input_now() -> PackedFloat32Array:
	var v := Vector2.ZERO if paused else Input.get_vector("left", "right", "back", "forward")
	return PackedFloat32Array([v.x, v.y, aim.x, aim.y, shots % 4096, uses % 4096, Net.me.gun, climbs % 4096, _held_keys()])


func _held_keys() -> int:
	if paused:
		return 0
	return (1 if Input.is_physical_key_pressed(KEY_SHIFT) else 0) | (2 if Input.is_physical_key_pressed(KEY_CTRL) else 0)


# ---- every frame ----

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if not paused:
		aim.x += Input.get_axis("turn_right", "turn_left") * 2.4 * _turn_speed() * dt
	if Net.running:
		if Net.is_host():
			_run(dt)
		else:
			_follow(dt)
	if sim.new_round:
		sim.new_round = false
		_beep = 4
		watching = -1
		_face_forward()
		for p in people:
			p.last_out = false
			p.last_ammo = 1
	var mine := me()
	if not paused and Net.running:
		set_choosing(mine != null and not mine.out and sim.pause == 0.0 and sim.clock < Sim.COUNTDOWN)
	_draw_world(dt)
	_draw_camera(dt)
	_update_hud()


func _run(dt: float) -> void:
	var was := sim.round_no
	var humans := {}
	for i in Sim.COUNT:
		var id: int = Net.slots[i]
		if id == 1:
			humans[i] = _input_now()
		elif id != 0:
			humans[i] = Net.inputs.get(id, PackedFloat32Array([0, 0, sim.bodies[i].yaw, 0, 0, 0, Net.players[id].gun if Net.players.has(id) else 1, 0, 0]))
	sim.step(dt, humans)
	if sim.round_no != was and Net.seat_waiting(): # latecomers join in between rounds
		for i in Sim.COUNT:
			var id: int = Net.slots[i]
			if id != 0 and Net.players.has(id) and Net.names[i] != sim.names[i]:
				sim.bodies[i].gun = Net.players[id].gun
				sim.bodies[i].pick = sim.bodies[i].gun
				sim.bodies[i].kills = 0 # they start fresh, not with the computer player's score
				sim.bodies[i].deaths = 0
		Net._send_roster()
	_send_t += dt
	if _send_t > 0.033 or sim.winner >= 0:
		_send_t = 0.0
		Net.send_state(sim.pack())
	if sim.winner >= 0:
		Net.end_match(sim.winner, sim.score)


func _follow(dt: float) -> void:
	_send_t += dt
	if _send_t > 0.016:
		_send_t = 0.0
		Net.send_input(_input_now())
	if Net.latest != _last_state:
		_last_state = Net.latest
		sim.unpack(_last_state)
	sim.follow(dt)
	sim.clock += dt
	# move my own view right away, then ease toward what the host says
	var b := me()
	if not b or b.out:
		return
	if b.climbing:
		my_pos = b.pos
	elif sim.clock >= Sim.COUNTDOWN and sim.pause == 0.0:
		var inp := _input_now()
		my_pos = sim.move(my_pos, b.gun, inp[Sim.MX], inp[Sim.MZ], aim.x, dt * sim.pace(sim.can_sprint(b, inp), int(inp[Sim.HELD]) & 2 != 0))
		var gap := b.net_pos - my_pos
		if gap.length() > 2.5:
			my_pos = b.net_pos
		else:
			my_pos += gap * minf(1.0, dt * (1.0 if inp[Sim.MX] or inp[Sim.MZ] else 6.0))


## Whose eyes to look through: mine, or a teammate's once I am out.
func viewed() -> Sim.Body:
	var mine := me()
	if mine and not mine.out:
		return mine
	var list := _watchable()
	if list.is_empty():
		return sim.bodies[0]
	if not watching in list: # the one I was watching is out, so move on to the next
		var after := list.filter(func(i): return i > watching)
		watching = list[0] if after.is_empty() else after[0]
	return sim.bodies[watching]


func _spectating() -> bool:
	var mine := me()
	return mine == null or mine.out


## Who I can watch: teammates still in, or everyone still in if I am not on a team or my whole team is out.
func _watchable() -> Array:
	var mine := me()
	var all := range(Sim.COUNT).filter(func(i): return not sim.bodies[i].out)
	var team := all.filter(func(i): return not mine or sim.bodies[i].team == mine.team)
	return all if team.is_empty() else team


func _watch_next(step: int) -> void:
	var list := _watchable()
	if list.size() > 1:
		var k := list.find(viewed().i)
		watching = list[posmod(k + step, list.size())]
		_ui("click")


func _draw_world(dt: float) -> void:
	var view := viewed()
	for i in people.size():
		var b := sim.bodies[i]
		var p := people[i]
		p.visible = not b.out and b != view
		p.show_body(b, dt)
		if b.out and not p.last_out:
			_burst(Vector3(b.pos.x, 1.25, b.pos.y), Art.TEAM_COLOR[b.team])
			_sound_at("tag", Vector3(b.pos.x, 1.2, b.pos.y), 26.0)
			if b == me():
				_ui("out")
		p.last_out = b.out
		if p.last_ammo and not b.ammo and not b.out:
			var fwd := Vector3(-sin(b.yaw), 0, -cos(b.yaw))
			var muzzle: Vector3 = Vector3(b.pos.x, 1.4 - b.duck * Sim.CROUCH_DROP, b.pos.y) + fwd * (0.6 + Sim.GUNS[b.gun].length * 0.5)
			_puff(muzzle, fwd)
			if b == view:
				_kick = 1.0
				_shot_sound.stream = load("res://assets/sounds/shot%d.wav" % b.gun)
				_shot_sound.play()
			else:
				_sound_at("shot%d" % b.gun, muzzle, 45.0)
		elif not p.last_ammo and b.ammo and b == me() and not b.out:
			_ui("load")
		p.last_ammo = b.ammo
	for i in _dart_pool.size():
		var on := i < sim.darts.size()
		_dart_pool[i].visible = on
		if on and sim.darts[i].v.length_squared() > 0.01:
			_dart_pool[i].look_at_from_position(sim.darts[i].p, sim.darts[i].p + sim.darts[i].v, Vector3.UP if absf(sim.darts[i].v.normalized().y) < 0.99 else Vector3.RIGHT)
	var now := Time.get_ticks_msec()
	for i in _drop_pool.size():
		var on := i < sim.drops.size()
		_drop_pool[i].visible = on
		if on:
			_drop_pool[i].position = Vector3(sim.drops[i].x, 0.22 + sin(now / 300.0 + i) * 0.05, sim.drops[i].y)
			_drop_pool[i].rotation.y = now / 600.0
	for g in map.gates.size():
		var hinge: Node3D = world.get_node("Gates/Gate%d/Hinge" % g)
		var open: bool = sim.gates & (1 << g)
		hinge.rotation.y = lerpf(hinge.rotation.y, map.gates[g].swing * 1.6 if open else 0.0, minf(1.0, dt * 10.0))
		if (sim.gates ^ _was_gates) & (1 << g) and sim.clock > 0.3:
			_sound_at("gate", Vector3(map.gates[g].x, 1, map.gates[g].z), 25.0)
	_was_gates = sim.gates


func _draw_camera(dt: float) -> void:
	var b := viewed()
	var mine := b == me()
	if mine and Net.is_host():
		my_pos = b.pos
	var at := my_pos if mine else b.pos
	var yaw := aim.x if mine else b.yaw
	var pitch := aim.y if mine else b.pitch
	var key := "%d%d" % [b.gun, b.team]
	if key != _held_key:
		_held_key = key
		if _held:
			_held.queue_free()
		_held = Art.view_model(b.gun, b.team)
		camera.add_child(_held)
	if mine:
		_duck = move_toward(_duck, 1.0 if _held_keys() & 2 and not b.climbing else 0.0, dt / 0.16)
	else:
		_duck = b.duck
	_rush = move_toward(_rush, 1.0 if b.sprinting else 0.0, dt / 0.2)
	if not _last.is_empty():
		var d: float = at.distance_to(_last[0])
		if d < 1.0:
			var was := floori(_bob / PI)
			_bob += d * 3.4
			if floori(_bob / PI) != was and mine and b.lift == 0.0 and _duck < 0.5:
				_step_sound.volume_db = -16.0 if b.sprinting else -20.0
				_step_sound.play()
		_bob_amount += ((1.0 if d > 0.2 * dt else 0.0) - _bob_amount) * minf(1.0, dt * 8.0)
		var f := minf(1.0, dt * 10.0)
		_sway.x += (clampf(angle_difference(_last[1], yaw) * 1.6, -0.09, 0.09) - _sway.x) * f
		_sway.y += (clampf((pitch - _last[2]) * 1.6, -0.07, 0.07) - _sway.y) * f
	_last = [at, yaw, pitch]
	_kick *= pow(0.0008, dt)
	_held.position = Vector3(0.2 + sin(_bob) * 0.012 * _bob_amount + _sway.x * 0.4,
		-0.2 - absf(cos(_bob)) * 0.012 * _bob_amount - _sway.y * 0.4 + sin(Time.get_ticks_msec() / 900.0) * 0.002,
		-0.36 + _kick * 0.09) + Vector3(-0.02, -0.035, 0.03) * _rush
	_held.rotation = Vector3(_kick * 0.16 - _sway.y - 0.12 * _rush, _sway.x + 0.03 + 0.3 * _rush, _sway.x * 0.6)
	_held.get_node("tip").visible = b.ammo == 1
	zoom = zoom and mine and b.gun == 0
	_held.visible = not zoom
	camera.fov = 28.0 if zoom else Settings.data.fov + 7.0 * _rush
	camera.position = Vector3(at.x, Sim.EYE + absf(sin(_bob)) * 0.022 * _bob_amount + b.lift * 0.6 - smoothstep(0.0, 1.0, _duck) * Sim.CROUCH_DROP, at.y)
	camera.rotation = Vector3(pitch - b.lift * 0.25, yaw, b.lift * 0.22)


func _update_hud() -> void:
	var mine := me()
	var b := viewed()
	var t := mine.team if mine else 0
	hud.scope = zoom
	hud.team = b.team
	hud.score = sim.score
	hud.my_team = t if mine else -1
	hud.lineup = [0, 1].map(func(k): return sim.bodies.filter(func(o): return o.team == k).map(func(o): return not o.out))
	hud.time_left = maxf(0.0, Sim.ROUND_TIME - maxf(0.0, sim.clock - Sim.COUNTDOWN))
	hud.blaster = Sim.GUNS[b.gun].name
	hud.loaded = b.ammo == 1
	hud.energy = b.energy
	hud.tired = b.tired
	hud.playing = b == mine and not choosing
	var left := ceili(Sim.COUNTDOWN - sim.clock)
	hud.headline = ""
	hud.subline = ""
	if sim.pause > 0.0:
		hud.headline = sim.note
	elif left > 0:
		hud.headline = "Round %d" % sim.round_no
		hud.subline = ("Choose your blaster. Starts in %d" if choosing else "Starts in %d") % left
	if left < _beep and sim.pause == 0.0:
		_beep = left
		if left >= 0:
			_ui("beep" if left > 0 else "go")
	if sim.note != _was_note:
		_was_note = sim.note
		if sim.note.contains(" tagged "):
			hud.add_note(sim.note)
	if sim.hero != _was_hero:
		_was_hero = sim.hero
		hud.hero = ""
		if sim.hero >= 0:
			hud.show_hero(sim.who(sim.hero) if sim.hero != Net.my_slot() else "You", Art.TEAM_COLOR[sim.bodies[sim.hero].team])
			_ui("hero")
	hud.tip = ""
	if not mine:
		hud.tip = ("" if Net.me.side == Net.CHOOSING else "Watching. You join in when the next round starts.") if Net.players.size() <= Sim.COUNT else "Watching"
	elif mine.out:
		hud.tip = "You're out. Watching %s." % sim.who(b.i)
	elif left <= 0 and sim.pause == 0.0 and not mine.climbing:
		if sim.gate_near(my_pos) >= 0:
			hud.tip = "E  Open or close the gate"
		elif not map.window_by(my_pos).is_empty():
			hud.tip = "Space  Climb over the hedge" if Net.map_style == "garden" else "Space  Climb through the window"
		elif not mine.ammo:
			hud.tip = "Find a dart. They sit in yellow rings."
	if _spectating() and hud.tip != "" and _watchable().size() > 1:
		hud.tip = hud.tip.trim_suffix(".") + ".  Click to switch player"
	var board_up := not paused and Input.is_physical_key_pressed(KEY_TAB)
	picker.visible = choosing and not board_up
	hud.board = [0, 1].map(_team_rows) if board_up else []
	hud.queue_redraw()


## One team's lines on the scoreboard: [name, kills, deaths, is out, is me], best first.
func _team_rows(team: int) -> Array:
	var list := sim.bodies.filter(func(b): return b.team == team)
	list.sort_custom(func(a, b): return a.i < b.i if a.kills == b.kills and a.deaths == b.deaths else (a.deaths < b.deaths if a.kills == b.kills else a.kills > b.kills))
	return list.map(func(b): return [sim.who(b.i), b.kills, b.deaths, b.out, b == me()])


# ---- effects ----

func _ui(sound: String) -> void:
	_ui_sound.stream = load("res://assets/sounds/%s.wav" % sound)
	_ui_sound.play()


func _sound_at(sound: String, at: Vector3, reach: float) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = load("res://assets/sounds/%s.wav" % sound)
	p.max_distance = reach
	p.unit_size = 6.0
	p.finished.connect(p.queue_free)
	add_child(p)
	p.position = at
	p.play()


func _particles(at: Vector3, count: int, size: float, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = life
	p.position = at
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size * 1.3
	p.finished.connect(p.queue_free)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _burst(at: Vector3, color: Color) -> void: # team-coloured confetti
	var p := _particles(at, 40, 0.07, 1.3)
	var q := QuadMesh.new()
	var m := _flat(Color.WHITE)
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	p.mesh = q
	p.spread = 180.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -6, 0)
	p.angle_max = 360.0
	p.angular_velocity_max = 500.0
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = [0.0, 0.5, 0.75]
	g.colors = [color, Color.WHITE, Color("#ffd84a")]
	p.color_initial_ramp = g
	add_child(p)
	p.emitting = true


func _puff(at: Vector3, dir: Vector3) -> void: # a little air out of the barrel
	var p := _particles(at, 8, 0.12, 0.4)
	var s := SphereMesh.new()
	s.radial_segments = 8
	s.rings = 4
	var m := _flat(Color(0.96, 0.97, 0.98, 0.35))
	m.vertex_color_use_as_albedo = true
	s.material = m
	p.mesh = s
	p.direction = dir
	p.spread = 25.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, 0.3, 0)
	var g := Gradient.new()
	g.colors = [Color.WHITE, Color(1, 1, 1, 0)]
	p.color_ramp = g
	add_child(p)
	p.emitting = true
