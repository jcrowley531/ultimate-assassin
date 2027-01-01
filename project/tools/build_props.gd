extends SceneTree
# Builds the furniture, crates, shed and car in assets/props. Fronts face -z, backs +z.
#   godot --headless -s tools/build_props.gd        (then tools/place_props.gd puts them in the original house)
const Kit := preload("res://tools/kit.gd")
const WALNUT := Color("#7d5334"); const OAK := Color("#c2935f"); const DARK := Color("#4a3122"); const CREAM := Color("#efe9dc"); const BRASS := Color("#d8b25a"); const STEEL := Color("#c3c8cc")
const COVERS := ["#8d2f2a", "#28496b", "#2f5b40", "#c58a2c", "#5a3357", "#d9cfb6", "#1f3a3f", "#a8512d", "#3d3d46", "#77884f", "#b9654e", "#4f7f92", "#6b2233", "#e0b04a"]
var k: Object
var rng := RandomNumberGenerator.new()

func _init() -> void:
	var only := OS.get_environment("PROPS").split(" ", false)
	for n in ["books", "wardrobe", "console", "trunk", "sofa", "tv", "bed0", "bed1", "bed2", "counter", "island", "counter_long", "dining", "pool", "crate", "crate_big", "shed", "car"]:
		if only.is_empty() or n in only:
			k = Kit.new(); rng.seed = 11
			match n:
				"bed0": bed(Color("#c9564a"), Color("#f0c9a8"))
				"bed1": bed(Color("#3f6a9c"), Color("#d9c27a"))
				"bed2": bed(Color("#5f8f72"), Color("#e6b9a8"))
				"counter": counter(4.0, true, true)
				"island": counter(2.8, false, false)
				"counter_long": counter(8.2, true, true)
				"crate": crate(1.2, 1.2)
				"crate_big": crate(1.5, 1.6)
				_: call(n)
			k.save("res://assets/props/%s.res" % n)
	quit()

func pick(a: Array): return a[rng.randi() % a.size()]
func rf(a: float, b: float) -> float: return rng.randf_range(a, b)

# ---- shared details ----

func feet(x: float, z: float, h: float, c: Color, r := 0.045) -> void: # turned feet at four corners
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			k.lathe("timber", [[r * 0.45, 0], [r * 0.9, 0.01], [r, h * 0.35], [r * 0.7, h * 0.65], [r * 1.15, h]], c, Vector3(x * sx, 0, z * sz), Basis.IDENTITY, 12)

func knob(x: float, y: float, z: float, s: float, c := BRASS) -> void: # s: which way it points along z
	k.lathe("metal", [[0.009, 0], [0.009, 0.014], [0.021, 0.021], [0.022, 0.029], [0.013, 0.037], [0, 0.038]], c, Vector3(x, y, z), Basis(Vector3.RIGHT, s * PI / 2), 12)

func pull(x: float, y: float, z: float, s: float, w := 0.14, c := STEEL) -> void:
	k.tube("metal", [Vector3(x - w / 2, y, z), Vector3(x - w / 2, y, z + s * 0.03), Vector3(x + w / 2, y, z + s * 0.03), Vector3(x + w / 2, y, z)], 0.007, c, 6)

func front(mat: String, x0: float, x1: float, y0: float, y1: float, z: float, s: float, c: Color, rail := 0.07) -> void: # framed door with a raised middle
	var at := func(a, b, d, e, t0, t1, r, col): k.sc(mat, a, b, minf(z + s * t0, z + s * t1), maxf(z + s * t0, z + s * t1), d, e, col, r)
	at.call(x0, x1, y0, y1, -0.005, 0.014, 0.004, c.darkened(0.12))
	at.call(x0, x0 + rail, y0, y1, 0.0, 0.03, 0.006, c); at.call(x1 - rail, x1, y0, y1, 0.0, 0.03, 0.006, c)
	at.call(x0 + rail - 0.004, x1 - rail + 0.004, y0, y0 + rail, 0.0, 0.029, 0.006, c); at.call(x0 + rail - 0.004, x1 - rail + 0.004, y1 - rail, y1, 0.0, 0.029, 0.006, c)
	if x1 - x0 > rail * 3.2 and y1 - y0 > rail * 3.2: at.call(x0 + rail + 0.018, x1 - rail - 0.018, y0 + rail + 0.018, y1 - rail - 0.018, 0.0, 0.026, 0.014, c)

func book(x: float, y: float, z: float, s: float, w: float, h: float, d: float, c: Color, tilt := 0.0, flat := false) -> void: # s: which way the spine faces
	var poly := PackedVector2Array([Vector2(-w / 2, -d), Vector2(w / 2, -d), Vector2(w / 2, -0.008), Vector2(w * 0.27, 0.0), Vector2(-w * 0.27, 0.0), Vector2(-w / 2, -0.008)])
	var up := Basis(Vector3(1, 0, 0), Vector3(0, 0, s), Vector3(0, 1, 0)); var keep: Transform3D = k.place
	k.place = keep * Transform3D(Basis(Vector3.BACK, tilt) if not flat else Basis(Vector3.BACK, PI / 2), Vector3(x, y, z))
	k.prism("matte", poly, h, c, Vector3(0, h / 2, 0), up)
	k.quad("matte", Vector3(0, h + 0.001, -s * (d / 2 + 0.004)), Vector3(0, 0, d / 2 - 0.012), Vector3(w / 2 - 0.004, 0, 0), Color("#e9dfc6"))
	if w > 0.022:
		var ink: Color = BRASS if c.get_luminance() < 0.45 else c.darkened(0.55)
		for b in ([0.14, 0.2, 0.84] if w > 0.034 else [0.16, 0.82]): k.quad("matte", Vector3(0, h * b, s * 0.0012), Vector3(w * 0.27 * s, 0, 0), Vector3(0, 0.0035, 0), ink)
		if w > 0.03: k.quad("matte", Vector3(0, h * 0.62, s * 0.0013), Vector3(w * 0.2 * s, 0, 0), Vector3(0, h * 0.09, 0), ink.darkened(0.1) if w > 0.04 else c.lightened(0.25))
	k.place = keep

func vase(at: Vector3, s: float, c: Color) -> void:
	k.lathe("gloss", [[0.035 * s, 0], [0.06 * s, 0.03 * s], [0.07 * s, 0.08 * s], [0.045 * s, 0.14 * s], [0.025 * s, 0.17 * s], [0.035 * s, 0.2 * s], [0.028 * s, 0.2 * s], [0.02 * s, 0.17 * s]], c, at, Basis.IDENTITY, 16)

func plant(at: Vector3, s: float, pot: Color) -> void:
	k.lathe("gloss", [[0.045 * s, 0], [0.065 * s, 0.09 * s], [0.072 * s, 0.09 * s], [0.072 * s, 0.11 * s], [0.06 * s, 0.11 * s], [0.055 * s, 0.095 * s], [0, 0.095 * s]], pot, at, Basis.IDENTITY, 16)
	for i in 13: # broad leaves that arch over
		var a := i * 2.4; var l := rf(0.11, 0.17) * s; var tip := rf(0.35, 1.0); var d := Vector3(cos(a), 0, sin(a)); var side := Vector3(-d.z, 0, d.x) * 0.022 * s; var rings := []
		for j in 5:
			var f := j / 4.0; var m := at + Vector3.UP * (0.09 * s + l * (f * 1.2 - f * f * tip)) + d * l * f * (0.35 + tip * 0.6); var w: float = [0.25, 0.8, 1.0, 0.7, 0.05][j]
			rings.append(PackedVector3Array([m + side * w, m + Vector3.UP * 0.004 * s, m - side * w, m - Vector3.UP * 0.006 * s]))
		k.loft("matte", rings, Color(pick(["#3f7a3a", "#4f8f45", "#2f6636"])), false)

