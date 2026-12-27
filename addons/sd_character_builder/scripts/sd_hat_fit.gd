class_name SDHatFit
extends RefCounted
## Puts hair under a hat: what lies above the hat's edge goes, the rest is drawn in so that it comes out from under the rim.

const ROOM := 0.003          # between the hair and the inside of the hat
const LIP := 0.008           # the hat reaches this far down below its edge plane
const FALL := 0.045          # this much further down the hair is back in its own shape ...
const REACH := 1.2           # ... or, if it sticks out further than that, this many times as far down as out
const LEAN := 0.5            # inside, above the edge, the hair is drawn in further by this much of its height: hats get narrower
const SLACK := 0.0015        # an edge that would have to bend more than this is halved ...
const SHORTEST := 0.006      # ... unless it is this short
const STEPS := 72

var _up: Vector3
var _right: Vector3
var _front: Vector3
var _middle: Vector3
var _rim := PackedFloat32Array()
var _lips := PackedFloat32Array()      # how far the hat reaches below its edge plane, all the way round; empty = LIP
var _tops := PackedFloat32Array()      # only for hats that are open at the top, such as a crown or a strap: how far they reach above it
var _d: SDMeshData
var _way := PackedVector3Array()
var _halves := {}            # new point -> [a, b, straight]
var _between := {}
var _taut := {}


## The inside of the hat all the way round, from its shape before it grew. plane: edge of the hat, middle: a point inside, deep: it comes down over the ears.
## open: a crown or a strap; hair above the edge stays, and beyond the top of the hat it is back in its own shape too.
func _init(hat: ArrayMesh, plane: Vector4, middle: Vector3, deep := false, open := false) -> void:
	_up = Vector3(plane.x, plane.y, plane.z)
	_middle = middle + _up * (plane.w - _up.dot(middle))
	_right = Vector3.BACK.cross(_up).normalized()
	_front = _up.cross(_right)
	_rim.resize(STEPS); _rim.fill(1e9)
	var d := SDMeshData.read(hat)
	for step in 3:
		var level := 0.001 + 0.004 * step
		for f in d.faces:
			for i in range(0, f.size(), 3):
				# where the face crosses this level
				var hits: Array[Vector3] = []
				for k in 3:
					var a := d.points[f[i + k]]
					var b := d.points[f[i + (k + 1) % 3]]
					var ha := _height(a) - level
					var hb := _height(b) - level
					if (ha > 0) != (hb > 0):
						hits.append(a.lerp(b, ha / (ha - hb)))
				if hits.size() != 2: continue
				for k in 41:
					var p := _flat(hits[0].lerp(hits[1], k / 40.0))
					var at := mini(STEPS - 1, int(_turn(p) * STEPS))
					_rim[at] = minf(_rim[at], p.length())
	if deep: _lips = _reach(d, -1)
	if open: _tops = _reach(d, 1)


# How far the hat reaches below (way -1) or above its edge plane (1). Only what lies as far out as the rim counts, because straps and buckles hang down further inside.
func _reach(d: SDMeshData, way: float) -> PackedFloat32Array:
	var far := PackedFloat32Array()
	far.resize(STEPS); far.fill(LIP)
	for f in d.faces:
		for i in range(0, f.size(), 3):
			for k in 3:
				var a := d.points[f[i + k]]
				var b := d.points[f[i + (k + 1) % 3]]
				for t in 41:
					var p := a.lerp(b, t / 40.0)
					var flat := _flat(p)
					var at := mini(STEPS - 1, int(_turn(flat) * STEPS))
					if flat.length() >= _rim[at] * 0.98:
						far[at] = maxf(far[at], ROOM + way * _height(p))
	return far


func _height(p: Vector3) -> float: return (p - _middle).dot(_up)
func _flat(p: Vector3) -> Vector3: return p - _middle - _up * _height(p)
func _turn(flat: Vector3) -> float: return fposmod(atan2(flat.dot(_front), flat.dot(_right)) / TAU, 1)


# How far a point sticks out beyond the inside of the hat.
func _beyond(p: Vector3) -> float:
	var flat := _flat(p)
	return flat.length() + ROOM + (LEAN * maxf(0, _height(p)) if _tops.is_empty() else 0.0) - _around(_rim, flat)


func _around(all: PackedFloat32Array, flat: Vector3) -> float:
	var turn := _turn(flat) * STEPS - 0.5
	var d := floori(turn)
	return lerpf(all[posmod(d, STEPS)], all[posmod(d + 1, STEPS)], turn - d)


