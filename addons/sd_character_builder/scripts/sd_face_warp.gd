class_name SDFaceWarp
extends RefCounted
## Moves, turns and resizes the left and right half of eyes or eyebrows along the skin of the head.
## Expressions are carried along, so they keep working on the changed shape.


## The front of the head as a radius for every direction and height, in the modelled pose.
class HeadSurface:
	const COLUMNS := 160
	const ROWS := 120
	const MAX_ANGLE := 1.9
	var radius := PackedFloat32Array()
	var bottom: float
	var top: float
	var center_z: float
	var scale: float

	func _init(mesh: ArrayMesh) -> void:
		radius.resize(COLUMNS * ROWS)
		var v := PackedVector3Array(); var t := PackedInt32Array()
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			for i: int in a[Mesh.ARRAY_INDEX]:
				t.append(v.size() + i)
			v.append_array(a[Mesh.ARRAY_VERTEX])
		var box := AABB(v[0], Vector3.ZERO)
		for p in v:
			box = box.expand(p)
		bottom = box.position.y; top = box.end.y; center_z = box.get_center().z; scale = box.size.x / 2
		for i in v.size():
			var z := v[i].z - center_z
			v[i] = Vector3(_column(atan2(v[i].x, z)), _row(v[i].y), Vector2(v[i].x, z).length())
		for i in range(0, t.size(), 3):
			_fill(v[t[i]], v[t[i + 1]], v[t[i + 2]])
		# Cells no triangle reached (the poles) take the value next to them, towards the middle.
		for r in range(ROWS / 2, ROWS):
			for c in COLUMNS:
				if radius[r * COLUMNS + c] == 0: radius[r * COLUMNS + c] = radius[(r - 1) * COLUMNS + c]
		for r in range(ROWS / 2, -1, -1):
			for c in COLUMNS:
				if radius[r * COLUMNS + c] == 0: radius[r * COLUMNS + c] = radius[(r + 1) * COLUMNS + c]

	func _column(angle: float) -> float: return (angle / MAX_ANGLE * 0.5 + 0.5) * (COLUMNS - 1)
	func _row(y: float) -> float: return (y - bottom) / (top - bottom) * (ROWS - 1)

	func _fill(a: Vector3, b: Vector3, c: Vector3) -> void:
		var area := (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)
		var x0 := minf(a.x, minf(b.x, c.x))
		var x1 := maxf(a.x, maxf(b.x, c.x))
		if absf(area) < 1e-6 or x1 - x0 > COLUMNS * 0.5:
			return      # edge-on, or wraps round the back
		for y in range(maxi(0, ceili(minf(a.y, minf(b.y, c.y)))), mini(ROWS - 1, floori(maxf(a.y, maxf(b.y, c.y)))) + 1):
			for x in range(maxi(0, ceili(x0)), mini(COLUMNS - 1, floori(x1)) + 1):
				var u := ((x - a.x) * (c.y - a.y) - (c.x - a.x) * (y - a.y)) / area
				var w := ((b.x - a.x) * (y - a.y) - (x - a.x) * (b.y - a.y)) / area
				if u < -1e-3 or w < -1e-3 or u + w > 1.001:
					continue
				var i := y * COLUMNS + x
				radius[i] = maxf(radius[i], a.z + u * (b.z - a.z) + w * (c.z - a.z))

	func _radius(angle: float, y: float) -> float:
		var c := clampf(_column(angle), 0, COLUMNS - 1.001)
		var r := clampf(_row(y), 0, ROWS - 1.001)
		var i := int(r) * COLUMNS + int(c)
		c -= int(c); r -= int(r)
		return lerpf(lerpf(radius[i], radius[i + 1], c), lerpf(radius[i + COLUMNS], radius[i + COLUMNS + 1], c), r)

	## x = distance round the face, y = height, z = distance above the skin.
	func unroll(p: Vector3) -> Vector3:
		var z := p.z - center_z
		var angle := atan2(p.x, z)
		return Vector3(angle * scale, p.y, Vector2(p.x, z).length() - _radius(angle, p.y))

	func roll(q: Vector3) -> Vector3:
		var angle := q.x / scale
		var r := _radius(angle, q.y) + q.z
		return Vector3(sin(angle) * r, q.y, cos(angle) * r + center_z)

	## Which way the skin faces near a point, without its small dents.
	func normal(p: Vector3) -> Vector3:
		const STEP := 0.035
		var q := unroll(p)
		var across := roll(q + Vector3.RIGHT * STEP) - roll(q - Vector3.RIGHT * STEP)
		var up := roll(q + Vector3.UP * STEP) - roll(q - Vector3.UP * STEP)
		return across.cross(up).normalized()

	## The point of the face at this width and height, lifted above the skin.
	func above(x: float, y: float, height: float) -> Vector3:
		var z := scale
		for i in 5:
			var r := _radius(atan2(x, z), y) + height
			z = sqrt(maxf(0, r * r - x * x))
		return Vector3(x, y, z + center_z)


