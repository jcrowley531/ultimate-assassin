extends SceneTree
# Watching teammates once you're out, and the celebration for tagging all five. OUT = folder for pictures (needs a display and --fixed-fps 60).
func _initialize():
	RenderingServer.render_loop_enabled = false # only draw what is saved; needs --fixed-fps 60
	var main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	while main.menu.screen != "main": await process_frame
	var N = root.get_node("Net"); N.map_choice = "house"; N.play_solo()
	while not main.match_view: await process_frame
	var v = main.match_view; var s = v.sim; var me = v.me(); var out := OS.get_environment("OUT")
	s.clock = 8.0; await process_frame; await process_frame
	var still := func(): for b in s.bodies: b.ammo = 0; b.think = 99.0; b.path = PackedVector2Array()
	var click := func(a): still.call(); var e := InputEventAction.new(); e.action = a; e.pressed = true; v._unhandled_input(e); await process_frame; return v.viewed().i
	var mates = s.bodies.filter(func(b): return b.team == me.team and b != me).map(func(b): return b.i)
	still.call(); await process_frame; print("no dart hint: ", v.hud.tip); me.pos = Vector2(s.map.gates[0].x, s.map.gates[0].z); await process_frame; print("gate hint: ", v.hud.tip)
	print("me ", me.i, " mates ", mates, " while I'm in I see ", v.viewed().i)
	var shots = v.shots; me.out = true; await process_frame
	var seen := [v.viewed().i]; for i in 5: seen.append(await click.call("fire"))
	print("clicking goes ", seen, " | fired nothing ", v.shots == shots, " | back ", await click.call("scope"), " | tip: ", v.hud.tip)
	var now = v.viewed().i; s.bodies[now].out = true; await process_frame; print(now, " goes out, now watching ", v.viewed().i, " same team ", v.viewed().team == me.team)
	if out: await snap(out + "/watch.png")
	for i in mates: if i != v.viewed().i: s.bodies[i].out = true
	var last = v.viewed().i; print("only ", last, " left, click gives ", await click.call("fire"))
	# one of them tags all five
	var foes = s.bodies.filter(func(b): return b.team != me.team)
	for f in foes:
		print("  hero before this tag: ", s.hero) if f == foes[-1] else null
		f.out = false; f.pos = Vector2(0, 22); var d = s.Dart.new(); d.p = Vector3(0, 1.4, 24); d.v = Vector3(0, 0, -40); d.reach = 30; d.by = last; s.darts.append(d)
		for i in 8: still.call(); await process_frame
	print("hero is ", s.hero, " hud says '", v.hud.hero, "' note '", s.note, "' pause ", s.pause > 0)
	var c = load("res://scripts/sim.gd").new(main.map); c.unpack(s.pack()); print("a friend's copy sees hero ", c.hero, " round ", c.round_no, " note ", c.note)
	if out: await snap(out + "/hero.png")
	while s.pause > 0: await process_frame
	for i in 3: await process_frame
	print("next round: hero ", s.hero, " hud '", v.hud.hero, "' I'm in ", not me.out, " watching ", v.viewed() == me)
	quit()
func snap(f):
	RenderingServer.render_loop_enabled = true
	for i in 4: # drawing is slow here, so hold the celebration at 1.6 s
		root.get_child(-1).hud._hero_from = Time.get_ticks_msec() - 1600
		await process_frame
	root.get_texture().get_image().save_png(f); RenderingServer.render_loop_enabled = false
