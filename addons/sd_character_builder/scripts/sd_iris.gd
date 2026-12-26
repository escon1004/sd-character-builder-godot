class_name SDIris
extends RefCounted
## Makes the irises whole and lets them move. In the files they are cut off where the lids begin; here each becomes a full disc,
## and the shaders show it only on the white of the eye. Five blend shapes move both irises along the skin of the face.

const LOOKS: PackedStringArray = ["LookLeft", "LookRight", "LookUp", "LookDown", "LookApart"]      # left and right of the character; apart = the right eye out and up, the left one out and down
const REACH := Vector2(0.022, 0.017)      # metres at the end of the sliders
const HEIGHT := 0.0032                    # above the skin; the white of the eye lies at 0.002, the lashes higher
const CORNERS := 32
const RINGS := [0.25, 0.5]


## The eyes with whole irises, still without the shapes that move them. The iris is surface number iris.
static func whole(mesh: ArrayMesh, iris: int, head: SDFaceWarp.HeadSurface) -> ArrayMesh:
	var d := SDMeshData.read(mesh)
	# Lids and whites lie on the face and take its roundness, also when they close; their own normals show every facet.
	for i in d.points.size():
		d.normals[i] = head.normal(d.points[i])
	for s in d.shape_names.size():
		for i in d.points.size():
			var move := d.shape_moves[s][i]
			d.shape_turns[s][i] = Vector3.ZERO if move == Vector3.ZERO else head.normal(d.points[i] + move) - d.normals[i]
	var old := {}
	for i in d.faces[iris]:
		old[i] = true
	var faces := PackedInt32Array()
	for right: bool in [false, true]:
		var from: Array = old.keys().filter(func(i: int) -> bool: return (d.points[i].x > 0) == right)
		if from.is_empty():
			continue
		var first := d.points.size()
		var spots := PackedVector2Array([Vector2.ZERO])      # on the picture, from its middle
		for r: float in RINGS:
			for k in CORNERS:
				spots.append(Vector2.from_angle(TAU * k / CORNERS) * r)
		var lies := _fit(d, from, PackedVector3Array())
		for p in spots:
			d.points.append(_spot(lies, p, head))
			d.normals.append(d.normals[from[0]])
			d.uvs.append(p + Vector2(0.5, 0.5))
			d.bones.append(d.bones[from[0]]); d.weights.append(d.weights[from[0]])
		for s in d.shape_names.size():
			var moves := d.shape_moves[s]
			var still := from.all(func(i: int) -> bool: return moves[i].length_squared() < 1e-12)
			var there := lies if still else _fit(d, from, moves)
			for k in spots.size():
				d.shape_moves[s].append(Vector3.ZERO if still else _spot(there, spots[k], head) - d.points[first + k])
				d.shape_turns[s].append(Vector3.ZERO)
		for k in CORNERS:
			var a := first + 1 + k
			var b := first + 1 + (k + 1) % CORNERS
			faces.append_array([first, a, b, a, a + CORNERS, b, b, a + CORNERS, b + CORNERS])
	d.faces[iris] = faces
	return d.write()


## Adds the shapes that move the iris.
static func add_looks(d: SDMeshData, iris: int, head: SDFaceWarp.HeadSurface) -> void:
	var points := {}
	for i in d.faces[iris]:
		points[i] = head.unroll(d.points[i])
	for s in LOOKS.size():
		var way: Vector2 = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP, Vector2(0.75, -0.35)][s] * REACH      # Vector2.DOWN is +y
		var moves := PackedVector3Array()
		var turns := PackedVector3Array()
		moves.resize(d.points.size()); turns.resize(d.points.size())
		for i: int in points:
			var to := -way if s == 4 and d.points[i].x < 0 else way
			moves[i] = head.roll(points[i] + Vector3(to.x, to.y, 0)) - d.points[i]
		d.shape_names.append(LOOKS[s]); d.shape_moves.append(moves); d.shape_turns.append(turns)


## Shows a look: x -1 to 1 = to the right or left of the character, y -1 to 1 = down or up; apart from 0 to 1, below 0 = as it is.
static func look(m: MeshInstance3D, to: Vector2, apart := -1.0) -> void:
	var weights := [maxf(0, to.x), maxf(0, -to.x), maxf(0, to.y), maxf(0, -to.y), apart]
	for s in LOOKS.size():
		if weights[s] < 0: continue
		var i := m.find_blend_shape_by_name(LOOKS[s])
		if i >= 0:
			m.set_blend_shape_value(i, weights[s])


# The picture lies evenly on the eye: place = middle + u * across + v * down, by least squares.
static func _fit(d: SDMeshData, from: Array, moves: PackedVector3Array) -> Array[Vector2]:
	var m := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
	var sx := Vector3.ZERO
	var sy := Vector3.ZERO
	for i: int in from:
		var q := Vector3(1, d.uvs[i].x - 0.5, d.uvs[i].y - 0.5)
		var p := d.points[i] + (moves[i] if moves else Vector3.ZERO)
		m.x += q * q.x; m.y += q * q.y; m.z += q * q.z
		sx += q * p.x; sy += q * p.y
	var inverse := m.inverse()
	var x := inverse * sx
	var y := inverse * sy
	return [Vector2(x.x, y.x), Vector2(x.y, y.y), Vector2(x.z, y.z)]


static func _spot(lies: Array[Vector2], p: Vector2, head: SDFaceWarp.HeadSurface) -> Vector3:
	var q := lies[0] + lies[1] * p.x + lies[2] * p.y
	return head.above(q.x, q.y, HEIGHT)
