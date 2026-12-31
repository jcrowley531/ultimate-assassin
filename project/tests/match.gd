extends SceneTree
# Plays whole matches with the computer in charge of everyone, as fast as possible.
func _initialize(): go()
func go():
	var main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	for i in 6: await process_frame
	var N = root.get_node("Net")
	N.map_choice = OS.get_environment("MAP") if OS.has_environment("MAP") else "house"
	N.play_solo()
	while not main.match_view: await process_frame
	N.slots[N.slots.find(1)] = 0   # nobody at the keyboard
	var v = main.match_view; var s = v.sim
	print("solids ", main.map.solids.size(), " links ok, nodes ", main.map.nodes.size())
	var tags := 0; var climbs := 0; var gates := 0; var note := ""; var was := {}; var g := 0; var still := {}; var worst := 0.0; var total := 0.0; var frames := 0; var stuck_t := 0.0; var inside := 0; var round_len := []; var r := 1; var res := []; var bytes := 0
	N.match_ended.connect(func(w, sc): res.append([w, sc]))
	while res.is_empty() and frames < 60 * 60 * 20:
		var c = s.clock; var p0 = s.bodies.map(func(b): return b.pos)
		var t = Time.get_ticks_usec(); await process_frame; t = (Time.get_ticks_usec() - t) / 1000.0
		frames += 1; total += t; worst = maxf(worst, t)
		bytes = maxi(bytes, s.pack().size())
		if s.note != note: note = s.note; if note.contains("tagged"): tags += 1
		if s.gates != g: gates += 1; g = s.gates
		if s.round_no != r or not res.is_empty(): r = s.round_no; round_len.append(snappedf(c, .1))
		for b in s.bodies:
			if b.climbing and not was.get(b.i, false): climbs += 1
			was[b.i] = b.climbing
			if not b.out and not b.climbing and main.map.stuck(b.pos.x, b.pos.y, s.gates): inside += 1
	print(N.map_style, " ", N.map_number, " result ", res, " rounds ", round_len, " tags ", tags, " climbs ", climbs, " gate moves ", gates, " frames inside a wall ", inside, " avg ms ", total / frames, " worst ms ", worst, " packet ", bytes, " kills ", s.bodies.map(func(b): return b.kills), " deaths ", s.bodies.map(func(b): return b.deaths))
	quit()
