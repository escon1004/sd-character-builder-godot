class_name SDMerger
extends RefCounted
## Joins the parts of a finished character so that it takes about 3 draw calls instead of about 25.
## Colours go into the vertices. Slider shapes are baked in, expressions and all bones stay. Used by SDCharacter.merge().

const NO_PICTURE := Vector2(-9, -9)

static var _shader: Shader = preload("res://addons/sd_character_builder/shaders/sd_toon_merged.gdshader")


## What goes into one surface of a new mesh.
class Batch:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var faces := PackedInt32Array()
	var moved: Array[PackedVector3Array] = []      # where the points are in each expression
	var turned: Array[PackedVector3Array] = []
	var picture: Texture2D
	var clear: ShaderMaterial      # see-through parts keep their own material


var _skeleton: Skeleton3D
var _skin := Skin.new()
var _binds := {}               # bone -> numbers in the new skin
var _names := PackedStringArray()      # expressions of this face
var _body := Batch.new()
var _face: Array[Batch] = []   # one for each picture; those without one join the first
var _plain := Batch.new()      # the face without a picture
var _clear: Array = []         # [Batch, has expressions]


## New meshes that look like the given parts. They share one skin and are not in the tree yet.
static func merge(parts: Array[MeshInstance3D], skeleton: Skeleton3D) -> Array[MeshInstance3D]:
	return SDMerger.new()._merge(parts, skeleton)


func _merge(parts: Array[MeshInstance3D], skeleton: Skeleton3D) -> Array[MeshInstance3D]:
	_skeleton = skeleton
	for m in parts:
		for x in SDCharacter.EXPRESSIONS:
			if x != "" and x not in _names and m.find_blend_shape_by_name(x) >= 0:
				_names.append(x)
	_start(_plain, true)
	for m in parts:
		_add(m)
	if _face.is_empty():
		_face.append(_plain)
	else:
		_join(_face[0], _plain)
	var made: Array[MeshInstance3D] = []
	_make(made, "MergedBody", [_body], false)
	_make(made, "MergedFace", _face, true)
	for c: Array in _clear:
		_make(made, "MergedClear", [c[0]], c[1])      # on their own, so they are sorted as before
	return made


func _start(b: Batch, moves: bool) -> void:
	if moves:
		for k in _names.size():
			b.moved.append(PackedVector3Array())
			b.turned.append(PackedVector3Array())


func _add(m: MeshInstance3D) -> void:
	var mesh: ArrayMesh = m.mesh
	var absolute := mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var number := PackedInt32Array()
	for i in m.skin.get_bind_count():
		number.append(_bind(m.skin, i))
	var expression := PackedInt32Array()      # shape of this mesh for each name, -1 = none
	var moves := false
	for x in _names:
		expression.append(m.find_blend_shape_by_name(x))
		moves = moves or expression[-1] >= 0

	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var place := PackedInt32Array()      # new number of each point, only for those in use
		place.resize(v.size()); place.fill(-1)
		var used := PackedInt32Array()
		var faces := PackedInt32Array()
		for i in range(0, index.size(), 3):
			if index[i] == index[i + 1] or index[i + 1] == index[i + 2] or index[i + 2] == index[i]:
				continue      # stands for an empty surface
			for j in 3:
				var p := index[i + j]
				if place[p] < 0:
					place[p] = used.size()
					used.append(p)
				faces.append(place[p])
		if faces.is_empty():
			continue

		# Sliders become the real shape.
		var shapes: Array = mesh.surface_get_blend_shape_arrays(s) if mesh.get_blend_shape_count() > 0 else []
		var base_v := v
		var base_n := n
		for k in shapes.size():
			var w := m.get_blend_shape_value(k)
			if w == 0 or mesh.get_blend_shape_name(k) in SDCharacter.EXPRESSIONS:
				continue
			var sv: PackedVector3Array = shapes[k][Mesh.ARRAY_VERTEX]
			var sn: PackedVector3Array = shapes[k][Mesh.ARRAY_NORMAL]
			if v == base_v:
				v = base_v.duplicate(); n = base_n.duplicate()
			for p in used:
				v[p] += (sv[p] - base_v[p] if absolute else sv[p]) * w
				n[p] += (sn[p] - base_n[p] if absolute else sn[p]) * w

		var mat: ShaderMaterial = m.get_active_material(s)
		var picture: Texture2D = mat.get_shader_parameter("base_map")
		var b := _batch_for(mat, picture, moves)
		var first := b.points.size()
		var tone: Color = mat.get_shader_parameter("base_color")
		tone.a = mat.get_shader_parameter("unlit")
		var uv = a[Mesh.ARRAY_TEX_UV]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		for p in used:
			b.points.append(v[p])
			b.normals.append(n[p].normalized())
			b.uvs.append(uv[p] if uv and picture else NO_PICTURE)
			b.colors.append(tone)
			for j in range(p * 4, p * 4 + 4):
				b.bones.append(number[bones[j]] if weights[j] > 0 else 0)
				b.weights.append(weights[j])
		for f in faces:
			b.faces.append(first + f)
		if not moves:
			continue
		for x in _names.size():
			var k := expression[x]
			for p in used:
				var move := Vector3.ZERO
				var turn := Vector3.ZERO
				if k >= 0:
					move = shapes[k][Mesh.ARRAY_VERTEX][p] - (base_v[p] if absolute else Vector3.ZERO)
					turn = shapes[k][Mesh.ARRAY_NORMAL][p] - (base_n[p] if absolute else Vector3.ZERO)
				b.moved[x].append(v[p] + move)
				b.turned[x].append((n[p] + turn).normalized())


