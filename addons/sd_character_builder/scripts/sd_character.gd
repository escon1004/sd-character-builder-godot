class_name SDCharacter
extends Node3D
## Builds one character from the catalog: swaps parts, colours, build and expressions. Everything follows one skeleton.

signal changed

const SKIN := "Face"
const HAIR := "Hair"
const IRIS := "Eye"
const EXPRESSIONS: PackedStringArray = ["", "Smile", "Talk", "Sad", "Blink", "><", "O_O"]
const GARMENTS: PackedStringArray = ["Inner", "Upper", "Lower", "Hands"]
## Build sliders and where male characters start.
const BODY_SLIDERS := {"Body_Shoulders": 0.6, "Body_Chest": -0.8, "Body_Waist": 0.6, "Body_Hips": -0.7, "Body_Ankles": 0.7}
const MAX_ARM_ANGLE := 78.0
const MAX_NECK := 0.07
const SHOULDER_STEP := 0.009      # skin and joint each move this far


class Worn:
	var index := -1
	var meshes: Array[MeshInstance3D] = []
	var fitted: SDBodyShape      # clothes that follow the build of the body


class Tinted:
	var mesh: MeshInstance3D
	var material: ShaderMaterial
	var channel: String
	var original: Color


## 0 = chin on the shoulders, 1 = longest neck.
@export_range(0, 1) var neck := 0.5:
	set(v): neck = clampf(v, 0, 1); _apply_pose()
## 0 = arms straight out, 1 = arms at the sides.
@export_range(0, 1) var arms_down := 0.8:
	set(v): arms_down = clampf(v, 0, 1); _apply_pose()

var catalog := SDCatalog.shared()
var skeleton: Skeleton3D
var male := false: set = _set_male
var iris := 0
var expression := ""

var _body: Node3D
var _torso: SDBodyShape
var _torso_numbers: PackedInt32Array
var _worn := {}            # slot -> Worn
var _colors := {}          # channel -> Color
var _shapes := {}          # key -> float
var _tinted: Array[Tinted] = []
var _body_colors := {}
static var _toon: Shader = preload("res://addons/sd_character_builder/shaders/sd_toon.gdshader")
static var _toon_clear: Shader = preload("res://addons/sd_character_builder/shaders/sd_toon_clear.gdshader")


func _ready() -> void:
	build()


func build() -> void:
	if _body:
		_body.free()
	_worn.clear(); _tinted.clear(); _body_colors.clear()
	_body = SDCatalog.model(catalog.data.body).instantiate()
	add_child(_body)
	skeleton = _body.find_children("*", "Skeleton3D", true, false)[0]
	for m: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		if m.name == "RoundBody":
			_torso = SDBodyShape.new(m.mesh)
			_torso_numbers = _torso.point_numbers()
			m.mesh = _torso.mesh
			_torso.apply(_current_build())
		_set_up_materials(m, "")
	for t in _tinted:
		_body_colors[t.channel] = t.original
	reset_all()


## Default parts, original colours, neutral face. Male or female stays as chosen.
func reset_all() -> void:
	_colors.clear(); _shapes.clear()
	iris = 0; expression = ""
	neck = 0.5; arms_down = 0.8
	for slot: String in catalog.slots:
		_attach(slot, catalog.default_for(slot, male))
	_apply_body()
	_apply_colors()
	changed.emit()


# ---------------------------------------------------------------- parts

func get_equipped(slot: String) -> int:
	return _worn[slot].index if _worn.has(slot) else -1


func worn_id(slot: String) -> String:
	var i := get_equipped(slot)
	return "" if i < 0 else catalog.modules(slot)[i].id


