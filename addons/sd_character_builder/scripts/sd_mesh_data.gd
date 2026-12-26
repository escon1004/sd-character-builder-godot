class_name SDMeshData
extends RefCounted
## A skinned mesh as plain lists, all surfaces in a row, so that parts can be cut, bent and written again.
## Shapes hold how far each point moves, whatever way the mesh stores them.

var points := PackedVector3Array()
var normals := PackedVector3Array()
var uvs := PackedVector2Array()
var bones: Array[PackedInt32Array] = []        # four per point
var weights: Array[PackedFloat32Array] = []
var faces: Array[PackedInt32Array] = []        # one list per surface
var materials: Array[Material] = []
var shape_names: PackedStringArray = []
var shape_moves: Array[PackedVector3Array] = []
var shape_turns: Array[PackedVector3Array] = []


static func read(mesh: ArrayMesh) -> SDMeshData:
	var d := SDMeshData.new()
	var absolute := mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for i in mesh.get_blend_shape_count():
		d.shape_names.append(mesh.get_blend_shape_name(i))
		d.shape_moves.append(PackedVector3Array())
		d.shape_turns.append(PackedVector3Array())
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var first := d.points.size()
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		d.points.append_array(v)
		d.normals.append_array(n)
		if a[Mesh.ARRAY_TEX_UV]:
			d.uvs.append_array(a[Mesh.ARRAY_TEX_UV])
		else:
			d.uvs.resize(d.points.size())
		var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		for i in v.size():
			d.bones.append(b.slice(i * 4, i * 4 + 4))
			d.weights.append(w.slice(i * 4, i * 4 + 4))
		var f := PackedInt32Array()
		for i: int in a[Mesh.ARRAY_INDEX]:
			f.append(first + i)
		d.faces.append(f)
		d.materials.append(mesh.surface_get_material(s))
		var shapes: Array = mesh.surface_get_blend_shape_arrays(s)
		for k in shapes.size():
			var sv: PackedVector3Array = shapes[k][Mesh.ARRAY_VERTEX]
			var sn: PackedVector3Array = shapes[k][Mesh.ARRAY_NORMAL]
			for i in v.size():
				d.shape_moves[k].append(sv[i] - v[i] if absolute else sv[i])
				d.shape_turns[k].append(sn[i] - n[i] if absolute else sn[i])
	return d


## Every surface keeps its number: one without faces gets a single face without area.
func write() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for n in shape_names:
		mesh.add_blend_shape(n)
	for s in faces.size():
		var list := faces[s]
		if list.is_empty():
			list = PackedInt32Array([0, 0, 0])
		var place := {}
		var used := PackedInt32Array()
		var index := PackedInt32Array()
		for i in list:
			if not place.has(i):
				place[i] = used.size()
				used.append(i)
			index.append(place[i])
		var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array()
		var b := PackedInt32Array(); var w := PackedFloat32Array()
		for i in used:
			v.append(points[i]); n.append(normals[i]); uv.append(uvs[i])
			b.append_array(bones[i]); w.append_array(weights[i])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_BONES] = b; a[Mesh.ARRAY_WEIGHTS] = w; a[Mesh.ARRAY_INDEX] = index
		var shapes: Array[Array] = []
		for k in shape_names.size():
			var sv := PackedVector3Array(); var sn := PackedVector3Array()
			for i in used:
				sv.append(points[i] + shape_moves[k][i])
				sn.append((normals[i] + shape_turns[k][i]).normalized())
			var sa := []
			sa.resize(Mesh.ARRAY_MAX)
			sa[Mesh.ARRAY_VERTEX] = sv; sa[Mesh.ARRAY_NORMAL] = sn
			shapes.append(sa)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, shapes)
		mesh.surface_set_material(s, materials[s])
	return mesh


## Adds a point between two others; the shapes go along. Returns its number.
func add_between(a: int, b: int, t: float, mix_skin := true) -> int:
	points.append(points[a].lerp(points[b], t))
	normals.append(normals[a].lerp(normals[b], t).normalized())
	uvs.append(uvs[a].lerp(uvs[b], t))
	if mix_skin:
		var sum := {}
		for q: Array in [[a, 1 - t], [b, t]]:
			for i in 4:
				if weights[q[0]][i] > 0:
					sum[bones[q[0]][i]] = sum.get(bones[q[0]][i], 0.0) + weights[q[0]][i] * q[1]
		var most := sum.keys()
		most.sort_custom(func(x: int, y: int) -> bool: return sum[x] > sum[y])
		var nb := PackedInt32Array([0, 0, 0, 0]); var nw := PackedFloat32Array([0, 0, 0, 0])
		var all := 0.0
		for i in mini(4, most.size()):
			nb[i] = most[i]; nw[i] = sum[most[i]]; all += nw[i]
		for i in 4:
			nw[i] /= maxf(all, 1e-6)
		bones.append(nb); weights.append(nw)
	else:
		bones.append(bones[a]); weights.append(weights[a])
	for k in shape_moves.size():
		shape_moves[k].append(shape_moves[k][a].lerp(shape_moves[k][b], t))
		shape_turns[k].append(shape_turns[k][a].lerp(shape_turns[k][b], t))
	return points.size() - 1
