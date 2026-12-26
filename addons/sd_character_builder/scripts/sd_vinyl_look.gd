class_name SDVinylLook
extends RefCounted
## The soft vinyl look of a character that is still being put together. Fills a small volume around the head with the shade that hair,
## hat and chin throw on what lies close to them, and hands it to the materials. Merged characters keep that shade in the points of their mesh.

## What a surface is made of, in the numbers of the shader.
enum Kind {CLOTH, SKIN, HAIR, GLOSSY, EYE_WHITE, IRIS}

const N := 64
const CELL := 0.011
const CORNER := Vector3(0, 0.80, 0.01) - Vector3.ONE * (N * CELL / 2)      # of the modelled pose
const LASH := "EyeBrowAndlash"

static var _head := PackedByteArray()      # the shade below the head: green = sharp for skin and clothes, blue = wide for hair. The head never changes.

var cells := PackedByteArray()
var volume: ImageTexture3D
var _task := -1
var _made := PackedByteArray()


static func kind_of(material: String, module: String) -> Kind:
	if material == "Sclera": return Kind.EYE_WHITE
	if SDCharacter._is_iris(material): return Kind.IRIS
	if material == SDCharacter.SKIN or material == "EarInner" or material.begins_with("Blush"): return Kind.SKIN
	if material == SDCharacter.HAIR or material in SDCharacter.BEARD_SLOTS or material == "EarFur" or material.begins_with("Tail"): return Kind.HAIR
	if material.begins_with("Mech") or material.begins_with("Gear") or material.begins_with("Horn") or material == "HatVisor": return Kind.GLOSSY
	if "Plate" in module or "Armor" in module or module.begins_with("SF_") or module.begins_with("Hat_SF_") or "Robot" in module: return Kind.GLOSSY
	return Kind.CLOTH


## Points and corners of a mesh as it is modelled, with its sliders. only = one material.
static func shape_of(m: MeshInstance3D, only := "") -> Array:
	var list := []
	var mesh: ArrayMesh = m.mesh
	var absolute := mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for s in mesh.get_surface_count():
		if only != "" and m.get_active_material(s).resource_name != only:
			continue
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var moves := []
		for k in mesh.get_blend_shape_count():
			var w := m.get_blend_shape_value(k)
			if w != 0:
				moves.append([mesh.surface_get_blend_shape_arrays(s)[k][Mesh.ARRAY_VERTEX], w])
		list.append([v, a[Mesh.ARRAY_INDEX], moves, absolute])
	return list


func busy() -> bool:
	return _task >= 0


## Works out the shade in the background; poll() takes it over. head, around, eyes: lists of shape_of().
func start(head: Array, around: Array, eyes: Array) -> void:
	finish()
	_task = WorkerThreadPool.add_task(func() -> void: _made = _work(head, around, eyes))


## True once when a new shade is there.
func poll() -> bool:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return false
	finish()
	return true


func finish() -> void:
	if _task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	cells = _made
	var slices: Array[Image] = []
	for z in N:
		slices.append(Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, cells.slice(z * N * N * 4, (z + 1) * N * N * 4)))
	if volume:
		volume.update(slices)
	else:
		volume = ImageTexture3D.new()
		volume.create(Image.FORMAT_RGBA8, N, N, N, false, slices)


## From the skeleton as it stands now into the volume.
static func box_of(skeleton: Skeleton3D) -> Transform3D:
	var b := skeleton.find_bone("Head")
	return Transform3D(Basis.from_scale(Vector3.ONE / (N * CELL)), -CORNER / (N * CELL)) * skeleton.get_bone_global_rest(b) * skeleton.get_bone_global_pose(b).affine_inverse()


## The shade at a point of the volume (0 to 1), for merged meshes. The same as in the shader.
func shade_at(kind: Kind, p: Vector3) -> float:
	p = p * N - Vector3.ONE * 0.5
	if p.x < 0 or p.y < 0 or p.z < 0 or p.x >= N - 1 or p.y >= N - 1 or p.z >= N - 1:
		return 0
	var x := int(p.x)
	var y := int(p.y)
	var z := int(p.z)
	var f := p - Vector3(x, y, z)
	var sum := Vector4.ZERO
	for k in 8:
		var a := k & 1
		var b := k >> 1 & 1
		var c := k >> 2
		var i := (x + a + N * (y + b + N * (z + c))) * 4
		sum += Vector4(cells[i], cells[i + 1], cells[i + 2], cells[i + 3]) * ((f.x if a else 1 - f.x) * (f.y if b else 1 - f.y) * (f.z if c else 1 - f.z) / 255.0)
	return sum.z if kind == Kind.HAIR else maxf(sum.x, sum.w) if kind == Kind.EYE_WHITE else maxf(sum.x, sum.y)


