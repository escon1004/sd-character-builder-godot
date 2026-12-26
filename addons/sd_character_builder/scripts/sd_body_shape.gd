class_name SDBodyShape
extends RefCounted
## Changes the build of the torso without touching the file: makes a mesh of its own from the skin or a garment.
## Both move by the same rule, so clothes follow the body. Joints are moved by SDCharacter.

const MIDDLE := 0.045      # depth of the spine
const JOINT := 0.057       # upper arm, distance from the middle
const E := 0.001

var mesh := ArrayMesh.new()
var points := PackedVector3Array()      # modelled pose, all surfaces in a row
var normals := PackedVector3Array()
var tuck_at := 0.0         ## Skin this high goes in a little to stay inside the shaft of a shoe. 0 = nothing.
var waist_at := 0.0        ## Clothes this high go in a little to stay behind a waistband. 0 = nothing.
var tucked_into := 0.0     ## Height of the waistband the hem is tucked into, 0 = worn outside.
var muscle_uv := false     ## Projects front/back UV onto RoundBody for muscle shading map.

var _sunk := PackedByteArray()
var _arrays: Array[Array] = []
var _full: Array[PackedInt32Array] = []       # triangles before anything is left out
var _first: PackedInt32Array = []             # number of the first point of each surface
var _materials: Array[Material] = []
var _tuck := PackedVector3Array()
var _build := {}
var _cloth := PackedFloat32Array()      # where each point lies on the body, for worn-out clothes

# Where worn-out clothes tear: middle, half size, side (0 front, 1 back, 2 top of the arms). x to the right of the character. The same list is in sd_worn.gdshaderinc.
const TEARS := [
	[0.058, 0.235, 0.034, 0.022, 0], [-0.064, 0.318, 0.028, 0.013, 0], [-0.056, 0.165, 0.030, 0.016, 0], [0.066, 0.130, 0.020, 0.010, 0],
	[0.062, 0.500, 0.034, 0.016, 0], [-0.105, 0.030, 0.030, 0.018, 2], [0.185, 0.030, 0.032, 0.015, 2], [-0.215, 0.030, 0.026, 0.013, 2],
	[-0.045, 0.565, 0.036, 0.014, 1], [0.060, 0.285, 0.030, 0.014, 1], [-0.060, 0.200, 0.028, 0.015, 1], [0.040, 0.490, 0.026, 0.011, 1],
	[-0.160, 0.600, 0.026, 0.012, 1],
]
const SLEEVE := 0.105
const FRAYED := 0.055
const CLOTH_FORMAT := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT


func _init(source: Mesh) -> void:
	for s in source.get_surface_count():
		var a := source.surface_get_arrays(s)
		_arrays.append(a)
		_full.append(a[Mesh.ARRAY_INDEX])
		_first.append(points.size())
		_materials.append(source.surface_get_material(s))
		points.append_array(a[Mesh.ARRAY_VERTEX])
		normals.append_array(a[Mesh.ARRAY_NORMAL])
	mesh.resource_name = source.resource_name


## Number each point had in the source file, see convert_models.py.
func point_numbers() -> PackedInt32Array:
	var list := PackedInt32Array()
	for a in _arrays:
		for uv: Vector2 in a[Mesh.ARRAY_TEX_UV2]:
			list.append(roundi(uv.x))
	return list


## Leaves out every triangle whose corners are all marked. Call apply afterwards.
func hide(covered: PackedByteArray) -> void:
	for s in _arrays.size():
		var t := _full[s]
		var first := _first[s]
		var kept := PackedInt32Array()
		for i in range(0, t.size(), 3):
			if not (covered[first + t[i]] and covered[first + t[i + 1]] and covered[first + t[i + 2]]):
				kept.append(t[i]); kept.append(t[i + 1]); kept.append(t[i + 2])
		_arrays[s][Mesh.ARRAY_INDEX] = kept


static func _on_arm(p: Vector3) -> bool:
	return absf(p.x) > SLEEVE and p.y > 0.52


## Ends of a garment in the modelled pose: x = how low it reaches, y = how far out its sleeves (0 = none).
func ends() -> Vector2:
	var low := INF
	var sleeve := 0.0
	for p in points:
		if _on_arm(p): sleeve = maxf(sleeve, absf(p.x))
		else: low = minf(low, p.y)
	return Vector2(low, 0.0 if sleeve < SLEEVE + 0.02 else sleeve)


## Notes in the mesh where the cloth lies on the body, for sd_worn.gdshaderinc. Without tears it only gets dirty. Call reapply afterwards.
func mark_cloth(tears: bool) -> void:
	var e := ends()
	_cloth.resize(points.size() * 4)
	for i in points.size():
		var p := points[i]
		_cloth[i * 4] = -p.x; _cloth[i * 4 + 1] = p.y; _cloth[i * 4 + 2] = p.z
		_cloth[i * 4 + 3] = 10.0 if not tears else p.y - e.x if not _on_arm(p) else e.y - absf(p.x) if e.y > 0 else 1.0


