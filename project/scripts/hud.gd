class_name Hud
extends Control
## Score, blaster, crosshair, scope and messages, drawn on top of the match.

var title_font: Font = load("res://assets/fonts/title.woff2")
var font: Font = load("res://assets/fonts/bold.woff2")
var scope := false
var team := 0
var my_team := 0
var score := [0, 0]
var lineup := [[], []]
var time_left := 0.0
var blaster := ""
var loaded := true
var playing := true
var energy := 1.0             # sprint left
var tired := false
var headline := ""
var subline := ""
var tip := ""
var board := []                # both teams' scoreboard lines while Tab is held
var notes := []                # [text, time it appeared]
var hero := ""                 # who just tagged the whole other team
var _hero_color := Color.WHITE
var _hero_from := 0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)


func add_note(text: String) -> void:
	notes.append([text, Time.get_ticks_msec()])
	if notes.size() > 5:
		notes.pop_front()


func show_hero(who: String, color: Color) -> void:
	hero = who
	_hero_color = color
	_hero_from = Time.get_ticks_msec()


## The celebration for tagging all five: spinning rays, falling confetti and a big HERO.
func _draw_hero() -> void:
	var t := (Time.get_ticks_msec() - _hero_from) / 1000.0
	var fade := clampf(t * 5.0, 0.0, 1.0)
	var mid := Vector2(size.x / 2, size.y * 0.5)
	for i in 14:
		var a := TAU * i / 14.0 + t * 0.35
		var far := size.length() * 0.6 * smoothstep(0.0, 0.4, t)
		var p := PackedVector2Array([mid, mid + Vector2.from_angle(a) * far, mid + Vector2.from_angle(a + TAU / 28.0) * far])
		if far > 1.0:
			draw_polygon(p, PackedColorArray([Color("#ffd21f", 0.5 * fade), Color("#ffd21f", 0.0), Color("#ffd21f", 0.0)]))
	for i in 90: # each piece has its own fixed path, worked out from its number
		var r := [fposmod(i * 0.618, 1.0), fposmod(i * 0.377 + 0.2, 1.0), fposmod(i * 0.733 + 0.5, 1.0)]
		var y: float = -40.0 - r[1] * size.y * 0.7 + t * (size.y * (0.35 + 0.25 * r[2]))
		if y < size.y + 20:
			draw_set_transform(Vector2(r[0] * size.x + sin(t * 2.5 + i) * 24.0, y), t * (2.0 + 4.0 * r[2]) + i, Vector2(1.0, cos(t * 6.0 + i)))
			draw_rect(Rect2(-8, -5, 16, 10), [_hero_color, Color("#ffd21f"), Color.WHITE, Color("#ff6a12")][i % 4])
	var pop := 1.0 + 1.6 * pow(1.0 - clampf(t / 0.3, 0.0, 1.0), 2.0) + 0.03 * sin(t * 6.0)
	draw_set_transform(mid, -0.05, Vector2.ONE * pop)
	var w := title_font.get_string_size("HERO", HORIZONTAL_ALIGNMENT_LEFT, -1, 170).x
	for pass_ in [[34, Color(0.04, 0.06, 0.1, fade)], [14, Color(_hero_color, fade)]]:
		draw_string_outline(title_font, Vector2(-w / 2, 60), "HERO", HORIZONTAL_ALIGNMENT_LEFT, -1, 170, pass_[0], pass_[1])
	draw_string(title_font, Vector2(-w / 2, 60), "HERO", HORIZONTAL_ALIGNMENT_LEFT, -1, 170, Color("#ffd21f", fade))
	draw_set_transform(Vector2.ZERO)
	_text(font, mid + Vector2(0, 130), "%s tagged all five!" % hero, 38, Color(1, 1, 1, fade), HORIZONTAL_ALIGNMENT_CENTER)


func _text(f: Font, at: Vector2, s: String, px: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		at.x -= w / 2
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		at.x -= w
	draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(4, px / 5), Color(0.04, 0.06, 0.1, 0.75 * c.a))
	draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
	return w


func _panel(r: Rect2, c: Color, radius := 10) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	draw_style_box(s, r)


