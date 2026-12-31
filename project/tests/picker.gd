extends SceneTree
func _initialize():
	var m = load("res://scenes/main.tscn").instantiate(); root.add_child(m)
	var U = root.get_node("Updater")
	if not U.done: await U.finished
	await process_frame
	var N = root.get_node("Net")
	for style in ["house", "any"]:
		N.map_choice = style; N.play_solo()
		while not m.match_view: await process_frame
		var v = m.match_view; var s = v.sim; var last := false; var t0 := 0.0; var rounds := 0
		var over := [false]; N.match_ended.connect(func(_a, _b): over[0] = true, CONNECT_ONE_SHOT)
		print("build ", U.build, " map ", N.map_style)
		while not over[0] and is_instance_valid(v):
			if m.picker.visible != last:
				last = m.picker.visible
				if last:
					rounds += 1; t0 = s.clock
					m.picker.cards[rounds % 3].pressed.emit()
				else: print("  round ", s.round_no, " cards ", snappedf(t0, .1), "s to ", snappedf(s.clock, .1), "s, chose ", s.GUNS[rounds % 3].name, ", holding ", s.GUNS[v.me().gun].name)
			await process_frame
		print("  cards shown ", rounds, " times in ", s.round_no, " rounds, was tagged ", v.me().deaths if is_instance_valid(v) and v.me() else "-"); N.leave("")
		await process_frame
	quit()
