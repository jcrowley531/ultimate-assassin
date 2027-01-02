class_name Menu
extends Control
## Every screen that isn't the match itself: main menu, lobby, joining, settings, pause and results.

signal resume_pressed
signal leave_match_pressed
signal team_picked

## Shown on the main menu. tools/publish.sh fills this in.
const NEWS := "Rifle slowed down a little and sniper sped up. Once you're out, click to switch between teammates. Tag all five in a round and you're a HERO."
const INK := Color("#0d1a30")
const PAPER := Color("#f5f7fb")
const BLUE := Color("#2f7de1")
const ORANGE := Color("#ff6a12")
const GUN_COLOR := [Color("#2f9a5f"), Color("#2272d8"), Color("#f4b80f")]

var screen := ""
var _box: VBoxContainer        # the current screen's column
var _panel := PanelContainer.new()
var _shade := ColorRect.new()
var _message := ""
var _friends: VBoxContainer
var _refresh := 0.0


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	theme = _make_theme()


func _ready() -> void:
	_shade.color = Color(0.03, 0.06, 0.12, 0.12)
	_shade.set_anchors_preset(PRESET_FULL_RECT)
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_shade)
	_panel.set_anchors_preset(PRESET_LEFT_WIDE)
	_panel.custom_minimum_size.x = 560
	add_child(_panel)
	Net.lobby_changed.connect(_lobby_news)


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = load("res://assets/fonts/body.woff2")
	t.default_font_size = 22
	var flat := func(c: Color, pad := 12, r := 8) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = c
		s.set_corner_radius_all(r)
		s.set_content_margin_all(pad)
		s.content_margin_left = pad * 1.6
		s.content_margin_right = pad * 1.6
		return s
	var side: StyleBoxFlat = flat.call(Color(INK, 0.93), 28, 0)
	side.content_margin_left = 48
	side.content_margin_right = 48
	t.set_stylebox("panel", "PanelContainer", side)
	for v in [["Button", Color("#22365a"), Color("#2e4877"), PAPER], ["Main", ORANGE, Color("#ff8238"), Color("#1c0c00")], ["Chosen", PAPER, PAPER, INK]]:
		if v[0] != "Button":
			t.set_type_variation(v[0], "Button")
		t.set_stylebox("normal", v[0], flat.call(v[1]))
		t.set_stylebox("hover", v[0], flat.call(v[2]))
		t.set_stylebox("pressed", v[0], flat.call(v[1].darkened(0.2)))
		t.set_stylebox("disabled", v[0], flat.call(Color(v[1], 0.4)))
		var ring: StyleBoxFlat = flat.call(Color.TRANSPARENT)
		ring.draw_center = false
		ring.set_border_width_all(3)
		ring.border_color = Color("#ffd21f")
		t.set_stylebox("focus", v[0], ring)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(c, v[0], v[3])
		t.set_color("font_disabled_color", v[0], Color(v[3], 0.55))
		t.set_font("font", v[0], load("res://assets/fonts/bold.woff2"))
	t.set_stylebox("normal", "LineEdit", flat.call(Color("#081224")))
	var focus: StyleBoxFlat = flat.call(Color("#081224"))
	focus.set_border_width_all(2)
	focus.border_color = Color("#ffd21f")
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_color("font_color", "Label", PAPER)
	t.set_constant("separation", "VBoxContainer", 12)
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_type_variation("Title", "Label")
	t.set_font("font", "Title", load("res://assets/fonts/title.woff2"))
	t.set_font_size("font_size", "Title", 62)
	t.set_constant("line_spacing", "Title", -14)
	t.set_type_variation("Heading", "Label")
	t.set_font("font", "Heading", load("res://assets/fonts/title.woff2"))
	t.set_font_size("font_size", "Heading", 40)
	t.set_type_variation("Quiet", "Label")
	t.set_color("font_color", "Quiet", Color("#a9b8d3"))
	t.set_font_size("font_size", "Quiet", 19)
	return t


# ---- small building blocks ----

func _label(text: String, kind := "", into: Control = null) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = kind
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(into if into else _box).add_child(l)
	return l


func _button(text: String, action: Callable, kind := "", into: Control = null) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = kind
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT if not into else HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(func():
		_click()
		action.call())
	(into if into else _box).add_child(b)
	return b


func _row(into: Control = null) -> HBoxContainer:
	var r := HBoxContainer.new()
	(into if into else _box).add_child(r)
	return r


func _gap(px: int) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = px
	_box.add_child(c)


func _spring() -> void:
	var c := Control.new()
	c.size_flags_vertical = SIZE_EXPAND_FILL
	_box.add_child(c)


