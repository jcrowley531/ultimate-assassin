class_name GameMap
extends RefCounted
## The solid boxes of the house and yard, plus the routes computer players use.
## Boxes are read from the collision shapes in scenes/world.tscn, so a crate you add there
## (with a BoxShape3D under "Solids") blocks players, darts and sight right away.

const RADIUS := 0.33
const CELL := 2.0

var solids: Array[AABB] = []
var gate_box: Array[int] = []      # index into solids for each gate
var gates: Array = []              # {x, z, hx, swing}
var windows: Array = []            # [axis, at, from, to]
var spots: Array[Vector2] = []     # where spare darts appear
var nodes: PackedVector2Array
var nav := AStar2D.new()
var space: PhysicsDirectSpaceState3D
var _grid := {}


func _init(world: Node3D) -> void:
	var data: Dictionary = world.get_meta("data") if world.has_meta("data") else JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/map.json"))
	for shape in world.get_node("Solids").get_children():
		_add(shape)
	for i in data.gates.size():
		var body: Node3D = world.get_node("Gates/Gate%d" % i)
		gate_box.append(solids.size())
		_add(body.get_node("Shape"))
		gates.append(data.gates[i])
	windows = data.windows
	for s in data.spots:
		spots.append(Vector2(s[0], s[1]))
	space = world.get_world_3d().direct_space_state
	if data.has("grid"):
		_make_routes(data.nodes)
		return
	for i in data.nodes.size():
		var p := Vector2(data.nodes[i][0], data.nodes[i][1])
		nodes.append(p)
		nav.add_point(i, p)
	for i in data.links.size():
		for j in data.links[i]:
			if int(j) > i and (clear_path(nodes[i], nodes[int(j)]) or _is_hop(nodes[i], nodes[int(j)])):
				nav.connect_points(i, int(j))


## Works out where computer players can walk on a generated map.
func _make_routes(doors: Array) -> void:
	var cells := {}
	for d in doors:
		_node(Vector2(d[0], d[1]), cells)
	var x := -23.1
	while x <= 23.2:
		var z := -31.0
		while z <= 31.1:
			if not stuck(x, z, -1):
				_node(Vector2(x, z), cells)
			z += 1.24
		x += 1.32
	for w in windows: # a pair of points for climbing through
		var mid: float = (w[2] + w[3]) / 2
		var ends := []
		for k in [-0.5, 0.5]:
			var o := window_by(Vector2(mid, w[1] + k) if w[0] == "x" else Vector2(w[1] + k, mid))
			if not o.is_empty():
				ends.append(o.to)
		if ends.size() == 2:
			nav.connect_points(_node(ends[0], cells), _node(ends[1], cells))
	for i in nodes.size():
		var c := Vector2i((nodes[i] / 2.0).floor())
		for a in [-1, 0, 1]:
			for b in [-1, 0, 1]:
				for j: int in cells.get(c + Vector2i(a, b), []):
					if j > i and nodes[i].distance_to(nodes[j]) < 1.95 and clear_path(nodes[i], nodes[j]):
						nav.connect_points(i, j)
	var start := _near_node(Vector2(0, 29.5))
	spots.assign(spots.filter(func(s): return not stuck(s.x, s.y, -1) and not nav.get_id_path(start, _near_node(s)).is_empty()))


func _node(p: Vector2, cells: Dictionary) -> int:
	var id := nodes.size()
	nodes.append(p)
	nav.add_point(id, p)
	cells.get_or_add(Vector2i((p / 2.0).floor()), []).append(id)
	return id


func _add(shape: CollisionShape3D) -> void:
	if not shape is CollisionShape3D or not shape.shape is BoxShape3D:
		return
	var size: Vector3 = shape.shape.size
	var box: AABB = shape.global_transform * AABB(-size / 2, size)
	var id := solids.size()
	solids.append(box)
	if box.position.y < 1.5 and box.end.y > 0.25: # only boxes at body height stop walking
		for cx in range(floori((box.position.x - 0.4) / CELL), floori((box.end.x + 0.4) / CELL) + 1):
			for cz in range(floori((box.position.z - 0.4) / CELL), floori((box.end.z + 0.4) / CELL) + 1):
				var key := Vector2i(cx, cz)
				if not _grid.has(key):
					_grid[key] = PackedInt32Array()
				_grid[key].append(id)