func frame(at: Vector3, s: float, w: float, h: float) -> void: # a photo in a stand
	var turn := Basis(Vector3.UP, 0.0 if s < 0 else PI) * Basis(Vector3.RIGHT, 0.16)
	k.soft("timber", Vector3(w, h, 0.015), DARK, at + Vector3(0, h / 2, 0), 0.005, turn)
	k.soft("matte", Vector3(w - 0.03, h - 0.03, 0.004), CREAM, at + Vector3(0, h / 2, 0) + turn * Vector3(0, 0, -0.008), 0.001, turn)
	k.soft("matte", Vector3(w - 0.07, h - 0.07, 0.004), Color(pick(["#7fa8b8", "#c99a6a", "#8aa27a"])), at + Vector3(0, h / 2, 0) + turn * Vector3(0, 0, -0.0095), 0.001, turn)

# ---- indoors ----

func books() -> void: # open on both sides
	var c := WALNUT
	k.shadow(2.0, 0.7)
	k.sc("timber", -0.985, 0.985, -0.335, 0.335, 0.0, 0.1, c.darkened(0.2), 0.012)
	for x in [-0.965, 0.965]: k.sc("timber", x - 0.03, x + 0.03, -0.335, 0.335, 0.09, 1.8, c, 0.008)
	k.sc("timber", -0.022, 0.022, -0.325, 0.325, 0.1, 1.8, c, 0.006)
	k.sc("timber", -0.95, 0.95, -0.01, 0.01, 0.1, 1.8, c.darkened(0.35), 0.003)
	var floors := [0.1, 0.53, 0.95, 1.37]
	for y in floors: k.sc("timber", -0.945, 0.945, -0.32, 0.32, y, y + 0.032, c, 0.006)
	k.sc("timber", -0.97, 0.97, -0.33, 0.33, 1.76, 1.81, c, 0.01); k.sc("timber", -0.985, 0.985, -0.34, 0.34, 1.805, 1.845, c, 0.018); k.sc("timber", -1.0, 1.0, -0.35, 0.35, 1.84, 1.895, c, 0.014, 2)
	for s in [-1.0, 1.0]:
		for x in [-0.965, 0.965]: # fluting on the uprights
			for o in [-0.012, 0.012]: k.sc("timber", x + o - 0.005, x + o + 0.005, minf(s * 0.33, s * 0.341), maxf(s * 0.33, s * 0.341), 0.2, 1.7, c.lightened(0.06), 0.004)
		for bay in 2:
			for f in 4: shelf(-0.93 + bay * 0.955, -0.93 + bay * 0.955 + 0.9, floors[f] + 0.032, s, (f + bay * 2 + (1 if s > 0 else 0)) % 6)

func shelf(x0: float, x1: float, y: float, s: float, plan: int) -> void:
	var x := x0 + 0.01; var stop := x1 - (0.3 if plan in [0, 2, 4] else 0.06); var run := 0; var c := Color(pick(COVERS)); var h := 0.28; var w := 0.03; var d := 0.2
	while true:
		if run <= 0: # books come in small matching sets
			run = pick([1, 1, 2, 3, 4, 5]); c = Color(pick(COVERS)).lightened(rf(0, 0.1)); h = rf(0.21, 0.345); w = rf(0.02, 0.055); d = rf(0.17, 0.23)
		if x + w > stop: break
		book(x + w / 2, y, s * (0.285 + rf(-0.012, 0.008)), s, w, h + rf(-0.004, 0.004), d, c); x += w + 0.0015; run -= 1
	if x + 0.09 < x1: book(x + 0.05, y, s * 0.28, s, 0.03, 0.27, 0.19, Color(pick(COVERS)), 0.2); x += 0.1
	var m := (x + x1) / 2
	match plan:
		0:
			for j in 3: book(m + 0.11, y + 0.018 + j * 0.036, s * 0.28, s, 0.034, 0.22 - j * 0.015, 0.17, Color(pick(COVERS)), 0, true)
			vase(Vector3(m, y + 0.11, s * 0.19), 0.8, Color("#c9d6d2"))
		2: plant(Vector3(m, y, s * 0.18), 1.05, Color("#d9d2c2"))
		4: frame(Vector3(m, y, s * 0.2), s, 0.19, 0.25)

func wardrobe() -> void:
	var c := OAK
	k.shadow(2.0, 1.14); feet(0.9, 0.48, 0.1, c.darkened(0.3), 0.06)
	k.sc("timber", -0.98, 0.98, -0.52, 0.55, 0.09, 0.2, c.darkened(0.1), 0.02)
	k.sc("timber", -0.95, 0.95, -0.49, 0.53, 0.18, 1.86, c, 0.015)
	k.sc("timber", -0.97, 0.97, -0.52, 0.55, 1.83, 1.89, c, 0.02); k.sc("timber", -1.0, 1.0, -0.56, 0.57, 1.88, 1.98, c, 0.035, 2)
	for x in [-1, 1]:
		front("timber", minf(0.012 * x, 0.9 * x), maxf(0.012 * x, 0.9 * x), 0.62, 1.8, -0.49, -1, c, 0.09); front("timber", minf(0.012 * x, 0.9 * x), maxf(0.012 * x, 0.9 * x), 0.23, 0.58, -0.49, -1, c, 0.06)
		knob(0.055 * x, 1.18, -0.52, -1); knob(0.45 * x, 0.405, -0.515, -1)
		for y in [0.75, 1.68]: k.lathe("metal", [[0.009, -0.04], [0.009, 0.04], [0, 0.041]], BRASS, Vector3(0.905 * x, y, -0.515), Basis.IDENTITY, 8)
		for z in [-0.23, 0.27]: # panelled sides
			var keep: Transform3D = k.place; k.place = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0.95 * x, 0, 0)); front("timber", -z - 0.23, -z + 0.23, 0.26, 1.78, 0, x, c, 0.07); k.place = keep