func _choices(options: Array, current: Variant, action: Callable) -> void:
	var r := _row()
	for o in options: # [value, text]
		var b := _button(o[1], func(): action.call(o[0]), "Chosen" if o[0] == current else "", r)
		b.size_flags_horizontal = SIZE_EXPAND_FILL


func _slider(text: String, key: String, low: float, high: float, step: float, show_as: Callable) -> void:
	var r := _row()
	var l := _label(text, "", r)
	l.custom_minimum_size.x = 170
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.value = Settings.data[key]
	s.size_flags_horizontal = SIZE_EXPAND_FILL
	s.size_flags_vertical = SIZE_SHRINK_CENTER
	r.add_child(s)
	var n := _label(show_as.call(s.value), "", r)
	n.custom_minimum_size.x = 60
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(v: float):
		n.text = show_as.call(v)
		Settings.put(key, v))


func _click() -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://assets/sounds/click.wav")
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


## Follows the connection: accepting an invite can happen on any screen, and a friend who joins picks a team first.
func _lobby_news() -> void:
	if Net.mode != "steam" and Net.mode != "direct":
		return
	if screen in ["lobby", "team"] or screen in ["main", "join", "settings"] and not Net.running:
		open("team" if Net.me.side == Net.CHOOSING and not Net.players.is_empty() else ("lobby" if screen != "team" or not Net.running else "team"))


# ---- screens ----

func close() -> void:
	screen = ""
	visible = false


func open(what: String, message := "") -> void:
	screen = what
	visible = true
	_message = message
	_friends = null
	if _box:
		var old := _box.get_parent()
		_panel.remove_child(old)
		old.queue_free()
	var scroll := ScrollContainer.new() # only scrolls when the window is very short
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_panel.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = SIZE_EXPAND_FILL
	_box.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.add_child(_box)
	_panel.custom_minimum_size.x = 680 if what in ["team", "lobby"] else 560
	_panel.size.x = 0
	call("_" + what + "_screen")
	for b in _box.find_children("*", "Button", true, false):
		if not b.disabled and b.theme_type_variation == "Main":
			b.grab_focus.call_deferred()
			break


func _note_line() -> void:
	if _message != "":
		var l := _label(_message)
		l.add_theme_color_override("font_color", Color("#ffd21f"))


func _main_screen() -> void:
	_label("Ultimate\nAssassin", "Title")
	_gap(6)
	_note_line()
	var n := LineEdit.new()
	n.max_length = 16
	n.placeholder_text = "Your name"
	n.text = Net.me.name if Net.me.name != "Player" else ""
	n.text_changed.connect(func(s: String):
		Net.me.name = Net.clean_name(s)
		Settings.put("name", s.strip_edges()))
	_box.add_child(n)
	_loadout()
	_map_row()
	_level_row()
	_gap(6)
	_button("Play against the computer", Net.play_solo, "Main")
	_button("Host a game on Steam", func(): _try_host(Net.host_steam())).disabled = Net.steam == null
	if Net.steam == null:
		_label(Net.steam_note, "Quiet")
	_button("Join a friend", open.bind("join"))
	_button("Host on this network, without Steam", func(): _try_host(Net.host_direct()))
	_spring()
	var r := _row()
	_button("Settings", open.bind("settings"), "", r)
	_button("Quit", func(): get_tree().quit(), "", r)
	var version := _label("Version %d" % Updater.build, "Quiet", r)
	version.autowrap_mode = TextServer.AUTOWRAP_OFF
	if NEWS != "":
		_label("What's new: " + NEWS, "Quiet")


func _wait_screen() -> void: # while looking for an update
	_label("Ultimate\nAssassin", "Title")
	_label(_message if _message != "" else "Starting…")


func _loadout() -> void:
	_choices([[-1, "Any team"], [0, "Front yard"], [1, "Backyard"]], Net.me.side, func(v: int):
		Settings.put("side", v)
		Net.set_me({side = v})
		open(screen, _message))


