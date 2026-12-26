class_name SDHeadShape
extends RefCounted
## Reshapes Head_Base and facial hair (Beard) in place for an angular jawline,
## prominent cheekbones, and hollow cheeks while protecting the eyes and mouth area.

const E := 0.001

var mesh := ArrayMesh.new()
var _arrays: Array[Array] = []
var _materials: Array[Material] = []
var _uv_project := false
var _jaw := 0.0


func _init(source: Mesh, uv_project := true) -> void:
	_uv_project = uv_project
	for s in source.get_surface_count():
		var a := source.surface_get_arrays(s)
		_arrays.append(a)
		_materials.append(source.surface_get_material(s))
	mesh.resource_name = source.resource_name
	apply(0.0)


func set_material(surface: int, material: Material) -> void:
	_materials[surface] = material
	if surface < mesh.get_surface_count():
		mesh.surface_set_material(surface, material)


func apply(jaw: float) -> void:
	_jaw = clampf(jaw, 0.0, 1.0)
	mesh.clear_surfaces()
	for s in _arrays.size():
		var a := _arrays[s].duplicate()
		var v: PackedVector3Array = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
		var n: PackedVector3Array = (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
		var uv: PackedVector2Array = (a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).duplicate() if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		if _uv_project and uv.size() != v.size():
			uv.resize(v.size())
		for i in v.size():
			var p := v[i]
			if _uv_project:
				if p.z >= 0.055:
					uv[i] = Vector2(clampf(p.x / 0.36 + 0.5, 0.02, 0.98), clampf(1.0 - (p.y - 0.61) / 0.38, 0.02, 0.98))
				else:
					uv[i] = Vector2(0.02, 0.02)
			if _jaw <= 0.0001 or p.y > 0.78 or p.z < 0.005:
				continue
			var q := _move(p, _jaw)
			v[i] = q
			var m := n[i]
			var x := (_move(p + Vector3(E, 0, 0), _jaw) - q) / E
			var y := (_move(p + Vector3(0, E, 0), _jaw) - q) / E
			var z := (_move(p + Vector3(0, 0, E), _jaw) - q) / E
			var nn := y.cross(z) * m.x + z.cross(x) * m.y + x.cross(y) * m.z
			if nn.length_squared() > 1e-8:
				n[i] = nn.normalized()
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		if _uv_project:
			a[Mesh.ARRAY_TEX_UV] = uv
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _materials[s])


static func _move(p: Vector3, k: float) -> Vector3:
	if k <= 0.0:
		return p
	var ax := absf(p.x)
	var sx := signf(p.x)
	# Protect mouth (y=0.662..0.666, |x|<0.016, z>0.165) and eyes (y>0.695, z>0.13)
	var mouth_guard := (1.0 - smoothstep(0.010, 0.030, ax)) * _bump(p.y, 0.653, 0.664, 0.678) * smoothstep(0.155, 0.172, p.z)
	var eye_guard := (1.0 - smoothstep(0.115, 0.140, ax)) * smoothstep(0.686, 0.702, p.y) * smoothstep(0.125, 0.145, p.z)
	var front := smoothstep(0.020, 0.075, p.z)

	# Unified lower-jaw zone: stays strong all the way to the bottom of the chin (no pinched bump!)
	var lower_y := 1.0 - smoothstep(0.652, 0.688, p.y)
	var chin_x := 1.0 - smoothstep(0.042, 0.088, ax)
	var chin_z := smoothstep(0.075, 0.135, p.z)
	var chin := lower_y * chin_x * chin_z * (1.0 - mouth_guard)

	# Sharp squared-off gonial jaw angle extending cleanly down to bottom of jaw
	var jaw_y := 1.0 - smoothstep(0.662, 0.694, p.y)
	var jaw_x := smoothstep(0.040, 0.082, ax) * (1.0 - smoothstep(0.132, 0.168, ax))
	var jaw_z := smoothstep(0.045, 0.088, p.z) * (1.0 - smoothstep(0.155, 0.185, p.z))
	var gonial := jaw_y * jaw_x * jaw_z * (1.0 - eye_guard)

	# Subtle chin cleft dimple at center front
	var cleft := (1.0 - smoothstep(0.002, 0.011, ax)) * lower_y * smoothstep(0.132, 0.165, p.z) * (1.0 - mouth_guard)

	# High sculpted cheekbones (outer lower eye edge)
	var cheek_bone := _bump(p.y, 0.684, 0.700, 0.720) * smoothstep(0.082, 0.115, ax) * smoothstep(0.095, 0.138, p.z) * (1.0 - eye_guard)

	# Hollow cheeks (subtle inward sculpt below cheekbones, above jawline)
	var hollow := _bump(p.y, 0.662, 0.679, 0.696) * smoothstep(0.048, 0.078, ax) * (1.0 - smoothstep(0.116, 0.145, ax)) * smoothstep(0.105, 0.145, p.z) * (1.0 - mouth_guard)

	var dx := sx * k * (0.017 * gonial + 0.010 * chin * smoothstep(0.010, 0.045, ax) + 0.007 * cheek_bone - 0.009 * hollow)
	var dy := k * (-0.018 * chin - 0.015 * gonial) * front
	var dz := k * (0.028 * chin + 0.012 * gonial + 0.005 * cheek_bone - 0.008 * hollow - 0.003 * cleft)
	return Vector3(p.x + dx, p.y + dy, p.z + dz)


static func _bump(y: float, from: float, peak: float, to: float) -> float:
	return smoothstep(from, peak, y) if y < peak else 1.0 - smoothstep(peak, to, y)
