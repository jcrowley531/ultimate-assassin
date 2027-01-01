class_name MapGen
extends RefCounted
## Makes a new map from a style and a number. The same number always gives the same map, so the host only has to
## send that number to friends. The yard is mirrored end to end, so neither team starts with better cover.

## What the host can choose: [name used in messages, name on screen]
const CHOICES := [["house", "The original house"], ["any", "Surprise me"], ["home", "Random house"], ["warehouse", "Random warehouse"], ["school", "Random school"], ["garden", "Random garden maze"]]
const STYLES := ["home", "warehouse", "school", "garden"]
const FX := 24.0                 # half the width of the yard
const FZ := 32.0                 # half its length

## Things that fill rooms and yards: [width, depth, height, turn so its back faces +z, model]. No model = drawn below.
const PROPS := {
	sofa = [3.0, 1.2, 0.9, 0.0, "sofa"], trunk = [1.7, 1.2, 0.5, 0.0, "trunk"], tv = [3.0, 0.8, 1.1, 0.0, "tv"], books = [2.0, 0.7, 1.9, 0.0, "books"],
	bed0 = [2.8, 3.0, 0.65, 0.0, "bed0"], bed1 = [2.8, 3.0, 0.65, 0.0, "bed1"], bed2 = [2.8, 3.0, 0.65, 0.0, "bed2"], wardrobe = [2.0, 1.14, 2.0, 0.0, "wardrobe"],
	console = [2.4, 1.2, 0.8, 0.0, "console"], dining = [4.0, 1.6, 0.85, 0.0, "dining"], counter = [4.0, 0.8, 1.0, 0.0, "counter"], pool = [3.2, 1.8, 0.85, 0.0, "pool"],
	crate = [1.2, 1.2, 1.2, 0.0, "crate"], crate_big = [1.5, 1.5, 1.6, 0.0, "crate_big"], car = [4.0, 2.0, 1.3, 0.0, "car"], shed = [5.0, 3.0, 2.4, 0.0, "shed"],
	planter = [3.0, 2.0, 0.85, 0.0, "planter"], ac = [2.0, 1.2, 1.7, 90.0, "ac"], hedge = [3.0, 1.0, 1.4, 0.0, "hedge"],
	tree0 = [0.6, 0.6, 2.4, 0.0, "tree0"], tree1 = [0.6, 0.6, 2.4, 0.0, "tree1"], tree2 = [0.6, 0.6, 2.4, 0.0, "tree2"],
	rack = [3.8, 1.1, 2.6, 0.0, ""], barrels = [1.4, 1.4, 0.95, 0.0, ""], container = [5.4, 2.3, 2.5, 0.0, ""], pallet = [1.4, 1.2, 1.15, 0.0, ""],
	desk = [1.4, 1.1, 0.78, 0.0, ""], teacher = [1.9, 0.9, 0.82, 0.0, ""], lockers = [2.4, 0.55, 1.9, 0.0, ""], table = [3.0, 1.5, 0.78, 0.0, ""],
	vending = [1.1, 0.9, 1.95, 0.0, ""], bench = [1.9, 0.6, 0.55, 0.0, ""], fountain = [2.6, 2.6, 1.0, 0.0, ""]}

var rng := RandomNumberGenerator.new()
var style := ""
var root := Node3D.new()
var b := MapBuilder.new()
var W := 0.0                     # half the building's width, depth and its wall height
var D := 0.0
var H := 3.0
var T := 0.14                    # half the wall thickness
var door := 1.7
var look := {}                   # colours for this map
var rooms: Array[Rect2] = []
var hall := -1
var walls: Array = []            # {x: runs along x, at, from, to, outer, hall, gaps}
var clear: Array[Rect2] = []     # floor that must stay empty: in front of doors and windows
var windows: Array = []
var gates: Array = []
var boxes: Array = []            # [x0, x1, y0, y1, z0, z1]
var trails: Array = []           # points along a sure way from every room to the start
var placed: Array = []           # {name, x, z, yaw, rect, room}


static func resolve(choice: String, number: int) -> String:
	return STYLES[posmod(hash(number), STYLES.size())] if choice == "any" else choice


static func make(what: String, number: int) -> Node3D:
	var g := MapGen.new()
	g.style = what
	g.rng.seed = number * 7919 + 17
	return g._build()


func _between(a: float, c: float) -> float:
	return snappedf(rng.randf_range(a, c), 0.05)


func _pick(list: Array) -> Variant:
	return list[rng.randi() % list.size()]


func _build() -> Node3D:
	_plan()
	_open_walls()
	_furnish_yard()
	_furnish_rooms()
	_free_rooms()
	_collision_walls()
	for p in placed:
		_add_prop(p)
	_draw_building()
	_draw_yard()
	var house := Node3D.new()
	house.name = "House"
	root.add_child(house)
	b.finish(house)
	_draw_props(house)
	_add_solids()
	_light()
	_waypoints()
	_grass()
	root.name = "World"
	return root


# ---- layout ----

func _plan() -> void:
	match style:
		"home":
			W = _between(14, 18)
			D = _between(10.5, 13.5)
			look = {outside = _pick(["#dfd3b6", "#c9d3d8", "#cdd6bd", "#e0c9b4", "#d7d2c8", "#b9c9d3"]), wall = "siding", inside = _pick(["#dfe5e2", "#efe7d6", "#e6dfe6", "#dde6d8"]),
				roof = _pick(["#7d4a40", "#5a5f68", "#5d5148", "#4f6058"]), shutter = _pick(["#39576b", "#5b3a3a", "#3f5a42", "#444a55"]), floor = _pick(["#c08d5c", "#a9764a", "#8f6547"])}
		"warehouse":
			W = _between(16, 19)
			D = _between(13, 16)
			H = 4.6
			door = 2.4
			look = {outside = _pick(["#8fa3b0", "#b7a58c", "#9aa58f", "#a8635a"]), wall = "siding", inside = "#cfd2d0", roof = "#6a6f73", shutter = "#d9a514", floor = _pick(["#a9a8a3", "#9c9f9c"])}
		"school":
			W = _between(16, 19)
			D = _between(12, 15)
			H = 3.3
			door = 1.9
			look = {outside = _pick(["#b5674d", "#a87a5c", "#c08a6a"]), wall = "brick", inside = _pick(["#dfe8ea", "#ece8d4", "#dfe9dc"]), roof = "#777a7a", shutter = _pick(["#2f6f8f", "#8f3b32", "#3e6a4a", "#b98a2a"]), floor = _pick(["#e3e4de", "#d4dde0"])}
		_:
			W = _between(17, 19.5)
			D = _between(14, 17)
			H = 2.2
			T = 0.35
			door = 2.0
			look = {outside = "#4c7f2e", wall = "", inside = "", roof = "", shutter = "", floor = ""}
	var least: float = {home = 4.6, warehouse = 7.5, school = 5.6}.get(style, 4.4)
	var all := Rect2(-W, -D, W * 2, D * 2)
	if style == "home" or style == "school":
		# a hall through the building with rooms on both sides
		var half := _between(1.7, 2.1) if style == "home" else _between(2.0, 2.4)
		if rng.randf() < 0.6:
			var x := _between(-W * 0.25, W * 0.25)
			hall = 0
			rooms.append(Rect2(x - half, -D, half * 2, D * 2))
			for s in [-half, half]:
				walls.append({x = false, at = x + s, from = -D, to = D, outer = false, hall = true, gaps = []})
			_cut(Rect2(-W, -D, x - half + W, D * 2), least)
			_cut(Rect2(x + half, -D, W - x - half, D * 2), least)
		else:
			var z := _between(-D * 0.15, D * 0.15)
			hall = 0
			rooms.append(Rect2(-W, z - half, W * 2, half * 2))
			for s in [-half, half]:
				walls.append({x = true, at = z + s, from = -W, to = W, outer = false, hall = true, gaps = []})
			_cut(Rect2(-W, -D, W * 2, z - half + D), least)
			_cut(Rect2(-W, z + half, W * 2, D - z - half), least)
	else:
		_cut(all, least)
	for s in [-1.0, 1.0]:
		walls.append({x = true, at = D * s, from = -W, to = W, outer = true, hall = false, gaps = []})
		walls.append({x = false, at = W * s, from = -D, to = D, outer = true, hall = false, gaps = []})


