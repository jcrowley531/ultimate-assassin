extends SceneTree
# Builds many random maps and checks each one can really be played.
func _initialize(): go()
func go():
	var N = int(OS.get_environment("N")) if OS.has_environment("N") else 25
	for style in load("res://scripts/map_gen.gd").STYLES:
		var worst := 0; var bad := []; var rooms := []; var spots := []; var win := []; var props := []; var lone := 0
		for n in range(1, N + 1):
			var t := Time.get_ticks_msec(); var g = load("res://scripts/map_gen.gd").new(); g.style = style; g.rng.seed = n * 7919 + 17
			var w: Node3D = g._build(); root.add_child(w); await physics_frame; await physics_frame
			var m = load("res://scripts/game_map.gd").new(w); worst = maxi(worst, Time.get_ticks_msec() - t)
			var why := ""
			for team in 2: for x in [-14, -7, 0, 7, 14]: if m.stuck(x, 29.5 * (1 - 2 * team), 0): why += " spawn blocked"
			if m.route(Vector2(0, 29.5), Vector2(0, -29.5)).size() < 2: why += " no way across"
			for r in g.rooms:
				var ok := false
				for i in m.nodes.size(): if r.has_point(m.nodes[i]) and m.nav.get_id_path(m._near_node(Vector2(0, 29.5)), i).size() > 0: ok = true; break
				if not ok: why += " room cut off"
			for s in m.spots: if m.nav.get_id_path(m._near_node(Vector2(0, 29.5)), m._near_node(s)).is_empty(): why += " dart out of reach"
			if m.ray(Vector3(0,1.5,29.5), Vector3(0,1.5,-29.5), 15) > 1 and m.ray(Vector3(-7,1.5,29.5), Vector3(7,1.5,-29.5), 15) > 1: why += " open sight spawn to spawn"
			if why != "": bad.append([n, why])
			rooms.append(g.rooms.size()); spots.append(m.spots.size()); win.append(g.windows.size()); props.append(g.placed.size())
			w.queue_free(); await process_frame
		print("%s: %d maps, bad %s, rooms %d-%d, windows %d-%d, props %d-%d, darts %d-%d, slowest %d ms" % [style, N, bad, rooms.min(), rooms.max(), win.min(), win.max(), props.min(), props.max(), spots.min(), spots.max(), worst])
	quit()