class Half:
	var center: Vector2
	var slope: float
	var half: float
	var half_height: float
	var sign: float
	var curve := PackedFloat32Array([0, 0, 0, 0])
	var lid_line := PackedFloat32Array()


const LID_STEPS := 32

var _source: SDMeshData
var _head: HeadSurface
var _line: bool
var _whole := -1               # surface of a whole iris, see SDIris; -1 = it is cut off at the lids
var _flat := PackedVector3Array()
var _shapes: Array[PackedVector3Array] = []
var _iris := PackedByteArray()
var _white := PackedByteArray()
var _sides: Array[Half] = []


## line: true for eyebrows; thickness and arch then follow the middle line of the stroke.
## iris and white: surfaces of the iris, which stays round when the lash line tilts, and of the eye white, whose upper edge is the lid. -1 = none.
## whole: the irises are full discs that show only on the white; they get the shapes that move them.
func _init(source: ArrayMesh, head: HeadSurface, line: bool, iris := -1, white := -1, whole := false) -> void:
	if whole:
		_whole = iris
	_source = SDMeshData.read(source)
	_head = head
	_line = line
	var n := _source.points.size()
	_iris.resize(n); _white.resize(n)
	if iris >= 0 and white >= 0:
		for i in _source.faces[iris]: _iris[i] = 1
		for i in _source.faces[white]: _white[i] = 1
	for p in _source.points:
		_flat.append(head.unroll(p))
	_sides = [_measure(false), _measure(true)]
	for moves in _source.shape_moves:
		var d := PackedVector3Array()
		for i in n:
			d.append(_flat[i] if moves[i].length_squared() < 1e-12 else head.unroll(_source.points[i] + moves[i]))
		_shapes.append(d)


func is_whole() -> bool:
	return _whole >= 0


func _measure(right: bool) -> Half:
	var low := Vector2.ONE * 9
	var high := -low
	for i in _flat.size():
		var q := _flat[i]
		if (q.x > 0) == right and not _iris[i]:
			low = low.min(Vector2(q.x, q.y)); high = high.max(Vector2(q.x, q.y))
	var s := Half.new()
	s.center = (low + high) / 2
	s.half = maxf(1e-4, (high.x - low.x) / 2)
	s.half_height = maxf(1e-4, (high.y - low.y) / 2)
	s.sign = 1.0 if right else -1.0
	if _line:
		s.curve = _fit_cubic(s, right)
	s.slope = s.curve[1]
	s.lid_line = _find_lid(s, right)
	return s


# Height of the upper edge of the eye white at even steps from one corner to the other:
# the upper hull of its points, so a coarse mesh gives a smooth line too.
func _find_lid(s: Half, right: bool) -> PackedFloat32Array:
	var points: Array[Vector2] = []
	for i in _flat.size():
		if _white[i] and (_flat[i].x > 0) == right:
			points.append(Vector2(_flat[i].x, _flat[i].y) - s.center)
	var line := PackedFloat32Array()
	if points.size() < 2:
		return line
	points.sort()
	var hull: Array[Vector2] = []
	for p in points:
		while hull.size() > 1 and (hull[-1] - hull[-2]).cross(p - hull[-2]) >= 0:
			hull.pop_back()
		hull.append(p)
	var h := 0
	for k in LID_STEPS:
		var x := (k / (LID_STEPS - 1.0) * 2 - 1) * s.half
		while h < hull.size() - 2 and hull[h + 1].x < x:
			h += 1
		var width := hull[h + 1].x - hull[h].x
		line.append(lerpf(hull[h].y, hull[h + 1].y, clampf((x - hull[h].x) / width, 0, 1) if width > 0 else 0.0))
	return line


