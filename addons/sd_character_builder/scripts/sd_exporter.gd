class_name SDExporter
extends RefCounted
## Writes the finished character as one GLB file: T-pose, metres, facing +Z.
## Sliders become the real shape, expressions stay as shape keys, skin hidden by clothes is left out.

const FLOAT := 5126
const USHORT := 5123
const UINT := 5125

var _bin := PackedByteArray()
var _views: Array = []
var _accessors: Array = []
var _materials: Array = []
var _textures: Array = []
var _images: Array = []
var _known := {}
var _labels := {}


## Next to the project in the editor, in the user's folder in an exported app.
static func folder() -> String:
	return ProjectSettings.globalize_path("res://Exports" if OS.has_feature("editor") else "user://Exports")


## Saves name/name.glb into the export folder and returns its path, "" if it cannot be written.
static func glb(character: SDCharacter, name: String) -> String:
	var dir := folder().path_join(name)
	DirAccess.make_dir_recursive_absolute(dir)
	if OS.has_feature("editor") and not FileAccess.file_exists(folder().path_join(".gdignore")):
		FileAccess.open(folder().path_join(".gdignore"), FileAccess.WRITE).close()      # Godot need not import them
	var path := dir.path_join(name + ".glb")
	return path if write(character, name, path) == OK else ""


static func write(character: SDCharacter, name: String, path: String) -> Error:
	var motion := character.get_motion()
	var arms := character.arms_down
	if motion != "":
		character.play_motion("")
	character.arms_down = 0      # rigs expect a T-pose
	character._cut_irises = true
	character._apply_shapes("Eyes")
	var bytes := SDExporter.new()._make(character, name)
	character._cut_irises = false
	character._apply_shapes("Eyes")
	character.arms_down = arms
	if motion != "":
		character.play_motion(motion)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(bytes)
	return OK