func _batch_for(mat: ShaderMaterial, picture: Texture2D, moves: bool) -> Batch:
	if mat.shader == SDCharacter._toon_clear:
		for c: Array in _clear:
			if c[1] == moves and c[0].clear.resource_name == mat.resource_name and c[0].picture == picture and c[0].clear.get_shader_parameter("base_color") == mat.get_shader_parameter("base_color"):
				return c[0]
		var b := Batch.new()
		_start(b, moves)
		b.clear = mat; b.picture = picture
		_clear.append([b, moves])
		return b
	if not picture:
		return _plain if moves else _body
	for b in _face:
		if b.picture == picture:
			return b
	var b := Batch.new()
	_start(b, true)
	b.picture = picture
	_face.append(b)
	return b


# Number in the new skin of a bone with this bind pose.
func _bind(skin: Skin, i: int) -> int:
	var bone := skin.get_bind_name(i)
	if bone == "":
		bone = _skeleton.get_bone_name(skin.get_bind_bone(i))
	var pose := skin.get_bind_pose(i)
	var list: Array = _binds.get_or_add(bone, [])
	for k: int in list:
		if _skin.get_bind_pose(k).is_equal_approx(pose):
			return k
	_skin.add_named_bind(bone, pose)
	list.append(_skin.get_bind_count() - 1)
	return list[-1]


static func _join(to: Batch, from: Batch) -> void:
	var first := to.points.size()
	to.points.append_array(from.points); to.normals.append_array(from.normals)
	to.uvs.append_array(from.uvs); to.colors.append_array(from.colors)
	to.bones.append_array(from.bones); to.weights.append_array(from.weights)
	for f in from.faces:
		to.faces.append(first + f)
	for k in to.moved.size():
		to.moved[k].append_array(from.moved[k])
		to.turned[k].append_array(from.turned[k])


func _make(made: Array[MeshInstance3D], name: String, batches: Array, moves: bool) -> void:
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	if moves:
		for x in _names:
			mesh.add_blend_shape(x)
	for b: Batch in batches:
		if b.faces.is_empty():
			continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = b.points; a[Mesh.ARRAY_NORMAL] = b.normals; a[Mesh.ARRAY_TEX_UV] = b.uvs
		if not b.clear:
			a[Mesh.ARRAY_COLOR] = b.colors
		a[Mesh.ARRAY_BONES] = b.bones; a[Mesh.ARRAY_WEIGHTS] = b.weights; a[Mesh.ARRAY_INDEX] = b.faces
		var shapes: Array[Array] = []
		for k in b.moved.size():
			var sa := []
			sa.resize(Mesh.ARRAY_MAX)
			sa[Mesh.ARRAY_VERTEX] = b.moved[k]; sa[Mesh.ARRAY_NORMAL] = b.turned[k]
			shapes.append(sa)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, shapes)
		var mat := b.clear
		if not mat:
			mat = ShaderMaterial.new()
			mat.resource_name = name
			mat.shader = _shader
			if b.picture:
				mat.set_shader_parameter("base_map", b.picture)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	if mesh.get_surface_count() == 0:
		return
	var m := MeshInstance3D.new()
	m.name = name
	m.mesh = mesh
	m.skin = _skin
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.append(m)