func console() -> void: # sideboard, finished on both sides
	var c := WALNUT
	k.shadow(2.4, 1.2); feet(1.05, 0.45, 0.16, c.darkened(0.25), 0.05)
	k.sc("timber", -1.14, 1.14, -0.54, 0.54, 0.14, 0.2, c.darkened(0.12), 0.02); k.sc("timber", -1.12, 1.12, -0.52, 0.52, 0.18, 0.755, c, 0.014)
	k.sc("timber", -1.2, 1.2, -0.6, 0.6, 0.755, 0.8, c.darkened(0.08), 0.018, 2)
	for s in [-1.0, 1.0]:
		for i in 3:
			var x := -0.735 + i * 0.735
			front("timber", x - 0.35, x + 0.35, 0.585, 0.735, s * 0.52, s, c.lightened(0.07), 0.035); front("timber", x - 0.35, x + 0.35, 0.215, 0.57, s * 0.52, s, c.lightened(0.07), 0.065)
			knob(x, 0.66, s * 0.545, s); knob(x + 0.3, 0.42, s * 0.548, s)
	# lamp
	k.lathe("gloss", [[0.085, 0], [0.09, 0.015], [0.05, 0.03], [0.095, 0.1], [0.1, 0.15], [0.05, 0.23], [0.018, 0.25], [0.014, 0.3]], Color("#3f7480"), Vector3(0.8, 0.8, 0.1), Basis.IDENTITY, 24)
	k.lathe("glow", [[0.19, 0.27], [0.12, 0.47]], Color("#f3dcb0"), Vector3(0.8, 0.8, 0.1), Basis.IDENTITY, 24); k.lathe("glow", [[0.0, 0.46], [0.12, 0.47]], Color("#fff2d2"), Vector3(0.8, 0.8, 0.1), Basis.IDENTITY, 24)
	# fruit bowl
	k.lathe("gloss", [[0.07, 0], [0.075, 0.012], [0.05, 0.02], [0.13, 0.05], [0.18, 0.1], [0.172, 0.1], [0.12, 0.06], [0, 0.045]], CREAM, Vector3(-0.72, 0.8, 0.0), Basis.IDENTITY, 24)
	for f in [[0.06, 0, "#c8372d"], [-0.06, 0.04, "#e39a2c"], [-0.01, -0.07, "#86a83c"], [0.0, 0.01, "#d5502f"]]: k.ball("gloss", 0.052, Color(f[2]), Vector3(-0.72 + f[0], 0.895 + (0.05 if f[0] == 0.0 else 0.0), f[1]))
	for j in 3: book(0.17, 0.82 + j * 0.037, -0.1 + 0.02 * j, -1.0, 0.035, 0.3 - j * 0.03, 0.21, Color(COVERS[j * 3 + 1]), 0, true)
	frame(Vector3(-0.2, 0.8, 0.2), -1, 0.22, 0.28)

func trunk() -> void: # low coffee table with drawers
	var c := OAK
	k.shadow(1.7, 1.2); feet(0.74, 0.49, 0.09, c.darkened(0.3), 0.045)
	k.sc("timber", -0.8, 0.8, -0.55, 0.55, 0.08, 0.45, c, 0.015); k.sc("timber", -0.85, 0.85, -0.6, 0.6, 0.445, 0.5, c.darkened(0.06), 0.022, 2)
	for s in [-1.0, 1.0]:
		for x in [-0.39, 0.39]: front("timber", x - 0.37, x + 0.37, 0.12, 0.42, s * 0.55, s, c.lightened(0.05), 0.055); pull(x, 0.27, s * 0.575, s, 0.16, BRASS)
	for j in 2: book(-0.32, 0.518 + j * 0.03, -0.05 - j * 0.02, -1.0, 0.028, 0.32 - j * 0.04, 0.24, Color(["#35566e", "#c6694a"][j]), 0, true)
	k.lathe("gloss", [[0.035, 0], [0.042, 0.01], [0.042, 0.09], [0.037, 0.09], [0.037, 0.03], [0, 0.03]], CREAM, Vector3(0.12, 0.5, -0.3), Basis.IDENTITY, 18)
	k.tube("gloss", [Vector3(0.16, 0.575, -0.3), Vector3(0.19, 0.57, -0.3), Vector3(0.195, 0.545, -0.3), Vector3(0.16, 0.522, -0.3)], 0.006, CREAM, 6)
	plant(Vector3(0.42, 0.5, 0.15), 1.25, Color("#b9624a"))

func sofa() -> void:
	var c := Color("#5d7690")
	k.shadow(3.0, 1.2); feet(1.36, 0.48, 0.1, DARK, 0.045)
	k.soft("cloth", Vector3(2.9, 0.2, 1.08), c.darkened(0.1), Vector3(0, 0.19, 0.02), 0.05, Basis.IDENTITY, 3)
	for s in [-1, 1]:
		k.cushion("cloth", Vector3(0.3, 0.56, 1.14), c, Vector3(1.34 * s, 0.38, 0.0), Basis.IDENTITY, 6.0, 9)
		k.cushion("cloth", Vector3(0.35, 0.16, 1.16), c, Vector3(1.335 * s, 0.6, 0.0), Basis.IDENTITY, 4.0, 9)
	k.cushion("cloth", Vector3(2.7, 0.66, 0.26), c, Vector3(0, 0.52, 0.45), Basis.IDENTITY, 9.0, 11)
	for i in 3:
		var x := -0.795 + i * 0.795
		k.cushion("cloth", Vector3(0.8, 0.22, 0.84), c.lightened(0.05), Vector3(x, 0.37, -0.13), Basis.IDENTITY, 5.5, 9)
		k.cushion("cloth", Vector3(0.78, 0.5, 0.25), c.lightened(0.05), Vector3(x, 0.66, 0.26), Basis(Vector3.RIGHT, 0.2), 4.5, 9)
	k.cushion("cloth", Vector3(0.44, 0.44, 0.17), Color("#d9a441"), Vector3(-1.0, 0.66, 0.02), Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, 0.35) * Basis(Vector3.BACK, 0.12), 2.9, 9)
	k.cushion("cloth", Vector3(0.42, 0.42, 0.17), Color("#b9553f"), Vector3(0.98, 0.65, 0.02), Basis(Vector3.UP, -0.4) * Basis(Vector3.RIGHT, 0.35) * Basis(Vector3.BACK, -0.1), 2.9, 9)
	# a knitted throw over the arm
	var rings := []
	for p in [[-0.17, 0.3], [-0.185, 0.45], [-0.19, 0.6], [-0.14, 0.685], [0, 0.7], [0.14, 0.685], [0.19, 0.6], [0.185, 0.4], [0.175, 0.2]]:
		var ring := PackedVector3Array()
		for q in 12: ring.append(Vector3(1.335 + p[0] + 0.004 * sin(q * 2.1), p[1] + 0.006 * sin(q * 1.7 + p[0] * 9), -0.42 + q * 0.042))
		for q in 12: ring.append(ring[11 - q] + Vector3(p[0], maxf(0, p[1] - 0.6), 0).normalized() * 0.018)
		rings.append(ring)
	k.loft("cloth", rings, Color("#e7dcc3"))