func _make(character: SDCharacter, name: String) -> PackedByteArray:
	var skeleton := character.skeleton
	var root := character.global_transform.affine_inverse() * skeleton.global_transform
	var parts: Array[MeshInstance3D] = []
	for m: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if m.visible and m.mesh.get_surface_count() > 0:
			parts.append(m)

	# The bones of the body and those of worn wings and tails.
	var used := {}
	for b in skeleton.get_bone_count():
		if b < character._own_bones:
			used[b] = true
	for m in parts:
		for i in m.skin.get_bind_count():
			var b := _bone_of(skeleton, m.skin, i)
			while b >= 0:
				used[b] = true
				b = skeleton.get_bone_parent(b)
	var number := {}
	var poses: Array[Transform3D] = []
	for b in skeleton.get_bone_count():
		if used.has(b):
			number[b] = poses.size()
			poses.append((root * skeleton.get_bone_global_pose(b)).orthonormalized())

	# node 0 = character, then the bones, then the meshes
	var nodes: Array = [{"name": name, "children": []}]
	for b: int in number:
		var up := skeleton.get_bone_parent(b)
		var t := poses[number[b]] if up < 0 else poses[number[up]].affine_inverse() * poses[number[b]]
		var q := t.basis.get_rotation_quaternion().normalized()
		nodes.append({"name": skeleton.get_bone_name(b), "translation": [t.origin.x, t.origin.y, t.origin.z], "rotation": [q.x, q.y, q.z, q.w]})
		var above: Dictionary = nodes[0 if up < 0 else number[up] + 1]
		if not above.has("children"): above.children = []
		above.children.append(nodes.size() - 1)

	var meshes: Array = []
	for m in parts:
		var mesh := _part(m, skeleton, root, number)
		if mesh.primitives.is_empty(): continue
		meshes.append(mesh)
		nodes.append({"name": m.name, "mesh": meshes.size() - 1, "skin": 0})
		nodes[0].children.append(nodes.size() - 1)

	var binds := StreamPeerBuffer.new()
	for p in poses:
		var x := p.affine_inverse()
		for c: Vector4 in [_column(x.basis.x, 0), _column(x.basis.y, 0), _column(x.basis.z, 0), _column(x.origin, 1)]:
			for i in 4: binds.put_float(c[i])
	var skin := {"skeleton": 1, "inverseBindMatrices": _accessor(_view(binds.data_array), FLOAT, poses.size(), "MAT4"), "joints": range(1, poses.size() + 1)}

	while _bin.size() % 4: _bin.append(0)
	var json := {"asset": {"version": "2.0", "generator": "SD Character Builder"}, "scene": 0, "scenes": [{"nodes": [0]}],
		"extensionsUsed": ["KHR_materials_unlit"], "nodes": nodes, "meshes": meshes, "materials": _materials, "skins": [skin],
		"accessors": _accessors, "bufferViews": _views, "buffers": [{"byteLength": _bin.size()}]}
	if _textures:
		json.textures = _textures
		json.samplers = [{"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}]      # smooth, not repeated
		json.images = _images
	var text := JSON.stringify(json, "", false, true).to_utf8_buffer()
	while text.size() % 4: text.append(32)
	var out := StreamPeerBuffer.new()
	for v: int in [0x46546C67, 2, 12 + 8 + text.size() + 8 + _bin.size(), text.size(), 0x4E4F534A]: out.put_u32(v)
	out.put_data(text)
	out.put_u32(_bin.size()); out.put_u32(0x004E4942)
	out.put_data(_bin)
	return out.data_array


static func _column(v: Vector3, w: float) -> Vector4: return Vector4(v.x, v.y, v.z, w)


static func _bone_of(skeleton: Skeleton3D, skin: Skin, bind: int) -> int:
	var n := skin.get_bind_name(bind)
	return skeleton.find_bone(n) if n != "" else skin.get_bind_bone(bind)


func _part(m: MeshInstance3D, skeleton: Skeleton3D, root: Transform3D, number: Dictionary) -> Dictionary:
	var d := SDMeshData.read(m.mesh)
	var poses: Array[Transform3D] = []
	var map := PackedInt32Array()
	for i in m.skin.get_bind_count():
		var b := _bone_of(skeleton, m.skin, i)
		poses.append(root * skeleton.get_bone_global_pose(b) * m.skin.get_bind_pose(i))
		map.append(number[b])
	var expressions: Array[int] = []
	var names: Array = []
	for k in d.shape_names.size():
		var w := m.get_blend_shape_value(k)
		if d.shape_names[k] in SDCharacter.EXPRESSIONS:
			expressions.append(k)
			names.append(d.shape_names[k])
		elif w != 0:
			for i in d.points.size():
				d.points[i] += d.shape_moves[k][i] * w
				d.normals[i] += d.shape_turns[k][i] * w
	var n := d.points.size()
	var joints := StreamPeerBuffer.new()
	var weights := StreamPeerBuffer.new()
	var moves: Array[PackedVector3Array] = []
	for k in expressions:
		moves.append(PackedVector3Array())
	for i in n:
		var sum := 0.0
		for j in 4: sum += d.weights[i][j]
		var t := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
		for j in 4:
			var w := d.weights[i][j] / sum
			joints.put_u16(map[d.bones[i][j]] if w > 0 else 0)
			weights.put_float(w)
			if w > 0:
				var p := poses[d.bones[i][j]]
				t = Transform3D(Basis(t.basis.x + p.basis.x * w, t.basis.y + p.basis.y * w, t.basis.z + p.basis.z * w), t.origin + p.origin * w)
		d.points[i] = t * d.points[i]
		d.normals[i] = (t.basis * d.normals[i]).normalized()
		for k in expressions.size():
			moves[k].append(t.basis * d.shape_moves[expressions[k]][i])
	var attributes := {"POSITION": _vectors(d.points, true), "NORMAL": _vectors(d.normals, false),
		"TEXCOORD_0": _accessor(_view(d.uvs.to_byte_array(), 34962), FLOAT, n, "VEC2"),
		"JOINTS_0": _accessor(_view(joints.data_array, 34962), USHORT, n, "VEC4"), "WEIGHTS_0": _accessor(_view(weights.data_array, 34962), FLOAT, n, "VEC4")}
	var targets: Array = []
	for v in moves:
		targets.append({"POSITION": _vectors(v, true)})
	var primitives: Array = []
	for s in d.faces.size():
		var f := PackedInt32Array()
		for i in range(0, d.faces[s].size(), 3):
			var a := d.faces[s][i]
			var b := d.faces[s][i + 1]
			var c := d.faces[s][i + 2]
			if a != b and b != c and c != a:
				f.append(a); f.append(c); f.append(b)      # glTF turns its faces the other way round
		if f.is_empty(): continue
		var p := {"attributes": attributes, "indices": _accessor(_view(f.to_byte_array(), 34963), UINT, f.size(), "SCALAR"), "material": _material(m.get_active_material(s))}
		if targets: p.targets = targets
		primitives.append(p)
	var mesh := {"name": m.name, "primitives": primitives}
	if targets:
		var zero: Array = []
		zero.resize(targets.size()); zero.fill(0)
		mesh.weights = zero
		mesh.extras = {"targetNames": names}
	return mesh


func _view(bytes: PackedByteArray, target := 0) -> int:
	while _bin.size() % 4: _bin.append(0)
	var v := {"buffer": 0, "byteOffset": _bin.size(), "byteLength": bytes.size()}
	if target: v.target = target
	_bin.append_array(bytes)
	_views.append(v)
	return _views.size() - 1


func _accessor(view: int, component: int, count: int, type: String) -> int:
	_accessors.append({"bufferView": view, "componentType": component, "count": count, "type": type})
	return _accessors.size() - 1


func _vectors(v: PackedVector3Array, bounds: bool) -> int:
	var a := _accessor(_view(v.to_byte_array(), 34962), FLOAT, v.size(), "VEC3")
	if bounds:
		var low := v[0]
		var high := v[0]
		for p in v:
			low = low.min(p); high = high.max(p)
		_accessors[a].min = [low.x, low.y, low.z]
		_accessors[a].max = [high.x, high.y, high.z]
	return a


func _material(m: ShaderMaterial) -> int:
	var c: Color = m.get_shader_parameter("base_color")
	var picture: Texture2D = m.get_shader_parameter("base_map")
	var ms_var = m.get_shader_parameter("map_strength")
	var map_strength: float = 1.0 if ms_var == null else float(ms_var)
	if map_strength <= 0.001:
		picture = null
	var key := [m.resource_name, c, picture, map_strength]
	if _known.has(key):
		return _known[key]
	var label := m.resource_name
	var i := 2
	while _labels.has(label):
		label = "%s_%d" % [m.resource_name, i]
		i += 1
	_labels[label] = true
	var pbr := {"metallicFactor": 0, "roughnessFactor": 1}
	if picture:
		# The tint goes into the picture.
		var image := picture.get_image()
		if image.is_compressed(): image.decompress()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
		if c != Color.WHITE or map_strength < 0.999:
			for y in image.get_height():
				for x in image.get_width():
					var px := image.get_pixel(x, y)
					var blended := Color(lerpf(1.0, px.r, map_strength), lerpf(1.0, px.g, map_strength), lerpf(1.0, px.b, map_strength), px.a)
					image.set_pixel(x, y, blended * c)
		_images.append({"name": label, "mimeType": "image/png", "bufferView": _view(image.save_png_to_buffer())})
		_textures.append({"source": _images.size() - 1, "sampler": 0})
		pbr.baseColorTexture = {"index": _textures.size() - 1}
		c = Color.WHITE
	var l := c.srgb_to_linear()
	pbr.baseColorFactor = [l.r, l.g, l.b, c.a]
	var made := {"name": label, "doubleSided": true, "pbrMetallicRoughness": pbr}
	if SDCharacter.is_clear(m): made.alphaMode = "BLEND"
	if m.get_shader_parameter("unlit") > 0.5: made.extensions = {"KHR_materials_unlit": {}}
	_materials.append(made)
	_known[key] = _materials.size() - 1
	return _known[key]
