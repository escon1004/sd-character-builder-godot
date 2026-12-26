class_name SDMerger
extends RefCounted
## Makes one mesh out of a finished character, so that it is drawn in a few steps instead of one for every part and colour.
## Plain colours move into the points of the mesh and share one material; pictures and see-through parts keep their own.
## Skeleton, skin weights and expressions stay, sliders and hidden skin are baked in. Works like CharacterMerger of the Unity version.

static var _flat: ShaderMaterial      # the same for every character


## What goes into one surface of the new mesh.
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
	var material: ShaderMaterial      # null = plain colours


var _skeleton: Skeleton3D
var _skin := Skin.new()
var _binds := {}               # bone -> numbers in the new skin
var _names := PackedStringArray()      # expressions of this face
var _batches: Array[Batch] = []


## The character as it looks now, as a new node next to it. The source is not changed: hide or free it.
## To change clothes later, use the source again and merge once more.
static func merge(source: SDCharacter, name := "") -> SDMergedCharacter:
	var motion := source.get_motion()
	var at := source._player._time
	if motion != "":
		source.play_motion("")
	var made := SDMergedCharacter.new()
	made.name = name if name != "" else source.name + "_Merged"
	made.transform = source.transform

	var from := source.skeleton
	var to := Skeleton3D.new()
	to.name = "Skeleton3D"
	var n: Node = from
	while n != source:      # shoes lift the body, so take the whole way
		if n is Node3D:
			to.transform = n.transform * to.transform
		n = n.get_parent()
	for b in from.get_bone_count():
		to.add_bone(from.get_bone_name(b))
	for b in from.get_bone_count():
		to.set_bone_parent(b, from.get_bone_parent(b))
		to.set_bone_rest(b, from.get_bone_rest(b))
		to.set_bone_pose(b, from.get_bone_pose(b))
		made._poses.append(from.get_bone_pose(b))
	made.skeleton = to
	made.add_child(to)

	var parts: Array[MeshInstance3D] = []
	var items := {}
	for m: MeshInstance3D in from.find_children("*", "MeshInstance3D", true, false):
		if not m.visible or not m.mesh or not m.skin:
			continue
		var slot := source.gear_slot(m)
		if slot == "":
			parts.append(m)
		else:
			items.get_or_add(slot, []).append(m)
	made.body = SDMerger.new()._join(parts, from, "Merged")
	to.add_child(made.body)
	made.body.skeleton = NodePath("..")
	made.set_expression(source.expression)
	made.look(source.get_look())

	# Each item stays a node of its own, so it can be put away or thrown.
	for slot: String in items:
		var one: Array[MeshInstance3D] = []
		one.assign(items[slot])
		var held := SDMerger.new()._join(one, from, slot + "_Merged", false)
		held.transform = one[0].skin.get_bind_pose(0)
		var holder := BoneAttachment3D.new()
		holder.name = slot
		holder.bone_name = SDGear.bone_of(slot)
		to.add_child(holder)
		holder.add_child(held)
		made.gear[slot] = holder

	var p := made._player
	p.skeleton = to
	p.own_bones = source._player.own_bones
	p.standing = source._player.standing.duplicate()
	p.wing_joints = source._player.wing_joints.duplicate(true)
	p.held = source._player.held.duplicate(true)
	if motion != "":
		source.play_motion(motion)
		source.show_motion_at(at)
	if source.get_parent():
		source.get_parent().add_child(made)
	return made


## Draw calls of everything on a skeleton.
static func draw_count(skeleton: Skeleton3D) -> int:
	var count := 0
	for m: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if m.visible and m.mesh:
			count += m.mesh.get_surface_count()
	return count