func tv() -> void:
	var c := WALNUT
	k.shadow(3.0, 0.8); feet(1.38, 0.3, 0.12, DARK, 0.04)
	k.sc("timber", -1.48, 1.48, -0.37, 0.38, 0.11, 0.47, c, 0.014); k.sc("timber", -1.5, 1.5, -0.4, 0.4, 0.465, 0.505, c.darkened(0.08), 0.014, 2)
	for x in [-1.08, 1.08]: front("timber", x - 0.37, x + 0.37, 0.14, 0.45, -0.37, -1, c.lightened(0.07), 0.055); knob(x - signf(x) * 0.31, 0.3, -0.398, -1)
	k.sc("matte", -0.68, 0.68, -0.376, -0.36, 0.145, 0.45, Color("#17130f"), 0.004)
	for i in 30: k.sc("timber", -0.67 + i * 0.0455, -0.645 + i * 0.0455, -0.395, -0.37, 0.14, 0.45, c.lightened(0.05), 0.005)
	# the television
	k.lathe("metal", [[0.0, 0.0], [0.24, 0.0], [0.24, 0.008], [0.2, 0.014], [0, 0.014]], Color("#3a3d42"), Vector3(0, 0.505, 0.05), Basis.IDENTITY, 28); k.sc("metal", -0.04, 0.04, 0.05, 0.08, 0.5, 0.65, Color("#3a3d42"), 0.01)
	k.sc("gloss", -0.68, 0.68, 0.0, 0.035, 0.56, 1.1, Color("#111215"), 0.01, 2); k.cushion("matte", Vector3(1.0, 0.36, 0.09), Color("#1b1c20"), Vector3(0, 0.8, 0.05), Basis.IDENTITY, 6.0, 5)
	var q := func(x, y, w, h, col, layer := 0): k.quad("glow", Vector3(x, y, -0.002 - 0.0015 * layer), Vector3(-w / 2, 0, 0), Vector3(0, h / 2, 0), Color(col))
	for i in 12: q.call(0, 0.865 + i * 0.0185, 1.31, 0.0186, Color("#f2b56b").lerp(Color("#3f6ea0"), i / 11.0)) # sunset over hills
	q.call(0.28, 0.9, 0.09, 0.09, "#fff0c0", 1)
	for l in [["#4f6a78", 0.84, 0.05, 3.0, 2], ["#38574c", 0.77, 0.04, 5.0, 3], ["#22382c", 0.69, 0.035, 8.0, 4]]:
		for i in 44:
			var top: float = l[1] + l[2] * sin(i * l[3] / 14.0) + l[2] * 0.4 * sin(i * l[3] / 5.0); q.call(-0.64 + i * 0.0298, (0.582 + top) / 2, 0.0299, top - 0.582, l[0], l[4])
	k.soft("cloth", Vector3(0.8, 0.055, 0.07), Color("#24262a"), Vector3(0, 0.533, -0.2), 0.022, Basis.IDENTITY, 3)
	k.sc("gloss", 0.82, 1.08, -0.2, 0.1, 0.505, 0.55, Color("#e9ebee"), 0.015, 2); k.sc("glow", 0.94, 0.955, -0.2015, -0.19, 0.524, 0.53, Color("#67c6ff"), 0.001)
	plant(Vector3(-1.2, 0.505, 0.05), 1.5, Color("#e2ddd0")); vase(Vector3(1.28, 0.505, 0.08), 1.4, Color("#a6573f"))

func bed(c: Color, accent: Color) -> void:
	var wood := OAK.darkened(0.25)
	k.shadow(2.8, 3.0); feet(1.28, 1.36, 0.1, DARK, 0.055)
	k.soft("timber", Vector3(2.76, 0.2, 2.84), wood, Vector3(0, 0.19, -0.04), 0.035, Basis.IDENTITY, 3)
	k.soft("timber", Vector3(2.8, 1.0, 0.07), wood, Vector3(0, 0.55, 1.46), 0.03, Basis.IDENTITY, 3)
	for i in 4:
		for j in 2: k.cushion("cloth", Vector3(0.67, 0.28, 0.13), Color("#d8cdb9"), Vector3(-1.005 + i * 0.67, 0.58 + j * 0.28, 1.4), Basis.IDENTITY, 4.5, 7)
	k.cushion("cloth", Vector3(2.62, 0.3, 2.74), Color("#f2f0ea"), Vector3(0, 0.4, -0.02), Basis.IDENTITY, 11.0, 10)
	# the duvet hangs over the sides, with soft folds
	var rings := []
	for p in [[1.30, 0.26, 1.0], [1.37, 0.27, 1.0], [1.365, 0.4, 0.7], [1.345, 0.52, 0.25], [1.29, 0.585, 0.0], [1.18, 0.605, 0.0], [0.8, 0.625, 0.0], [0.3, 0.63, 0.0]]:
		var ring := PackedVector3Array()
		for q in 120:
			var a := TAU * q / 120.0; var e := 14.0; var l := pow(pow(absf(cos(a)), e) + pow(absf(sin(a)), e), -1.0 / e); var f: float = 0.016 * p[2] * (sin(a * 23) + 0.6 * sin(a * 37 + 1))
			ring.append(Vector3(cos(a) * l * (p[0] + f), p[1] + 0.008 * sin(a * 7 + p[0] * 5) * (1 - p[2]), -0.47 + sin(a) * l * (p[0] * 0.77 + f)))
		rings.append(ring)
	k.loft("cloth", rings, c)
	k.cushion("cloth", Vector3(2.66, 0.075, 0.42), c.lightened(0.4), Vector3(0, 0.625, 0.36), Basis.IDENTITY, 4.0, 11)
	k.cushion("cloth", Vector3(2.76, 0.07, 0.5), accent, Vector3(0, 0.63, -0.95), Basis.IDENTITY, 7.0, 11)
	for s in [-1, 1]:
		k.soft("cloth", Vector3(0.02, 0.3, 0.48), accent, Vector3(1.39 * s, 0.48, -0.95), 0.009)
		k.cushion("cloth", Vector3(1.06, 0.26, 0.56), Color("#fbfaf6"), Vector3(0.64 * s, 0.68, 1.0), Basis(Vector3.RIGHT, 0.45), 3.0, 10)
		k.cushion("cloth", Vector3(0.9, 0.22, 0.48), c.lightened(0.15), Vector3(0.62 * s, 0.72, 0.76), Basis(Vector3.RIGHT, 0.6), 3.0, 10)
	k.cushion("cloth", Vector3(0.5, 0.17, 0.34), accent, Vector3(0, 0.73, 0.54), Basis(Vector3.RIGHT, 0.7), 2.8, 9)

