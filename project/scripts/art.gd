class_name Art
extends RefCounted
## Loads models and builds players, blasters and darts from them.

const TEAM_COLOR: Array[Color] = [Color("#2f7de1"), Color("#e8611a")]
static var _meshes := {}
static var _mats := {}


static func mesh(file: String) -> Mesh:
	if not _meshes.has(file):
		var root: Node = load("res://assets/models/%s.glb" % file).instantiate()
		_meshes[file] = root.find_children("*", "MeshInstance3D", true, false)[0].mesh
		root.free()
	return _meshes[file]


## close_up materials are for the blaster in your own hands: they never poke into walls.
static func material(shiny: bool, close_up := false) -> StandardMaterial3D:
	var key := "%s%s" % [shiny, close_up]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.38 if shiny else 0.8
		m.rim_enabled = true
		m.rim = 0.25
		if close_up:
			m.use_z_clip_scale = true
			m.z_clip_scale = 0.25
		_mats[key] = m
	return _mats[key]


static func part(file: String, shiny: bool, parent: Node, at := Vector3.ZERO, close_up := false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh(file)
	m.material_override = material(shiny, close_up)
	m.position = at
	if close_up:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


## Soft footsteps, a different one each time. Several can overlap, so a new step never cuts off the last one.
static func footsteps() -> AudioStreamRandomizer:
	var r := AudioStreamRandomizer.new()
	for i in 4:
		r.add_stream(-1, load("res://assets/sounds/step%d.wav" % i))
	r.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	r.random_pitch = 1.08
	r.random_volume_offset_db = 1.5
	return r


static func dart() -> Node3D:
	var n := Node3D.new()
	part("dart", true, n)
	return n


## The blaster and hands seen in first person. The "tip" child is the loaded dart.
static func view_model(gun: int, team: int) -> Node3D:
	var n := Node3D.new()
	part("gun%d" % gun, true, n, Vector3.ZERO, true)
	part("hands%d%d" % [gun, team], false, n, Vector3.ZERO, true)
	part("tip%d" % gun, true, n, Vector3.ZERO, true).name = "tip"
	n.scale = Vector3.ONE * 0.62
	return n
