class_name SDHairRoom
extends RefCounted
## Cuts hair off at the inner wall of a closed helmet. What lies inside keeps its shape and its shading,
## and the cut itself is closed so nobody looks into hollow hair.

const WALL := 1.00001        # a little play, so that rounding does not shorten moves along the wall

var center: Vector3
var _from: Vector4           # hats open at the top: only what lies above this plane is cut
var _side: float
var _front: float
var _back: float
var _top: float
var _bottom: float
var _n: float
var _m: float
var _d: SDMeshData
var _first_new: int
var _known := {}
var _caps := {}              # corners that belong to the lid on a cut


func _init(room: Dictionary, from := Vector4.ZERO) -> void:
	_from = from
	center = Vector3(room.center[0], room.center[1], room.center[2])
	_side = room.side; _front = room.front; _back = room.back; _top = room.top; _bottom = room.bottom; _n = room.n; _m = room.m


## 1 on the wall, more outside.
func out(p: Vector3) -> float:
	if _from.x * p.x + _from.y * p.y + _from.z * p.z < _from.w: return 0.0
	p -= center
	var around := pow(absf(p.x) / _side, _n) + pow(absf(p.z) / (_front if p.z > 0 else _back), _n)
	return pow(pow(around, _m / _n) + pow(absf(p.y) / (_bottom if p.y < 0 else _top), _m), 1 / _m)


func _clamp(p: Vector3) -> Vector3: return center + (p - center) / maxf(1, out(p))


func cut(hair: ArrayMesh) -> ArrayMesh:
	_d = SDMeshData.read(hair)
	_known.clear(); _caps.clear()
	_first_new = _d.points.size()
	var inside := PackedByteArray()
	for p in _d.points:
		inside.append(1 if out(p) <= 1 else 0)
	var edges: Array[Vector3i] = []      # from, to, surface; in the direction in which the lid runs along it
	for part in _d.faces.size():
		var all := _d.faces[part]
		var list := PackedInt32Array()
		for i in range(0, all.size(), 3):
			var n := inside[all[i]] + inside[all[i + 1]] + inside[all[i + 2]]
			if n == 0: continue
			var c := 0
			if n < 3:
				while (inside[all[i + c]] == 1) != (n == 1): c += 1      # the odd one out
			var x := all[i + c]
			var a := all[i + (c + 1) % 3]
			var b := all[i + (c + 2) % 3]
			if n == 3:
				list.append_array([x, a, b])
			elif n == 1:
				list.append_array([x, _corner(x, a), _corner(x, b)])
				edges.append(Vector3i(_corner(x, b), _corner(x, a), part))
			else:
				list.append_array([_corner(a, x), a, b, _corner(a, x), b, _corner(b, x)])
				edges.append(Vector3i(_corner(a, x), _corner(b, x), part))
		_d.faces[part] = list
	_close(edges)
	for i: int in _caps:
		_d.normals[i] = (_d.points[i] - center).normalized()      # lids face the wall
	_hold()
	return _d.write()


# A new corner on the wall, on the edge from an inside corner to an outside one.
func _corner(i: int, o: int) -> int:
	var key := Vector2i(i, o)
	if _known.has(key):
		return _known[key]
	var low := 0.0
	var high := 1.0
	for k in 20:
		var t := (low + high) / 2
		if out(_d.points[i].lerp(_d.points[o], t)) <= 1: low = t
		else: high = t
	_known[key] = _d.add_between(i, o, low, false)
	return _known[key]


# Lids on the cuts. The edges on the wall are joined to rings; a line whose ends are close to each other counts as a ring too.
# Wide rings stay open: a flat lid would leave the wall by more than 4 mm and run through the hair.
func _close(edges: Array[Vector3i]) -> void:
	var own: Array[int] = []
	var first := {}
	var same := func(i: int) -> int:      # one number for all corners within 0.05 mm
		if first.has(i): return first[i]
		for o in own:
			if _d.points[o].distance_squared_to(_d.points[i]) < 2.5e-9:
				first[i] = o
				return o
		own.append(i)
		first[i] = i
		return i
	var next := {}
	var starts := {}      # how many more edges leave a corner than arrive
	for e in edges:
		var from: int = same.call(e.x)
		var to: int = same.call(e.y)
		if from == to: continue
		if not next.has(from): next[from] = []
		next[from].append(Vector2i(to, e.z))
		starts[from] = starts.get(from, 0) + 1
		starts[to] = starts.get(to, 0) - 1
	for i: int in next.keys():
		for k in maxi(0, starts[i]): _follow(i, next)
	for i: int in next.keys():
		while not next[i].is_empty(): _follow(i, next)