func counter(w: float, sink: bool, hob: bool) -> void:
	var c := Color("#4f7073"); var h := w / 2; var n := roundi(w / 0.66); var cw := (w - 0.06) / n
	k.shadow(w, 0.8)
	k.sc("matte", -h + 0.03, h - 0.03, -0.32, 0.36, 0.0, 0.1, Color("#26282a"), 0.004); k.sc("matte", -h + 0.02, h - 0.02, -0.365, 0.38, 0.09, 0.95, c, 0.006)
	for i in n:
		var x := -h + 0.03 + cw * (i + 0.5)
		front("matte", x - cw / 2 + 0.008, x + cw / 2 - 0.008, 0.755, 0.935, -0.365, -1, c, 0.035); pull(x, 0.845, -0.393, -1)
		if i % 3 == 2:
			for y in [0.115, 0.435]: front("matte", x - cw / 2 + 0.008, x + cw / 2 - 0.008, y, y + 0.3, -0.365, -1, c, 0.045); pull(x, y + 0.2, -0.393, -1)
		else:
			front("matte", x - cw / 2 + 0.008, x + cw / 2 - 0.008, 0.115, 0.735, -0.365, -1, c, 0.065); knob(x + (1 if i % 3 == 0 else -1) * (cw / 2 - 0.045), 0.65, -0.392, -1, STEEL)
	if not sink: # the back shows when it stands in the middle of a room
		for i in n: var x := -h + 0.03 + cw * (i + 0.5); front("matte", x - cw / 2 + 0.008, x + cw / 2 - 0.008, 0.115, 0.935, 0.38, 1, c, 0.07)
	k.sc("gloss", -h, h, -0.41, 0.4, 0.95, 1.0, Color("#dcd8cf"), 0.014, 2)
	if sink:
		var x := -w * 0.22
		k.loft("metal", [k.rrect(0.33, 0.23, 0.06, 1.004), k.rrect(0.33, 0.23, 0.06, 1.01), k.rrect(0.29, 0.19, 0.05, 1.01), k.rrect(0.285, 0.185, 0.05, 1.003)], STEEL, false, Vector3(x, 0, -0.06)); k.loft("metal", [k.rrect(0.289, 0.189, 0.05, 1.002), k.rrect(0.29, 0.19, 0.05, 1.0025)], Color("#5d6468"), true, Vector3(x, 0, -0.06))
		k.lathe("metal", [[0.03, 0], [0.03, 0.02], [0.015, 0.03], [0.015, 0.05]], STEEL, Vector3(x, 1.0, 0.24)); var arc := [Vector3(x, 1.04, 0.24), Vector3(x, 1.22, 0.24)]
		for j in 9: arc.append(Vector3(x, 1.24 + 0.09 * sin(PI * j / 8.0), 0.15 + 0.09 * cos(PI * j / 8.0)))
		k.tube("metal", arc, 0.013, STEEL, 10); k.tube("metal", [Vector3(x + 0.02, 1.05, 0.24), Vector3(x + 0.09, 1.07, 0.24)], 0.008, STEEL)
	if hob:
		var x := w * 0.25; k.soft("gloss", Vector3(0.62, 0.012, 0.52), Color("#15171a"), Vector3(x, 1.004, -0.02), 0.005)
		for a in [-0.15, 0.15]:
			for b in [-0.13, 0.13]: k.lathe("matte", [[0.075, 0.0], [0.09, 0.0], [0.09, 0.001], [0.075, 0.001]], Color("#6a7076"), Vector3(x + a, 1.01, b - 0.02), Basis.IDENTITY, 24)
		k.lathe("gloss", [[0.1, 0], [0.11, 0.02], [0.1, 0.1], [0.05, 0.15], [0.035, 0.155], [0.012, 0.17], [0.02, 0.185], [0, 0.19]], Color("#b8402f"), Vector3(x - 0.15, 1.011, 0.11), Basis.IDENTITY, 22); k.tube("metal", range(9).map(func(j): return Vector3(x - 0.15 + 0.1 * cos(PI * j / 8.0), 1.11 + 0.14 * sin(PI * j / 8.0), 0.11)), 0.008, STEEL)
	k.soft("timber", Vector3(0.42, 0.025, 0.28), OAK, Vector3(w * 0.03, 1.013, -0.08), 0.01, Basis(Vector3.UP, 0.2), 2)
	k.lathe("gloss", [[0.045, 0], [0.1, 0.05], [0.12, 0.09], [0.113, 0.09], [0.09, 0.05], [0, 0.02]], Color("#d9a441"), Vector3(w * 0.4, 1.0, 0.1), Basis.IDENTITY, 20)
	for j in 3: k.lathe("gloss", [[0.045, 0], [0.05, 0.01], [0.05, 0.13 - j * 0.02], [0.046, 0.135 - j * 0.02], [0.052, 0.137 - j * 0.02], [0.052, 0.155 - j * 0.02], [0, 0.16 - j * 0.02]], Color("#efe9dc"), Vector3(-w * 0.44 + j * 0.13, 1.0, 0.24), Basis.IDENTITY, 18)

func dining() -> void:
	k.shadow(4.0, 1.6)
	var rings := [] # a tablecloth whose folds open out towards the floor
	for p in [[0.05, 1.0], [0.06, 1.0], [0.2, 0.9], [0.42, 0.62], [0.62, 0.32], [0.77, 0.1], [0.825, 0.02], [0.845, 0.0]]:
		var ring := PackedVector3Array(); var top: bool = p[0] > 0.83; var base: PackedVector3Array = k.rrect(1.9 if not top else 1.875, 0.71 if not top else 0.685, 0.09, p[0], 4)
		for i in base.size(): # many points along the straight sides
			var a := base[i]; var b := base[(i + 1) % base.size()]; var n := 52 if a.distance_to(b) > 2 else (20 if a.distance_to(b) > 0.5 else 1)
			for j in n: ring.append(a.lerp(b, float(j) / n))
		for i in ring.size():
			var d := (ring[i] - ring[i - 1]).cross(Vector3.DOWN).normalized(); if d.dot(ring[i]) < 0: d = -d
			var s := i * 0.62; ring[i] += d * p[1] * (0.045 + 0.022 * sin(s) + 0.014 * sin(s * 0.43 + 1))
		rings.append(ring)
	k.loft("cloth", rings, Color("#f0ebdf"))
	k.soft("cloth", Vector3(3.96, 0.008, 0.42), Color("#6c8f9a"), Vector3(0, 0.852, 0), 0.003)
	for s in [-1, 1]:
		for x in [-1.3, -0.43, 0.43, 1.3]:
			var z: float = 0.47 * s
			k.lathe("gloss", [[0.07, 0], [0.13, 0.012], [0.135, 0.018], [0.085, 0.01], [0, 0.009]], Color("#fbfaf5"), Vector3(x, 0.848, z), Basis.IDENTITY, 24); k.lathe("gloss", [[0.04, 0], [0.085, 0.03], [0.08, 0.03], [0, 0.012]], Color("#7fa3ad"), Vector3(x, 0.86, z), Basis.IDENTITY, 20)
			k.lathe("gloss", [[0.035, 0], [0.006, 0.008], [0.006, 0.075], [0.034, 0.1], [0.038, 0.135], [0.032, 0.165], [0.029, 0.165], [0.033, 0.135], [0, 0.085]], Color("#bcd3da"), Vector3(x + 0.19 * s, 0.846, z - 0.17 * s), Basis.IDENTITY, 14)
			for o in [-0.165, 0.165]: k.soft("metal", Vector3(0.014, 0.005, 0.18), STEEL, Vector3(x + o, 0.851, z), 0.002)
	vase(Vector3(0, 0.855, 0), 1.3, Color("#b9624a")); bouquet(Vector3(0, 1.1, 0))
	for x in [-0.75, 0.75]: k.lathe("metal", [[0.05, 0], [0.05, 0.01], [0.012, 0.02], [0.012, 0.1], [0.025, 0.11], [0.02, 0.12]], BRASS, Vector3(x, 0.855, 0), Basis.IDENTITY, 14); k.lathe("matte", [[0.011, 0.11], [0.01, 0.3], [0, 0.305]], CREAM, Vector3(x, 0.855, 0), Basis.IDENTITY, 10)

func bouquet(at: Vector3) -> void:
	for i in 11:
		var a := i * 2.4; var r := 0.03 + 0.012 * i; var q := at + Vector3(cos(a) * r, 0.16 - 0.006 * i, sin(a) * r); k.tube("matte", [at, at.lerp(q, 0.6) + Vector3.UP * 0.02, q], 0.003, Color("#4c7a3c"), 5)
		k.lathe("matte", [[0, 0], [0.035, 0.012], [0.04, 0.028], [0.022, 0.036], [0.02, 0.024], [0, 0.03]], Color(pick(["#e0705a", "#f0b45a", "#f3e3d0", "#d4566a"])), q, Basis(Vector3(-sin(a), 0, cos(a)), -0.5), 10)