func is_marked() -> bool:
	return not _cloth.is_empty()


## True where a hole or frayed hem of worn-out clothes with these ends may show this place of the skin.
static func bared(p: Vector3, e: Vector2) -> bool:
	const MORE := 0.022
	if (e.y > 0 and absf(p.x) > e.y - FRAYED) if _on_arm(p) else p.y < e.x + FRAYED + 0.01:
		return true
	for t: Array in TEARS:
		if (p.z < MIDDLE - 0.01 or _on_arm(p)) if t[4] == 0 else p.z > MIDDLE + 0.01 if t[4] == 1 else p.y < 0.59:
			continue
		if absf(-p.x - t[0]) < t[2] + MORE and absf((p.z if t[4] == 2 else p.y) - t[1]) < t[3] + t[2] * 0.5 + MORE:
			return true
	return false


## Skin under the basic clothes goes in a little, so that it stays under their edge when arms and legs move. Call apply afterwards.
func sink(under: PackedByteArray) -> void:
	_sunk = under


## Puts the hem inside trousers or a skirt whose upper edge is this high, close to the skin. 0 = back outside.
func tuck_into(top: float, skin: SDBodyShape) -> void:
	tucked_into = top
	_tuck = PackedVector3Array()
	var gone := PackedByteArray()
	gone.resize(points.size())
	if top > 0:
		_tuck.resize(points.size())
		var torso := PackedInt32Array()      # not the hands
		for j in skin.points.size():
			var q := skin.points[j]
			if q.y > top - 0.064 and q.y < top + 0.076 and absf(q.x) < 0.17:
				torso.append(j)
		for i in points.size():
			var p := points[i]
			gone[i] = 1 if p.y < top - 0.02 else 0
			var k := 1.0 - smoothstep(top + 0.002, top + 0.032, p.y)
			if k <= 0 or torso.is_empty():
				continue
			var near := torso[0]
			var best := INF
			for j in torso:
				var d := skin.points[j].distance_squared_to(p)
				if d < best:
					best = d
					near = j
			var n := skin.normals[near]
			_tuck[i] = -n * (maxf(0, (p - skin.points[near]).dot(n) - 0.003) * k)
	hide(gone)


## build: shoulders, chest, waist, hips, muscle; 0 = as modelled.
func apply(build: Dictionary) -> void:
	_build = build
	var muscle: float = build.get("muscle", 0.0)
	var plain: bool = build.shoulders == 0 and build.chest == 0 and build.waist == 0 and build.hips == 0 and muscle == 0
	mesh.clear_surfaces()
	for s in _arrays.size():
		var a := _arrays[s].duplicate()
		if (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			continue
		var v: PackedVector3Array = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
		var n: PackedVector3Array = (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
		var uv: PackedVector2Array = (a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).duplicate() if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		if muscle_uv and uv.size() != v.size():
			uv.resize(v.size())
		for i in v.size():
			var p := v[i]
			var m := n[i]
			if muscle_uv:
				var u_norm := clampf(p.x / 0.86, -0.49, 0.49)
				var uu := (0.25 + u_norm * 0.5) if p.z >= MIDDLE else (0.75 - u_norm * 0.5)
				var vv := clampf(1.0 - (p.y - 0.35) / 0.36, 0.01, 0.99)
				uv[i] = Vector2(uu, vv)
			if tuck_at > 0:
				p -= m * (0.006 * (1 - smoothstep(tuck_at + 0.012, tuck_at + 0.05, p.y)))
			if not _sunk.is_empty() and _sunk[_first[s] + i]:
				p -= m * 0.003
			if waist_at > 0:
				p -= m * (0.005 * (1 - smoothstep(waist_at + 0.004, waist_at + 0.022, p.y)))
			if not _tuck.is_empty():
				p += _tuck[_first[s] + i]
			v[i] = p
			if plain or p.y <= 0.2 or p.y >= 0.72:
				continue
			var q := _move(p, build)
			v[i] = q
			if p.y < 0.70:
				# The surface turns with the slope of the movement.
				var x := (_move(p + Vector3(E, 0, 0), build) - q) / E
				var y := (_move(p + Vector3(0, E, 0), build) - q) / E
				var z := (_move(p + Vector3(0, 0, E), build) - q) / E
				n[i] = (y.cross(z) * m.x + z.cross(x) * m.y + x.cross(y) * m.z).normalized()
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		if muscle_uv:
			a[Mesh.ARRAY_TEX_UV] = uv
		if _cloth:
			a[Mesh.ARRAY_CUSTOM0] = _cloth.slice(_first[s] * 4, (_first[s] + v.size()) * 4)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, CLOTH_FORMAT if _cloth else 0)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _materials[s])


