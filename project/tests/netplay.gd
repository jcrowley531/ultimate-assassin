extends SceneTree
var role = OS.get_environment("ROLE")
var N; var main
func say(a): print("[%s] %s" % [role, a])
func secs(t): await create_timer(t).timeout
func hold(action, on): 
	if on: Input.action_press(action)
	else: Input.action_release(action)
func tap(action):
	var e = InputEventAction.new(); e.action = action; e.pressed = true; main.match_view._unhandled_input(e)
func _initialize(): go()
func go():
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	for i in 6: await process_frame
	N = root.get_node("Net")
	N.closed.connect(func(r): say("closed: '%s'" % r)); N.match_ended.connect(func(w, s): say("match ended %s %s, menu text: %s" % [w, s, main.menu._message]))
	if role == "host":
		N.me = {name="Hostess", gun=1, side=0}; say("host_direct -> '%s'" % N.host_direct())
		await secs(4); say("players %s" % [N.players]); N.map_choice = "any"; N.start_match()
		while not main.match_view: await process_frame
		say("FINGER %s %d %s" % [N.map_style, N.map_number, str(main.map.solids).md5_text()])
		var s = main.match_view.sim
		var k = -1
		for i in 10: if N.names[i] == "Bobby": k = i
		say("Bobby is body %d team %d gun %d" % [k, s.bodies[k].team, s.bodies[k].gun])
		for b in s.bodies: if b.i != k and b.i != 0: b.pos = Vector2(-22 + b.i * .8, -31) if b.team else Vector2(22 - b.i * .8, 31)
		s.bodies[k].pos = Vector2(10, -29)
		await secs(7.2); var p = s.bodies[k].pos; await secs(1.0); say("Bobby moved %.2f m in 1 s (rifle/pistol speed %.1f)" % [p.distance_to(s.bodies[k].pos), s.GUNS[s.bodies[k].gun].move])
		await secs(1.5); say("Bobby ammo after firing: %d, darts+drops %d" % [s.bodies[k].ammo, s.darts.size() + s.drops.size()])
		await secs(3.5); say("late joiner seated yet? %s" % [N.names])
		s.pause = 0.01; await secs(1.0); say("after new round: %s round %d" % [N.names, s.round_no])
		await secs(3.0); say("after Bobby quits: players %d names %s" % [N.players.size(), N.names])
		s.bodies[2].kills = 3; s.bodies[7].deaths = 4; s.score = [2, 2]
		for b in s.bodies: if b.team == 1: b.out = true
		await secs(6.0); say("BOARD %s" % [s.bodies.map(func(b): return [b.kills, b.deaths])]); say("running %s, players still connected %d" % [N.running, N.players.size()]); 
		main.menu.open("lobby"); N.start_match(); await secs(1.0); say("REMATCH %s %d" % [N.map_style, N.map_number]); say("rematch running %s" % N.running); await secs(1.0); N.leave(""); 
	else:
		if role == "late": await secs(13.0)
		else: await secs(1.5)
		N.me = {name="Bobby" if role == "bobby" else "Late Larry", gun=2, side=1 if role == "bobby" else 0}; N.join_direct("127.0.0.1")
		await secs(1.5); say("SCREEN %s running %s" % [main.menu.screen, N.running]); main.menu._pick_team(1 if role == "bobby" else 0); await secs(.3); say("then %s side %d" % [main.menu.screen, N.me.side]); say("lobby sees %s" % [N.players])
		if role == "bobby":
			while not main.match_view: await process_frame
			var v = main.match_view; say("FINGER %s %d %s" % [N.map_style, N.map_number, str(main.map.solids).md5_text()]); say("my slot %d, tag names shown: %s" % [N.my_slot(), v.people.filter(func(q): return q.tag.visible).map(func(q): return q.tag.text)])
			await secs(1.5); say('cards up %s'%v.choosing); v._pick(0); await secs(.5); say('gun after picking sniper %d'%v.me().gun); v._pick(2); await secs(5.1); say('cards up %s'%v.choosing); hold("forward", true); var worst = 0.0
			for i in 90: await process_frame; worst = maxf(worst, v.my_pos.distance_to(v.me().net_pos))
			hold("forward", false); say("largest gap between my view and the host while running %.2f m" % worst)
			var ev = func(code, on): var e = InputEventKey.new(); e.physical_keycode = code; e.pressed = on; Input.parse_input_event(e)
			ev.call(KEY_SHIFT, true); hold("forward", true); worst = 0.0; await secs(.2); var a0 = v.my_pos; var sp = false
			for i in 40: await process_frame; worst = maxf(worst, v.my_pos.distance_to(v.me().net_pos)); sp = sp or v.me().sprinting
			say("SPRINTNET sprinting %s gap %.2f energy %.2f" % [sp, worst, v.me().energy]); ev.call(KEY_SHIFT, false); hold("forward", false)
			ev.call(KEY_CTRL, true); await secs(.5); say("CROUCHNET host says %s duck %.1f eye %.2f" % [v.me().crouching, v.me().duck, v.camera.position.y]); ev.call(KEY_CTRL, false)
			await secs(.3); tap("fire"); await secs(.6); say("I see my ammo %d" % v.me().ammo)
			await secs(6.4); v._pick(1) if v.choosing else null; await secs(.4); say("round %d cards %s gun %d quitting" % [v.sim.round_no, v.choosing, v.me().gun]); N.leave("")
		else:
			await secs(1.0); say("FINGER %s %d %s" % [N.map_style, N.map_number, str(main.map.solids).md5_text()]); say("watching: slot %d view '%s'" % [N.my_slot(), main.match_view.hud.tip])
			await secs(3.0); say("now slot %d" % N.my_slot())
			await secs(5.0); var vv = main.match_view; if vv: say("BOARD %s" % [vv.sim.bodies.map(func(b): return [b.kills, b.deaths])])
			await secs(9.0)
	await secs(.3); quit()