func _draw() -> void:
	var mid := size / 2
	if scope:
		var r := size.y * 0.42
		draw_arc(mid, r + size.x / 2, 0, TAU, 128, Color.BLACK, size.x)
		draw_arc(mid, r, 0, TAU, 128, Color(0, 0, 0, 0.9), 6, true)
		draw_line(mid - Vector2(r, 0), mid + Vector2(r, 0), Color(0, 0, 0, 0.7), 1.5)
		draw_line(mid - Vector2(0, r), mid + Vector2(0, r), Color(0, 0, 0, 0.7), 1.5)
		draw_circle(mid, 2.5, Color("#ff6a12"))
	elif playing:
		var col := Color.WHITE if loaded else Color(1, 1, 1, 0.45)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(mid + d * 8, mid + d * 17, Color(0, 0, 0, 0.55), 5)
			draw_line(mid + d * 9, mid + d * 16, col, 2.5)
		draw_circle(mid, 2.2, col)
	# scores, with one mark for each player still in
	for t in 2:
		var s := -1.0 if t == 0 else 1.0
		var x := mid.x + s * 46
		var c := Art.TEAM_COLOR[t]
		_panel(Rect2(x if s > 0 else x - 230, 16, 230, 46), Color(c.darkened(0.25), 0.92))
		_text(title_font, Vector2(x + s * 26, 50), str(score[t]), 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		_text(font, Vector2(x + s * 52, 37), Sim.TEAMS[t] + (" (you)" if t == my_team else ""), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT if s > 0 else HORIZONTAL_ALIGNMENT_RIGHT)
		for i in lineup[t].size():
			var at := Vector2(x + s * (59 + i * 19), 50)
			if lineup[t][i]:
				draw_circle(at, 6, Color.WHITE, true, -1, true)
			else:
				draw_circle(at, 5, Color(1, 1, 1, 0.45), false, 2, true)
	_text(font, Vector2(mid.x, 48), "%d:%02d" % [int(time_left) / 60, int(time_left) % 60], 28, Color.WHITE if time_left > 30 else Color("#ffd21f"), HORIZONTAL_ALIGNMENT_CENTER)
	# blaster and dart
	var low := size.y - 28
	_text(title_font, Vector2(28, low), blaster, 34, Color.WHITE)
	_text(font, Vector2(28, low - 44), "Sprint", 19, Color.WHITE if not tired else Color(1, 1, 1, 0.6))
	_panel(Rect2(88, low - 57, 150, 12), Color(0.05, 0.08, 0.14, 0.75), 6)
	if energy > 0.04:
		_panel(Rect2(88, low - 57, 150 * energy, 12), Color("#8fa0b8") if tired else Color("#ffd21f"), 6)
	var wide := title_font.get_string_size(blaster, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	var dart := Vector2(28 + wide + 22, low - 12)
	if loaded:
		_panel(Rect2(dart - Vector2(0, 7), Vector2(46, 14)), Color("#2a63d6"), 4)
		_panel(Rect2(dart + Vector2(38, -8), Vector2(18, 16)), Color("#ff6a12"), 8)
	else:
		_text(font, dart + Vector2(0, 8), "No dart", 22, Color("#ffd21f"))
	if hero != "" and board.is_empty():
		_draw_hero()
	if not board.is_empty():
		_draw_board()
		return
	if tip != "":
		var w := font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		_panel(Rect2(mid.x - w / 2 - 16, size.y - 118, w + 32, 38), Color(0.05, 0.08, 0.14, 0.72))
		_text(font, Vector2(mid.x, size.y - 92), tip, 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	if headline != "":
		_text(title_font, Vector2(mid.x, size.y * 0.2), headline, 60, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		_text(font, Vector2(mid.x, size.y * 0.2 + 40), subline, 28, Color("#ffd21f"), HORIZONTAL_ALIGNMENT_CENTER)
	var now := Time.get_ticks_msec()
	notes = notes.filter(func(n): return now - n[1] < 6000)
	for i in notes.size():
		_text(font, Vector2(size.x - 28, 40 + i * 28), notes[i][0], 20, Color(1, 1, 1, clampf((6000 - now + notes[i][1]) / 800.0, 0, 1)), HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_board() -> void:
	var wide := 470.0
	var tall := 392.0
	var top := maxf(84.0, size.y / 2 - tall / 2)
	for t in 2:
		var x := size.x / 2 + (-wide - 10 if t == 0 else 10.0)
		_panel(Rect2(x, top, wide, tall), Color(0.05, 0.1, 0.19, 0.94))
		_panel(Rect2(x, top, wide, 62), Art.TEAM_COLOR[t].darkened(0.25))
		draw_string(title_font, Vector2(x + 24, top + 42), Sim.TEAMS[t], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color.WHITE)
		var cols := [x + wide - 142, x + wide - 50]
		for c in 2:
			_plain(font, Vector2(cols[c], top + 92), ["Kills", "Deaths"][c], 19, Color("#a9b8d3"))
		for i in board[t].size():
			var r: Array = board[t][i]
			var y: float = top + 104 + i * 55
			if r[4]:
				_panel(Rect2(x + 10, y, wide - 20, 48), Color(1, 1, 1, 0.16), 8)
			var ink := Color("#ffd21f") if r[4] else Color.WHITE
			if r[3]: # out for this round
				ink.a = 0.5
			draw_string(font, Vector2(x + 24, y + 33), r[0] + (" (you)" if r[4] else ""), HORIZONTAL_ALIGNMENT_LEFT, wide - 220, 25, ink)
			for c in 2:
				_plain(title_font, Vector2(cols[c], y + 34), str(r[1 + c]), 27, ink)


func _plain(f: Font, at: Vector2, s: String, px: int, c: Color) -> void: # centred, without an outline
	draw_string(f, at - Vector2(f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