# Least squares: height = c0 + c1 t + c2 t² + c3 t³, t from -1 to 1 along the stroke.
func _fit_cubic(s: Half, right: bool) -> PackedFloat32Array:
	var a: Array[PackedFloat64Array] = []
	for r in 4:
		a.append(PackedFloat64Array([0, 0, 0, 0, 0]))
	for q in _flat:
		if (q.x > 0) != right:
			continue
		var t := (q.x - s.center.x) / s.half
		var p := [1.0, t, t * t, t * t * t]
		for r in 4:
			for c in 4: a[r][c] += p[r] * p[c]
			a[r][4] += p[r] * (q.y - s.center.y)
	for r in 4:
		a[r][r] += 1e-9
	for k in 4:
		for r in 4:
			if r == k: continue
			var f := a[r][k] / a[k][k]
			for c in range(k, 5): a[r][c] -= f * a[k][c]
	var x := PackedFloat32Array()
	for r in 4:
		x.append(a[r][4] / a[r][r])
	return x


# The lid comes down over the iris; where it goes up, only an iris edge cut by the lid follows it.
func _iris_height(x: float, y: float, s: Half, k: Dictionary, tilt: float) -> float:
	var at := clampf((x / s.half * 0.5 + 0.5) * (LID_STEPS - 1), 0, LID_STEPS - 1.001)
	var lid: float = lerpf(s.lid_line[int(at)], s.lid_line[int(at) + 1], at - int(at)) * k.thickness
	var shift := s.sign * x * tilt
	y *= k.thickness
	if shift <= 0:
		return minf(y, lid + shift)
	return y + shift * smoothstep(lid - 0.007, lid - 0.001, y)


func _move(q: Vector3, k: Dictionary, tilt: float, sine: float, cosine: float, round: bool) -> Vector3:
	var s := _sides[1 if q.x > 0 else 0]
	var x := q.x - s.center.x
	var y := q.y - s.center.y
	if _line:
		var t := clampf(x / s.half, -1.2, 1.2)
		var straight := s.curve[0] + s.slope * t
		var bend := (s.curve[2] + s.curve[3] * t) * t * t
		y = straight + bend * k.arch + (y - straight - bend) * k.thickness
	elif round and _whole >= 0:
		y *= k.thickness      # the white cuts it off
	elif round and tilt != 0 and not s.lid_line.is_empty():
		y = _iris_height(x, y, s, k, tilt)
	else:
		# The lower lid stays, the upper lash line tilts fully; white and iris in between follow, so no gap opens.
		y = y * k.thickness + s.sign * x * tilt * smoothstep(-0.9, 0.35, y / s.half_height)
	x *= k.length
	return Vector3(s.center.x + s.sign * k.spacing + x * cosine - s.sign * y * sine, s.center.y + k.up + s.sign * x * sine + y * cosine, q.z)


## up, spacing (metres, outwards), angle (degrees, lifts the outer end), lid (slope of the upper lash line), length, thickness, arch (factors).
func create(k: Dictionary) -> ArrayMesh:
	var sine := sin(deg_to_rad(k.angle))
	var cosine := cos(deg_to_rad(k.angle))
	var made := SDMeshData.new()
	made.normals = _source.normals; made.uvs = _source.uvs; made.bones = _source.bones; made.weights = _source.weights
	made.faces = _source.faces; made.materials = _source.materials
	made.shape_names = _source.shape_names; made.shape_turns = _source.shape_turns
	var n := _flat.size()
	made.points.resize(n)
	for i in n:
		made.points[i] = _head.roll(_move(_flat[i], k, k.lid, sine, cosine, _iris[i] == 1))
	for s in _shapes.size():
		# A closed eye is a single line; it keeps its modelled angle.
		var tilt: float = 0.0 if made.shape_names[s] in ["Blink", "><"] else k.lid
		var d := PackedVector3Array()
		d.resize(n)
		for i in n:
			if tilt != k.lid or _shapes[s][i] != _flat[i]:
				d[i] = _head.roll(_move(_shapes[s][i], k, tilt, sine, cosine, _iris[i] == 1)) - made.points[i]
		made.shape_moves.append(d)
	if _whole >= 0:
		# The names are shared with the source, the shapes that move the iris are not.
		made.shape_names = made.shape_names.duplicate(); made.shape_turns = made.shape_turns.duplicate()
		SDIris.add_looks(made, _whole, _head)
	return made.write()