## Both teams side by side: who is on each, and a button to join it.
func _teams() -> void:
	var r := _row()
	for t in 2:
		var on := Net.on_side(t)
		var mine: bool = Net.me.side == t
		var card := PanelContainer.new()
		var look := StyleBoxFlat.new()
		look.bg_color = Color(Art.TEAM_COLOR[t].darkened(0.55), 0.95)
		look.set_corner_radius_all(10)
		look.set_content_margin_all(14)
		look.set_border_width_all(3)
		look.border_color = Color.WHITE if mine else Art.TEAM_COLOR[t]
		card.add_theme_stylebox_override("panel", look)
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		r.add_child(card)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		card.add_child(col)
		_label(Sim.TEAMS[t], "", col).add_theme_font_override("font", load("res://assets/fonts/bold.woff2"))
		_label("%d of 5 players" % on.size(), "Quiet", col)
		for k in 5:
			var l := _label(Net.players[on[k]].name + (" (you)" if on[k] == Net.my_id() else "") if k < on.size() else "Open", "" if k < on.size() else "Quiet", col)
			l.autowrap_mode = TextServer.AUTOWRAP_OFF
			l.clip_text = true
			if k >= on.size():
				l.modulate.a = 0.55
		var b := _button("Your team" if mine else ("Full" if on.size() >= 5 else "Join"), _pick_team.bind(t), "Chosen" if mine else "", col)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.disabled = on.size() >= 5 and not mine
		if not mine:
			for s in [["normal", 0.0], ["hover", 0.15]]:
				var paint: StyleBoxFlat = b.get_theme_stylebox(s[0]).duplicate()
				paint.bg_color = Art.TEAM_COLOR[t].lightened(s[1])
				b.add_theme_stylebox_override(s[0], paint)
	_button("Either team is fine" if Net.me.side == -1 else "I don't mind, put me on either team", _pick_team.bind(-1), "Chosen" if Net.me.side == -1 else "")
	for q in [[-1, "Either team: "], [Net.CHOOSING, "Still choosing: "]]:
		var who := Net.on_side(q[0]).map(func(id): return Net.players[id].name)
		if not who.is_empty():
			_label(q[1] + ", ".join(who), "Quiet")


func _pick_team(t: int) -> void:
	var first: bool = Net.me.side == Net.CHOOSING
	if Net.is_host():
		Settings.put("side", t)
	Net.set_me({side = t})
	if first and Net.running:
		team_picked.emit()
	else:
		open("lobby")


func _team_screen() -> void:
	_label("Pick your team", "Title")
	if Net.players.has(1):
		_label("You joined %s's game." % Net.players[1].name + (" The match has already started, so you'll jump in when the next round begins." if Net.running else ""))
	_gap(4)
	_teams()
	_spring()
	_button("Leave", func(): Net.leave(""))


func _map_name() -> String:
	for c in MapGen.CHOICES:
		if c[0] == Net.map_choice:
			return c[1]
	return "Same map again"


func _level_row() -> void:
	var step := func(by: int) -> void:
		var n := posmod(Net.level + by, Sim.LEVELS.size())
		Settings.put("level", n)
		Net.choose_level(n)
		open(screen, _message)
	_arrows("Computer players: " + Sim.LEVELS[Net.level].name, step)


## A line of text with an arrow on each side to change it.
func _arrows(text: String, step: Callable) -> void:
	var r := _row()
	_button("<", step.bind(-1), "", r).tooltip_text = "Previous"
	var l := _label(text, "", r)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = SIZE_FILL
	_button(">", step.bind(1), "", r).tooltip_text = "Next"


func _map_row() -> void:
	var list := MapGen.CHOICES.map(func(c): return c[0])
	if Net.map_number > 0 and Net.map_style != "house":
		list.append("again")
	var step := func(by: int) -> void:
		var next: String = list[posmod(list.find(Net.map_choice) + by, list.size())]
		if next != "again":
			Settings.put("map", next)
		Net.choose_map(next)
		open(screen, _message)
	_arrows("Map: " + _map_name(), step)


func _try_host(problem: String) -> void:
	if problem != "":
		open("main", problem)
	else:
		open("lobby")


func _join_screen() -> void:
	_label("Join a friend", "Heading")
	_note_line()
	if Net.steam:
		_label("Friends playing right now")
		_friends = VBoxContainer.new()
		_box.add_child(_friends)
		_fill_friends()
	else:
		_label("To join through Steam: " + Net.steam_note, "Quiet")
	_gap(10)
	_label("On the same network")
	var r := _row()
	var a := LineEdit.new()
	a.placeholder_text = "Host's address, like 192.168.1.20"
	a.text = Settings.data.address
	a.size_flags_horizontal = SIZE_EXPAND_FILL
	r.add_child(a)
	var go := func(_t := ""):
		Settings.put("address", a.text.strip_edges())
		var problem := Net.join_direct(a.text)
		open("join" if problem != "" else "lobby", problem)
	a.text_submitted.connect(go)
	_button("Join", go, "Main", r)
	_label("The host sees their address after choosing “Host on this network”.", "Quiet")
	_spring()
	_button("Back", open.bind("main"))


