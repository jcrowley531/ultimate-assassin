extends SceneTree
# Pictures of each prop on its own. PROPS="books sofa" picks some; OUT is the folder.
func _initialize(): go()
func go():
	var out = OS.get_environment("OUT") if OS.has_environment("OUT") else "/tmp/shots"; DirAccess.make_dir_recursive_absolute(out)
	var w = load("res://scenes/world.tscn").instantiate(); var env = w.get_node("Sky").environment.duplicate(); w.free()
	var we = WorldEnvironment.new(); we.environment = env; env.fog_enabled = false; root.add_child(we)
	var sun = DirectionalLight3D.new(); root.add_child(sun); sun.look_at_from_position(Vector3(4, 6, 5), Vector3.ZERO); sun.shadow_enabled = true; sun.light_energy = 0.9
	var fl = MeshInstance3D.new(); fl.mesh = PlaneMesh.new(); fl.mesh.size = Vector2(60, 60); fl.material_override = load("res://assets/materials/plaster.tres"); root.add_child(fl)
	var cam = Camera3D.new(); cam.fov = 40; root.add_child(cam); cam.make_current(); root.msaa_3d = Viewport.MSAA_4X
	var names = OS.get_environment("PROPS").split(" ", false); if names.is_empty(): names = Array(DirAccess.get_files_at("res://assets/props")).map(func(f): return f.get_basename())
	for n in names:
		var m = MeshInstance3D.new(); m.mesh = load("res://assets/props/%s.res" % n); root.add_child(m)
		var bb = m.mesh.get_aabb(); var tris = 0; var mats = []
		for s in m.mesh.get_surface_count(): tris += m.mesh.surface_get_array_index_len(s) / 3; var q = m.mesh.surface_get_material(s); mats.append(q.resource_path.get_file() if q else "-")
		print(n, " ", bb, " tris ", tris, " ", mats)
		var c = bb.get_center(); var r = bb.size.length() / 2
		var yaw = float(OS.get_environment("YAW")) if OS.has_environment("YAW") else 0.6
		cam.look_at_from_position(c + Vector3(sin(yaw), 0.45, cos(yaw)).normalized() * r * 2.1, c)
		for i in 3: await process_frame
		root.get_texture().get_image().save_png("%s/%s.png" % [out, n]); m.free()
	quit()
