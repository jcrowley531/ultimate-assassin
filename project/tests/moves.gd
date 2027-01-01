extends SceneTree
# Sprint and crouch: speeds, the 3 s burst, the 10 s refill, and being harder to hit.
func _initialize():
	var main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	while main.menu.screen != "main": await process_frame
	var N = root.get_node("Net"); N.map_choice = "house"; N.play_solo()
	while not main.match_view: await process_frame
	var s = main.match_view.sim; main.match_view.set_process(false); var S = load("res://scripts/sim.gd")
	var me = s.bodies[0]; me.gun = 1
	for b in s.bodies: if b.i > 0: b.out = b.team == 0; b.pos = Vector2(22 - b.i, -31)
	var inp = func(mz, held): return PackedFloat32Array([0, mz, PI / 2, 0, 0, 0, 1, 0, held])
	var hold = func(sec, mz, held):
		var p = me.pos; var d := 0.0
		for i in int(sec * 60): 
			for b in s.bodies: if b.i > 0: b.ammo = 0; b.think = 9; b.path = PackedVector2Array(); b.pos = Vector2(22 - b.i, -31)
			s.drops.clear(); s.step(1 / 60.0, {0: inp.call(mz, held)}); d += me.pos.distance_to(p); p = me.pos
		return snappedf(d / sec, .01)
	s.clock = 8.0; me.pos = Vector2(21, 30.8)
	print("walk ", hold.call(1, 1, 0), " crouch ", hold.call(1, 1, 2), " backwards+shift ", hold.call(1, -1, 1), " energy ", me.energy)
	me.pos = Vector2(21, 30.8); var n := 0
	while not me.tired: hold.call(1 / 60.0, 1, 1); n += 1; if n % 60 == 0: me.pos.x = 21
	print("burst lasted ", n / 60.0, " s"); print("sprint held while tired ", hold.call(1, 1, 1))
	while not me.tired: hold.call(1 / 60.0, 1, 1)
	hold.call(.5, 0, 0); n = 0; me.pos = Vector2(21, 30.8); print("let go for half a second: bar ", snappedf(me.energy, .01), " can sprint ", not me.tired)
	while not me.tired: hold.call(1 / 60.0, 1, 1); n += 1
	print("short sprint of ", n / 60.0, " s"); hold.call(3.5, 0, 0); me.pos = Vector2(21, 30.8); print("sprint ", hold.call(1, 1, 1))
	# a dart at head height misses someone crouching
	s.bodies[1].out = false # a teammate keeps the round going
	for held in [0, 2]:
		me.out = false; me.pos = Vector2(0, 29); hold.call(.5, 0, held); var d = S.Dart.new(); d.p = Vector3(0, 1.6, 22); d.v = Vector3(0, 0, 50); d.reach = 30; d.by = 9; s.darts.append(d); hold.call(.4, 0, held); print("crouched " if held else "standing ", "hit: ", me.out, " duck ", me.duck)
	quit()