## Stays with the surface also while all of it is hidden.
func set_material(surface: int, material: Material) -> void:
	_materials[surface] = material
	mesh.surface_set_material(surface, material)


func reapply() -> void:
	if not _build.is_empty():
		apply(_build)


static func _move(p: Vector3, k: Dictionary) -> Vector3:
	var side := absf(p.x)
	var hips: float = k.hips * _bump(p.y, 0.21, 0.39, 0.50)
	var waist: float = k.waist * _bump(p.y, 0.42, 0.505, 0.585) * (1 - smoothstep(0.085, 0.12, side))
	var depth := p.z - MIDDLE
	p.x = p.x * (1 + hips + waist) + signf(p.x) * k.shoulders * smoothstep(0, 1, side / JOINT) * _bump(p.y, 0.49, 0.60, 0.72)
	var size := 1 + hips * 0.5 + waist * 0.4
	if k.chest < 0 and depth > 0:
		size += k.chest * _bump(p.y, 0.44, 0.565, 0.635) * (1 - smoothstep(0.06, 0.10, side))
	p.z = MIDDLE + depth * size
	if k.chest > 0 and depth > 0:
		var a := (side - 0.036) / 0.032
		var b := (p.y - 0.55) / 0.034
		p.z += k.chest * exp(-a * a - b * b) * smoothstep(0, 1, depth / 0.05)
	var mus: float = k.get("muscle", 0.0)
	if mus > 0.0:
		var front := smoothstep(0.015, 0.045, depth)
		var back := smoothstep(-0.010, -0.040, depth)
		# 1. Square chiseled pectorals (flat manly slab, not pointed) with central sternum cleft
		var pec_x := smoothstep(0.007, 0.018, side) * (1.0 - smoothstep(0.078, 0.106, side))
		var pec_y := smoothstep(0.540, 0.556, p.y) * (1.0 - smoothstep(0.605, 0.625, p.y))
		var sternum := (1.0 - smoothstep(0.002, 0.014, side)) * pec_y
		p.z += mus * front * (0.014 * pec_x * pec_y - 0.004 * sternum)
		# 2. Six-pack abs (3 rows x 2 columns) + linea alba
		var ab_x := smoothstep(0.005, 0.015, side) * (1.0 - smoothstep(0.036, 0.052, side))
		var ab_wave := 0.0
		for row_y: float in [0.525, 0.499, 0.473]:
			var dy := (p.y - row_y) / 0.011
			ab_wave += exp(-dy * dy)
		var linea := (1.0 - smoothstep(0.002, 0.010, side)) * smoothstep(0.455, 0.470, p.y) * (1.0 - smoothstep(0.530, 0.545, p.y))
		p.z += mus * front * (0.0075 * ab_x * ab_wave - 0.0035 * linea)
		# 3. Trapezius (rising muscular slope from neck to shoulders)
		var trap := smoothstep(0.018, 0.042, side) * (1.0 - smoothstep(0.095, 0.135, side)) * _bump(p.y, 0.598, 0.630, 0.665)
		p.y += mus * 0.013 * trap
		# Thicker muscular neck
		var neck_zone := (1.0 - smoothstep(0.025, 0.048, side)) * smoothstep(0.622, 0.642, p.y) * (1.0 - smoothstep(0.675, 0.695, p.y))
		p.x += signf(p.x) * mus * 0.007 * neck_zone
		# 4. Lats V-taper (wide upper back)
		var lats := smoothstep(0.052, 0.088, side) * (1.0 - smoothstep(0.118, 0.145, side)) * _bump(p.y, 0.505, 0.568, 0.618)
		p.x += signf(p.x) * mus * 0.013 * lats
		p.z -= mus * back * 0.011 * lats
		# 5. Deltoids & Biceps/Triceps (smooth overlapping muscular arms)
		if side > 0.105 and side < 0.320 and p.y > 0.545 and p.y < 0.665:
			var arm_cy := 0.602
			var arm_cz := 0.032
			var r_vec := Vector2(p.y - arm_cy, p.z - arm_cz)
			var r_dir := r_vec.normalized() if r_vec.length() > 1e-4 else Vector2(1, 0)
			var delt := _bump(side, 0.105, 0.155, 0.215)
			var bicep := _bump(side, 0.165, 0.218, 0.275)
			var forearm := _bump(side, 0.245, 0.278, 0.315)
			var grow := mus * (0.014 * delt + 0.010 * bicep + 0.005 * forearm)
			p.y += r_dir.x * grow + mus * 0.004 * delt
			p.z += r_dir.y * grow
	return p


# 0 at both ends, 1 at the peak, no kinks.
static func _bump(y: float, from: float, peak: float, to: float) -> float:
	return smoothstep(from, peak, y) if y < peak else 1.0 - smoothstep(peak, to, y)
