extends SceneTree
# Computer players of different levels against each other, straight through the rules, no drawing.
func _initialize(): go()
func go():
	var main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	while main.menu.screen != "main": await process_frame
	var S = load("res://scripts/sim.gd"); var N := int(OS.get_environment("N")) if OS.has_environment("N") else 12
	for style in ["house", "warehouse"]:
		root.get_node("Net").map_style = style; root.get_node("Net").map_number = 42
		await main._load_map("house" if style == "house" else style + " 42")
		for pair in [[0, 1], [1, 1], [1, 2], [0, 2]]:
			var won := [0, 0]; var kills := [0, 0]; var rounds := 0; var draws := 0; var walls := 0; var crouch := 0; var secs := 0.0; var t := Time.get_ticks_msec(); var ticks := 0
			for n in N:
				var s = S.new(main.map); var flip := n % 2; s.levels = [pair[flip], pair[1 - flip]]
				while s.winner < 0 and ticks < 60 * 60 * 20 * (n + 1):
					s.step(1 / 60.0, {}); ticks += 1
					for b in s.bodies:
						if b.crouching: crouch += 1
						if not b.out and not b.climbing and main.map.stuck(b.pos.x, b.pos.y, s.gates): walls += 1
				if s.winner >= 0: won[s.winner if not flip else 1 - s.winner] += 1
				rounds += s.round_no; draws += s.round_no - s.score[0] - s.score[1]
				for b in s.bodies: kills[b.team if not flip else 1 - b.team] += b.kills
			print("%s: %s vs %s, matches %s, kills %s, draws %d, round %.0f s, inside a wall %d, crouched frames %d, %.2f ms a step" % [style, S.LEVELS[pair[0]].name, S.LEVELS[pair[1]].name, won, kills, draws, ticks / 60.0 / rounds, walls, crouch, float(Time.get_ticks_msec() - t) / ticks])
	quit()
