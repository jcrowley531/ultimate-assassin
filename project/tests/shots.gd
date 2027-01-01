extends SceneTree
# Pictures of the menu and of a match from fixed spots. MAP picks the map, NUM its number, ONLY some of the spots, OUT the folder.
var main
var out := OS.get_environment("OUT") if OS.has_environment("OUT") else "/tmp/shots"
func wait(n): for i in n: await process_frame
func snap(name):
	RenderingServer.render_loop_enabled = true; await wait(4)
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name]); RenderingServer.render_loop_enabled = false
func _initialize(): go()
func go():
	DirAccess.make_dir_recursive_absolute(out); RenderingServer.render_loop_enabled = false # only draw the frames that are saved; needs --fixed-fps 60
	var S = root.get_node("Settings"); S.data.fullscreen = false; S.data.quality = int(OS.get_environment("Q")) if OS.has_environment("Q") else 1
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	var N = root.get_node("Net"); var map = OS.get_environment("MAP") if OS.has_environment("MAP") else "house"; var only = OS.get_environment("ONLY").split(" ", false)
	while main.menu.screen != "main": await process_frame
	if only.is_empty() or "menu" in only: await snap("menu")
	N.map_choice = map
	if OS.has_environment("NUM"): N.map_style = map; N.map_number = int(OS.get_environment("NUM")); N.map_choice = "again"
	N.play_solo()
	while not main.match_view: await process_frame
	var v = main.match_view; v.sim.clock = 9.0; v.set_process(false); v.choosing = false; main.picker.visible = false
	var spots := [["living", -7.9, 6.4, 1.0], ["living2", -15.5, 11.0, -1.0], ["kitchen", 11.4, 10.3, -1.7], ["hall", 0, 11.5, 0.0], ["books", -8.9, 7.0, -1.1], ["study", -6.0, -2.0, 2.44], ["bedroom", -6.5, -6.0, 0.75], ["pool", 14.3, -2.5, 2.0], ["yard", 1.5, 26, -.75], ["shed", -11, -27, 2.75], ["crates", 4.6, 28.0, 0.75]]
	if map != "house":
		spots = []
		for i in main.map.spots.size(): var p = main.map.spots[i]; spots.append(["%s%d" % [map, i], p.x, p.y, atan2(p.x, p.y) if i % 2 else atan2(-p.y, p.x)])
	for p in spots:
		if not only.is_empty() and not p[0] in only: continue
		var b = v.me(); b.pos = Vector2(p[1], p[2]); b.gun = 2; v.my_pos = b.pos; v.aim = Vector2(p[3], -0.12); b.yaw = p[3]; v.sim.note = ""
		for i in 14: v._draw_world(.016); v._draw_camera(.016)
		v._held.position = Vector3(.2, -.2, -.36); v._update_hud(); await snap(p[0])
	quit()