# ---------------------------------------------------------------- in the background

static func _work(head: Array, around: Array, eyes: Array) -> PackedByteArray:
	if _head.is_empty():
		_head = _below(head)
	var hair := _blur(_fill(around))
	var lash := _blur(_fill(eyes))
	var out := _head.duplicate()
	# The studio light comes from above and in front of the face, whichever way the character turns.
	for z in range(N - 2, -1, -1):
		var fz := mini(z, N - 1 - z)
		for y in range(N - 2, -1, -1):
			var fy := mini(fz, mini(y, N - 1 - y))
			var i := N * (y + N * z)
			for x in N:
				var h := maxf(hair[i], hair[i + N + N * N] * 0.74)
				var l := maxf(lash[i], lash[i + N] * 0.55)
				if h > 0:
					hair[i] = h
					if h > 0.06: out[i * 4] = _byte((h - 0.06) * 1.9 * _fade(mini(fy, mini(x, N - 1 - x))))
				if l > 0:
					lash[i] = l
					out[i * 4 + 3] = _byte(l * 1.6 * _fade(mini(fy, mini(x, N - 1 - x))))
				i += 1
	return out


static func _below(head: Array) -> PackedByteArray:
	var under := _blur(_fill(head))
	for i in range(N * N * N - 1, -1, -1):
		if i / N % N < N - 1:
			under[i] = maxf(under[i], under[i + N] * 0.84)
	# Hair on itself would only show the cells as blotches; it takes the wide, smooth shade of the head instead.
	var near := _blur(_blur(_blur(under)))
	var out := PackedByteArray()
	out.resize(N * N * N * 4)
	for i in N * N * N:
		var x := i % N
		var y := i / N % N
		var z := i / N / N
		var fade := _fade(mini(mini(mini(x, N - 1 - x), mini(y, N - 1 - y)), mini(z, N - 1 - z)))
		out[i * 4 + 1] = _byte((under[i] - 0.24) * 2.4 * fade)
		out[i * 4 + 2] = _byte(near[i] * 1.7 * fade)
	return out


static func _byte(x: float) -> int: return int(clampf(x, 0, 1) * 255)
static func _fade(side: int) -> float: return smoothstep(0.0, 1.0, side / 12.0)      # no visible end


# Marks every cell a surface passes through.
static func _fill(meshes: Array) -> PackedFloat32Array:
	var to := PackedFloat32Array()
	to.resize(N * N * N)
	for part: Array in meshes:
		var v: PackedVector3Array = part[0]
		var t: PackedInt32Array = part[1]
		var p := v.duplicate()
		for move: Array in part[2]:
			var there: PackedVector3Array = move[0]
			for i in v.size():
				p[i] += (there[i] - v[i] if part[3] else there[i]) * move[1]
		for i in p.size():
			p[i] = (p[i] - CORNER) / CELL
		for i in range(0, t.size(), 3):
			var a := p[t[i]]
			var b := p[t[i + 1]] - a
			var c := p[t[i + 2]] - a
			var steps := clampi(ceili(sqrt(maxf(maxf(b.length_squared(), c.length_squared()), (b - c).length_squared())) * 1.4), 1, 60)
			b /= steps
			c /= steps
			for j in steps + 1:
				var q := a + b * j
				for k in steps - j + 1:
					if q.x >= 0 and q.y >= 0 and q.z >= 0 and q.x < N and q.y < N and q.z < N:
						to[int(q.x) + N * (int(q.y) + N * int(q.z))] = 1
					q += c
	return to


# Only where something is: the rest stays 0.
static func _blur(a: PackedFloat32Array) -> PackedFloat32Array:
	var low := Vector3i(N, N, N)
	var high := Vector3i(-1, -1, -1)
	for z in N:
		for y in N:
			var i := N * (y + N * z)
			var row := a.slice(i, i + N)
			if row.count(0.0) == N:
				continue
			for x in N:
				if row[x] != 0:
					low = low.min(Vector3i(x, y, z)); high = high.max(Vector3i(x, y, z))
	low = (low - Vector3i.ONE * 2).max(Vector3i(0, 0, 2))
	high = (high + Vector3i.ONE * 2).min(Vector3i(N - 1, N - 1, N - 3))
	for step: int in [1, N, N * N]:
		var b := PackedFloat32Array()
		b.resize(a.size())
		var two := step * 2
		for z in range(low.z, high.z + 1):
			for y in range(low.y, high.y + 1):
				var from := N * (y + N * z)
				for i in range(from + low.x, from + high.x + 1):
					b[i] = a[i] * 0.375 + (a[i - step] + a[i + step]) * 0.25 + (a[i - two] + a[i + two]) * 0.0625
		a = b
	return a