func _cut(r: Rect2, least: float) -> void:
	var along_x := r.size.x > r.size.y * rng.randf_range(0.75, 1.3)
	if (r.size.x if along_x else r.size.y) < least * 2:
		along_x = not along_x
	var length := r.size.x if along_x else r.size.y
	if length < least * 2 or (r.get_area() < least * least * 2.4 and rng.randf() < 0.45):
		rooms.append(r)
		return
	var cut := _between(least, length - least)
	if along_x:
		walls.append({x = false, at = r.position.x + cut, from = r.position.y, to = r.end.y, outer = false, hall = false, gaps = []})
		_cut(Rect2(r.position, Vector2(cut, r.size.y)), least)
		_cut(Rect2(r.position + Vector2(cut, 0), Vector2(r.size.x - cut, r.size.y)), least)
	else:
		walls.append({x = true, at = r.position.y + cut, from = r.position.x, to = r.end.x, outer = false, hall = false, gaps = []})
		_cut(Rect2(r.position, Vector2(r.size.x, cut)), least)
		_cut(Rect2(r.position + Vector2(0, cut), Vector2(r.size.x, r.size.y - cut)), least)


## The stretches of a wall between the places where other walls meet it.
func _stretches(w: Dictionary) -> Array:
	var cuts := [w.from, w.to]
	for o in walls:
		if o.x != w.x and o.at > w.from + 0.1 and o.at < w.to - 0.1 and (absf(o.from - w.at) < 0.1 or absf(o.to - w.at) < 0.1):
			cuts.append(o.at)
	cuts.sort()
	var out := []
	for i in cuts.size() - 1:
		if cuts[i + 1] - cuts[i] > door + 1.2:
			out.append([cuts[i] + T + 0.35, cuts[i + 1] - T - 0.35])
	return out


func _open_walls() -> void:
	var front_doors := 1 if style == "home" else 2
	for w in walls:
		var parts := _stretches(w)
		var doors := parts.duplicate()
		for i in range(doors.size() - 1, 0, -1): # shuffle with our own dice, so every computer agrees
			var j := rng.randi() % (i + 1)
			var t: Variant = doors[i]
			doors[i] = doors[j]
			doors[j] = t
		var count := maxi(1, roundi((w.to - w.from) / 8.0))
		if w.hall:
			count = doors.size()
		elif w.outer:
			count = front_doors if w.x else 1
			if style == "garden":
				count = 3 if w.x else 2
		doors = doors.slice(0, count)
		for p in parts:
			if p in doors:
				var wide := door + (1.2 if style == "warehouse" and w.outer else 0.0)
				wide = minf(wide, p[1] - p[0])
				var c := _between(p[0] + wide / 2, p[1] - wide / 2)
				w.gaps.append([c - wide / 2, c + wide / 2, "d"])
				if w.outer and p[1] - c > wide / 2 + 3.4:
					_window(w, _between(c + wide / 2 + 1.7, p[1] - 1.25))
				elif w.outer and c - p[0] > wide / 2 + 3.4:
					_window(w, _between(p[0] + 1.25, c - wide / 2 - 1.7))
			elif w.outer or (style == "garden" and rng.randf() < 0.5):
				var n := clampi(floori((p[1] - p[0]) / 4.4), 1, 3)
				for k in n:
					var c: float = p[0] + (k + 0.5) * (p[1] - p[0]) / n
					if p[1] - p[0] > 2.6 and rng.randf() < 0.85:
						_window(w, c)
		w.gaps.sort_custom(func(m, n): return m[0] < n[0])
		for g in w.gaps:
			var reach := 1.5 if g[2] == "d" else 1.9
			clear.append(Rect2(g[0], w.at - reach, g[1] - g[0], reach * 2) if w.x else Rect2(w.at - reach, g[0], reach * 2, g[1] - g[0]))
			if g[2] == "w":
				windows.append(["x" if w.x else "z", w.at, g[0], g[1]])


func _window(w: Dictionary, c: float) -> void:
	w.gaps.append([c - 1.15, c + 1.15, "w"])


# ---- furniture and cover ----

func _rect(name: String, x: float, z: float, yaw: int) -> Rect2:
	var p: Array = PROPS[name]
	var s := Vector2(p[0], p[1]) if yaw % 180 == 0 else Vector2(p[1], p[0])
	return Rect2(Vector2(x, z) - s / 2, s)


func _put(name: String, x: float, z: float, yaw: int, room: int, gap := 0.95) -> bool:
	var r := _rect(name, x, z, yaw)
	for c in clear:
		if c.intersects(r):
			return false
	for p in placed:
		if p.rect.grow(gap).intersects(r):
			return false
	placed.append({name = name, x = x, z = z, yaw = yaw, rect = r, room = room})
	return true


func _against_wall(name: String, room: int) -> bool:
	var r := rooms[room].grow(-T - 0.06)
	var p: Array = PROPS[name]
	for tries in 14:
		var yaw: int = _pick([0, 90, 180, 270])
		var side := r.size.x if yaw % 180 == 0 else r.size.y
		if side < p[0] + 0.1:
			continue
		var t := _between(p[0] / 2, side - p[0] / 2)
		var d: float = p[1] / 2
		var at: Vector2 = {0: Vector2(r.position.x + t, r.end.y - d), 90: Vector2(r.end.x - d, r.position.y + t), 180: Vector2(r.position.x + t, r.position.y + d), 270: Vector2(r.position.x + d, r.position.y + t)}[yaw]
		if _put(name, at.x, at.y, yaw, room):
			return true
	return false


func _in_middle(name: String, room: int, edge := 1.2) -> bool:
	for tries in 14:
		var yaw: int = _pick([0, 90])
		var r := rooms[room].grow(-T - edge)
		var s := _rect(name, 0, 0, yaw).size / 2
		if r.size.x < s.x * 2 or r.size.y < s.y * 2:
			continue
		if _put(name, _between(r.position.x + s.x, r.end.x - s.x), _between(r.position.y + s.y, r.end.y - s.y), yaw, room):
			return true
	return false


func _rows(name: String, room: int, gap: Vector2) -> void:
	var r := rooms[room].grow(-T - 1.2)
	var yaw := 0 if r.size.x > r.size.y else 90
	var s := _rect(name, 0, 0, yaw).size
	var n := Vector2i(floori((r.size.x + gap.x) / (s.x + gap.x)), floori((r.size.y + gap.y) / (s.y + gap.y)))
	var from := r.get_center() - (Vector2(n - Vector2i.ONE) * (s + gap)) / 2
	for i in n.x:
		for j in n.y:
			if rng.randf() < 0.88:
				_put(name, from.x + i * (s.x + gap.x), from.y + j * (s.y + gap.y), yaw, room, minf(0.9, minf(gap.x, gap.y) - 0.05))