## Wears part number index of the slot, -1 takes it off.
func equip(slot: String, index: int) -> void:
	_attach(slot, index)
	# A one-piece takes both places, so it and trousers or skirts replace each other.
	var top := get_equipped("Upper")
	if top >= 0 and catalog.modules("Upper")[top].get("full_body", false):
		if slot == "Upper":
			_attach("Lower", -1)
		elif slot == "Lower" and index >= 0:
			_attach("Upper", -1)
	_apply_colors()
	changed.emit()


func equip_id(slot: String, id: String) -> void:
	var i := catalog.find(slot, id)
	if i < 0 and id != "":
		push_warning("No such part: " + id)
	equip(slot, i)


func _set_male(value: bool) -> void:
	if male == value:
		return
	male = value
	if not _body:
		return
	for slot: String in catalog.slots:
		var i := get_equipped(slot)
		if slot == "Inner" and i == catalog.default_for(slot, not male):
			_attach(slot, catalog.default_for(slot, male))
		elif i >= 0:
			var m: Dictionary = catalog.modules(slot)[i]
			if m.has("male_model") or not SDCatalog.fits_for(m, male):
				_attach(slot, i)
	_apply_body()
	_apply_colors()
	changed.emit()


func _attach(slot: String, index: int) -> void:
	_detach(slot)
	var list := catalog.modules(slot)
	if index >= 0 and index < list.size() and not SDCatalog.fits_for(list[index], male):
		index = catalog.default_for(slot, male)
	if index >= 0 and index < list.size():
		_wear(slot, index, list[index])
	if slot in GARMENTS or slot == "Shoes":
		_hide_skin()
	if slot == "Shoes":
		_apply_pose()
	_apply_shapes(slot)
	if slot == "HairTail" and get_equipped("HairTie") >= 0:
		_attach("HairTie", get_equipped("HairTie"))      # it sits somewhere else on every tied hairstyle


func _wear(slot: String, index: int, module: Dictionary) -> void:
	var w := Worn.new()
	w.index = index
	_worn[slot] = w
	var model: String = module.male_model if male and module.has("male_model") else module.model
	if slot == "HairTie":
		model = module.fits.get(worn_id("HairTail"), "")      # nothing to put it on, but the choice is remembered
	if model == "":
		return
	var source: Node = SDCatalog.model(model).instantiate()
	var from: Skeleton3D = source.find_children("*", "Skeleton3D", true, false)[0]
	_adopt_bones(from)
	for m: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		m.owner = null
		m.get_parent().remove_child(m)
		m.transform = Transform3D.IDENTITY
		skeleton.add_child(m)
		m.name = slot
		m.skeleton = NodePath("..")
		w.meshes.append(m)
		if slot in GARMENTS or slot == "Shoes":
			w.fitted = SDBodyShape.new(m.mesh)
			m.mesh = w.fitted.mesh
			w.fitted.apply(_current_build())
		_set_up_materials(m, slot)
		if module.get("glows", false):
			for t in _tinted:
				if t.channel == slot + "/ClothAccent" or t.channel == slot + "/HatAccent":
					t.material.set_shader_parameter("unlit", 1.0)
	source.free()


func _detach(slot: String) -> void:
	if not _worn.has(slot):
		return
	var w: Worn = _worn[slot]
	_worn.erase(slot)
	_tinted = _tinted.filter(func(t: Tinted) -> bool: return t.mesh not in w.meshes)
	for m in w.meshes:
		skeleton.remove_child(m)
		m.queue_free()


# Tails and wings bring bones of their own.
func _adopt_bones(from: Skeleton3D) -> void:
	for i in from.get_bone_count():
		var n := from.get_bone_name(i)
		var b := skeleton.find_bone(n)
		if b < 0:
			b = skeleton.add_bone(n)
			var p := from.get_bone_parent(i)
			if p >= 0:
				skeleton.set_bone_parent(b, skeleton.find_bone(from.get_bone_name(p)))
		elif not (n.begins_with("Tail_") or "Wing" in n):
			continue
		skeleton.set_bone_rest(b, from.get_bone_rest(i))
		skeleton.reset_bone_pose(b)


