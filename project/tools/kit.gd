extends "res://scripts/map_builder.gd"
# More shapes for tools/build_props.gd: cushions, turned parts, tubes, shells and flat cut-outs.

func sc(mat: String, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, color: Color, r := 0.012, steps := 1) -> void:
	soft(mat, Vector3(x1 - x0, y1 - y0, z1 - z0), color, Vector3(x0 + x1, y0 + y1, z0 + z1) / 2.0, r, Basis.IDENTITY, steps)

func _v(p: Dictionary, t: Transform3D, v: Vector3, n: Vector3, uv: Vector2, c: Color) -> int:
	p.v.append(t * v); p.n.append((t.basis * n).normalized()); p.u.append(uv); p.c.append(c)
	return p.v.size() - 1

func _tri(p: Dictionary, a: int, b: int, c: int) -> void: # front faces wind clockwise
	var g: Vector3 = (p.v[b] - p.v[a]).cross(p.v[c] - p.v[a])
	if g.length_squared() < 1e-14: return
	p.i.append_array([a, c, b] if g.dot(p.n[a] + p.n[b] + p.n[c]) > 0 else [a, b, c])

# Puffy box. e is how square it is: 3 is a pillow, 8 is a mattress.
func cushion(mat: String, size: Vector3, color: Color, at: Vector3, turn := Basis.IDENTITY, e := 4.5, n := 7) -> void:
	var p := _part(mat); var c := color.srgb_to_linear(); var t := place * Transform3D(turn, at); var h := size / 2.0; var r: float = 1.0 / TILE.get(mat, 1.0)
	for f in FACES:
		var first: int = p.v.size()
		for j in n + 1:
			for i in n + 1:
				var q: Vector3 = f[0] + f[1] * sin((float(i) / n - 0.5) * PI) + f[2] * sin((float(j) / n - 0.5) * PI)
				q /= pow(pow(absf(q.x), e) + pow(absf(q.y), e) + pow(absf(q.z), e), 1.0 / e)
				var g := Vector3(signf(q.x) * pow(absf(q.x), e - 1) / h.x, signf(q.y) * pow(absf(q.y), e - 1) / h.y, signf(q.z) * pow(absf(q.z), e - 1) / h.z)
				var v := q * h
				_v(p, t, v, g.normalized(), Vector2(v.dot(f[1]), -v.dot(f[2])) * r, c)
		for j in n:
			for i in n:
				var k := first + j * (n + 1) + i
				_tri(p, k, k + 1, k + n + 2); _tri(p, k, k + n + 2, k + n + 1)

# Something turned on a lathe. outline: [radius, height] pairs from bottom to top.
func lathe(mat: String, outline: Array, color: Color, at: Vector3, turn := Basis.IDENTITY, sides := 18) -> void:
	var p := _part(mat); var c := color.srgb_to_linear(); var t := place * Transform3D(turn, at); var r: float = 1.0 / TILE.get(mat, 1.0)
	var ns := []
	for k in outline.size() - 1:
		ns.append(Vector2(outline[k + 1][1] - outline[k][1], outline[k][0] - outline[k + 1][0]).normalized())
	for k in outline.size() - 1:
		var lo: Vector2 = ns[k]; var hi: Vector2 = ns[k]
		if k > 0 and ns[k].dot(ns[k - 1]) > 0.72: lo = (ns[k] + ns[k - 1]).normalized()
		if k + 2 < outline.size() and ns[k].dot(ns[k + 1]) > 0.72: hi = (ns[k] + ns[k + 1]).normalized()
		var first: int = p.v.size()
		for i in sides + 1:
			var a := TAU * i / sides; var d := Vector3(cos(a), 0, sin(a))
			for e in [[outline[k], lo], [outline[k + 1], hi]]:
				_v(p, t, d * e[0][0] + Vector3.UP * e[0][1], d * e[1].x + Vector3.UP * e[1].y, Vector2(e[0][1], a * 0.16) * r if mat == "timber" else Vector2(a * 0.16, -e[0][1]) * r, c)
		for i in sides:
			var q := first + i * 2
			_tri(p, q, q + 2, q + 3); _tri(p, q, q + 3, q + 1)

# A smooth skin over closed rings of points. All rings need the same number of points.
func loft(mat: String, rings: Array, color: Color, caps := true, at := Vector3.ZERO, turn := Basis.IDENTITY) -> void:
	var p := _part(mat); var c := color.srgb_to_linear(); var t := place * Transform3D(turn, at); var r: float = 1.0 / TILE.get(mat, 1.0)
	var m: int = rings[0].size(); var acc := []; var mids := []; var sum := 0.0
	for ring in rings:
		var a := PackedVector3Array(); a.resize(m); acc.append(a)
		var mid := Vector3.ZERO
		for q in ring: mid += q / m
		mids.append(mid)
	for j in rings.size() - 1:
		for i in m:
			var i2 := (i + 1) % m
			var g: Vector3 = (rings[j][i2] - rings[j + 1][i]).cross(rings[j + 1][i2] - rings[j][i])
			sum += g.dot(rings[j][i] - mids[j])
			for e in [[j, i], [j, i2], [j + 1, i], [j + 1, i2]]: acc[e[0]][e[1]] += g
	var s := signf(sum); var first: int = p.v.size(); var down := 0.0
	for j in rings.size():
		var along := 0.0
		if j > 0: down += mids[j].distance_to(mids[j - 1])
		for i in m + 1:
			if i > 0: along += rings[j][i % m].distance_to(rings[j][i - 1])
			_v(p, t, rings[j][i % m], acc[j][i % m] * s, Vector2(along, down) * r, c)
	for j in rings.size() - 1:
		for i in m:
			var k := first + j * (m + 1) + i
			_tri(p, k, k + 1, k + m + 2); _tri(p, k, k + m + 2, k + m + 1)
	if caps:
		for e in [0, rings.size() - 1]:
			var n := Vector3.ZERO # straight out of the end ring
			for i in m: n += (rings[e][i] - mids[e]).cross(rings[e][(i + 1) % m] - mids[e])
			n = n.normalized() * signf(n.dot(mids[e] - mids[1 if e == 0 else e - 1]))
			var mid := _v(p, t, mids[e], n, Vector2.ZERO, c); var f: int = p.v.size()
			for q in rings[e]: _v(p, t, q, n, Vector2(q.x, q.z) * r, c)
			for i in m: _tri(p, mid, f + i, f + (i + 1) % m)