func pool() -> void:
	var c := Color("#6b3d27")
	k.shadow(3.2, 1.8)
	for x in [-1.3, 1.3]:
		for z in [-0.6, 0.6]: k.lathe("timber", [[0.09, 0], [0.11, 0.03], [0.08, 0.07], [0.13, 0.16], [0.15, 0.26], [0.1, 0.38], [0.13, 0.41], [0.13, 0.5]], c, Vector3(x, 0, z), Basis.IDENTITY, 20)
	k.sc("timber", -1.34, 1.34, -0.64, 0.64, 0.24, 0.62, c.darkened(0.15), 0.03, 2); k.sc("timber", -1.5, 1.5, -0.8, 0.8, 0.5, 0.74, c, 0.03, 2)
	k.sc("cloth", -1.44, 1.44, -0.74, 0.74, 0.7, 0.785, Color("#1f7a55"), 0.004)
	for s in [-1, 1]:
		k.sc("timber", -1.6, 1.6, minf(s * 0.9, s * 0.77), maxf(s * 0.9, s * 0.77), 0.7, 0.85, c, 0.03, 3); k.sc("timber", minf(s * 1.6, s * 1.47), maxf(s * 1.6, s * 1.47), -0.79, 0.79, 0.7, 0.849, c, 0.03, 3)
		for h in [-1, 1]: k.soft("cloth", Vector3(1.32, 0.05, 0.07), Color("#1a6a49"), Vector3(0.735 * h, 0.81, 0.745 * s), 0.022, Basis.IDENTITY, 2)
		k.soft("cloth", Vector3(0.07, 0.05, 1.28), Color("#1a6a49"), Vector3(1.445 * s, 0.81, 0), 0.022, Basis.IDENTITY, 2)
		for x in [-1.455, 0.0, 1.455]:
			k.lathe("matte", [[0.0, 0.0], [0.065, 0.0]], Color("#0b0b0c"), Vector3(x, 0.8505, 0.765 * s), Basis.IDENTITY, 20); k.lathe("metal", [[0.065, 0], [0.085, 0.0], [0.083, 0.006], [0.066, 0.004]], BRASS, Vector3(x, 0.8495, 0.765 * s), Basis.IDENTITY, 24)
		for x in [-1.1, -0.73, -0.37, 0.37, 0.73, 1.1]: k.soft("gloss", Vector3(0.02, 0.003, 0.02), CREAM, Vector3(x, 0.8505, 0.835 * s), 0.001, Basis(Vector3.UP, PI / 4))
	var cols := ["#e3b62f", "#27539e", "#c4362c", "#5c3478", "#dd7426", "#2c7147", "#7c2a2a", "#17171a", "#e3b62f", "#27539e", "#c4362c", "#5c3478", "#dd7426", "#2c7147", "#7c2a2a"]; var n := 0
	for r in 5:
		for j in r + 1: k.ball("gloss", 0.032, Color(cols[n]), Vector3(0.6 + r * 0.056, 0.817, (j - r / 2.0) * 0.065)); n += 1
	k.ball("gloss", 0.032, Color("#f6f2e6"), Vector3(-0.75, 0.817, 0.08))
	var turn := Basis(Vector3.UP, 0.25) * Basis(Vector3.BACK, -PI / 2); k.lathe("timber", [[0.017, -0.75], [0.015, -0.3], [0.006, 0.68]], OAK, Vector3(-0.45, 0.803, -0.3), turn, 10); k.lathe("gloss", [[0.0185, -0.76], [0.0165, -0.4]], Color("#1f2a3a"), Vector3(-0.45, 0.803, -0.3), turn, 10)

# ---- outdoors ----

func crate(w: float, h: float) -> void:
	var c := Color("#b98a57"); var e := Color("#8a6038"); var r := w / 2; var n := 6; var pw := (w - 0.06) / n
	k.shadow(w, w); k.sc("matte", -r + 0.05, r - 0.05, -r + 0.05, r - 0.05, 0.04, h - 0.03, Color("#2a1e14"), 0.004)
	var dir := 1.0
	for q in 4:
		k.place = Transform3D(Basis(Vector3.UP, q * PI / 2), Vector3.ZERO)
		for i in n: k.sc("timber", -r + 0.03 + i * pw + 0.004, -r + 0.03 + (i + 1) * pw - 0.004, r - 0.055, r - 0.028 + rf(-0.004, 0.004), 0.03, h - 0.03, c.lightened(rf(-0.02, 0.12)).darkened(rf(0, 0.16)), 0.006)
		for y in [0.0, h - 0.13]: k.sc("timber", -r, r - 0.0, r - 0.035, r, y, y + 0.13, e.lightened(rf(0, 0.06)), 0.009)
		for x in [-r, r - 0.12]: k.sc("timber", x, x + 0.12, r - 0.034, r - 0.001, 0.125, h - 0.125, e, 0.009)
		var d := Vector2(w - 0.24, h - 0.26); k.soft("timber", Vector3(d.length() - 0.07, 0.11, 0.03), e.lightened(0.04), Vector3(0, h / 2, r - 0.019), 0.008, Basis(Vector3.BACK, atan2(d.y, d.x) * dir))
		for x in [-r + 0.06, r - 0.06]:
			for y in [0.035, 0.095, h - 0.095, h - 0.035]: k.lathe("metal", [[0.011, 0], [0.009, 0.005], [0, 0.006]], Color("#6d6a66"), Vector3(x, y, r), Basis(Vector3.RIGHT, PI / 2), 8)
	k.place = Transform3D.IDENTITY
	for i in n: k.sc("timber", -r + 0.03 + i * pw + 0.004, -r + 0.03 + (i + 1) * pw - 0.004, -r + 0.03, r - 0.03, h - 0.05, h - 0.022, c.lightened(rf(0, 0.12)).darkened(rf(0, 0.14)), 0.006)
	for s in [-1, 1]: k.sc("timber", -r + 0.005, r - 0.005, s * (r - 0.065) - 0.06, s * (r - 0.065) + 0.06, h - 0.03, h, e, 0.009)