# Skin under clothes is left out, so it can never show through them.
func _hide_skin() -> void:
	if _torso == null:
		return
	var zones: Array = []
	# The basic clothes are left out above this height under a top, and below that one under trousers or a skirt.
	var from := INF
	var to := -INF
	for slot: String in _worn:
		for z: Array in catalog.modules(slot)[_worn[slot].index].get("hides", []):
			zones.append(z)
			if slot == "Upper":
				from = minf(from, z[2])
			elif slot == "Lower":
				to = maxf(to, z[3])
	if from < INF and to > -INF and from > to and from - to < 0.06:
		# Only a sliver of the basic clothes would be left between the two. The halves of one outfit close there; others show the skin.
		if worn_id("Upper").rsplit("_", true, 1)[0] == worn_id("Lower").rsplit("_", true, 1)[0]:
			zones.append([0.0, 0.15, to - 0.001, from + 0.001])
		from = to

	var numbers := {}
	for slot: String in _worn:
		for c in catalog.modules(slot)[_worn[slot].index].get("covers", []):
			numbers[int(c)] = numbers.get(int(c), false) or slot != "Inner"      # true = whatever happens to the basic clothes
	var covered := PackedByteArray()
	covered.resize(_torso.points.size())
	for i in covered.size():
		var p := _torso.points[i]
		var n := _torso_numbers[i]
		if numbers.has(n) and (numbers[n] or not (p.y > from or p.y < to)):
			covered[i] = 1
		else:
			var s := absf(p.x)
			for z: Array in zones:
				if s >= z[0] and s <= z[1] and p.y >= z[2] and p.y <= z[3]:
					covered[i] = 1
					break
	_torso.hide(covered)
	var boots := get_equipped("Shoes")
	var shaft: float = 0.0 if boots < 0 else catalog.modules("Shoes")[boots].get("hide_below", 0.0)
	_torso.tuck_at = shaft if shaft >= 0.05 else 0.0      # low shoes end below the ankle
	_torso.reapply()

	var legs := get_equipped("Lower")
	if _worn.has("Inner") and _worn.Inner.fitted:
		var inner: SDBodyShape = _worn.Inner.fitted
		var under := PackedByteArray()
		under.resize(inner.points.size())
		for i in under.size():
			under[i] = 1 if inner.points[i].y > from or inner.points[i].y < to else 0
		inner.hide(under)
		inner.waist_at = to if to > -INF else 0.0
		inner.reapply()
	if _worn.has("Upper") and _worn.Upper.fitted:
		var top: SDBodyShape = _worn.Upper.fitted
		var belt := 0.0
		if legs >= 0 and catalog.modules("Upper")[_worn.Upper.index].get("can_tuck", false):
			belt = catalog.modules("Lower")[legs].get("tuck_top", 0.0)
		if top.tucked_into != belt:
			top.tuck_into(belt, _torso)
			top.reapply()
	if _worn.has("Shoes") and _worn.Shoes.fitted:
		# The shaft of a boot goes away inside long trousers.
		var pair: SDBodyShape = _worn.Shoes.fitted
		var hem: float = 0.0 if legs < 0 else catalog.modules("Lower")[legs].get("hem", 0.0)
		var inside := PackedByteArray()
		inside.resize(pair.points.size())
		if hem > 0:
			for i in inside.size():
				inside[i] = 1 if pair.points[i].y > hem else 0
		pair.hide(inside)
		pair.reapply()


# ---------------------------------------------------------------- pose and build

func _body_value(key: String) -> float:
	return get_body(key) + (BODY_SLIDERS[key] if male else 0.0)


func get_body(key: String) -> float:
	return _shapes.get(key, 0.0)


## -1 to 1, 0 is the usual build of the chosen sex. Keys: BODY_SLIDERS.
func set_body(key: String, value: float) -> void:
	_shapes[key] = clampf(value, -1, 1)
	_apply_body()


