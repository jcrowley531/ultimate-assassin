class_name Picker
extends Control
## The three blaster cards shown before each round. Click one, or press 1, 2 or 3.

signal picked(gun: int)

const STATS := [["Range", [1.0, 0.45, 0.22]], ["Running", [0.3, 0.75, 1.0]], ["Turning", [0.4, 1.0, 1.0]]]
var cards: Array[Button] = []


func _init(t: Theme) -> void:
	theme = t
	visible = false
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)


func _ready() -> void:
	var center := CenterContainer.new()
	center.mouse_filter = MOUSE_FILTER_IGNORE
	center.set_anchors_preset(PRESET_FULL_RECT)
	center.anchor_top = 0.34
	center.anchor_bottom = 0.9
	add_child(center)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	center.add_child(row)
	for g in 3:
		row.add_child(_card(g))


func _card(g: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(290, 330)
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(func(): picked.emit(g))
	cards.append(b)
	var col := VBoxContainer.new()
	col.mouse_filter = MOUSE_FILTER_IGNORE
	col.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 20)
	col.add_theme_constant_override("separation", 8)
	b.add_child(col)
	var title := Label.new()
	title.text = "%d  %s" % [g + 1, Sim.GUNS[g].name]
	title.add_theme_font_override("font", load("res://assets/fonts/title.woff2"))
	title.add_theme_font_size_override("font_size", 32)
	col.add_child(title)
	col.add_child(_picture(g))
	for s in STATS:
		var r := HBoxContainer.new()
		r.mouse_filter = MOUSE_FILTER_IGNORE
		col.add_child(r)
		var l := Label.new()
		l.text = s[0]
		l.custom_minimum_size.x = 84
		l.add_theme_font_size_override("font_size", 19)
		r.add_child(l)
		var bar := ProgressBar.new()
		bar.mouse_filter = MOUSE_FILTER_IGNORE
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.step = 0.01
		bar.value = s[1][g]
		bar.custom_minimum_size.y = 10
		bar.size_flags_horizontal = SIZE_EXPAND_FILL
		bar.size_flags_vertical = SIZE_SHRINK_CENTER
		for part in [["background", Color(0.5, 0.58, 0.7, 0.35)], ["fill", Color("#ff6a12")]]:
			var box := StyleBoxFlat.new()
			box.bg_color = part[1]
			box.set_corner_radius_all(5)
			bar.add_theme_stylebox_override(part[0], box)
		r.add_child(bar)
	return b


func _picture(g: int) -> Control: # the real 3D model, seen from the side
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	holder.size_flags_vertical = SIZE_EXPAND_FILL
	var v := SubViewport.new()
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	holder.add_child(v)
	var gun := Art.part("gun%d" % g, true, v)
	var mid := gun.mesh.get_aabb().get_center()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(0.36, gun.mesh.get_aabb().size.z * 0.72)
	cam.near = 0.01
	v.add_child(cam)
	cam.look_at_from_position(mid + Vector3(2, 0.5, 0.5), mid)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 60, 0)
	sun.light_energy = 1.3
	v.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.6
	cam.environment = env
	return holder


func choose(gun: int) -> void:
	for g in 3:
		var on := g == gun
		cards[g].theme_type_variation = "Chosen" if on else ""
		for l in cards[g].find_children("*", "Label", true, false):
			l.add_theme_color_override("font_color", Menu.INK if on else Menu.PAPER)