func _furnish_rooms() -> void:
	var kinds := ["living", "kitchen", "bed", "study", "games", "bed", "living", "study"]
	var shift := rng.randi() % kinds.size()
	for i in rooms.size():
		var big := rooms[i].get_area()
		if i == hall:
			for k in 3:
				_against_wall(_pick(["books", "console"]) if style == "home" else _pick(["lockers", "lockers", "vending", "bench"]), i)
			continue
		match style:
			"home":
				match kinds[(i + shift) % kinds.size()]:
					"living":
						_against_wall("sofa", i)
						_against_wall("tv", i)
						_in_middle("trunk", i, 1.0)
						_against_wall("books", i)
					"kitchen":
						_against_wall("counter", i)
						_in_middle("dining", i, 1.0)
						_against_wall("counter", i)
					"bed":
						_against_wall(_pick(["bed0", "bed1", "bed2"]), i)
						_against_wall("wardrobe", i)
						if big > 34:
							_against_wall("console", i)
					"study":
						_in_middle("console", i, 1.0)
						_against_wall("books", i)
						_against_wall("books", i)
						_against_wall("trunk", i)
					"games":
						_in_middle("pool", i, 1.0)
						_against_wall("sofa", i)
						_against_wall("books", i)
			"warehouse":
				if big > 75 and rng.randf() < 0.7:
					_rows("rack", i, Vector2(1.8, 2.3))
				else:
					for k in 2:
						_in_middle(_pick(["container", "rack"]), i, 1.3)
				for k in int(big / 22.0):
					if rng.randf() < 0.5:
						_against_wall(_pick(["crate_big", "pallet", "barrels"]), i)
					else:
						_in_middle(_pick(["crate", "crate_big", "pallet", "barrels"]), i, 1.0)
			"school":
				if big > 85:
					_rows("table", i, Vector2(1.6, 1.7))
					_against_wall("counter", i)
					_against_wall("vending", i)
				elif rng.randf() < 0.75:
					_against_wall("teacher", i)
					_rows("desk", i, Vector2(1.3, 1.3))
					_against_wall("books", i)
				else:
					for k in 3:
						_against_wall("books", i)
					_in_middle("table", i)
					_in_middle("table", i)
			_:
				_in_middle(_pick(["fountain", "planter", "tree0", "tree1", "shed", "planter"]), i, 1.3)
				for k in int(big / 24.0):
					_in_middle(_pick(["bench", "crate", "hedge", "tree2", "planter", "crate_big"]), i, 1.0)


func _furnish_yard() -> void:
	var list: Array = {home = ["car", "hedge", "hedge", "crate", "crate", "tree0", "tree1", "planter", "shed", "crate_big"], warehouse = ["container", "container", "crate_big", "pallet", "barrels", "crate", "car", "barrels", "pallet"],
		school = ["bench", "hedge", "hedge", "tree0", "tree1", "bench", "crate", "planter", "car", "tree2"]}.get(style, ["hedge", "hedge", "tree0", "tree1", "bench", "planter", "crate", "hedge"])
	for side in [1, -1]: # keep the paths to the doors open
		for g in walls.filter(func(w): return w.outer and w.x and w.at * side > 0)[0].gaps:
			if g[2] == "d":
				clear.append(Rect2(g[0], D if side > 0 else -D - 3.5, g[1] - g[0], 3.5))
	var lo := D + 1.4
	var hi := 27.4
	for name in list:
		for tries in 16:
			var yaw: int = _pick([0, 90])
			var s := _rect(name, 0, 0, yaw).size / 2
			if hi - lo < s.y * 2:
				continue
			var x := _between(-FX + 0.6 + s.x, FX - 0.6 - s.x)
			var z := _between(lo + s.y, hi - s.y)
			var gate_lane := absf(absf(x) - (W + FX) / 2) < 1.6 + s.x and z - s.y < D + 2.6
			if gate_lane or not _put(name, x, z, yaw, -1, 1.3):
				continue
			if not _put(name, -x, -z, yaw + 180, -1, 1.3): # the same thing on the other team's side
				placed.pop_back()
				continue
			break
	for s in [1.0, -1.0]: # one piece of cover in each side yard
		var name: String = _pick(["crate", "ac"]) if style != "garden" else "crate"
		_put(name, s * (FX - 0.9), s * _between(-D * 0.5, D * 0.5), 90 if s > 0 else 270, -1)


## Walks the finished floor. A room that furniture has cut off, even partly, loses its furniture.
func _free_rooms() -> void:
	for round in 4:
		_collision_walls()
		for p in placed:
			var h: float = PROPS[p.name][2]
			boxes.append([p.rect.position.x, p.rect.end.x, 0.0, h, p.rect.position.y, p.rect.end.y])
		var open := PackedByteArray()
		var nx := 97
		var nz := 129
		open.resize(nx * nz)
		open.fill(1)
		for k in boxes:
			if k[2] > 1.4 or k[3] < 0.26:
				continue
			for i in range(maxi(0, ceili((k[0] - 0.36 + FX) * 2)), mini(nx - 1, floori((k[1] + 0.36 + FX) * 2)) + 1):
				for j in range(maxi(0, ceili((k[4] - 0.36 + FZ) * 2)), mini(nz - 1, floori((k[5] + 0.36 + FZ) * 2)) + 1):
					open[j * nx + i] = 0
		var queue := PackedInt32Array([123 * nx + 48])
		open[queue[0]] = 2
		var back := {queue[0]: -1}
		var head := 0
		while head < queue.size():
			var c := queue[head]
			head += 1
			for d in [1, -1, nx, -nx]:
				var n: int = c + d
				if n >= 0 and n < open.size() and open[n] == 1:
					open[n] = 2
					back[n] = c
					queue.append(n)
		var bad := []
		for r in rooms.size():
			var a := rooms[r]
			var free := 0
			for i in range(ceili((a.position.x + FX) * 2), floori((a.end.x + FX) * 2) + 1):
				for j in range(ceili((a.position.y + FZ) * 2), floori((a.end.y + FZ) * 2) + 1):
					free += 1 if open[j * nx + i] == 1 else 0
			if free > 3:
				bad.append(r)
		boxes = []
		if bad.is_empty() or round == 3:
			var seen := {}
			for a in rooms:
				var mid := (a.get_center() + Vector2(FX, FZ)) * 2
				var best := -1
				var near := 1e9
				for i in range(ceili((a.position.x + FX) * 2), floori((a.end.x + FX) * 2) + 1):
					for j in range(ceili((a.position.y + FZ) * 2), floori((a.end.y + FZ) * 2) + 1):
						if back.has(j * nx + i) and mid.distance_squared_to(Vector2(i, j)) < near:
							near = mid.distance_squared_to(Vector2(i, j))
							best = j * nx + i
				while best >= 0 and not seen.has(best):
					seen[best] = true
					trails.append([(best % nx) / 2.0 - FX, floori(float(best) / nx) / 2.0 - FZ])
					best = back[best]
			return
		if round > 0: # its own furniture wasn't the problem, so clear the rooms next to it as well
			for r in rooms.size():
				if bad.any(func(q): return rooms[q].grow(0.3).intersects(rooms[r])) and not r in bad:
					bad.append(r)
		placed = placed.filter(func(p): return not p.room in bad)


func _collision_walls() -> void:
	boxes = []
	for w in walls:
		var put := func(a: float, c: float, y0: float, y1: float) -> void:
			if c - a > 0.01:
				boxes.append([a, c, y0, y1, w.at - T, w.at + T] if w.x else [w.at - T, w.at + T, y0, y1, a, c])
		var p: float = w.from
		for g in w.gaps:
			put.call(p, g[0], 0.0, H)
			if g[2] == "w":
				put.call(g[0], g[1], 0.0, 1.0)
				if style != "garden":
					put.call(g[0], g[1], 2.2, H)
			elif style != "garden":
				put.call(g[0], g[1], 2.4, H)
			p = g[1]
		put.call(p, w.to, 0.0, H)


