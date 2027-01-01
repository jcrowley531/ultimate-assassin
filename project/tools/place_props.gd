extends SceneTree
# Takes the old furniture out of the original house's meshes and stands the models from assets/props in its place.
# Safe to run again. Run after tools/build_props.gd:   godot --headless -s tools/place_props.gd
# number of the box under "Solids": [model, which way its back faces (0 = +z, 90 = +x, 180 = -z, 270 = -x)]
const PUT := {85: ["sofa", 0], 86: ["trunk", 0], 87: ["tv", 270], 88: ["books", 90], 89: ["books", 90], 90: ["books", 90], 91: ["trunk", 0], 92: ["bed0", 180], 93: ["wardrobe", 90],
	94: ["console", 0], 95: ["books", 90], 96: ["dining", 0], 97: ["island", 0], 98: ["counter", 90], 99: ["counter_long", 0], 100: ["pool", 0], 101: ["sofa", 0], 102: ["bed1", 180], 103: ["wardrobe", 270],
	104: ["bed2", 180], 105: ["wardrobe", 90], 106: ["trunk", 0], 107: ["console", 0], 108: ["books", 90], 109: ["books", 90], 110: ["car", 0], 113: ["crate", 0], 114: ["crate", 90], 115: ["crate_big", 0],
	117: ["crate", 180], 118: ["crate", 0], 119: ["shed", 180], 122: ["crate", 90], 123: ["crate_big", 180], 124: ["crate_big", 90], 125: ["crate", 180], 126: ["crate", 0], 127: ["crate", 90], 128: ["crate", 0], 129: ["crate", 270], 130: ["crate", 90]}

func _init() -> void:
	var w: Node3D = load("res://scenes/world.tscn").instantiate()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/map.json"))
	if w.has_node("Props"): w.get_node("Props").free()
	var props := Node3D.new(); props.name = "Props"; w.add_child(props); props.owner = w
	var zones := []
	for i in PUT:
		var s: Array = data.solids[i]; var m := MeshInstance3D.new(); var turn := Basis(Vector3.UP, deg_to_rad(PUT[i][1]))
		m.name = "%s%d" % [PUT[i][0].capitalize().replace(" ", ""), i]; m.mesh = load("res://assets/props/%s.res" % PUT[i][0])
		m.transform = Transform3D(turn, Vector3(s[0] + s[1], 0, s[4] + s[5]) / 2)
		var info: Array = MapGen.PROPS.get({island = "counter", counter_long = "counter"}.get(PUT[i][0], PUT[i][0]))
		var size := Vector3(s[1] - s[0], s[3], s[5] - s[4]); var mine := Vector3({island = 2.8, counter_long = 8.2}.get(PUT[i][0], info[0]), info[2], info[1])
		if int(PUT[i][1]) % 180: size = Vector3(size.z, size.y, size.x)
		m.scale = (size / mine) # a few pieces in the house are slightly smaller or larger
		if (size / mine - Vector3.ONE).length() > 0.02: print(m.name, " scaled ", size / mine)
		props.add_child(m); m.owner = w
		var tall: float = 2.2 if PUT[i][0] == "car" else (3.6 if PUT[i][0] == "shed" else s[3] + 0.75); var edge := 0.5 if PUT[i][0] == "shed" else 0.13
		zones.append([AABB(Vector3(s[0] - edge, -0.02, s[4] - edge), Vector3(s[1] - s[0] + edge * 2, tall + 0.05, s[5] - s[4] + edge * 2)), AABB(Vector3(s[0] - 0.27 * (s[1] - s[0]), 0.0, s[4] - 0.27 * (s[5] - s[4])), Vector3(1.54 * (s[1] - s[0]), 0.06, 1.54 * (s[5] - s[4])))])
	for node: MeshInstance3D in w.get_node("House").get_children():
		var mat: String = String(node.name).to_lower(); var a: Array = node.mesh.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		if mat == "plaster": continue
		var keep := PackedInt32Array(); var gone := 0
		for k in range(0, ix.size(), 3):
			var hit := false
			if mat != "blob" and maxf(v[ix[k]].y, maxf(v[ix[k + 1]].y, v[ix[k + 2]].y)) < 0.05: keep.append_array([ix[k], ix[k + 1], ix[k + 2]]); continue # floors, rugs and paths stay
			for z in zones:
				var box: AABB = z[1] if mat == "blob" else z[0]
				if box.has_point(v[ix[k]]) and box.has_point(v[ix[k + 1]]) and box.has_point(v[ix[k + 2]]): hit = true; break
			if hit: gone += 1
			else: keep.append_array([ix[k], ix[k + 1], ix[k + 2]])
		if gone == 0: continue
		print(mat, ": took out ", gone, " of ", ix.size() / 3)
		if keep.is_empty(): node.free(); continue
		var used := {}; var order := PackedInt32Array(); var index := PackedInt32Array()
		for i in keep:
			if not used.has(i): used[i] = order.size(); order.append(i)
			index.append(used[i])
		var out := []; out.resize(Mesh.ARRAY_MAX)
		for c in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
			if a[c] == null: continue
			var from: Variant = a[c]; var to: Variant = from.duplicate(); to.resize(order.size())
			for i in order.size(): to[i] = from[order[i]]
			out[c] = to
		out[Mesh.ARRAY_INDEX] = index
		var st := SurfaceTool.new(); st.create_from_arrays(out); st.generate_tangents(); var file := "res://assets/meshes/world_%s.res" % mat; ResourceSaver.save(st.commit(), file, ResourceSaver.FLAG_COMPRESS); node.mesh = ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE)
	var ps := PackedScene.new(); ps.pack(w); print("saved ", ResourceSaver.save(ps, "res://scenes/world.tscn")); w.free(); quit()