func tube(mat: String, pts: Array, radius: float, color: Color, sides := 8) -> void:
	var rings := []
	for k in pts.size():
		var d: Vector3 = (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var b := Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT); var ring := PackedVector3Array()
		for i in sides: ring.append(pts[k] + b * Vector3(cos(TAU * i / sides), sin(TAU * i / sides), 0) * radius)
		rings.append(ring)
	loft(mat, rings, color)

# A flat shape (x, y) with thickness along z.
func prism(mat: String, poly: PackedVector2Array, depth: float, color: Color, at: Vector3, turn := Basis.IDENTITY) -> void:
	var p := _part(mat); var c := color.srgb_to_linear(); var t := place * Transform3D(turn, at); var r: float = 1.0 / TILE.get(mat, 1.0); var m := poly.size(); var ns := []
	var s := 1.0 if not Geometry2D.is_polygon_clockwise(poly) else -1.0
	for i in m:
		var d := poly[(i + 1) % m] - poly[i]; ns.append(Vector2(d.y, -d.x).normalized() * s)
	for i in m:
		var n0: Vector2 = ns[i]; var n1: Vector2 = ns[i]
		if ns[i].dot(ns[i - 1]) > 0.7: n0 = ns[i] + ns[i - 1]
		if ns[i].dot(ns[(i + 1) % m]) > 0.7: n1 = ns[i] + ns[(i + 1) % m]
		var f: int = p.v.size()
		for e in [[poly[i], n0], [poly[(i + 1) % m], n1]]:
			for z in [-0.5, 0.5]: _v(p, t, Vector3(e[0].x, e[0].y, z * depth), Vector3(e[1].x, e[1].y, 0), Vector2(z * depth, e[0].x + e[0].y) * r, c)
		_tri(p, f, f + 1, f + 3); _tri(p, f, f + 3, f + 2)
	var tri := Geometry2D.triangulate_polygon(poly)
	for z in [-0.5, 0.5]:
		var f: int = p.v.size()
		for q in poly: _v(p, t, Vector3(q.x, q.y, z * depth), Vector3(0, 0, z), Vector2(q.x, -q.y) * r, c)
		for i in range(0, tri.size(), 3): _tri(p, f + tri[i], f + tri[i + 1], f + tri[i + 2])

func quad(mat: String, at: Vector3, a: Vector3, b: Vector3, color: Color) -> void: # a and b are half sides; faces a x b
	var p := _part(mat); var c := color.srgb_to_linear(); var n := a.cross(b).normalized(); var f: int = p.v.size()
	for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]: _v(p, place, at + a * k[0] + b * k[1], n, Vector2(k[0] + 1, 1 - k[1]) / 2, c)
	_tri(p, f, f + 1, f + 2); _tri(p, f, f + 2, f + 3)

func rrect(hx: float, hz: float, r: float, y: float, each := 5) -> PackedVector3Array: # rounded rectangle, flat
	var out := PackedVector3Array()
	for q in 4:
		var m := Vector2([1, -1, -1, 1][q] * (hx - r), [1, 1, -1, -1][q] * (hz - r))
		for i in each + 1:
			var a := PI / 2 * (q + float(i) / each); out.append(Vector3(m.x + cos(a) * r, y, m.y + sin(a) * r))
	return out

func shadow(w: float, d: float) -> void:
	quad("blob", Vector3(0, 0.035, 0), Vector3(0, 0, d * 0.75), Vector3(w * 0.75, 0, 0), Color.BLACK)

func save(file: String) -> void:
	var im := ImporterMesh.new(); var mesh_tris := 0
	for mat: String in _parts:
		var p: Dictionary = _parts[mat]; var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = p.v; a[Mesh.ARRAY_NORMAL] = p.n; a[Mesh.ARRAY_TEX_UV] = p.u; a[Mesh.ARRAY_COLOR] = p.c; a[Mesh.ARRAY_INDEX] = p.i
		var st := SurfaceTool.new(); st.create_from_arrays(a); st.generate_tangents(); mesh_tris += p.i.size() / 3
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, load("res://assets/materials/%s.tres" % mat), mat)
	if mesh_tris > 1500: im.generate_lods(60, 0, [])
	var m := im.get_mesh()
	ResourceSaver.save(m, file, ResourceSaver.FLAG_COMPRESS)
	print(file.get_file(), " ", mesh_tris, " tris ", FileAccess.get_file_as_bytes(file).size() / 1024, " KB")
	_parts = {}; place = Transform3D.IDENTITY