func _add_prop(p: Dictionary) -> void:
	boxes.append([p.rect.position.x, p.rect.end.x, 0.0, PROPS[p.name][2], p.rect.position.y, p.rect.end.y])
	if p.name == "car": # the cabin sits on top
		boxes.append([p.x - 0.85, p.x + 0.85, 0.0, 1.95, p.z - 0.85, p.z + 0.85])


func _add_solids() -> void:
	if style != "garden":
		boxes.append([-W - T, W + T, H, H + 0.15, -D - T, D + T])
	for s in [-1.0, 1.0]:
		boxes.append([minf(s * FX, s * (FX + 0.2)), maxf(s * FX, s * (FX + 0.2)), 0.0, 2.6, -FZ, FZ])
		boxes.append([-FX, FX, 0.0, 2.6, minf(s * FZ, s * (FZ + 0.2)), maxf(s * FZ, s * (FZ + 0.2))])
	var solids := StaticBody3D.new()
	solids.name = "Solids"
	solids.collision_mask = 0
	root.add_child(solids)
	var gate_root := Node3D.new()
	gate_root.name = "Gates"
	root.add_child(gate_root)
	var i := 0
	for s in [-1.0, 1.0]:
		for z in [D, -D]:
			var mid: float = s * (W + T + FX) / 2.0
			var x0: float = minf(s * (W + T), mid - s)
			var x1: float = maxf(s * (W + T), mid - s)
			boxes.append([x0, x1, 0.0, 2.3, z - 0.1, z + 0.1])
			_fence(x0, x1, z)
			x0 = minf(mid + s, s * FX)
			x1 = maxf(mid + s, s * FX)
			boxes.append([x0, x1, 0.0, 2.3, z - 0.1, z + 0.1])
			_fence(x0, x1, z)
			var gate := StaticBody3D.new()
			gate.name = "Gate%d" % i
			gate.collision_layer = 2 << i
			gate.collision_mask = 0
			gate_root.add_child(gate)
			var shape := _shape([mid - 1, mid + 1, 0.0, 2.3, z - 0.1, z + 0.1])
			shape.name = "Shape"
			gate.add_child(shape)
			var hinge := Node3D.new()
			hinge.name = "Hinge"
			hinge.position = Vector3(mid - s, 0, z)
			gate.add_child(hinge)
			for mat in ["boards", "wood", "metal"]:
				var m := MeshInstance3D.new()
				m.mesh = load("res://assets/meshes/gate%d_%s.res" % [i, mat])
				m.material_override = load("res://assets/materials/%s.tres" % mat)
				hinge.add_child(m)
			gates.append({x = mid, z = z, hx = mid - s, swing = s * signf(z)})
			i += 1
	for k in boxes:
		solids.add_child(_shape(k))
	var fences := Node3D.new()
	root.add_child(fences)
	b.finish(fences)


func _shape(k: Array) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(k[1] - k[0], k[3] - k[2], k[5] - k[4])
	c.shape = s
	c.position = Vector3(k[0] + k[1], k[2] + k[3], k[4] + k[5]) / 2.0
	return c


# ---- places for computer players to walk and for spare darts ----

func _waypoints() -> void:
	var nodes := []
	for w in walls:
		for g in w.gaps:
			if g[2] == "d":
				var c: float = (g[0] + g[1]) / 2
				for k in [-1.1, 0.0, 1.1]:
					nodes.append([c, w.at + k] if w.x else [w.at + k, c])
	for g in gates:
		for k in [-1.1, 0.0, 1.1]:
			nodes.append([g.x, g.z + k])
	var spots := []
	for r in rooms:
		spots.append(_open_spot(r.grow(-1.0), spots, 2.0))
	for k in 5: # the yards get matching ones
		var p := _open_spot(Rect2(-FX + 2, D + 1.5, FX * 2 - 4, 26.5 - D - 1.5), spots, 6.0)
		if p != Vector2.INF:
			spots.append(p)
			spots.append(-p)
	spots = spots.filter(func(p): return p != Vector2.INF).slice(0, 26)
	nodes.append_array(trails)
	root.set_meta("data", {windows = windows, gates = gates, nodes = nodes, spots = spots.map(func(p): return [p.x, p.y]), grid = true, half = [W, D]})


func _open_spot(r: Rect2, others: Array, apart: float) -> Vector2:
	for tries in 40:
		var p := Vector2(_between(r.position.x, r.end.x), _between(r.position.y, r.end.y))
		if others.any(func(o): return o != Vector2.INF and o.distance_to(p) < apart):
			continue
		if not boxes.any(func(k): return k[2] < 1.4 and p.x > k[0] - 0.5 and p.x < k[1] + 0.5 and p.y > k[4] - 0.5 and p.y < k[5] + 0.5):
			return p
	return Vector2.INF


# ---- pictures ----

const TRIM := Color("#f7f4ec")

