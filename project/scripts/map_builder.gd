class_name MapBuilder
extends RefCounted
## Collects boxes and cylinders and turns them into one mesh per material. Textures are laid out in metres.

const TILE := {grass = 5.0, siding = 1.0, plaster = 1.5, floor = 2.4, boards = 1.0, wood = 1.0, brick = 1.0, shingle = 1.2, concrete = 1.6, asphalt = 3.0, tile = 1.2, cloth = 0.35, timber = 1.3}
const FACES := [[Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP], [Vector3.UP, Vector3.RIGHT, Vector3.BACK],
	[Vector3.DOWN, Vector3.RIGHT, Vector3.BACK], [Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP]]

var place := Transform3D.IDENTITY   # moves everything drawn until it is changed
var bevel := 0.0                     # when above 0, boxes get edges rounded by this much
var _parts := {}


func _part(mat: String) -> Dictionary:
	if not _parts.has(mat):
		_parts[mat] = {v = PackedVector3Array(), n = PackedVector3Array(), u = PackedVector2Array(), c = PackedColorArray(), i = PackedInt32Array()}
	return _parts[mat]


func box(mat: String, size: Vector3, color: Color, at: Vector3, turn := Basis.IDENTITY) -> void:
	if bevel > 0.0 and minf(size.x, minf(size.y, size.z)) > bevel * 1.5:
		soft(mat, size, color, at, bevel, turn)
		return
	var p := _part(mat)
	var c := color.srgb_to_linear()
	var r: float = 1.0 / TILE.get(mat, 1.0)
	var t := place * Transform3D(turn, at)
	var h := size / 2.0
	for f in FACES:
		var n: Vector3 = f[0]
		var a: Vector3 = f[1]
		var b: Vector3 = f[2]
		var first: int = p.v.size()
		for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var q: Vector3 = (n + a * k.x + b * k.y) * h
			p.v.append(t * q)
			p.n.append((t.basis * n).normalized())
			var w: Vector3 = q + at
			p.u.append(Vector2(w.dot(a) * r, 1.0 - w.dot(b) * r))
			p.c.append(c)
		var order := [0, 1, 2, 0, 2, 3] if a.cross(b).dot(n) < 0.0 else [0, 2, 1, 0, 3, 2]
		for o in order:
			p.i.append(first + o)


## A box with rounded edges. Wood grain runs along its longest side.
func soft(mat: String, size: Vector3, color: Color, at: Vector3, round := 0.012, turn := Basis.IDENTITY, steps := 1) -> void:
	var p := _part(mat)
	var c := color.srgb_to_linear()
	var r: float = 1.0 / TILE.get(mat, 1.0)
	var t := place * Transform3D(turn, at)
	var h := size / 2.0
	round = minf(round, minf(h.x, minf(h.y, h.z)) * 0.96)
	var inner := h - Vector3.ONE * round
	var wooden := mat == "wood" or mat == "timber"
	var shift := Vector2(fposmod(at.x * 3.7 + at.z * 1.9, 1.0), fposmod(at.y * 5.3 + at.x * 2.3 + at.z, 1.0)) if wooden else Vector2.ZERO
	for f in FACES:
		var n: Vector3 = f[0]
		var a: Vector3 = f[1]
		var b: Vector3 = f[2]
		var cuts := [PackedFloat32Array(), PackedFloat32Array()]
		for k in 2:
			var e: float = ([a, b][k] * inner).length()
			for i in range(steps, -1, -1):
				cuts[k].append(-e - round * tan(PI / 4 * i / steps))
			for i in steps + 1:
				cuts[k].append(e + round * tan(PI / 4 * i / steps))
		var wide: int = cuts[0].size()
		var swap := wooden and (size * b).length() > (size * a).length()
		var first: int = p.v.size()
		for y: float in cuts[1]:
			for x: float in cuts[0]:
				var q := n * h + a * x + b * y
				var core := q.clamp(-inner, inner)
				var nn := (q - core).normalized()
				var v := core + nn * round
				p.v.append(t * v)
				p.n.append((t.basis * nn).normalized())
				var uv := Vector2((v + at).dot(a) * r, 1.0 - (v + at).dot(b) * r)
				p.u.append((Vector2(uv.y, uv.x) if swap else uv) + shift)
				p.c.append(c)
		var order := [0, 1, wide + 1, 0, wide + 1, wide] if a.cross(b).dot(n) < 0.0 else [0, wide + 1, 1, 0, wide, wide + 1]
		for j in cuts[1].size() - 1:
			for i in wide - 1:
				for o in order:
					p.i.append(first + j * wide + i + o)


func cube(mat: String, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, color: Color) -> void:
	box(mat, Vector3(x1 - x0, y1 - y0, z1 - z0), color, Vector3(x0 + x1, y0 + y1, z0 + z1) / 2.0)


func cylinder(mat: String, r0: float, r1: float, height: float, color: Color, at: Vector3, turn := Basis.IDENTITY, sides := 16) -> void:
	var m := CylinderMesh.new()
	m.bottom_radius = r0
	m.top_radius = r1
	m.height = height
	m.radial_segments = sides
	m.rings = 0
	solid(mat, m, color, at, turn)


func ball(mat: String, r: float, color: Color, at: Vector3) -> void:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2
	m.radial_segments = 14
	m.rings = 7
	solid(mat, m, color, at)


## The triangular end of a pointed roof, facing along x or z.
func gable(mat: String, half: float, rise: float, color: Color, at: Vector3, yaw: float) -> void:
	var m := PrismMesh.new()
	m.size = Vector3(half * 2, rise, 0.1)
	solid(mat, m, color, at + Vector3.UP * rise / 2, Basis(Vector3.UP, yaw), true)


func solid(mat: String, m: PrimitiveMesh, color: Color, at: Vector3, turn := Basis.IDENTITY, flat_uv := false) -> void:
	var p := _part(mat)
	var a := m.get_mesh_arrays()
	var t := place * Transform3D(turn, at)
	var first: int = p.v.size()
	var c := color.srgb_to_linear()
	var r: float = 1.0 / TILE.get(mat, 1.0)
	for k in a[Mesh.ARRAY_VERTEX].size():
		var v: Vector3 = a[Mesh.ARRAY_VERTEX][k]
		p.v.append(t * v)
		p.n.append((t.basis * a[Mesh.ARRAY_NORMAL][k]).normalized())
		p.u.append(Vector2(v.x, -v.y - at.y) * r if flat_uv else a[Mesh.ARRAY_TEX_UV][k])
		p.c.append(c)
	for k in a[Mesh.ARRAY_INDEX]:
		p.i.append(first + k)


func finish(parent: Node3D) -> void:
	for mat: String in _parts:
		var p: Dictionary = _parts[mat]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = p.v
		a[Mesh.ARRAY_NORMAL] = p.n
		a[Mesh.ARRAY_TEX_UV] = p.u
		a[Mesh.ARRAY_COLOR] = p.c
		a[Mesh.ARRAY_INDEX] = p.i
		var st := SurfaceTool.new()
		st.create_from_arrays(a)
		st.generate_tangents()
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		m.material_override = load("res://assets/materials/%s.tres" % mat)
		if mat in ["glow", "grass"]:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(m)
	_parts = {}