func _join(parts: Array[MeshInstance3D], skeleton: Skeleton3D, name: String, skinned := true) -> MeshInstance3D:
	_skeleton = skeleton
	for x in SDCharacter.EXPRESSIONS + SDIris.LOOKS:
		if x != "" and parts.any(func(m: MeshInstance3D) -> bool: return m.find_blend_shape_by_name(x) >= 0):
			_names.append(x)
	for m in parts:
		_add(m)
	# Plain colours first, the glass of a helmet last.
	_batches.sort_custom(func(a: Batch, b: Batch) -> bool: return _order(a) < _order(b))
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for x in _names:
		mesh.add_blend_shape(x)
	for b in _batches:
		_write(mesh, b, skinned)
	var m := MeshInstance3D.new()
	m.name = name
	m.mesh = mesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if skinned:
		m.skin = _skin
	return m


static func _order(b: Batch) -> int:
	return 0 if not b.material else 1 if b.material.shader != SDCharacter._toon_clear else 2 + b.material.render_priority


func _add(m: MeshInstance3D) -> void:
	var mesh: ArrayMesh = m.mesh
	var absolute := mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var number := PackedInt32Array()
	for i in m.skin.get_bind_count():
		number.append(_bind(m.skin, i))
	var expression := PackedInt32Array()      # shape of this mesh for each name, -1 = none
	for x in _names:
		expression.append(m.find_blend_shape_by_name(x))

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
			if w == 0 or mesh.get_blend_shape_name(k) in _names:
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
		var b := _batch_for(mat, picture)
		var first := b.points.size()
		var tone: Color = mat.get_shader_parameter("base_color")
		tone.a = 1.0 - mat.get_shader_parameter("unlit")
		var uv = a[Mesh.ARRAY_TEX_UV]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		for p in used:
			b.points.append(v[p])
			b.normals.append(n[p].normalized())
			b.uvs.append(uv[p] if uv and picture else Vector2.ZERO)
			b.colors.append(tone)
			for j in range(p * 4, p * 4 + 4):
				b.bones.append(number[bones[j]] if weights[j] > 0 else 0)
				b.weights.append(weights[j])
		for f in faces:
			b.faces.append(first + f)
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


func _batch_for(mat: ShaderMaterial, picture: Texture2D) -> Batch:
	var plain := not picture and mat.shader == SDCharacter._toon      # the white of the eye marks where the iris shows, so it stays apart
	for b in _batches:
		if plain and not b.material:
			return b
		if not plain and b.material and b.material.resource_name == mat.resource_name and b.material.get_shader_parameter("base_map") == picture and b.material.get_shader_parameter("base_color") == mat.get_shader_parameter("base_color"):
			return b
	var b := Batch.new()
	b.material = null if plain else mat.duplicate()      # the source may change its own
	for k in _names.size():
		b.moved.append(PackedVector3Array())
		b.turned.append(PackedVector3Array())
	_batches.append(b)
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


static func _write(mesh: ArrayMesh, b: Batch, skinned: bool) -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = b.points; a[Mesh.ARRAY_NORMAL] = b.normals; a[Mesh.ARRAY_INDEX] = b.faces
	if b.material:
		a[Mesh.ARRAY_TEX_UV] = b.uvs
	else:
		a[Mesh.ARRAY_COLOR] = b.colors
	if skinned:
		a[Mesh.ARRAY_BONES] = b.bones; a[Mesh.ARRAY_WEIGHTS] = b.weights
	var shapes: Array[Array] = []
	for k in b.moved.size():
		var sa := []
		sa.resize(Mesh.ARRAY_MAX)
		sa[Mesh.ARRAY_VERTEX] = b.moved[k]; sa[Mesh.ARRAY_NORMAL] = b.turned[k]
		shapes.append(sa)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, shapes)
	if not b.material and not _flat:
		_flat = ShaderMaterial.new()
		_flat.resource_name = "Merged"
		_flat.shader = load("res://addons/sd_character_builder/shaders/sd_toon_merged.gdshader")
	mesh.surface_set_material(mesh.get_surface_count() - 1, b.material if b.material else _flat)