func _draw_building() -> void:
	if style == "garden":
		_draw_hedges()
		return
	var out := Color(look.outside)
	var ins := Color(look.inside)
	for w in walls:
		var s := signf(w.at)
		var c := func(mat: String, a: float, z: float, q0: float, q1: float, y0: float, y1: float, col: Color) -> void:
			if z - a < 0.01:
				return
			if w.x:
				b.cube(mat, a, z, minf(q0, q1), maxf(q0, q1), y0, y1, col)
			else:
				b.cube(mat, minf(q0, q1), maxf(q0, q1), a, z, y0, y1, col)
		var piece := func(a: float, z: float, y0: float, y1: float) -> void:
			if w.outer:
				c.call(look.wall, a, z, w.at, w.at + s * T, y0, y1, out)
				c.call("plaster", a, z, w.at, w.at - s * T, y0, y1, ins)
				if y0 == 0.0:
					c.call("brick" if style == "home" else "concrete", a, z, w.at, w.at + s * (T + 0.02), 0.0, 0.32, Color("#a5654d") if style == "home" else Color("#8e8f8c"))
					c.call("matte", a, z, w.at, w.at - s * (T + 0.015), 0.0, 0.14, TRIM)
			else:
				c.call("plaster", a, z, w.at - T, w.at + T, y0, y1, ins)
				if y0 == 0.0:
					c.call("matte", a, z, w.at - T - 0.015, w.at + T + 0.015, 0.0, 0.14, TRIM if style == "home" else Color(look.shutter))
		var p: float = w.from
		for g in w.gaps + [[w.to, w.to, ""]]:
			piece.call(p, g[0], 0.0, H)
			if g[0] - p > 2.6 and not w.outer and style != "warehouse":
				_picture(w, (p + g[0]) / 2)
			p = g[1]
			if g[2] == "":
				continue
			var frame := TRIM if style != "warehouse" else Color(look.shutter)
			var y0 := 1.0 if g[2] == "w" else 0.0
			var y1 := 2.2 if g[2] == "w" else 2.4
			if g[2] == "w":
				piece.call(g[0], g[1], 0.0, 1.0)
				c.call("matte", g[0] - 0.14, g[1] + 0.14, w.at - T - 0.08, w.at + T + 0.08, 0.93, 1.01, frame)
			piece.call(g[0], g[1], y1, H)
			for e in [[g[0] - 0.09, g[0] + 0.02], [g[1] - 0.02, g[1] + 0.09], [g[0] - 0.12, g[1] + 0.12]]:
				var top: bool = e[1] - e[0] > 0.5
				c.call("matte", e[0], e[1], w.at - T - 0.03, w.at + T + 0.03, y1 - 0.02 if top else y0, y1 + 0.1, frame)
			if g[2] == "w" and w.outer and style == "home":
				for e in [g[0] - 0.33, g[1] + 0.33]:
					c.call("boards", e - 0.2, e + 0.2, w.at + s * (T + 0.005), w.at + s * (T + 0.06), 0.95, 2.28, Color(look.shutter))
	# floors and ceiling
	var tones: Array = {home = [["floor", look.floor], ["floor", look.floor], ["tile", "#dfe3df"]], school = [["tile", look.floor]]}.get(style, [["concrete", look.floor]])
	for i in rooms.size():
		var r := rooms[i]
		var f: Array = tones[0] if i == hall else _pick(tones)
		b.cube(f[0], r.position.x, r.end.x, r.position.y, r.end.y, -0.1, 0.02, Color(f[1]))
		if style == "home" and i != hall and f[0] == "floor":
			var q := r.grow(-minf(r.size.x, r.size.y) * 0.24)
			var tint := Color(_pick(["#a8483a", "#3f5b6b", "#3e5a3a", "#c9b48a", "#5b2f33"]))
			b.cube("cloth", q.position.x, q.end.x, q.position.y, q.end.y, 0.02, 0.03, tint)
			q = q.grow(-0.2)
			b.cube("cloth", q.position.x, q.end.x, q.position.y, q.end.y, 0.02, 0.034, Color("#e6d6b8"))
			q = q.grow(-0.12)
			b.cube("cloth", q.position.x, q.end.x, q.position.y, q.end.y, 0.02, 0.038, tint)
	b.cube("plaster" if style != "warehouse" else "concrete", -W - T, W + T, -D - T, D + T, H, H + 0.15, Color("#f4f1e8") if style != "warehouse" else Color("#a5a8a6"))
	for x in [-W - 0.07, W + 0.07]:
		for z in [-D - 0.07, D + 0.07]:
			b.cube("matte", x - 0.13, x + 0.13, z - 0.13, z + 0.13, 0.0, H, TRIM if style == "home" else out.darkened(0.25))
	if style == "home":
		_pointed_roof(Vector3(0, H + 0.12, 0), W + 1.0, D + 0.95, D * 0.28, W + 0.14, D + 0.14, Color(look.roof), out, "siding")
		var cx := _between(-W * 0.6, W * 0.6)
		b.cube("brick", cx - 0.6, cx + 0.6, -3.4, -2.2, H + 0.2, H + 5.0, Color("#a5654d"))
	else:
		b.cube("asphalt", -W - 0.1, W + 0.1, -D - 0.1, D + 0.1, H + 0.15, H + 0.25, Color(look.roof))
		for s in [-1.0, 1.0]:
			b.cube(look.wall, -W - T - 0.06, W + T + 0.06, s * D - 0.2, s * D + 0.2, H, H + 0.8, out)
			b.cube(look.wall, s * W - 0.2, s * W + 0.2, -D - 0.2, D + 0.2, H, H + 0.8, out)
			b.cube("matte", -W - T - 0.1, W + T + 0.1, s * D - 0.25, s * D + 0.25, H + 0.8, H + 0.88, Color(look.shutter))
			b.cube("matte", s * W - 0.25, s * W + 0.25, -D - 0.25, D + 0.25, H + 0.8, H + 0.88, Color(look.shutter))
		for k in 4:
			var x := _between(-W + 3, W - 3)
			var z := _between(-D + 3, D - 3)
			b.cube("metal", x - 1, x + 1, z - 0.8, z + 0.8, H + 0.2, H + 1.4, Color("#aeb3b4"))
	# porches over the front and back doors
	for w in walls:
		if w.outer and w.x:
			for g in w.gaps:
				if g[2] == "d":
					var s := signf(w.at)
					var c: float = (g[0] + g[1]) / 2
					var half: float = (g[1] - g[0]) / 2 + 0.6
					b.box("shingle" if style == "home" else "matte", Vector3(half * 2, 0.08, 1.4), Color(look.roof) if style == "home" else Color(look.shutter), Vector3(c, 2.75, s * (D + 0.8)), Basis(Vector3.RIGHT, s * 0.16))
					for x in [c - half + 0.1, c + half - 0.1]:
						b.cube("glow", x - 0.05, x + 0.05, s * (D + 0.22) - 0.07, s * (D + 0.22) + 0.07, 1.9, 2.08, Color("#ffdc96"))


func _pointed_roof(at: Vector3, rx: float, run: float, rise: float, wx: float, wz: float, col: Color, side: Color, mat: String, turn := false) -> void:
	var keep := b.place
	b.place = keep * Transform3D(Basis(Vector3.UP, PI / 2 if turn else 0.0), at)
	var slope := atan2(rise, run)
	var length := Vector2(run, rise).length()
	for s in [-1.0, 1.0]:
		b.box("shingle", Vector3(rx * 2, 0.14, length), col, Vector3(0, rise / 2 + 0.03, s * run / 2), Basis(Vector3.RIGHT, s * slope))
		b.cube("matte", -rx, rx, s * run - 0.05, s * run + 0.05, -0.12, 0.08, TRIM)
		b.gable(mat, wz, rise * wz / run - 0.05, side, Vector3(s * wx, 0, 0), PI / 2)
		for k in [-1.0, 1.0]:
			b.box("matte", Vector3(0.06, 0.2, length), TRIM, Vector3(s * (rx + 0.02), rise / 2 - 0.02, k * run / 2), Basis(Vector3.RIGHT, k * slope))
	b.place = keep


func _picture(w: Dictionary, c: float) -> void:
	if rng.randf() < 0.35:
		return
	var s: float = _pick([-1.0, 1.0])
	var tall := style == "school"
	var size := Vector2(2.2, 1.1) if tall else Vector2(1.2, 0.8)
	var at: float = w.at + s * (T + 0.015)
	var colors: Array = [Color("#2f4a3c")] if tall else _pick([[Color("#e9c98a"), Color("#3f6f7f")], [Color("#a9c7d6"), Color("#4f7a4a")], [Color("#e8b7a2"), Color("#7a4f6b")]])
	var turn := Basis.IDENTITY if w.x else Basis(Vector3.UP, PI / 2)
	var pos := Vector3(c, 1.65, at) if w.x else Vector3(at, 1.65, c)
	var n := Vector3(0, 0, s) if w.x else Vector3(s, 0, 0)
	b.box("wood", Vector3(size.x, size.y, 0.03), Color("#3a2a1c") if not tall else Color("#b9956a"), pos, turn)
	b.box("matte", Vector3(size.x - 0.1, size.y - 0.1, 0.01), colors[0], pos + n * 0.014, turn)
	if not tall:
		b.box("matte", Vector3(size.x - 0.1, (size.y - 0.1) * 0.4, 0.01), colors[1], pos + n * 0.017 - Vector3(0, (size.y - 0.1) * 0.3, 0), turn)


