extends Node
## Switches between the menus and the match, and applies the graphics settings.

@onready var world: Node3D = $World
var _map_key := "house"      # which map is loaded
var _loading := 0
var menu := Menu.new()
var hud := Hud.new()
var picker: Picker
var match_view: MatchView
var map: GameMap
var backdrop := Camera3D.new()
var _spin := 0.0


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.visible = false
	layer.add_child(hud)
	picker = Picker.new(menu.theme)
	layer.add_child(picker)
	layer.add_child(menu)
	add_child(backdrop)
	backdrop.fov = 60
	Net.me.gun = clampi(Settings.data.gun, 0, 2)
	if MapGen.CHOICES.any(func(c): return c[0] == Settings.data.map):
		Net.map_choice = Settings.data.map
	Net.me.side = clampi(Settings.data.side, -1, 1)
	Net.level = clampi(Settings.data.level, 0, 2)
	if Settings.data.name != "":
		Net.me.name = Net.clean_name(Settings.data.name)
	Settings.changed.connect(_apply_settings)
	_apply_settings()
	Net.match_started.connect(_begin)
	Net.match_ended.connect(_ended)
	Net.closed.connect(_closed)
	menu.resume_pressed.connect(_pause.bind(false))
	menu.leave_match_pressed.connect(func(): Net.leave(""))
	menu.team_picked.connect(_pause.bind(false))
	await get_tree().physics_frame
	await get_tree().physics_frame
	map = GameMap.new(world)
	Updater.progress.connect(func(text: String): menu.open("wait", text))
	menu.open("wait", "")
	await preload("res://scripts/signed_updates.gd").check(Updater)
	menu.open("lobby" if Net.mode != "" else "main")


func _process(dt: float) -> void:
	if not match_view:
		_spin += dt * 0.08
		var x := sin(_spin) * 9.0
		backdrop.position = Vector3(x + 3, 3.4 + sin(_spin * 0.7) * 0.6, 30.5)
		backdrop.look_at(Vector3(x * 0.4 - 7, 1.9, 8))


func _begin() -> void:
	_clear_match()
	_loading += 1
	var mine := _loading
	var key := "house" if Net.map_style == "house" else "%s %d" % [Net.map_style, Net.map_number]
	if key != _map_key:
		menu.open("wait", "Building the map…")
		await get_tree().process_frame
		await get_tree().process_frame
		if mine != _loading:
			return
		await _load_map(key)
		if mine != _loading: # left, or a new match started meanwhile
			return
	match_view = MatchView.new(world, map, hud, picker)
	add_child(match_view)
	menu.close()
	hud.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Net.me.side == Net.CHOOSING and Net.my_slot() < 0: # joined halfway through: pick a team while watching
		match_view.paused = true
		menu.open("team")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _load_map(key: String) -> void:
	var fresh: Node3D = load("res://scenes/world.tscn").instantiate() if key == "house" else MapGen.make(Net.map_style, Net.map_number)
	remove_child(world)
	world.queue_free()
	world = fresh
	_map_key = key
	add_child(world)
	_apply_settings()
	await get_tree().physics_frame
	await get_tree().physics_frame
	map = GameMap.new(world)


func _clear_match() -> void:
	get_tree().paused = false
	if match_view:
		match_view.queue_free()
		match_view = null
	hud.visible = false
	picker.visible = false
	hud.notes.clear()
	hud.hero = ""
	backdrop.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _ended(winner: int, score: Array) -> void:
	_loading += 1
	var mine: Sim.Body = match_view.me() if match_view else null
	var text := "%s wins the match, %d to %d" % [Sim.TEAMS[winner], maxi(score[0], score[1]), mini(score[0], score[1])]
	if mine:
		text = ("You win! " if mine.team == winner else "You lost. ") + text + ".\nYour kills: %d. Your deaths: %d." % [mine.kills, mine.deaths]
	_clear_match()
	menu.open("result", text)
	if not mine or mine.team == winner:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/sounds/win.wav")
		p.finished.connect(p.queue_free)
		add_child(p)
		p.play()


func _closed(reason: String) -> void:
	_loading += 1
	_clear_match()
	menu.open("main", reason)


func _pause(on: bool) -> void:
	if not match_view:
		return
	match_view.paused = on
	match_view.set_choosing(false)
	if Net.mode == "solo":
		match_view.process_mode = PROCESS_MODE_DISABLED if on else PROCESS_MODE_INHERIT
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	if on:
		menu.open("pause")
	else:
		menu.close()


func _input(e: InputEvent) -> void:
	if e.is_action_pressed("menu") and match_view and menu.screen != "team":
		_pause(not match_view.paused)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and match_view and not match_view.paused:
		_pause(true)


func _apply_settings() -> void:
	var s: Dictionary = Settings.data
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, s.volume)))
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if s.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
	var q: int = clampi(s.quality, 0, 2)
	var v := get_viewport()
	v.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	v.scaling_3d_scale = [0.75, 1.0, 1.0][q]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 8192][q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([1, 2, 4][q])
	var env: Environment = world.get_node("Sky").environment
	env.ssao_enabled = q > 0
	env.glow_enabled = q > 0
	env.ssil_enabled = q == 2
	var grass: MultiMeshInstance3D = world.get_node("Grass")
	grass.multimesh.visible_instance_count = [6000, 14000, -1][q]