func shed() -> void:
	var red := Color("#9c4535"); var w := 2.4; var d := 1.4; var h := 2.1
	k.shadow(5.0, 3.0); k.sc("concrete", -w - 0.05, w + 0.05, -d - 0.05, d + 0.05, 0, 0.12, Color("#a5a29a"), 0.02)
	k.cube("matte", -w, w, -d, d, 0.1, h, red.darkened(0.35))
	for s in [-1, 1]: # overlapping boards
		for i in 10:
			var y := 0.12 + i * 0.2
			k.soft("timber", Vector3(2 * w, 0.215, 0.028), red.lightened(rf(0, 0.05)).darkened(rf(0, 0.07)), Vector3(0, y + 0.1, s * (d + 0.012)), 0.008, Basis(Vector3.RIGHT, -s * 0.07)); k.soft("timber", Vector3(0.028, 0.215, 2 * d), red.lightened(rf(0, 0.05)).darkened(rf(0, 0.07)), Vector3(s * (w + 0.012), y + 0.1, 0), 0.008, Basis(Vector3.BACK, s * 0.07))
		for z in [-1, 1]: k.sc("matte", s * w - 0.075, s * w + 0.075, z * d - 0.075, z * d + 0.075, 0.1, h + 0.05, CREAM, 0.015)
		k.prism("matte", PackedVector2Array([Vector2(-d, 0), Vector2(d, 0), Vector2(0, 0.85)]), 0.06, red, Vector3(s * (w - 0.02), h, 0), Basis(Vector3.UP, PI / 2))
		for i in 4: var y := h + 0.1 + i * 0.19; var half := (0.85 - (y - h)) / 0.85 * d - 0.03; k.soft("timber", Vector3(0.03, 0.2, half * 2), red, Vector3(s * (w + 0.018), y, 0), 0.008)
		k.lathe("matte", [[0.16, 0], [0.16, 0.04], [0.12, 0.04], [0.12, 0]], CREAM, Vector3(s * (w + 0.03), h + 0.34, 0), Basis(Vector3.BACK, -s * PI / 2), 20); k.lathe("glass", [[0.12, 0.02], [0, 0.021]], Color("#2a3a44"), Vector3(s * (w + 0.03), h + 0.34, 0), Basis(Vector3.BACK, -s * PI / 2), 20)
	var run := 1.72; var rise := 1.0; var a := atan2(rise, run)
	for s in [-1, 1]:
		var n := 8; var step := Vector2(run, rise).length() / n
		for i in n: k.soft("shingle", Vector3(5.1, 0.035, step + 0.07), Color("#565b63"), Vector3(0, h - 0.11 + rise * (i + 0.5) / n + 0.02, s * run * (1 - (i + 0.5) / n)), 0.01, Basis(Vector3.RIGHT, s * (a - 0.05)))
		for x in [-2.56, 2.56]: k.soft("matte", Vector3(0.05, 0.16, Vector2(run, rise).length() + 0.04), CREAM, Vector3(x, h - 0.11 + rise / 2, s * run / 2), 0.012, Basis(Vector3.RIGHT, s * a))
	k.soft("metal", Vector3(5.14, 0.05, 0.22), Color("#4a4e55"), Vector3(0, h - 0.11 + rise + 0.035, 0), 0.02)
	# double door with braces, a window and a flower box
	for s in [-1, 1]:
		var x0 := minf(0.01 * s, 0.68 * s) - 0.6; var x1 := maxf(0.01 * s, 0.68 * s) - 0.6; var z := -d - 0.045
		for i in 5: k.sc("timber", x0 + 0.01 + i * 0.13, x0 + 0.135 + i * 0.13, z - 0.02, z + 0.02, 0.15, 1.9, Color("#8a3d2e"), 0.006)
		for y in [0.17, 1.0, 1.78]: k.sc("matte", x0, x1, z - 0.045, z - 0.015, y, y + 0.1, CREAM, 0.008)
		for x in [x0, x1 - 0.09]: k.sc("matte", x, x + 0.09, z - 0.046, z - 0.015, 0.15, 1.9, CREAM, 0.008)
		for y in [0.635, 1.44]: k.soft("matte", Vector3(0.86, 0.08, 0.028), CREAM, Vector3((x0 + x1) / 2, y, z - 0.029), 0.008, Basis(Vector3.BACK, s * 0.95))
		for y in [0.22, 1.83]: k.soft("metal", Vector3(0.3, 0.035, 0.012), Color("#22242a"), Vector3(-0.6 + s * 0.52, y, z - 0.051), 0.004)
		k.tube("metal", [Vector3(-0.6 + s * 0.05, 0.98, z - 0.045), Vector3(-0.6 + s * 0.05, 0.98, z - 0.085), Vector3(-0.6 + s * 0.05, 1.16, z - 0.085), Vector3(-0.6 + s * 0.05, 1.16, z - 0.045)], 0.01, Color("#22242a"))
	var z := -d - 0.03; k.sc("glass", 1.0, 1.9, z - 0.01, z, 1.0, 1.7, Color("#33474f"), 0.002)
	for q in [[0.93, 1.97, 1.68, 1.78], [0.93, 1.97, 0.93, 1.03], [0.93, 1.02, 0.95, 1.75], [1.88, 1.97, 0.95, 1.75], [1.43, 1.47, 1.0, 1.7], [1.0, 1.9, 1.34, 1.37]]: k.sc("matte", q[0], q[1], z - 0.045, z + 0.01, q[2], q[3], CREAM, 0.008)
	k.sc("timber", 0.95, 1.95, z - 0.2, z - 0.01, 0.72, 0.9, OAK, 0.012)
	for i in 16:
		var at := Vector3(1.01 + i * 0.059, 0.9 + rf(0.03, 0.1), z - 0.105 + rf(-0.05, 0.05)); k.cushion("matte", Vector3(0.11, 0.1, 0.11), Color("#457a38"), at - Vector3.UP * 0.05, Basis(Vector3.UP, i), 2.3, 3); k.lathe("matte", [[0, 0], [0.032, 0.012], [0.03, 0.026], [0, 0.02]], Color(pick(["#e0705a", "#f0c45a", "#e9e0f0", "#c8567a"])), at, Basis.IDENTITY, 8)

func _spline(rows: Array, x: float) -> Array:
	var i := 0
	while i < rows.size() - 2 and rows[i + 1][0] < x: i += 1
	var t := clampf((x - rows[i][0]) / (rows[i + 1][0] - rows[i][0]), 0, 1); var out := []
	for j in rows[0].size(): out.append(cubic_interpolate(rows[i][j], rows[i + 1][j], rows[maxi(i - 1, 0)][j], rows[mini(i + 2, rows.size() - 1)][j], t))
	return out