func _draw_hedges() -> void:
	var mesh: Mesh = load("res://assets/props/hedge_wall.res")
	var spots: Array[Transform3D] = []
	for w in walls:
		var row := func(a: float, z: float, tall: float) -> void:
			if z - a < 0.05:
				return
			var n := maxi(1, roundi(z - a))
			for k in n:
				var c: float = a + (k + 0.5) * (z - a) / n
				var turn := Basis(Vector3.UP, (0.0 if w.x else PI / 2) + (PI if k % 2 else 0.0))
				spots.append(Transform3D(turn * Basis.from_scale(Vector3((z - a) / n, tall / 2.2, 1.0)), Vector3(c, 0, w.at) if w.x else Vector3(w.at, 0, c)))
		var p: float = w.from
		for g in w.gaps:
			row.call(p, g[0], 2.2)
			if g[2] == "w":
				row.call(g[0], g[1], 1.0)
			p = g[1]
		row.call(p, w.to, 2.2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	root.add_child(m)


func _draw_yard() -> void:
	b.cube("grass", -75, 75, -80, 80, -0.2, -0.03, Color("#e8efe0"))
	b.cube("grass", -FX, FX, -FZ, FZ, -0.03, 0.0, Color.WHITE)
	if style == "warehouse":
		for s in [-1.0, 1.0]:
			b.cube("asphalt", -FX, FX, minf(s * D, s * FZ), maxf(s * D, s * FZ), -0.02, 0.006, Color("#8d8f90"))
			b.cube("asphalt", minf(s * W, s * FX), maxf(s * W, s * FX), -D, D, -0.02, 0.006, Color("#8d8f90"))
	else:
		for w in walls: # paths from the doors to the fence
			if w.outer and w.x:
				for g in w.gaps:
					if g[2] == "d":
						b.cube("concrete", g[0] + 0.1, g[1] - 0.1, minf(w.at, signf(w.at) * FZ), maxf(w.at, signf(w.at) * FZ), -0.02, 0.012, Color("#d3cdc0"))
	b.cube("asphalt", -75, 75, 33.5, 41, -0.03, -0.01, Color("#55565c"))
	b.cube("concrete", -75, 75, 32.3, 33.6, -0.03, 0.03, Color("#c6c2b8"))
	for k in 29:
		b.cube("matte", -71 + k * 5, -68.8 + k * 5, 37.15, 37.3, -0.02, -0.004, Color("#e9d27a"))
	var c := Color("#c79a66")
	var d := Color("#a87c4c")
	for s in [-1.0, 1.0]:
		var px: float = s * (FX + 0.1)
		var pz: float = s * (FZ + 0.1)
		b.cube("boards", px - 0.06, px + 0.06, -FZ, FZ, 0.0, 2.5, c)
		b.cube("boards", -FX, FX, pz - 0.06, pz + 0.06, 0.0, 2.5, c)
		b.cube("wood", px - 0.1, px + 0.1, -FZ - 0.1, FZ + 0.1, 2.5, 2.58, d)
		b.cube("wood", -FX - 0.1, FX + 0.1, pz - 0.1, pz + 0.1, 2.5, 2.58, d)
		for y in [0.45, 2.0]:
			b.cube("wood", s * (FX + 0.02) - 0.03, s * (FX + 0.02) + 0.03, -FZ, FZ, y, y + 0.1, d)
			b.cube("wood", -FX, FX, s * (FZ + 0.02) - 0.03, s * (FZ + 0.02) + 0.03, y, y + 0.1, d)
		for k in 21:
			b.cube("wood", px - 0.11, px + 0.11, -FZ + k * 3.2 - 0.09, -FZ + k * 3.2 + 0.09, 0.0, 2.72, d)
		for k in 15:
			b.cube("wood", -21 + k * 3 - 0.09, -21 + k * 3 + 0.09, pz - 0.11, pz + 0.11, 0.0, 2.72, d)
	# the neighbours
	for n in [[-33, 15, 9, 12, true], [-34, -13, 10, 12, true], [33, 11, 9, 13, true], [34, -16, 10, 12, true], [-20, -46, 13, 9, false], [10, -47, 14, 9, false], [-25, 52, 13, 9, false], [3, 53, 13, 9, false], [30, 52, 13, 9, false]]:
		var col := Color(_pick(["#b9c7cf", "#d8b9a0", "#c3cda9", "#e3ddcf", "#dcc79c", "#c9b3a5"]))
		b.cube("siding", n[0] - n[2] / 2.0, n[0] + n[2] / 2.0, n[1] - n[3] / 2.0, n[1] + n[3] / 2.0, -0.03, 4.6, col)
		var a: float = (n[3] if n[4] else n[2]) / 2.0
		var z: float = (n[2] if n[4] else n[3]) / 2.0
		_pointed_roof(Vector3(n[0], 4.6, n[1]), a + 0.45, z + 0.5, 2.4, a, z, Color(_pick(["#4d5560", "#5d4a42", "#6b4038"])), col, "siding", n[4])
		for s in [-1.0, 1.0]:
			for k in [-1, 0, 1]:
				if n[4]:
					var x: float = n[0] + s * n[2] / 2.0
					b.cube("matte", x - 0.05, x + 0.05, n[1] + k * 3.4 - 0.75, n[1] + k * 3.4 + 0.75, 2.6, 4.1, TRIM)
					b.cube("glass", x - 0.07, x + 0.07, n[1] + k * 3.4 - 0.63, n[1] + k * 3.4 + 0.63, 2.72, 3.98, Color("#24323e"))
				else:
					var zz: float = n[1] + s * n[3] / 2.0
					b.cube("matte", n[0] + k * 3.8 - 0.75, n[0] + k * 3.8 + 0.75, zz - 0.05, zz + 0.05, 2.6, 4.1, TRIM)
					b.cube("glass", n[0] + k * 3.8 - 0.63, n[0] + k * 3.8 + 0.63, zz - 0.07, zz + 0.07, 2.72, 3.98, Color("#24323e"))


func _fence(x0: float, x1: float, z: float) -> void:
	if x1 - x0 < 0.05:
		return
	b.cube("boards", x0, x1, z - 0.05, z + 0.05, 0.0, 2.25, Color("#c79a66"))
	b.cube("wood", x0, x1, z - 0.08, z + 0.08, 2.22, 2.3, Color("#a87c4c"))
	for x in [x0 + 0.08, x1 - 0.08]:
		b.cube("wood", x - 0.09, x + 0.09, z - 0.1, z + 0.1, 0.0, 2.42, Color("#a87c4c"))


func _draw_props(parent: Node3D) -> void:
	for p in placed:
		var info: Array = PROPS[p.name]
		if info[4] != "":
			_model(info[4], Vector3(p.x, 0, p.z), deg_to_rad(p.yaw + info[3]), 1.0, parent)
			continue
		b.place = Transform3D(Basis(Vector3.UP, deg_to_rad(p.yaw)), Vector3(p.x, 0, p.z))
		b.bevel = 0.012
		call("_draw_" + p.name)
		b.bevel = 0.0
		b.place = Transform3D.IDENTITY
	b.finish(parent)
	for k in 30: # trees all around
		var a := k / 30.0 * TAU
		var r := rng.randf_range(1.0, 1.2)
		var at := Vector3(cos(a) * 46 * r, 0, sin(a) * 56 * r)
		if absf(at.z - 37) < 5:
			at.z = 45.0
		_model("tree%d" % (k % 3), at, a * 3, rng.randf_range(1.6, 2.3), parent)


func _model(name: String, at: Vector3, yaw: float, size: float, parent: Node3D) -> void:
	var m := MeshInstance3D.new()
	m.mesh = load("res://assets/props/%s.res" % name)
	m.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at)
	parent.add_child(m)


func _draw_rack() -> void:
	for x in [-1.85, 0.0, 1.85]:
		for z in [-0.5, 0.5]:
			b.cube("metal", x - 0.04, x + 0.04, z - 0.04, z + 0.04, 0.0, 2.6, Color("#2f6fb0"))
	for y in [0.12, 0.95, 1.78]:
		b.cube("timber", -1.84, 1.84, -0.48, 0.48, y + 0.02, y + 0.065, Color("#b98d5a"))
		for z in [-0.52, 0.52]:
			b.cube("metal", -1.88, 1.88, z - 0.025, z + 0.025, y - 0.04, y + 0.07, Color("#e0762a"))
		var x := -1.72
		while x < 1.5:
			var w := rng.randf_range(0.5, 0.95)
			var h := rng.randf_range(0.45, 0.72)
			_box_or_crate(x, minf(x + w, 1.8), y + 0.07, h)
			x += w + 0.05


