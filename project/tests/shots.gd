extends SceneTree
# Loads the game, takes pictures of menus and of the match from fixed spots.
var main
func wait(n): for i in n: await process_frame
func snap(name):
	await wait(2)
	root.get_texture().get_image().save_png("/tmp/shots/%s.png" % name)
func _initialize():
	go()
func go():
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	var S = root.get_node("Settings"); S.data.fullscreen=false; S.data.quality=int(OS.get_environment("Q")) if OS.has_environment("Q") else 1
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	var N = root.get_node("Net")
	await wait(8); await snap("menu")
	N.play_solo(); await wait(2)
	var v = main.match_view
	print("solids ", main.map.solids.size(), " nodes ", main.map.nodes.size())
	v.sim.clock = 4.0
	v.set_process(false)
	for p in [["living",-9,9.5,0.6,0,1],["kitchen",5,11,-1.2,-.05,2],["hall",0,11,0,0,0],["books",-9.5,-2.8,1.2,0,1],["window",-6.8,14.2,0,0,2],["yard",-8,27,-.5,.02,0],["back",-20,-28,-2.6,.05,1],["side",21,16,0,0,1]]:
		var b = v.me(); b.pos = Vector2(p[1],p[2]); b.gun = p[5]; v.my_pos=b.pos; v.aim = Vector2(p[3],p[4]); b.yaw=p[3]
		if p[0]=="hall":
			for k in [1,2,5,6,7]: v.sim.bodies[k].pos = Vector2(-1.8+k*.5, 5.5-k*.4); v.sim.bodies[k].yaw = .6*k; v.sim.bodies[k].out=false
		v.sim.note=""
		for i in 14: v._draw_world(.016); v._draw_camera(.016)
		v._held.position=Vector3(.2,-.2,-.36)
		v._update_hud(); await snap(p[0])
	v.zoom=true; var b2=v.me(); b2.gun=0; b2.pos=Vector2(-8,27); v.aim=Vector2(-.3,0); v._draw_camera(.016); v._update_hud(); await snap("scope")
	main._pause(true); await snap("pause")
	quit()
