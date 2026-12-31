extends SceneTree
# Builds project settings, materials and scenes/world.tscn from the models and map data. Already run once for you.
# Run again only to rebuild from scratch: it overwrites scenes/world.tscn and assets/materials.
#   godot --headless --script tools/build_world.gd

func _init() -> void:
	_settings()
	_world()
	quit()

func _settings() -> void:
	var keys := {forward = [KEY_W, KEY_UP], back = [KEY_S, KEY_DOWN], left = [KEY_A], right = [KEY_D], turn_left = [KEY_LEFT], turn_right = [KEY_RIGHT],
		fire = [KEY_F], use = [KEY_E], climb = [KEY_SPACE], scope = [KEY_Q], blaster_1 = [KEY_1], blaster_2 = [KEY_2], blaster_3 = [KEY_3], menu = [KEY_ESCAPE]}
	for a in keys:
		var ev := []
		for k in keys[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			ev.append(e)
		if a in ["fire", "scope"]:
			var m := InputEventMouseButton.new()
			m.button_index = MOUSE_BUTTON_LEFT if a == "fire" else MOUSE_BUTTON_RIGHT
			ev.append(m)
		ProjectSettings.set_setting("input/" + a, {deadzone = 0.2, events = ev})
	ProjectSettings.save()

func tex(n: String) -> Texture2D:
	return load("res://assets/textures/%s.png" % n)

func _materials() -> Dictionary:
	var out := {}
	# name: [roughness, metallic, has a normal map, normal strength]
	var list := {grass = [1.0, 0.0, false], siding = [0.7, 0.0, true], plaster = [0.95, 0.0, true], floor = [0.4, 0.0, true], boards = [0.85, 0.0, true], wood = [0.6, 0.0, true],
		brick = [0.95, 0.0, true], shingle = [0.95, 0.0, true], concrete = [0.95, 0.0, true], asphalt = [1.0, 0.0, true], tile = [0.22, 0.0, true], cloth = [1.0, 0.0, true],
		matte = [0.75, 0.0, false], gloss = [0.2, 0.0, false], metal = [0.35, 0.85, false], glass = [0.05, 0.6, false], glow = [1.0, 0.0, false], blob = [1.0, 0.0, false]}
	for n in list:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = list[n][0]
		m.metallic = list[n][1]
		if FileAccess.file_exists("res://assets/textures/%s.png" % n):
			m.albedo_texture = tex(n)
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if list[n][2]:
			m.normal_enabled = true
			m.normal_texture = tex(n + "_n")
			m.normal_scale = 0.8
		if n == "glow":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(1.5, 1.5, 1.5)
		if n == "blob":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(1, 1, 1, 0.4)
			m.render_priority = -1
		if n == "cloth":
			m.rim_enabled = true
			m.rim = 0.2
		ResourceSaver.save(m, "res://assets/materials/%s.tres" % n)
		out[n] = load("res://assets/materials/%s.tres" % n)
	for n in ["leaf", "grass"]:
		var s := ShaderMaterial.new()
		s.shader = load("res://shaders/%s.gdshader" % n)
		if n == "leaf":
			s.set_shader_parameter("leaf", tex("leaf"))
		var key := "leaf" if n == "leaf" else "blades"
		ResourceSaver.save(s, "res://assets/materials/%s.tres" % key)
		out[key] = load("res://assets/materials/%s.tres" % key)
	return out

func add(parent: Node, n: Node, name: String, root: Node) -> Node:
	n.name = name
	parent.add_child(n)
	n.owner = root
	return n

func box(s: Array) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(s[1] - s[0], s[3] - s[2], s[5] - s[4])
	c.shape = b
	c.position = Vector3(s[0] + s[1], s[2] + s[3], s[4] + s[5]) / 2.0
	return c

func models(file: String, parent: Node, mats: Dictionary, root: Node) -> void:
	var g: Node = load("res://assets/models/%s.glb" % file).instantiate()
	for m in g.find_children("*", "MeshInstance3D", true, false):
		var mat := String(m.name)
		var i := MeshInstance3D.new()
		var saved := "res://assets/meshes/%s_%s.res" % [file, mat]
		ResourceSaver.save(m.mesh, saved, ResourceSaver.FLAG_COMPRESS)
		i.mesh = load(saved)
		i.material_override = mats[mat]
		if mat in ["blob", "glow", "grass"]:
			i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add(parent, i, mat.capitalize(), root)
	g.free()

func _world() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/materials")
	DirAccess.make_dir_recursive_absolute("res://assets/meshes")
	var mats := _materials()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/map.json"))
	var w := Node3D.new()
	w.name = "World"
	models("world", add(w, Node3D.new(), "House", w), mats, w)
	var gate_ids: Array = data.gates.map(func(g): return int(g.box))
	var solids := add(w, StaticBody3D.new(), "Solids", w)
	solids.collision_mask = 0
	for i in data.solids.size():
		if not i in gate_ids:
			add(solids, box(data.solids[i]), "Box%d" % i, w)
	var gates := add(w, Node3D.new(), "Gates", w)
	for i in 4:
		var g := data.gates[i] as Dictionary
		var body := StaticBody3D.new()
		body.collision_layer = 2 << i
		body.collision_mask = 0
		add(gates, body, "Gate%d" % i, w)
		add(body, box(data.solids[gate_ids[i]]), "Shape", w)
		var hinge := Node3D.new()
		hinge.position = Vector3(g.hx, 0, g.z)
		models("gate%d" % i, add(body, hinge, "Hinge", w), mats, w)
	# grass blades
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var blade: Node = load("res://assets/models/blade.glb").instantiate()
	mm.mesh = blade.find_children("*", "MeshInstance3D", true, false)[0].mesh
	blade.free()
	var raw := FileAccess.get_file_as_bytes("res://assets/data/lawn.bin").to_float32_array()
	mm.instance_count = raw.size() / 12
	mm.buffer = raw
	ResourceSaver.save(mm, "res://assets/data/grass.res", ResourceSaver.FLAG_COMPRESS)
	var grass := MultiMeshInstance3D.new()
	grass.multimesh = load("res://assets/data/grass.res")
	grass.material_override = mats.blades
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add(w, grass, "Grass", w)
	# light
	var sun := DirectionalLight3D.new()
	sun.look_at_from_position(Vector3(29, 41, 24), Vector3.ZERO)
	sun.light_color = Color("#ffedd0")
	sun.light_energy = 1.7
	sun.light_angular_distance = 0.5
	sun.shadow_enabled = true
	sun.shadow_blur = 0.8
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 85.0
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.5
	add(w, sun, "Sun", w)
	var env := Environment.new()
	var sky := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = tex("sky")
	sky.sky_material = pano
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 0.9
	env.ssao_intensity = 2.2
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#cfe2ee")
	env.fog_depth_begin = 45.0
	env.fog_depth_end = 170.0
	env.fog_density = 0.75
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add(w, we, "Sky", w)
	# inside, light comes from the lamps and windows and not from the open sky
	var probe := ReflectionProbe.new()
	probe.position = Vector3(0, 1.4, 0)
	probe.size = Vector3(36.1, 3.4, 26.1)
	probe.origin_offset = Vector3(0, 0.3, 5.0)
	probe.interior = true
	probe.box_projection = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color("#fff0dc")
	probe.ambient_color_energy = 0.42
	probe.intensity = 0.5
	probe.blend_distance = 0.02
	add(w, probe, "IndoorLight", w)
	var lamps := add(w, Node3D.new(), "Lamps", w)
	var n := 0
	for p in [[-10.7, 8, 1.1], [10.7, 8, 1.1], [-10.7, -0.5, 1.1], [10.7, -0.5, 1.1], [-7.2, -8.5, 0.9], [7.2, -8.5, 0.9], [-14.5, -8.5, 0.9], [14.5, -8.5, 0.9], [0, 8, 0.8], [0, -8, 0.8]]:
		var l := OmniLight3D.new()
		l.position = Vector3(p[0], 2.4, p[1])
		l.light_color = Color("#ffdca8")
		l.light_energy = p[2]
		l.omni_range = 9.0
		l.omni_attenuation = 1.2
		l.light_specular = 0.4
		n += 1
		add(lamps, l, "Lamp%d" % n, w)
	var ps := PackedScene.new()
	ps.pack(w)
	print("world saved: ", ResourceSaver.save(ps, "res://scenes/world.tscn"))
	w.free()