# How much of its own shape and of its sliders the hair keeps: nothing at the rim, everything further down.
func _own(p: Vector3, beyond: float) -> float:
	var away := -_height(p)
	var held := _lips
	if away < 0 and not _tops.is_empty():
		away = -away
		held = _tops
	return smoothstep(0, 1, (away - (LIP if held.is_empty() else _around(held, _flat(p)))) / maxf(FALL, beyond * REACH))


# How a point beyond the rim comes in: all the way at the rim and less and less below it.
func _way_of(p: Vector3) -> Vector3:
	var beyond := _beyond(p)
	if beyond <= 0:
		return Vector3.ZERO
	var flat := _flat(p)
	return flat * (beyond * (_own(p, beyond) - 1) / flat.length())


static func _edge(a: int, b: int) -> Vector2i: return Vector2i(mini(a, b), maxi(a, b))


func _bends(a: int, b: int) -> bool:
	var p := _d.points
	if p[a].distance_to(p[b]) < SHORTEST or _taut.has(_edge(a, b)):
		return false
	for t: float in [0.25, 0.5, 0.75]:
		if (_way_of(p[a].lerp(p[b], t)) - _way[a].lerp(_way[b], t)).length_squared() > SLACK * SLACK:
			return true
	return false


func _halfway(a: int, b: int) -> int:
	var edge := _edge(a, b)
	if _between.has(edge):
		return _between[edge]
	var bends := _bends(a, b)
	var m := _d.add_between(a, b, 0.5)
	_between[edge] = m
	_way.append(_way_of(_d.points[m]) if bends else (_way[a] + _way[b]) / 2)
	_halves[m] = [a, b, not bends]
	if not bends:
		_taut[_edge(a, m)] = true; _taut[_edge(m, b)] = true
	return m


# The faces that stay, halved along their longest edge as long as one of their edges has to bend.
func _faces(all: PackedInt32Array) -> PackedInt32Array:
	var kept := PackedInt32Array()
	var todo: Array[Vector3i] = []
	var left := all.size() * 2 + 3000
	for i in range(all.size() - 3, -1, -3):
		todo.append(Vector3i(all[i], all[i + 1], all[i + 2]))
	while not todo.is_empty():
		var f: Vector3i = todo.pop_back()
		var p := _d.points
		if _tops.is_empty() and _height(p[f.x]) > 0 and _height(p[f.y]) > 0 and _height(p[f.z]) > 0:
			continue
		if left > 0 and (_bends(f.x, f.y) or _bends(f.y, f.z) or _bends(f.z, f.x)):
			left -= 1
			var xy := p[f.x].distance_to(p[f.y])
			var yz := p[f.y].distance_to(p[f.z])
			var zx := p[f.z].distance_to(p[f.x])
			if yz >= xy and yz >= zx: f = Vector3i(f.y, f.z, f.x)
			elif zx >= xy: f = Vector3i(f.z, f.x, f.y)
			var m := _halfway(f.x, f.y)
			todo.append(Vector3i(m, f.y, f.z))
			todo.append(Vector3i(f.x, m, f.z))
		else:
			kept.append(f.x); kept.append(f.y); kept.append(f.z)
	return kept


## A copy of a hair mesh for wearing under the hat, sliders included.
func tuck(hair: ArrayMesh) -> ArrayMesh:
	_d = SDMeshData.read(hair)
	_way.clear(); _halves.clear(); _between.clear(); _taut.clear()
	var old := _d.points.size()
	for p in _d.points:
		_way.append(_way_of(p))
	for s in _d.faces.size():
		_d.faces[s] = _faces(_d.faces[s])
	# What a slider still moves: nothing where the hat holds the hair.
	for k in _d.shape_moves.size():
		for i in _d.points.size():
			var h: Array = _halves.get(i, [0, 0, false])
			if i >= old and h[2]:
				_d.shape_moves[k][i] = (_d.shape_moves[k][h[0]] + _d.shape_moves[k][h[1]]) / 2
			else:
				var p := _d.points[i]
				_d.shape_moves[k][i] *= _own(p, _beyond(p))
	for i in _d.points.size():
		_d.points[i] += _way[i]
	return _d.write()


## Larger hat for fuller hair.
static func grow(hat: ArrayMesh, pivot: Vector3, size: float) -> ArrayMesh:
	var d := SDMeshData.read(hat)
	for i in d.points.size():
		d.points[i] = pivot + (d.points[i] - pivot) * size
	return d.write()