func _fill_friends() -> void:
	if not _friends:
		return
	for c in _friends.get_children():
		c.queue_free()
	var in_lobby := screen == "lobby"
	var list := Net.steam_friends().filter(func(f): return in_lobby or f.lobby > 0)
	if list.is_empty():
		_label("None of your friends are online." if in_lobby else "Nobody yet. Friends show up here once they host a game.", "Quiet", _friends)
	for f in list:
		var r := _row(_friends)
		var l := _label(f.name, "", r)
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		if in_lobby:
			var b := _button("Invite", func(): pass, "", r)
			b.pressed.connect(func():
				Net.invite(f.id)
				b.text = "Invited"
				b.disabled = true)
		else:
			_button("Join", func():
				Net.join_steam(f.lobby)
				open("lobby"), "Main", r)


func _process(dt: float) -> void:
	_refresh += dt
	if _refresh > 3.0 and screen == "join":
		_refresh = 0.0
		_fill_friends()


func _lobby_screen() -> void:
	_label("Lobby", "Heading")
	if Net.status != "":
		_label(Net.status, "Quiet")
	if not Net.players.is_empty():
		_label("Players: %d of %d. Host: %s" % [Net.players.size(), Net.MAX_PLAYERS, Net.players[1].name if Net.players.has(1) else ""])
		_teams()
		_gap(4)
		if Net.is_host():
			_map_row()
			_level_row()
			_gap(4)
			_button("Start the match", Net.start_match, "Main")
			_label("Computer players fill the empty spots.", "Quiet")
		else:
			_label("Map: " + _map_name())
			_label("Computer players: " + Sim.LEVELS[Net.level].name)
			_label("Waiting for the host to start.")
	if Net.mode == "steam" and Net.lobby_id and Net.steam:
		_label("Invite friends")
		var s := ScrollContainer.new()
		s.size_flags_vertical = SIZE_EXPAND_FILL
		s.custom_minimum_size.y = 150
		s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_box.add_child(s)
		_friends = VBoxContainer.new()
		_friends.size_flags_horizontal = SIZE_EXPAND_FILL
		s.add_child(_friends)
		_fill_friends()
	else:
		_spring()
	_button("Leave", func(): Net.leave(""))


func _settings_rows() -> void:
	var pct := func(v: float) -> String: return "%d%%" % roundi(v * 100)
	_slider("Mouse speed", "mouse", 0.2, 3.0, 0.05, pct)
	_slider("Volume", "volume", 0.0, 1.0, 0.05, pct)
	_slider("Field of view", "fov", 60.0, 100.0, 1.0, func(v: float) -> String: return "%d°" % roundi(v))
	_label("Graphics")
	_choices([[0, "Fast"], [1, "Balanced"], [2, "Best"]], Settings.data.quality, func(v: int):
		Settings.put("quality", v)
		open(screen))
	_label("Window")
	_choices([[true, "Full screen"], [false, "Windowed"]], Settings.data.fullscreen, func(v: bool):
		Settings.put("fullscreen", v)
		open(screen))


func _settings_screen() -> void:
	_label("Settings", "Heading")
	_settings_rows()
	_gap(8)
	_controls()
	_spring()
	_button("Back", open.bind("main"))


func _controls() -> void:
	_label("Controls")
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 2)
	_box.add_child(g)
	for c in [["Move", "W A S D"], ["Sprint, as long as the bar lasts", "Hold Shift"], ["Crouch", "Hold Ctrl"], ["Aim and fire", "Mouse and left click, or F"], ["Climb through a window", "Space"], ["Open or close a gate", "E"], ["Sniper scope", "Right click or Q"], ["Watch another teammate, once you're out", "Left or right click"], ["Choose a blaster", "1, 2, 3 or click, before each round"], ["Scoreboard", "Hold Tab"], ["Menu", "Esc"]]:
		for i in 2:
			var l := _label(c[i], "Quiet" if i == 0 else "", g)
			l.autowrap_mode = TextServer.AUTOWRAP_OFF
			l.add_theme_font_size_override("font_size", 19)


func _pause_screen() -> void:
	_label("Paused" if Net.mode == "solo" else "Menu", "Heading")
	if Net.mode != "solo":
		_label("The match keeps going while this is open.", "Quiet")
	_button("Back to the match", func(): resume_pressed.emit(), "Main")
	_gap(4)
	_settings_rows()
	_gap(4)
	_controls()
	_spring()
	_button("Leave the match", func(): leave_match_pressed.emit())


func _result_screen() -> void:
	_label(_message, "Heading")
	_gap(8)
	if Net.mode == "solo":
		_button("Play again", Net.play_solo, "Main")
		_button("Main menu", func(): Net.leave(""))
	else:
		_button("Back to the lobby", open.bind("lobby"), "Main")
		_button("Leave", func(): Net.leave(""))