## Something on a warehouse shelf: a slatted crate or a taped-up cardboard box with a label.
func _box_or_crate(x0: float, x1: float, y: float, h: float) -> void:
	var c := Color(_pick(["#b98d5a", "#c69a66", "#a87b4b", "#d3ad7a"]))
	var mid := (x0 + x1) / 2
	if rng.randf() < 0.3:
		b.cube("matte", x0 + 0.03, x1 - 0.03, -0.43, 0.43, y + 0.01, y + h - 0.02, c.darkened(0.7))
		var n := maxi(3, roundi(h / 0.14))
		for k in n:
			b.cube("timber", x0 + 0.005, x1 - 0.005, -0.46, 0.46, y + k * h / n + 0.012, y + (k + 1) * h / n - 0.012, c.lightened(0.08 * (k % 2)))
		for x in [x0 + 0.05, x1 - 0.05]:
			b.cube("timber", x - 0.045, x + 0.045, -0.48, 0.48, y, y + h, c.darkened(0.22))
		return
	b.cube("matte", x0, x1, -0.46, 0.46, y, y + h, c)
	b.cube("gloss", mid - 0.035, mid + 0.035, -0.4625, 0.4625, y + h * 0.68, y + h + 0.0025, c.lightened(0.35)) # tape
	for s in [-1.0, 1.0]:
		b.cube("matte", mid - s * 0.16 - 0.08, mid - s * 0.16 + 0.08, minf(s * 0.462, s * 0.455), maxf(s * 0.462, s * 0.455), y + h * 0.2, y + h * 0.2 + 0.11, Color("#f4f1e8"))
		b.cube("matte", mid - s * 0.16 - 0.06, mid - s * 0.16 + 0.05, minf(s * 0.464, s * 0.455), maxf(s * 0.464, s * 0.455), y + h * 0.2 + 0.03, y + h * 0.2 + 0.06, Color("#2a2c30"))


func _draw_barrels() -> void:
	for x in [-0.35, 0.35]:
		for z in [-0.35, 0.35]:
			var c := Color(_pick(["#2f6fb0", "#b8433a", "#d9a514", "#3e6a4a"]))
			b.cylinder("gloss", 0.31, 0.31, 0.92, c, Vector3(x, 0.46, z))
			for y in [0.04, 0.32, 0.62, 0.92]:
				b.cylinder("gloss", 0.33, 0.33, 0.035, c.darkened(0.25), Vector3(x, y, z))


func _draw_container() -> void:
	var c := Color(_pick(["#2f6fb0", "#b8433a", "#3e7a5a", "#c98a2a", "#6a6f73"]))
	b.cube("matte", -2.62, 2.62, -1.08, 1.08, 0.1, 2.44, c)
	for k in 22:
		var x := -2.5 + k * 0.238
		b.cube("matte", x - 0.06, x + 0.06, -1.14, 1.14, 0.18, 2.36, c.lightened(0.06))
	for x in [-2.64, 2.64]:
		for z in [-1.09, 1.09]:
			b.cube("matte", x - 0.06, x + 0.06, z - 0.06, z + 0.06, 0.0, 2.5, c.darkened(0.3))
	for y in [0.06, 2.44]:
		for z in [-1.09, 1.09]:
			b.cube("matte", -2.7, 2.7, z - 0.06, z + 0.06, y - 0.06, y + 0.06, c.darkened(0.3))
	for z in [-0.75, -0.25, 0.25, 0.75]:
		b.cube("metal", 2.66, 2.7, z - 0.025, z + 0.025, 0.2, 2.35, Color("#c9ccd0"))


func _draw_pallet() -> void:
	for x in [-0.6, 0.0, 0.6]:
		b.cube("timber", x - 0.06, x + 0.06, -0.58, 0.58, 0.0, 0.1, Color("#a87c4c"))
	for k in 6:
		b.cube("timber", -0.7, 0.7, -0.58 + k * 0.2, -0.44 + k * 0.2, 0.1, 0.13, Color("#c79a66"))
	for x in [-0.34, 0.34]:
		for z in [-0.28, 0.28]:
			for y in [0.13, 0.64]:
				b.cube("matte", x - 0.32, x + 0.32, z - 0.27, z + 0.27, y, y + 0.49, Color(_pick(["#c69a66", "#b98d5a", "#d3ad7a"])))
				b.cube("matte", x - 0.05, x + 0.05, z - 0.272, z + 0.272, y, y + 0.492, Color("#e8dcc0"))


func _draw_desk() -> void:
	b.cube("timber", -0.62, 0.62, -0.5, 0.05, 0.7, 0.74, Color("#d3ad7a"))
	b.cube("metal", -0.55, 0.55, -0.42, -0.05, 0.55, 0.69, Color("#8a9098"))
	for x in [-0.56, 0.56]:
		for z in [-0.45, 0.0]:
			b.cube("metal", x - 0.02, x + 0.02, z - 0.02, z + 0.02, 0.0, 0.7, Color("#8a9098"))
	var c := Color(look.shutter)
	b.cube("gloss", -0.22, 0.22, 0.12, 0.5, 0.42, 0.46, c)
	b.cube("gloss", -0.22, 0.22, 0.48, 0.52, 0.5, 0.78, c)
	for x in [-0.19, 0.19]:
		b.cube("metal", x - 0.015, x + 0.015, 0.47, 0.5, 0.0, 0.78, Color("#8a9098"))
		b.cube("metal", x - 0.015, x + 0.015, 0.14, 0.17, 0.0, 0.42, Color("#8a9098"))
	if rng.randf() < 0.6:
		b.cube("matte", -0.3, 0.05, -0.4, -0.15, 0.74, 0.78, Color(_pick(["#b8433a", "#2f6f7f", "#c9a24a", "#3e5a3a"])))


func _draw_teacher() -> void:
	b.cube("timber", -0.95, 0.95, -0.45, 0.45, 0.76, 0.82, Color("#8a6440"))
	b.cube("timber", -0.9, 0.9, -0.4, -0.36, 0.1, 0.76, Color("#7a5231"))
	for x in [-0.68, 0.68]:
		b.cube("timber", x - 0.2, x + 0.2, -0.38, 0.4, 0.0, 0.76, Color("#7a5231"))
	b.ball("gloss", 0.05, Color("#d8432f"), Vector3(0.6, 0.87, 0.1))
	b.cube("matte", -0.5, -0.1, -0.2, 0.1, 0.82, 0.9, Color("#e8e4d8"))


func _draw_lockers() -> void:
	var c := Color(look.shutter)
	b.cube("matte", -1.2, 1.2, -0.24, 0.27, 0.0, 1.9, c.darkened(0.25))
	for k in 6:
		var x := -1.0 + k * 0.4
		b.cube("gloss", x - 0.185, x + 0.185, -0.27, -0.23, 0.08, 1.84, c)
		for y in [1.55, 1.6, 1.65]:
			b.cube("matte", x - 0.09, x + 0.09, -0.276, -0.26, y, y + 0.018, c.darkened(0.6))
		b.cube("metal", x + 0.11, x + 0.14, -0.29, -0.26, 0.95, 1.1, Color("#d9d9d9"))


func _draw_table() -> void:
	b.cube("matte", -1.5, 1.5, -0.38, 0.38, 0.73, 0.78, Color("#e6e2d6"))
	for z in [-0.62, 0.62]:
		b.cube("matte", -1.45, 1.45, z - 0.13, z + 0.13, 0.42, 0.46, Color(look.shutter))
	for x in [-1.0, 1.0]:
		b.cube("metal", x - 0.03, x + 0.03, -0.7, 0.7, 0.36, 0.42, Color("#8a9098"))
		b.cube("metal", x - 0.04, x + 0.04, -0.04, 0.04, 0.0, 0.73, Color("#8a9098"))
		b.cube("metal", x - 0.03, x + 0.03, -0.7, 0.7, 0.0, 0.05, Color("#8a9098"))