func _follow(first: int, next: Dictionary) -> void:
	if next[first].is_empty(): return
	var part: int = next[first][0].y
	var ring: Array[int] = [first]
	var length := 0.0
	while next.has(ring[-1]) and not next[ring[-1]].is_empty():
		var to: int = next[ring[-1]].pop_front().x
		length += _d.points[ring[-1]].distance_to(_d.points[to])
		ring.append(to)
		if to == first: break
	var gap := _d.points[first].distance_to(_d.points[ring[-1]])
	if ring[-1] == first: ring.pop_back()
	if ring.size() >= 3 and gap <= length / 2: _lid(ring, part)


func _lid(ring: Array[int], part: int) -> void:
	# Seen from the middle of the room the ring is flattened around its own direction.
	var c := Vector3.ZERO
	for i in ring: c += (_d.points[i] - center).normalized()
	c = c.normalized()
	# The ring runs the way round that suits Unity's hand; here x is mirrored, so the flat picture is too.
	var u := (Vector3.UP if absf(c.y) < 0.9 else Vector3.RIGHT).cross(c).normalized()
	var v := c.cross(u)
	var flat := PackedVector2Array()
	for i in ring:
		var d := (_d.points[i] - center).normalized()
		flat.append(Vector2(d.dot(u), d.dot(v)) / (1 + d.dot(c)))
	var lid := _ears(flat)
	for i in range(0, lid.size(), 3):
		if out((_d.points[ring[lid[i]]] + _d.points[ring[lid[i + 1]]] + _d.points[ring[lid[i + 2]]]) / 3) <= 0.98: return
	if lid.is_empty(): return
	var start := _d.points.size()
	for i in ring:      # corners of its own, because they face another way
		_caps[_d.add_between(i, i, 0, false)] = true
	for i in lid: _d.faces[part].append(start + i)


# Splits a flat ring into triangles, shortest cut first. Empty if the ring crosses itself.
static func _ears(ring: PackedVector2Array) -> PackedInt32Array:
	const TINY := 1e-8
	var found := PackedInt32Array()
	var turn := func(a: Vector2, b: Vector2, c: Vector2) -> float: return (b - a).cross(c - a)
	var area := 0.0
	for i in ring.size(): area += ring[i].cross(ring[(i + 1) % ring.size()]) / 2
	if absf(area) <= 1e-7: return found
	var s := signf(area)      # Godot's front faces run the other way round than Unity's
	if s > 0: return found
	var left := range(ring.size())
	while left.size() > 2:
		var n := left.size()
		var best := -1
		var flat := -1
		var shortest := INF
		for k in n:
			var a := ring[left[(k + n - 1) % n]]
			var b := ring[left[k]]
			var c := ring[left[(k + 1) % n]]
			var t: float = turn.call(a, b, c) * s
			if flat < 0 and absf(t) <= TINY: flat = k
			if a.distance_squared_to(c) >= shortest or t <= TINY: continue
			var free := true
			for i in range(2, n - 1):
				var p := ring[left[(k + i) % n]]
				if turn.call(a, b, p) * s > TINY and turn.call(b, c, p) * s > TINY and turn.call(c, a, p) * s > TINY:
					free = false
					break
			if free:
				best = k
				shortest = a.distance_squared_to(c)
		if best < 0 and flat < 0: return PackedInt32Array()
		if best < 0:
			left.remove_at(flat)
			continue
		found.append_array([left[(best + n - 1) % n], left[best], left[(best + 1) % n]])
		left.remove_at(best)
	return found


# A move that would end outside ends at the wall. Two moves that would end outside together (length and volume) get smaller.
func _hold() -> void:
	var count := _d.shape_moves.size()
	for i in _d.points.size():
		var p := _d.points[i]
		if out(p) > 1.0001: continue      # no triangle uses it any more
		var moves: Array[Vector3] = []
		var size: Array[float] = []
		for a in count:
			moves.append(_clamp(p + _d.shape_moves[a][i]) - p); size.append(1.0)
		for a in range(1, count):
			for b in a:
				var both := moves[a] + moves[b]
				if both == Vector3.ZERO or out(p + both) <= WALL: continue
				var low := 0.5
				var high := 1.0
				for k in 10:
					var t := (low + high) / 2
					if out(p + both * t) <= WALL: low = t
					else: high = t
				size[a] = minf(size[a], low); size[b] = minf(size[b], low)
		for a in count: _d.shape_moves[a][i] = moves[a] * size[a]