func _current_build() -> Dictionary:
	var chest := maxf(_body_value("Body_Chest"), -1.2)      # flatter than this caves in
	return {
		"shoulders": _body_value("Body_Shoulders") * SHOULDER_STEP, "chest": chest * (0.32 if chest < 0 else 0.022),
		"waist": _body_value("Body_Waist") * 0.14, "hips": _body_value("Body_Hips") * 0.16,
	}


func _apply_body() -> void:
	_apply_pose()
	if _torso == null:
		return
	var b := _current_build()
	_torso.apply(b)
	for w: Worn in _worn.values():
		if w.fitted:
			w.fitted.apply(b)


# Always starts from the modelled T-pose, so it can be called any number of times.
func _apply_pose() -> void:
	if skeleton == null:
		return
	for n: String in ["Head", "Left_UpperArm", "Right_UpperArm", "Left_Foot", "Right_Foot"]:
		skeleton.reset_bone_pose(skeleton.find_bone(n))
	var i := get_equipped("Shoes")
	var shoes: Dictionary = {} if i < 0 else catalog.modules("Shoes")[i]
	_body.position.y = shoes.get("lift", 0.0)
	_turn("Head", Basis.IDENTITY, Vector3.UP * neck * MAX_NECK)
	for x: float in [1.0, -1.0]:      # the left side is +x in Godot
		var side := "Left_" if x > 0 else "Right_"
		var out := Vector3.RIGHT * x * (_body_value("Body_Shoulders") * SHOULDER_STEP + arms_down * 0.008)
		_turn(side + "UpperArm", Basis(Vector3.BACK, -x * deg_to_rad(arms_down * MAX_ARM_ANGLE)), out)
		# Heels first, then outward: the other way round the soles would tilt.
		_turn(side + "Foot", Basis(Vector3.UP, x * deg_to_rad(_body_value("Body_Ankles") * 25)) * Basis(Vector3.RIGHT, deg_to_rad(shoes.get("foot_pitch", 0.0))), Vector3.ZERO)


# Turns and moves a bone in the space of the character.
func _turn(bone: String, turn: Basis, move: Vector3) -> void:
	var b := skeleton.find_bone(bone)
	var g := skeleton.get_bone_global_pose(b)
	g = Transform3D(turn * g.basis, g.origin + move)
	skeleton.set_bone_pose(b, skeleton.get_bone_global_pose(skeleton.get_bone_parent(b)).affine_inverse() * g)


# ---------------------------------------------------------------- colours

# Every outfit and hat uses the same material names, so their colours are kept per slot: "Upper/ClothMain".
static func _channel_of(material: String, slot: String) -> String:
	if material.begins_with("Blush"):
		return "Blush"
	return slot + "/" + material if slot != "" and (material.begins_with("Cloth") or slot == "Hat") else material


func _set_up_materials(m: MeshInstance3D, slot: String) -> void:
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in m.mesh.get_surface_count():
		var src := m.mesh.surface_get_material(i) as BaseMaterial3D
		var name := src.resource_name if src else "Default"
		var c := src.albedo_color if src else Color.WHITE
		c.a = 1.0
		var clear := name.begins_with("Blush") or name == "WingMembrane" or name == "HatVisor"
		var unlit := clear or _is_iris(name) or name in ["Sclera", "EyeBrowAndlash", "EyeBrow", "EyelidLine"] or name.begins_with("Mouth")
		if _is_iris(name): c = Color.WHITE
		if name.begins_with("Blush"): c.a = 0.62
		if name == "WingMembrane": c.a = 0.6
		if name == "HatVisor": c.a = 0.17
		var mat := ShaderMaterial.new()
		mat.resource_name = name
		mat.shader = _toon_clear if clear else _toon
		mat.set_shader_parameter("unlit", 1.0 if unlit else 0.0)
		if catalog.data.textures.has(name):
			mat.set_shader_parameter("base_map", SDCatalog.texture(catalog.data.textures[name]))
		if name == "HatVisor":
			mat.render_priority = 1      # the glass lies over the blush
		# On the mesh for parts whose surfaces come and go, on the instance for shared files.
		var own := _own_shape(m.mesh)
		if own:
			own.set_material(i, mat)
		else:
			m.set_surface_override_material(i, mat)
		var t := Tinted.new()
		t.mesh = m; t.material = mat; t.channel = _channel_of(name, slot); t.original = c
		_tinted.append(t)