func _draw_vending() -> void:
	var c := Color(_pick(["#b8332c", "#2358a8", "#2f7a4a"]))
	b.cube("gloss", -0.55, 0.55, -0.42, 0.45, 0.0, 1.95, c)
	b.cube("glow", -0.46, 0.2, -0.43, -0.415, 0.6, 1.8, Color("#5b6a78"))
	for y in 5:
		for x in 4:
			b.cube("matte", -0.42 + x * 0.155, -0.31 + x * 0.155, -0.445, -0.42, 0.68 + y * 0.22, 0.83 + y * 0.22, Color(_pick(["#e8b33a", "#d8432f", "#f0ede4", "#4f9a72", "#e8761e"])))
	b.cube("matte", 0.27, 0.48, -0.43, -0.415, 1.0, 1.5, Color("#1b1c20"))
	b.cube("matte", -0.4, 0.15, -0.43, -0.415, 0.2, 0.42, Color("#111"))


func _draw_bench() -> void:
	for z in [-0.18, 0.0, 0.18]:
		b.cube("timber", -0.95, 0.95, z - 0.075, z + 0.075, 0.48, 0.54, Color("#a27849"))
	for x in [-0.7, 0.7]:
		b.cube("metal", x - 0.04, x + 0.04, -0.24, 0.24, 0.0, 0.48, Color("#33363a"))


func _draw_fountain() -> void:
	b.cylinder("concrete", 1.3, 1.3, 0.6, Color("#cfcabd"), Vector3(0, 0.3, 0), Basis.IDENTITY, 28)
	b.cylinder("glass", 1.12, 1.12, 0.02, Color("#4f8fae"), Vector3(0, 0.605, 0), Basis.IDENTITY, 28)
	b.cylinder("concrete", 0.22, 0.16, 0.9, Color("#cfcabd"), Vector3(0, 0.6, 0))
	b.cylinder("concrete", 0.2, 0.55, 0.14, Color("#dcd7ca"), Vector3(0, 1.05, 0), Basis.IDENTITY, 24)
	b.ball("concrete", 0.15, Color("#dcd7ca"), Vector3(0, 1.22, 0))


# ---- light, sky and grass ----

func _light() -> void:
	var golden := rng.randf() < 0.35
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	var turn: float = _pick([1.0, -1.0])
	sun.transform = Transform3D.IDENTITY.translated(Vector3(38 * turn, 22, 24) if golden else Vector3(29 * turn, 41, 24)).looking_at(Vector3.ZERO)
	sun.light_color = Color("#ffc98a") if golden else Color("#ffedd0")
	sun.light_energy = 1.7
	sun.light_angular_distance = 0.5
	sun.shadow_enabled = true
	sun.shadow_blur = 0.8
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0
	sun.directional_shadow_max_distance = 85.0
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.5
	root.add_child(sun)
	var original: Node = load("res://scenes/world.tscn").instantiate()
	var env: Environment = original.get_node("Sky").environment.duplicate()
	original.free()
	if golden:
		var m := ProceduralSkyMaterial.new()
		m.sky_top_color = Color("#4a6fa8")
		m.sky_horizon_color = Color("#f3c193")
		m.ground_horizon_color = Color("#d9ab83")
		m.ground_bottom_color = Color("#6f5f52")
		m.sky_curve = 0.2
		var sky := Sky.new()
		sky.sky_material = m
		env.sky = sky
		env.fog_light_color = Color("#f0cda6")
	var we := WorldEnvironment.new()
	we.name = "Sky"
	we.environment = env
	root.add_child(we)
	if style == "garden":
		return
	var probe := ReflectionProbe.new()
	probe.position = Vector3(0, H / 2 - 0.1, 0)
	probe.size = Vector3(W * 2 + 0.1, H + 0.4, D * 2 + 0.1)
	probe.origin_offset = Vector3(rooms[0].get_center().x, 0.2, rooms[0].get_center().y)
	probe.interior = true
	probe.box_projection = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color("#fff0dc") if style == "home" else Color("#eef3f5")
	probe.ambient_color_energy = 0.45
	probe.intensity = 0.4
	probe.blend_distance = 0.02
	root.add_child(probe)
	var glow := MapBuilder.new()
	for r in rooms:
		var n := Vector2i(maxi(1, roundi(r.size.x / 9.0)), maxi(1, roundi(r.size.y / 9.0)))
		for i in n.x:
			for j in n.y:
				var at := r.position + r.size * (Vector2(i, j) + Vector2(0.5, 0.5)) / Vector2(n)
				var l := OmniLight3D.new()
				l.position = Vector3(at.x, H - 0.6, at.y)
				l.light_color = Color("#ffdca8") if style == "home" else Color("#eef4ff")
				l.light_energy = 1.0 if style == "home" else 1.3
				l.omni_range = 8.5 if H < 4 else 10.0
				l.omni_attenuation = 1.2
				l.light_specular = 0.4
				root.add_child(l)
				if style == "home":
					glow.cylinder("metal", 0.02, 0.02, 0.24, Color("#77706a"), Vector3(at.x, H - 0.12, at.y))
					glow.cylinder("glow", 0.26, 0.12, 0.18, Color("#ffe9c4"), Vector3(at.x, H - 0.3, at.y))
				else:
					glow.cube("glow", at.x - 0.7, at.x + 0.7, at.y - 0.16, at.y + 0.16, H - 0.07, H - 0.01, Color("#f4f8ff"))
	glow.finish(root)


func _grass() -> void:
	var blade := MultiMesh.new()
	blade.transform_format = MultiMesh.TRANSFORM_3D
	blade.mesh = load("res://assets/data/grass.res").mesh
	var at: Array[Vector2] = []
	if style != "warehouse":
		var blocks := boxes.filter(func(k): return k[2] < 0.5 and k[3] > 0.2)
		var cells := {}
		for k in blocks:
			for i in range(floori(k[0] - 0.1), floori(k[1] + 0.1) + 1):
				for j in range(floori(k[4] - 0.1), floori(k[5] + 0.1) + 1):
					cells.get_or_add(Vector2i(i, j), []).append(k)
		var paths := clear.filter(func(_r): return false)
		for w in walls:
			if w.outer and w.x:
				for g in w.gaps:
					if g[2] == "d":
						paths.append(Rect2(g[0], minf(w.at, signf(w.at) * FZ), g[1] - g[0], FZ - absf(w.at)))
		for k in 17000:
			var p := Vector2(rng.randf_range(-FX + 0.1, FX - 0.1), rng.randf_range(-FZ + 0.1, FZ - 0.1))
			if style != "garden" and absf(p.x) < W + 0.3 and absf(p.y) < D + 0.3:
				continue
			if cells.get(Vector2i(floori(p.x), floori(p.y)), []).any(func(q): return p.x > q[0] - 0.05 and p.x < q[1] + 0.05 and p.y > q[4] - 0.05 and p.y < q[5] + 0.05):
				continue
			if not paths.any(func(r): return r.has_point(p)):
				at.append(p)
	blade.instance_count = maxi(1, at.size())
	blade.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(0, -5, 0)))
	for i in at.size():
		var s := rng.randf_range(0.8, 1.5)
		blade.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s, rng.randf_range(0.07, 0.15), s)), Vector3(at[i].x, 0, at[i].y)))
	var m := MultiMeshInstance3D.new()
	m.name = "Grass"
	m.multimesh = blade
	m.material_override = load("res://assets/materials/blades.tres")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)