func car() -> void: # a small family car, nose towards +x
	var c := Color("#b3261f"); var dark := Color("#15171a")
	k.shadow(4.0, 2.0)
	var rows := [ # x, half width, underside, widest height, top
		[-1.97, 0.66, 0.42, 0.66, 0.9], [-1.93, 0.78, 0.32, 0.66, 0.99], [-1.8, 0.845, 0.27, 0.68, 1.06], [-1.3, 0.875, 0.24, 0.7, 1.1], [0.0, 0.88, 0.23, 0.72, 1.12],
		[0.8, 0.875, 0.24, 0.72, 1.1], [1.3, 0.86, 0.25, 0.7, 1.03], [1.7, 0.82, 0.27, 0.64, 0.94], [1.9, 0.74, 0.32, 0.6, 0.84], [1.97, 0.6, 0.4, 0.58, 0.72]]
	var rings := []
	for i in 49:
		var q := _spline(rows, -1.97 + 3.94 * (0.5 - 0.5 * cos(PI * i / 48.0))); var w: float = q[1]; var lo: float = q[2]; var m: float = q[3]; var t: float = q[4]; var ring := PackedVector3Array(); var half := []
		for p in [[0.5, lo], [0.9, lo + 0.01], [0.97, lo + 0.07], [1.0, lerpf(lo, m, 0.55)], [1.005, m], [0.99, m + 0.05], [0.965, lerpf(m, t, 0.5)], [0.925, lerpf(m, t, 0.82)], [0.84, lerpf(m, t, 0.96)], [0.6, t + 0.008], [0.3, t + 0.018]]: half.append(Vector3(q[0], p[1], p[0] * w))
		ring.append_array(half); ring.append(Vector3(q[0], t + 0.02, 0)); half.reverse()
		for p in half: ring.append(Vector3(p.x, p.y, -p.z))
		ring.append(Vector3(q[0], lo, 0)); rings.append(ring)
	k.loft("paint", rings, c)
	# glass and roof
	var shell := func(y: float, x0: float, x1: float, hz: float, r: float) -> PackedVector3Array:
		var ring: PackedVector3Array = k.rrect((x1 - x0) / 2, hz, r, y, 6)
		for i in ring.size(): ring[i].x += (x0 + x1) / 2
		return ring
	k.loft("glass", [shell.call(1.06, -1.36, 1.0, 0.8, 0.16), shell.call(1.4, -1.24, 0.7, 0.755, 0.17), shell.call(1.7, -1.1, 0.42, 0.7, 0.18)], Color("#1c262d"), false)
	k.loft("paint", [shell.call(1.685, -1.13, 0.43, 0.715, 0.18), shell.call(1.72, -1.11, 0.4, 0.71, 0.19), shell.call(1.755, -1.03, 0.3, 0.66, 0.2), shell.call(1.78, -0.85, 0.12, 0.52, 0.2), shell.call(1.787, -0.6, -0.1, 0.25, 0.15)], c)
	for s in [-1, 1]:
		for p in [[Vector3(0.96, 1.08, 0.745), Vector3(0.68, 1.4, 0.71), Vector3(0.39, 1.71, 0.65), 0.032], [Vector3(-0.2, 1.08, 0.79), Vector3(-0.22, 1.4, 0.755), Vector3(-0.25, 1.71, 0.7), 0.035], [Vector3(-1.3, 1.08, 0.75), Vector3(-1.19, 1.4, 0.71), Vector3(-1.07, 1.71, 0.66), 0.055]]:
			k.tube("paint", [0, 1, 2].map(func(i): return Vector3(p[i].x, p[i].y, p[i].z * s)), p[3], c if p[0].x != -0.2 else dark, 10)
		k.tube("metal", [Vector3(-1.0, 1.77, 0.56 * s), Vector3(-0.95, 1.83, 0.56 * s), Vector3(0.1, 1.83, 0.56 * s), Vector3(0.18, 1.765, 0.56 * s)], 0.016, STEEL)
		# doors: seams, handles, sill
		for x in [-1.0, -0.2, 0.78]: k.soft("matte", Vector3(0.008, 0.7, 0.01), Color("#3c0d0a"), Vector3(x, 0.72, 0.877 * s), 0.002)
		k.soft("matte", Vector3(1.78, 0.008, 0.01), Color("#3c0d0a"), Vector3(-0.11, 0.37, 0.865 * s), 0.002)
		for x in [-0.72, 0.1]: k.soft("metal", Vector3(0.15, 0.025, 0.03), STEEL, Vector3(x, 0.9, 0.87 * s), 0.011, Basis.IDENTITY, 2)
		k.soft("matte", Vector3(1.62, 0.09, 0.05), dark, Vector3(0, 0.29, 0.865 * s), 0.02, Basis.IDENTITY, 2)
		k.cushion("paint", Vector3(0.14, 0.13, 0.19), c, Vector3(0.66, 1.16, 0.93 * s), Basis.IDENTITY, 3.0, 6); k.quad("metal", Vector3(0.588, 1.16, 0.93 * s), Vector3(0, 0, 0.065), Vector3(0, 0.045, 0), Color("#dfe6ea"))
		for x in [-1.2, 1.2]: wheel(x, s, c)
		# lights
		k.cushion("glow", Vector3(0.12, 0.13, 0.3), Color("#e8eef2"), Vector3(1.83, 0.76, 0.6 * s), Basis(Vector3.UP, -0.38 * s), 3.5, 7); k.cushion("metal", Vector3(0.11, 0.17, 0.34), Color("#8f969b"), Vector3(1.81, 0.76, 0.6 * s), Basis(Vector3.UP, -0.38 * s), 4.0, 6)
		k.cushion("gloss", Vector3(0.1, 0.26, 0.17), Color("#d61f1a"), Vector3(-1.88, 0.86, 0.69 * s), Basis(Vector3.UP, 0.3 * s), 4.0, 7); k.cushion("gloss", Vector3(0.1, 0.07, 0.14), Color("#f0a030"), Vector3(-1.9, 0.68, 0.69 * s), Basis(Vector3.UP, 0.3 * s), 4.0, 5)
	k.soft("gloss", Vector3(0.06, 0.15, 0.72), dark, Vector3(1.94, 0.68, 0), 0.02, Basis.IDENTITY, 2)
	for i in 4: k.soft("metal", Vector3(0.07, 0.012, 0.7), STEEL, Vector3(1.945, 0.63 + i * 0.034, 0), 0.005)
	for e in [[1.9, 0.43], [-1.9, 0.43]]: k.cushion("matte", Vector3(0.2, 0.19, 1.62), dark, Vector3(e[0], e[1], 0), Basis.IDENTITY, 6.0, 9)
	for e in [[2.0, 0.44, 1], [-2.0, 0.44, -1]]: k.soft("matte", Vector3(0.012, 0.11, 0.42), Color("#f4f1e6"), Vector3(e[0], e[1], 0), 0.005); k.soft("matte", Vector3(0.014, 0.05, 0.3), Color("#28487a"), Vector3(e[0], e[1], 0), 0.003)
	k.tube("matte", [Vector3(0.93, 1.13, -0.55), Vector3(0.9, 1.17, 0.0)], 0.009, dark, 5); k.tube("matte", [Vector3(0.93, 1.13, 0.05), Vector3(0.9, 1.17, 0.58)], 0.009, dark, 5)

func wheel(x: float, s: float, c: Color) -> void:
	var out := Basis(Vector3.RIGHT, s * PI / 2); var at := Vector3(x, 0.36, s * 0.885)
	k.lathe("matte", [[0.45, -0.05], [0.45, 0.0], [0, 0.0]], Color("#0c0d0f"), at, out, 32) # wheel arch
	var arch := []; for i in 17: arch.append(Vector3(x + cos(PI * i / 16.0) * 0.455, 0.36 + sin(PI * i / 16.0) * 0.455, s * 0.87))
	k.tube("matte", arch, 0.035, Color("#1a1c1f"), 8)
	k.lathe("matte", [[0.23, 0.07], [0.3, 0.085], [0.345, 0.07], [0.36, 0.03], [0.36, -0.1]], Color("#1d1f22"), at, out, 32)
	k.lathe("metal", [[0.245, 0.072], [0.235, 0.08], [0.215, 0.06], [0.2, 0.01], [0, 0.012]], Color("#7f868c"), at, out, 32)
	for i in 5:
		var a := TAU * i / 5 + 0.3
		for o in [-0.14, 0.14]: var d := Vector3(cos(a + o), sin(a + o), 0); var m := Vector3(cos(a), sin(a), 0); k.tube("metal", [at + m * 0.03 + Vector3(0, 0, s * 0.06), at + d * 0.13 + Vector3(0, 0, s * 0.062), at + d * 0.225 + Vector3(0, 0, s * 0.05)], 0.016, Color("#d5dadd"), 6)
	k.lathe("metal", [[0.055, 0.04], [0.05, 0.075], [0.03, 0.085], [0, 0.087]], Color("#d5dadd"), at, out, 16)