func _own_shape(mesh: Mesh) -> SDBodyShape:
	if _torso and _torso.mesh == mesh:
		return _torso
	for w: Worn in _worn.values():
		if w.fitted and w.fitted.mesh == mesh:
			return w.fitted
	return null


## Colour channels used by a slot; "" = the body itself.
func channels_of(slot: String) -> PackedStringArray:
	var list := PackedStringArray()
	var meshes: Array = _worn[slot].meshes if _worn.has(slot) else []
	for t in _tinted:
		var own := _is_body(t.mesh) if slot == "" else t.mesh in meshes
		if own and t.channel not in list:
			list.append(t.channel)
	return list


func _is_body(m: MeshInstance3D) -> bool:
	return not _worn.values().any(func(w: Worn) -> bool: return m in w.meshes)


func get_color(channel: String) -> Color:
	for t in _tinted:
		if t.channel == channel:
			return _resolve(t)
	return Color.WHITE


func set_color(channel: String, c: Color) -> void:
	_colors[channel] = c
	_apply_colors()
	changed.emit()


func clear_color(channel: String) -> void:
	_colors.erase(channel)
	_apply_colors()
	changed.emit()


func set_iris(index: int) -> void:
	iris = clampi(index, 0, catalog.data.irises.size() - 1)
	_apply_colors()
	changed.emit()


func _resolve(t: Tinted) -> Color:
	var c := t.original
	if _colors.has(t.channel):
		c = _colors[t.channel]
	# Parts modelled in the skin or hair colour (horn roots, animal fur) follow it.
	elif _colors.has(SKIN) and _same(t.original, SKIN):
		c = _colors[SKIN]
	elif _colors.has(HAIR) and _same(t.original, HAIR):
		c = _colors[HAIR]
	c.a = t.original.a
	return c


func _same(c: Color, channel: String) -> bool:
	var o = _body_colors.get(channel)
	if o == null:
		for t in _tinted:
			if t.channel == channel:
				o = t.original
				break
	return o != null and absf(c.r - o.r) + absf(c.g - o.g) + absf(c.b - o.b) < 0.03


func _apply_colors() -> void:
	for t in _tinted:
		t.material.set_shader_parameter("base_color", _resolve(t))
		if t.channel == IRIS:
			t.material.set_shader_parameter("base_map", SDCatalog.texture(catalog.data.irises[iris].texture))


static func _is_iris(material: String) -> bool:
	return material == IRIS or material.begins_with("Eye_")


# ---------------------------------------------------------------- expressions

func set_expression(shape: String) -> void:
	expression = shape
	for slot: String in ["Eyes", "EyeBrow", "Mouth"]:
		_apply_shapes(slot)
	changed.emit()


func _apply_shapes(slot: String) -> void:
	if not _worn.has(slot):
		return
	for m: MeshInstance3D in _worn[slot].meshes:
		for x in EXPRESSIONS:
			var i := m.find_blend_shape_by_name(x) if x != "" else -1
			if i >= 0:
				m.set_blend_shape_value(i, 1.0 if x == expression else 0.0)


## Triangles drawn now; skin hidden by clothes does not count.
func triangle_count() -> int:
	var corners := 0
	for m: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			corners += (m.mesh as ArrayMesh).surface_get_array_index_len(s)
	return corners / 3