func _is_hop(a: Vector2, b: Vector2) -> bool:
	for w in windows:
		var x: bool = w[0] == "x"
		var da: float = (a.y if x else a.x) - w[1]
		var db: float = (b.y if x else b.x) - w[1]
		var ma: float = a.x if x else a.y
		if da * db < 0 and ma > w[2] - 0.2 and ma < w[3] + 0.2:
			return true
	return false


## True when a player standing here would overlap something. open_gates is a bit mask; -1 ignores gates.
func stuck(x: float, z: float, open_gates: int) -> bool:
	var cell: Variant = _grid.get(Vector2i(floori(x / CELL), floori(z / CELL)))
	if cell == null:
		return false
	for id: int in cell:
		var b := solids[id]
		if x > b.position.x - RADIUS and x < b.end.x + RADIUS and z > b.position.z - RADIUS and z < b.end.z + RADIUS:
			var g := gate_box.find(id)
			if g < 0 or not (open_gates & (1 << g)):
				return true
	return false


func walk(p: Vector2, d: Vector2, open_gates: int) -> Vector2:
	if not stuck(p.x + d.x, p.y, open_gates):
		p.x += d.x
	if not stuck(p.x, p.y + d.y, open_gates):
		p.y += d.y
	return p


func clear_path(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 0.3)
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		if stuck(p.x, p.y, -1):
			return false
	return true


## The window within reach of p, and the free spot on its other side. Empty when there is none.
func window_by(p: Vector2) -> Dictionary:
	var best := {}
	var near := 1.5
	for w in windows:
		var x: bool = w[0] == "x"
		var off: float = (p.y if x else p.x) - w[1]
		var along: float = p.x if x else p.y
		if absf(off) >= near or along < w[2] - 0.15 or along > w[3] + 0.15:
			continue
		var side := -1.0 if off > 0 else 1.0
		var far := 1e9
		var go: float = w[2] + 0.4
		while go <= w[3] - 0.39:
			var d := 0.55
			while d < 2.1:
				var q: float = w[1] + side * d
				var to := Vector2(go, q) if x else Vector2(q, go)
				var cost := d + absf(go - along)
				if cost < far and not stuck(to.x, to.y, -1):
					far = cost
					best = {axis = w[0], at = w[1], to = to}
				d += 0.2
			go += 0.2
		if far < 1e9:
			near = absf(off)
	return best


## Fraction (0..1) of the way from a to b where something solid is met, or 2 when the line is clear.
func ray(a: Vector3, b: Vector3, open_gates: int) -> float:
	var mask := 1
	for g in gates.size():
		if not (open_gates & (1 << g)):
			mask |= 2 << g
	var q := PhysicsRayQueryParameters3D.create(a, b, mask)
	q.hit_from_inside = true
	var hit := space.intersect_ray(q)
	return 2.0 if hit.is_empty() else a.distance_to(hit.position) / maxf(a.distance_to(b), 0.0001)


func sees(a: Vector2, b: Vector2, open_gates: int, height := 1.3) -> bool:
	return ray(Vector3(a.x, 1.55, a.y), Vector3(b.x, height, b.y), open_gates) > 1.0


func _near_node(p: Vector2) -> int:
	var order: Array = []
	for i in nodes.size():
		var d := nodes[i].distance_squared_to(p)
		if d < 36.0 and nav.get_point_connections(i).size() > 0:
			order.append([d, i])
	order.sort()
	for o in order:
		if o[0] < 0.36 or clear_path(p, nodes[o[1]]):
			return o[1]
	return nav.get_closest_point(p)


func route(p: Vector2, goal: Vector2) -> PackedVector2Array:
	var out := nav.get_point_path(_near_node(p), _near_node(goal))
	if out.is_empty():
		return out
	out.append(goal)
	# skip ahead to the furthest point that can be walked to directly
	var k := 0
	while k + 1 < out.size() and k < 12 and clear_path(p, out[k + 1]):
		k += 1
	return out.slice(k)
