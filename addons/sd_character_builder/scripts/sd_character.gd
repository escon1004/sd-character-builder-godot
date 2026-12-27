class_name SDCharacter
extends Node3D
## Builds one character from the catalog: swaps parts, colours, sliders, expressions and motions. Everything follows one skeleton.

signal changed

const SKIN := "Face"
const HAIR := "Hair"
const IRIS := "Eye"
const EXPRESSIONS: PackedStringArray = ["", "Smile", "Talk", "Sad", "Blink", "><", "O_O"]
const GARMENTS: PackedStringArray = ["Inner", "Upper", "Lower", "Hands"]
## Build sliders and where male characters start.
const BODY_SLIDERS := {"Body_Shoulders": 0.6, "Body_Chest": -0.8, "Body_Waist": 0.6, "Body_Hips": -0.7, "Body_Ankles": 0.7, "Body_Muscle": 0.0}
## Sliders made of two opposite blend shapes: label, shape above 0, shape below 0.
const SHAPE_PAIRS := [
	["길이", "Ear_Longer", "Ear_Shorter"], ["위아래 각도", "Ear_Up", "Ear_Down"], ["뒤로 젖힘", "Ear_Back", "Ear_Forward"],
	["간격", "SpacingWide", "SpacingNarrow"], ["높이", "HeightUp", "HeightDown"], ["앞뒤", "DepthBack", "DepthFront"],
	["두께", "ThicknessUp", "ThicknessDown"], ["최대 두께", "MaxThicknessUp", "MaxThicknessDown"],
	["길이", "LengthUp", "LengthDown"], ["풍성함", "VolumeUp", "VolumeDown"],
	# Beards and moustaches; their files hold them as shapes that follow the skin.
	["위아래 위치", "MoveUp", "MoveDown"], ["앞뒤 위치", "MoveFront", "MoveBack"],
	["가로 크기", "WidthUp", "WidthDown"], ["세로 크기", "TallUp", "TallDown"], ["두께", "ThickUp", "ThickDown"],
]
## Done by moving the part along the skin of the face, see SDFaceWarp.
const EYE_WARPS := [["위아래", "Warp_Up"], ["좌우 간격", "Warp_Spacing"], ["눈 전체 각도", "Warp_Angle"], ["윗속눈썹 각도", "Warp_Lid"], ["너비", "Warp_Length"], ["세로 크기", "Warp_Thickness"]]
## Moves the irises, see look().
const GAZE := [["눈동자 좌우", "Gaze_X"], ["눈동자 위아래", "Gaze_Y"], ["눈동자 따로 보기", "Gaze_Apart"]]
const BROW_WARPS := [["위아래", "Warp_Up"], ["좌우 간격", "Warp_Spacing"], ["각도", "Warp_Angle"], ["길이", "Warp_Length"], ["굵기", "Warp_Thickness"], ["휘어짐", "Warp_Arch"]]
## Done by turning bones.
const TAIL_BENDS := [["위아래 각도", "Bend_Angle"], ["위아래 휘어짐", "Bend_Curve"]]
const WING_SWING := ["앞뒤 각도", "Wing_Angle"]
const HAIR_SLOTS: PackedStringArray = ["HairBase", "HairFront", "HairSide", "HairBack", "HairTail", "HairTie", "HairExtra"]
const TUCKED: PackedStringArray = ["HairBase", "HairFront", "HairSide", "HairBack"]
const BEARD_SLOTS: PackedStringArray = ["Mustache", "Beard"]
const NEAR_HAT: PackedStringArray = ["HairBase", "HairFront", "HairSide", "HairBack", "HairTail", "HairTie", "HairExtra", "Horn", "EarSide", "EarTop", "Mustache", "Beard"]
const MAX_ARM_ANGLE := 78.0
const MAX_NECK := 0.07
const SHOULDER_STEP := 0.009      # skin and joint each move this far


class Worn:
	var index := -1
	var meshes: Array[MeshInstance3D] = []
	var fitted: SDBodyShape      # clothes that follow the build of the body
	var names := PackedStringArray()      # of the meshes in the file
	var lies := Transform3D.IDENTITY      # items: where on their bone
	var full: Array[ArrayMesh] = []      # as in the file, before a hat or a slider changed them
	var warp: SDFaceWarp
	var eyes: Array[ArrayMesh] = []      # with whole irises: without and with the shapes that move them


class Tinted:
	var mesh: MeshInstance3D
	var material: ShaderMaterial
	var channel: String
	var original: Color
	var surface := 0                 # solid, white of the eye, iris, see-through or worn-out cloth, the order of TOON and VINYL
	var kind := SDVinylLook.Kind.CLOTH


## A character saved in the customizer. It is put on when the scene starts.
@export_file("*.json") var preset := ""
## 0 = chin on the shoulders, 1 = longest neck.
@export_range(0, 1) var neck := 0.5:
	set(v): neck = clampf(v, 0, 1); _apply_pose()
## 0 = arms straight out, 1 = arms at the sides.
@export_range(0, 1) var arms_down := 0.8:
	set(v): arms_down = clampf(v, 0, 1); _apply_pose()

## Hair, long beards, animal ears and tails swing after the movements of the body.
@export var hair_swing := true:
	set(v):
		hair_swing = v
		if skeleton and not v: swing.rest(); swing.settle()

## Off = flat toon shades, on = a soft vinyl figure. Saved characters do not store it.
@export var vinyl := false:
	set(v):
		if vinyl == v: return
		vinyl = v
		for t in _tinted: _dress(t)
		if not v: _soft = null
		changed.emit()

var catalog := SDCatalog.shared()
var skeleton: Skeleton3D
var male := false: set = _set_male
var iris := 0
var pupil := -1            ## -1 = the usual one of the eyes
var expression := ""

var _body: Node3D
var _torso: SDBodyShape
var _torso_numbers: PackedInt32Array
var _torso_mat: ShaderMaterial
var _worn := {}            # slot -> Worn
var _colors := {}          # channel -> Color
var _shapes := {}          # key -> float
var _tinted: Array[Tinted] = []
var _body_colors := {}
var _head: SDFaceWarp.HeadSurface
var _cut_irises := false      # for files: other programs cannot hide the iris behind the lids
var _hat: SDHatFit
var _alive := {}           # what the character looked like before it became a zombie
var _own_bones := 0        # bones of the body itself, wings and tails come after them
var _player := SDMotionPlayer.new()
var swing := SDHairSwing.new()      ## Call swing.settle() after putting the character somewhere else.
static var _toon: Shader = preload("res://addons/sd_character_builder/shaders/sd_toon.gdshader")
static var _toon_white: Shader = preload("res://addons/sd_character_builder/shaders/sd_toon_white.gdshader")
static var _toon_iris: Shader = preload("res://addons/sd_character_builder/shaders/sd_toon_iris.gdshader")
static var _toon_clear: Shader = preload("res://addons/sd_character_builder/shaders/sd_toon_clear.gdshader")
static var TOON: Array[Shader] = [_toon, _toon_white, _toon_iris, _toon_clear, preload("res://addons/sd_character_builder/shaders/sd_toon_worn.gdshader")]
static var VINYL: Array[Shader] = [preload("res://addons/sd_character_builder/shaders/sd_vinyl.gdshader"), preload("res://addons/sd_character_builder/shaders/sd_vinyl_white.gdshader"),
	preload("res://addons/sd_character_builder/shaders/sd_vinyl_iris.gdshader"), preload("res://addons/sd_character_builder/shaders/sd_vinyl_clear.gdshader"),
	preload("res://addons/sd_character_builder/shaders/sd_vinyl_worn.gdshader")]
var _soft: SDVinylLook           # only in the soft look
var _soft_old := false           # shapes have changed since
var _soft_box := Transform3D()
static var _muscle_tex: Texture2D


func _ready() -> void:
	build()
	if preset != "":
		var p := SDPreset.read(preset)
		if p.is_empty():
			push_warning("Cannot read the character " + preset)
		else:
			apply_preset(p)


func build() -> void:
	if _body:
		_body.free()
	_worn.clear(); _tinted.clear(); _body_colors.clear()
	_torso_mat = null
	_body = SDCatalog.model(catalog.data.body).instantiate()
	add_child(_body)
	skeleton = _body.find_children("*", "Skeleton3D", true, false)[0]
	_own_bones = skeleton.get_bone_count()
	_player.skeleton = skeleton
	_player.own_bones = _own_bones
	swing.skeleton = skeleton
	for m: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		if m.name == "RoundBody":
			_torso = SDBodyShape.new(m.mesh)
			_torso.muscle_uv = true
			_torso_numbers = _torso.point_numbers()
			m.mesh = _torso.mesh
			_torso.apply(_current_build())
		elif m.name == "Head_Base":
			_head = SDFaceWarp.HeadSurface.new(m.mesh)
		_set_up_materials(m, "")
		if m.name == "RoundBody" and not _tinted.is_empty():
			_torso_mat = _tinted[-1].material
	for t in _tinted:
		_body_colors[t.channel] = t.original
	reset_all()


## Default parts, original colours, neutral face. Male or female stays as chosen.
func reset_all() -> void:
	_colors.clear(); _shapes.clear()
	iris = 0; pupil = -1; expression = ""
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
	if slot == "Hat":
		_hat = null
	var list := catalog.modules(slot)
	if index >= 0 and index < list.size() and not SDCatalog.fits_for(list[index], male):
		index = catalog.default_for(slot, male)
	if index >= 0 and index < list.size():
		_wear(slot, index, list[index])
	if slot in GARMENTS or slot == "Shoes":
		_hide_skin()
	if slot == "Shoes" or slot in SDGear.SLOTS:
		_apply_pose()
	_apply_shapes(slot)
	_fit_hat(slot)
	if slot == "HairTail" and get_equipped("HairTie") >= 0:
		_attach("HairTie", get_equipped("HairTie"))      # it sits somewhere else on every tied hairstyle


func _wear(slot: String, index: int, module: Dictionary) -> void:
	var w := Worn.new()
	w.index = index
	_worn[slot] = w
	var model: String = module.male_model if male and module.has("male_model") else module.model
	if slot == "HairTie":
		# Without tied hair there is nothing to put it on, but the choice is remembered.
		model = (module if tie_fits(index) else catalog.modules(slot)[0]).fits.get(worn_id("HairTail"), "")
	if model == "":
		return
	var source: Node = SDCatalog.model(model).instantiate()
	var from: Skeleton3D = source.find_children("*", "Skeleton3D", true, false)[0]
	if slot not in SDGear.SLOTS:
		_adopt_bones(from)
	for m: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		m.owner = null
		m.get_parent().remove_child(m)
		m.transform = Transform3D.IDENTITY
		skeleton.add_child(m)
		w.names.append(String(m.name))
		m.name = slot
		m.skeleton = NodePath("..")
		if slot in SDGear.SLOTS:      # hangs on one bone, _place_gear says how
			m.skin = Skin.new()
			m.skin.add_named_bind(SDGear.bone_of(slot), Transform3D.IDENTITY)
		SDHairBones.hang(slot, m, skeleton, _own_bones, swing)
		w.meshes.append(m)
		w.full.append(m.mesh)
		if slot in GARMENTS or slot == "Shoes":
			w.fitted = SDBodyShape.new(m.mesh)
			m.mesh = w.fitted.mesh
			w.fitted.apply(_current_build())
		_set_up_materials(m, slot)
		if module.get("glows", false):
			for t in _tinted:
				if t.channel == slot + "/ClothAccent" or t.channel == slot + "/HatAccent":
					t.material.set_shader_parameter("unlit", 1.0)
	_wear_out(slot)
	source.free()


func _detach(slot: String) -> void:
	if not _worn.has(slot):
		return
	var w: Worn = _worn[slot]
	_worn.erase(slot)
	_soft_old = true
	swing.remove(slot)
	var gone := _tinted.filter(func(t: Tinted) -> bool: return t.mesh in w.meshes)
	_tinted = _tinted.filter(func(t: Tinted) -> bool: return t.mesh not in w.meshes)
	for m in w.meshes:
		m.mesh = null      # first the mesh, then its materials: the other way round the renderer looks for materials that are gone
		skeleton.remove_child(m)
		m.queue_free()
	gone.clear()


# Tails, wings and long hair bring bones of their own. Other parts use the same names for bones in other places.
func _adopt_bones(from: Skeleton3D) -> void:
	for i in from.get_bone_count():
		var n := from.get_bone_name(i)
		var b := skeleton.find_bone(n)
		if b < 0:
			b = skeleton.add_bone(n)
			var p := from.get_bone_parent(i)
			if p >= 0:
				skeleton.set_bone_parent(b, skeleton.find_bone(from.get_bone_name(p)))
		elif b < _own_bones:
			continue
		skeleton.set_bone_rest(b, from.get_bone_rest(i))
		skeleton.reset_bone_pose(b)


# ---------------------------------------------------------------- worn-out clothes

const WEAR_KEY := "Cloth_Worn"

## 0 = new clothes, 1 = rags: frayed hems, tears and dirt on whatever is worn.
var wear: float:
	get: return _shapes.get(WEAR_KEY, 0.0)
	set(v):
		if v > 0: _shapes[WEAR_KEY] = minf(v, 1)
		else: _shapes.erase(WEAR_KEY)
		for slot: String in _worn: _wear_out(slot)
		_hide_skin()


## Pale green skin, clouded eyes that look past each other and ragged clothes on the character as it is; false gives it its own face, colours and clothes back.
func make_zombie(dead := true) -> void:
	var clouded: int = catalog.data.pupils.find_custom(func(x: Dictionary) -> bool: return x.id == "dead")
	var parts := {"Eyes": "Eyes_08_Menhera", "Blush": "Blush_03_Band"}
	# Without clothes there is nothing to tear: then a T-shirt and jeans.
	var lent := {"Upper": "Modern_03_Tshirt_Upper", "Lower": "Modern_04_Jeans_Lower"}
	if (get_equipped("Upper") < 0 and get_equipped("Lower") < 0) if dead else (_alive and (worn_id("Upper") == lent.Upper or worn_id("Lower") == lent.Lower)):
		parts.merge(lent)
	if dead and (_alive.is_empty() or pupil != clouded):
		_alive = to_preset()
	var colors := {}
	for x: Dictionary in _alive.get("colors", []): colors[x.channel] = Color.html(x.color)
	var shapes := {}
	for x: Dictionary in _alive.get("shapes", []): shapes[x.key] = x.value
	var worn := {}
	for x: Dictionary in _alive.get("modules", []): worn[x.slot] = x.module
	if dead:
		colors = {SKIN: Color("#BCCBA9"), "Sclera": Color("#E9E6C8"), "Blush": Color("#6F6A78")}
		shapes = {"EyesGaze_Apart": 1.0, "EyesGaze_Y": 0.2, WEAR_KEY: 0.8}
	for channel: String in [SKIN, "Sclera", "Blush"]:
		if colors.has(channel): _colors[channel] = colors[channel]
		else: _colors.erase(channel)
	for key: String in ["EyesGaze_Apart", "EyesGaze_Y"]:
		if shapes.has(key): _shapes[key] = shapes[key]
		else: _shapes.erase(key)
	for slot: String in parts:
		if dead: _attach(slot, catalog.find(slot, parts[slot]))
		elif worn_id(slot) == parts[slot]: _attach(slot, catalog.find(slot, worn[slot]) if worn.has(slot) else catalog.default_for(slot, male))
	pupil = clouded if dead else catalog.data.pupils.find_custom(func(x: Dictionary) -> bool: return x.id == _alive.get("pupil", ""))
	wear = shapes.get(WEAR_KEY, 0.0)
	var face: String = "Talk" if dead else _alive.get("expression", "")
	if not dead: _alive = {}
	_apply_colors()
	set_expression(face)


func _wear_out(slot: String) -> void:
	var w: Worn = _worn[slot]
	if w.fitted == null or slot not in ["Upper", "Lower", "Shoes"]:
		return
	var rags := wear > 0
	if rags and not w.fitted.is_marked():
		w.fitted.mark_cloth(slot != "Shoes")
		w.fitted.reapply()
	for t in _tinted:
		if t.mesh not in w.meshes or t.surface not in [0, 4]:
			continue
		t.material.set_shader_parameter("worn", wear)
		if rags != (t.surface == 4):
			t.surface = 4 if rags else 0
			_dress(t)


# Skin under clothes is left out, so it can never show through them. Only behind the holes of worn-out ones it stays, a little deeper.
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
	var basic := {}      # under the basic clothes
	for slot: String in _worn:
		for c in catalog.modules(slot)[_worn[slot].index].get("covers", []):
			numbers[int(c)] = numbers.get(int(c), false) or slot != "Inner"      # true = whatever happens to the basic clothes
			if slot == "Inner":
				basic[int(c)] = true
	var covered := PackedByteArray()
	covered.resize(_torso.points.size())
	var sunk := covered.duplicate()
	for i in covered.size():
		var p := _torso.points[i]
		var n := _torso_numbers[i]
		var bare := p.y > from or p.y < to
		sunk[i] = 1 if basic.has(n) and not bare else 0
		if numbers.has(n) and (numbers[n] or not bare):
			covered[i] = 1
		else:
			var s := absf(p.x)
			for z: Array in zones:
				if s >= z[0] and s <= z[1] and p.y >= z[2] and p.y <= z[3]:
					covered[i] = 1
					break
	if wear > 0:
		for slot: String in ["Upper", "Lower"]:
			if _worn.has(slot) and _worn[slot].fitted:
				var ends: Vector2 = _worn[slot].fitted.ends()
				for i in covered.size():
					if covered[i] and SDBodyShape.bared(_torso.points[i], ends):
						covered[i] = 0
						sunk[i] = 1
	_torso.hide(covered)
	_torso.sink(sunk)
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


# ---------------------------------------------------------------- hats

func _worn_hat() -> Dictionary:
	var i := get_equipped("Hat")
	return {} if i < 0 else catalog.modules("Hat")[i]


## Some hair ties are made for one tied hairstyle only; on the others the basic one is worn.
func tie_fits(index: int) -> bool:
	return catalog.modules("HairTie")[index].fits.has(worn_id("HairTail"))


## The hat has no room for the part worn here. It stays chosen and comes back without the hat.
func hidden_by_hat(slot: String) -> bool:
	return slot in NEAR_HAT and worn_id("HairTail" if slot == "HairTie" else slot) in _worn_hat().get("hide_modules", [])


# Called after a slot changed: everything near a new hat, or only the new part under the old one.
func _fit_hat(slot: String) -> void:
	if slot != "Hat" and slot not in NEAR_HAT:
		return
	var hat := _worn_hat()
	var room: SDHairRoom = null
	var ear_room: SDHairRoom = null
	if hat.has("ear_room"):
		ear_room = SDHairRoom.new(hat.ear_room)      # comes down over the ears, so tied hair is tucked in too
	var edge: Vector4 = Vector4(hat.hair_above[0], hat.hair_above[1], hat.hair_above[2], hat.hair_above[3]) if hat else Vector4.ZERO
	var open := false      # a crown or a strap does both: it tucks the loose hair in where it sits, and its room counts only above its edge
	if hat.get("room", {}).get("side", 0.0) > 0:
		open = edge.w < 5
		room = SDHairRoom.new(hat.room, edge if open else Vector4.ZERO)      # a closed helmet cuts all hair to its room, other hats tuck the loose hair in
	if hat and _hat == null and (room == null or open):
		_hat = SDHatFit.new(_worn.Hat.full[0], edge, _vector(hat.pivot), ear_room != null and not open, open)
	for near: String in _worn:
		if near not in NEAR_HAT or (slot != "Hat" and near != slot):
			continue
		var w: Worn = _worn[near]
		var hidden := hidden_by_hat(near)
		swing.hold(near, hidden or (room != null and not open))
		for i in w.meshes.size():
			w.meshes[i].visible = not hidden
			var mesh := w.full[i]
			if not hidden and near == "EarSide":
				if ear_room: mesh = ear_room.cut(mesh)
			elif not hidden and (near in HAIR_SLOTS or near in BEARD_SLOTS):
				if hat and near in HAIR_SLOTS and (near in TUCKED or ear_room) and (room == null or open and near in TUCKED): mesh = _hat.tuck(mesh)
				if room and not (open and near in BEARD_SLOTS): mesh = room.cut(mesh)      # only a closed helmet cuts beards
			w.meshes[i].mesh = mesh
		if near in HAIR_SLOTS or near in BEARD_SLOTS or near == "EarSide":
			_apply_shapes(near, false)
	_grow_hat()


# Fuller hair needs a bigger hat.
func _grow_hat() -> void:
	var hat := _worn_hat()
	if hat.is_empty():
		return
	var full := 0.0
	for slot: String in _worn:
		if slot in HAIR_SLOTS and not hidden_by_hat(slot):
			full = maxf(full, _shapes.get(slot + "VolumeUp", 0.0))
	var size: float = 1 + hat.get("grow", 0.0) * full
	var w: Worn = _worn.Hat
	_soft_old = true
	for i in w.meshes.size():
		w.meshes[i].mesh = w.full[i] if size <= 1 else SDHatFit.grow(w.full[i], _vector(hat.pivot), size)


static func _vector(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


# ---------------------------------------------------------------- pose and build

func _body_value(key: String) -> float:
	return get_body(key) + (BODY_SLIDERS[key] if male else 0.0)


func get_body(key: String) -> float:
	return _shapes.get(key, 0.0)


## -1 to 1, 0 is the usual build of the chosen sex. Keys: BODY_SLIDERS.
func set_body(key: String, value: float) -> void:
	_shapes[key] = clampf(value, -1, 1)
	_apply_body()


func clear_body() -> void:
	for key: String in BODY_SLIDERS:
		_shapes.erase(key)
	_apply_body()
	changed.emit()


func _muscle_value() -> float:
	return clampf(_body_value("Body_Muscle"), 0.0, 1.0)


func _current_build() -> Dictionary:
	var chest := maxf(_body_value("Body_Chest"), -1.2)      # flatter than this caves in
	return {
		"shoulders": _body_value("Body_Shoulders") * SHOULDER_STEP, "chest": chest * (0.32 if chest < 0 else 0.022),
		"waist": _body_value("Body_Waist") * 0.14, "hips": _body_value("Body_Hips") * 0.16,
		"muscle": _muscle_value(),
	}


func _apply_body() -> void:
	_apply_pose()
	var muscle := _muscle_value()
	if muscle > 0 and _muscle_tex == null: _muscle_tex = SDCatalog.texture("textures/body_muscle_shade.png")
	_shade(_torso_mat, _muscle_tex, muscle)
	if _torso == null:
		return
	var b := _current_build()
	_torso.apply(b)
	for w: Worn in _worn.values():
		if w.fitted:
			w.fitted.apply(b)


# Without strength there is no picture at all: merged characters then need no draw call of their own for it.
static func _shade(mat: ShaderMaterial, picture: Texture2D, strength: float) -> void:
	if mat:
		mat.set_shader_parameter("base_map", picture if strength > 0 else null)
		mat.set_shader_parameter("map_strength", strength if strength > 0 else 1.0)


# Always starts from the modelled T-pose, so it can be called any number of times.
func _apply_pose() -> void:
	if skeleton == null:
		return
	skeleton.reset_bone_poses()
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
	_bend_wings()
	_bend_tail()
	_update_held()
	_player.close_hands()
	_player.standing.clear()
	for n: String in ["Left_Foot", "Right_Foot"]:
		_player.standing[n] = skeleton.get_bone_pose_rotation(skeleton.find_bone(n))


# What the hands hold, how it lies there and which of its parts motions can move.
func _update_held() -> void:
	_player.held = {}
	_player.parts = {}
	for slot: String in ["HandLeft", "HandRight"]:
		if not _worn.has(slot):
			continue
		var w: Worn = _worn[slot]
		var module: Dictionary = catalog.modules(slot)[w.index]
		var places: Dictionary = catalog.data.get("item_parts", {}).get(module.id, {})
		_player.held[slot] = [module.id, w.lies, module.get("motions_of", "")]
		_player.parts[slot] = {}
		for i in w.meshes.size():
			if places.has(w.names[i]):
				var p: Array = places[w.names[i]]
				_player.parts[slot][w.names[i]] = [w.meshes[i].skin, Transform3D(Basis(Quaternion(p[3], p[4], p[5], p[6]).normalized()), Vector3(p[0], p[1], p[2]))]


## Whether that hand holds the item, or one that is held in the same way: one rifle is held like another.
func holds(slot: String, id: String) -> bool:
	return _player.holds(slot, id)


## The gear slot a mesh belongs to, "" for body, hair and clothes.
func gear_slot(m: MeshInstance3D) -> String:
	for slot in SDGear.SLOTS:
		if _worn.has(slot) and m in _worn[slot].meshes:
			return slot
	return ""


# Names of the bones a part brought along, in the order of the skeleton.
func _part_bones(slot: String) -> PackedStringArray:
	var list := PackedStringArray()
	if _worn.has(slot):
		for m: MeshInstance3D in _worn[slot].meshes:
			for i in m.skin.get_bind_count():
				var n := m.skin.get_bind_name(i)
				if skeleton.find_bone(n) >= _own_bones and n not in list:
					list.append(n)
	list.sort()
	return list


# Both wings swing to the front (-1) or the back (1), always mirrored. Further and they would meet or cut into the back.
func _bend_wings() -> void:
	_player.wing_joints.clear()
	var bones := _part_bones("Wing")
	var value: float = _shapes.get("Wing" + WING_SWING[1], 0.0)
	var degrees := value * (45.0 if value > 0 else 25.0)
	for n in bones:
		if n.ends_with("_Root"):
			_turn(n, Basis(Vector3.UP, deg_to_rad(degrees if n.begins_with("Left") else -degrees)), Vector3.ZERO)
	for n in bones:
		# The beat runs from the root to the tip: outer joints move less and later.
		var part := 0 if n.ends_with("_Root") else 1 if n.ends_with("_Middle") else 2 if n.ends_with("_Tip") else -1
		if part < 0:
			continue
		var b := skeleton.find_bone(n)
		var axis := skeleton.get_bone_global_pose(skeleton.get_bone_parent(b)).basis.inverse() * (Vector3.BACK if n.begins_with("Left") else Vector3.FORWARD)
		_player.wing_joints.append([b, skeleton.get_bone_pose_rotation(b), axis.normalized(), 1.0 if part == 0 else 0.55, part * 0.8])


# The tail only moves up and down, never sideways.
func _bend_tail() -> void:
	var angle: float = _shapes.get("Tail" + TAIL_BENDS[0][1], 0.0)
	var curve: float = _shapes.get("Tail" + TAIL_BENDS[1][1], 0.0)
	var first := true
	for n in _part_bones("Tail"):
		var degrees := angle * (20.0 if angle > 0 else 30.0) if first else curve * (10.0 if curve > 0 else 15.0)
		_turn(n, Basis(Vector3.RIGHT, deg_to_rad(degrees)), Vector3.ZERO)
		first = false


# ---------------------------------------------------------------- motions

## The motion played now, "" while the character stands still.
func get_motion() -> String:
	return _player.current()


## Plays a motion of the catalog again and again; "" stops it.
func play_motion(id: String) -> void:
	_apply_pose()
	_player.play(id)
	changed.emit()


## Shows one moment of the motion played now, in seconds.
func show_motion_at(seconds: float) -> void:
	_player.show_at(seconds)


## Length of the motion played now in seconds.
func motion_length() -> float:
	return _player.length()


func _process(delta: float) -> void:
	_player.step(delta)
	if hair_swing:
		swing.step(delta)
	if vinyl and _body:
		_step_look()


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
	return slot + "/" + material if slot != "" and (material.begins_with("Cloth") or material.begins_with("Gear") or slot == "Hat") else material


func _set_up_materials(m: MeshInstance3D, slot: String) -> void:
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in m.mesh.get_surface_count():
		var src := m.mesh.surface_get_material(i) as BaseMaterial3D
		var name := src.resource_name if src else "Default"
		var c := src.albedo_color if src else Color.WHITE
		c.a = 1.0
		var clear := name.begins_with("Blush") or name == "WingMembrane" or name == "HatVisor"
		var unlit := clear or _is_iris(name) or name in ["Sclera", "EyeBrowAndlash", "EyeBrow", "EyelidLine"] or name.begins_with("Mouth") or name.begins_with("GearGlow")
		if _is_iris(name): c = Color.WHITE
		if name.begins_with("Blush"): c.a = 0.62
		if name == "WingMembrane": c.a = 0.6
		if name == "HatVisor": c.a = 0.17
		var mat := ShaderMaterial.new()
		mat.resource_name = name
		if _is_iris(name):
			mat.render_priority = -1      # under the blush and the glass of a helmet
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
		t.surface = 3 if clear else 2 if _is_iris(name) else 1 if name == "Sclera" else 0
		t.kind = SDVinylLook.kind_of(name, worn_id(slot) if slot != "" else "")
		_dress(t)
		_tinted.append(t)


static func is_clear(m: ShaderMaterial) -> bool:
	return m.shader == TOON[3] or m.shader == VINYL[3]


func _dress(t: Tinted) -> void:
	t.material.shader = (VINYL if vinyl else TOON)[t.surface]
	if vinyl: t.material.set_shader_parameter("made_of", float(t.kind))
	_soft_old = true


## Works out anew what hair, hat and chin throw their shade on. Happens by itself while the character is processed; null in the toon look.
func refresh_look(wait := true) -> SDVinylLook:
	if not vinyl or not _body:
		return null
	if _soft == null:
		_soft = SDVinylLook.new()
	if _soft_old:
		_soft_old = false
		var head := []
		var around := []
		var eyes := []
		for m: MeshInstance3D in _body.find_children("Head_Base", "MeshInstance3D", true, false):
			head.append_array(SDVinylLook.shape_of(m))
		for slot: String in _worn:
			if slot in HAIR_SLOTS or slot == "Hat":
				for m: MeshInstance3D in _worn[slot].meshes:
					if m.visible: around.append_array(SDVinylLook.shape_of(m))
		if _worn.has("Eyes"):
			eyes = SDVinylLook.shape_of(_worn.Eyes.meshes[0], SDVinylLook.LASH)
		_soft.start(head, around, eyes)
	if wait:
		_soft.finish()
		_hand_shade()
	return _soft


# Hats and hair ties would lie in the shade they throw themselves.
func _takes_shade(t: Tinted) -> bool:
	return not t.channel.begins_with("Hat/") and t.channel != "HairTie"


func _hand_shade() -> void:
	_soft_box = SDVinylLook.box_of(skeleton)
	for t in _tinted:
		var on := _takes_shade(t)
		t.material.set_shader_parameter("contact", 1.0 if on else 0.0)
		if on:
			t.material.set_shader_parameter("contact_map", _soft.volume)
			t.material.set_shader_parameter("head_box", Projection(_soft_box))


func _step_look() -> void:
	if _soft_old and (_soft == null or not _soft.busy()):
		refresh_look(false)
	if _soft.poll():
		_hand_shade()
	elif _soft.volume:
		var now := SDVinylLook.box_of(skeleton)      # moves with the head
		if not now.is_equal_approx(_soft_box):
			_soft_box = now
			for t in _tinted:
				if _takes_shade(t): t.material.set_shader_parameter("head_box", Projection(now))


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


## -1 = the usual pupil of the eyes.
func set_pupil(index: int) -> void:
	pupil = clampi(index, -1, catalog.data.pupils.size() - 1)
	_apply_colors()
	changed.emit()


func _iris_picture(material: String, pupil_index: int) -> Texture2D:
	if pupil_index >= 0:
		return SDCatalog.texture(catalog.data.pupils[pupil_index].textures[iris])
	return SDCatalog.texture(catalog.data.irises[iris].texture if material == IRIS else catalog.data.textures[material])


## The iris as it looks on the eyes worn now with pupil number index.
func iris_picture(index: int) -> Texture2D:
	for c in channels_of("Eyes"):
		if _is_iris(c):
			return _iris_picture(c, index)
	return _iris_picture(IRIS, index)


## Yandere and menhera eyes have their own iris picture unless another pupil is chosen.
func can_change_iris() -> bool:
	return pupil >= 0 or IRIS in channels_of("Eyes")


func has_custom_color(channel: String) -> bool:
	return _colors.has(channel)


## What an outfit colour is on the piece worn now, "" for every other colour.
func outfit_color_name(channel: String) -> String:
	if "/" not in channel:
		return ""
	var slot := channel.get_slice("/", 0)
	var material := channel.get_slice("/", 1)
	var i := get_equipped(slot)
	return material if i < 0 else catalog.modules(slot)[i].get("color_names", {}).get(material, material)


func _resolve(t: Tinted) -> Color:
	var c := t.original
	if _colors.has(t.channel):
		c = _colors[t.channel]
	elif t.channel in BEARD_SLOTS and _colors.has(HAIR):
		c = _colors[HAIR]
	# Parts modelled in the skin or hair colour (horn roots, animal fur) follow it.
	elif _colors.has(SKIN) and _same(t.original, SKIN):
		c = _colors[SKIN]
	elif not t.channel.contains("/") and _colors.has(HAIR) and _same(t.original, HAIR):    # not gold on hats, clothes and gear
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
		if _is_iris(t.channel):
			t.material.set_shader_parameter("base_map", _iris_picture(t.channel, pupil))


static func _is_iris(material: String) -> bool:
	return material == IRIS or material.begins_with("Eye_")


# ---------------------------------------------------------------- sliders and expressions

## Sliders of the part worn in a slot: [label, key, ...]. The label is a key of SDWords.
func sliders_of(slot: String) -> Array:
	var list := []
	if slot == "HairTie" or not _worn.has(slot) or _worn[slot].meshes.is_empty():
		return list      # ties follow the hair
	if slot == "Eyes": list.append_array(GAZE + EYE_WARPS)
	if slot == "EyeBrow": list.append_array(BROW_WARPS)
	if slot == "Tail" and not _part_bones("Tail").is_empty(): list.append_array(TAIL_BENDS)
	if slot == "Wing" and not _part_bones("Wing").is_empty(): list.append(WING_SWING)
	if slot in SDGear.SLOTS: list.append_array(SDGear.SLIDERS)
	for p: Array in SHAPE_PAIRS:
		if _worn[slot].meshes.any(func(m: MeshInstance3D) -> bool: return m.find_blend_shape_by_name(p[1]) >= 0):
			list.append(p)
	return list


func get_shape(slot: String, key: String) -> float:
	return _shapes.get(slot + key, 0.0)


## -1 to 1, 0 is the modelled shape. The key is the second entry of a slider.
func set_shape(slot: String, key: String, value: float) -> void:
	_shapes[slot + key] = clampf(value, -1, 1)
	_apply_shapes(slot, not key.begins_with("Gaze_"))
	if slot in HAIR_SLOTS and key == "VolumeUp":
		_grow_hat()


## Moves the irises: x from -1 (to the right of the character) to 1 (to its left), y from -1 (down) to 1 (up). Can be called every frame.
func look(to: Vector2) -> void:
	set_shape("Eyes", "Gaze_X", to.x)
	set_shape("Eyes", "Gaze_Y", to.y)


func get_look() -> Vector2:
	return Vector2(get_shape("Eyes", "Gaze_X"), get_shape("Eyes", "Gaze_Y"))


func clear_shapes(slot: String) -> void:
	for p: Array in sliders_of(slot):
		_shapes.erase(slot + p[1])
	_apply_shapes(slot)
	if slot in HAIR_SLOTS:
		_grow_hat()
	changed.emit()


func set_expression(shape: String) -> void:
	expression = shape
	for slot: String in ["Eyes", "EyeBrow", "Mouth"]:
		_apply_shapes(slot, false)
	changed.emit()


func _apply_shapes(slot: String, reshape := true) -> void:
	if slot == "HairTail":
		_apply_shapes("HairTie", reshape)
	if reshape and slot in ["Eyes", "EyeBrow"]:
		_apply_warp(slot)
	if reshape and slot in ["Wing", "Tail"]:
		_apply_pose()
	if not _worn.has(slot):
		return
	if reshape and slot in SDGear.SLOTS:
		var lies := SDGear.place(skeleton, slot, catalog.modules(slot)[_worn[slot].index], func(key: String) -> float: return get_shape(slot, key))
		for m: MeshInstance3D in _worn[slot].meshes:
			m.skin.set_bind_pose(0, lies)
		_worn[slot].lies = lies
		_update_held()
	for m: MeshInstance3D in _worn[slot].meshes:
		for p: Array in SHAPE_PAIRS:
			var v := get_shape("HairTail" if slot == "HairTie" else slot, p[1])
			_set_weight(m, p[1], maxf(0, v))
			_set_weight(m, p[2], maxf(0, -v))
		for x in EXPRESSIONS:
			if x != "":
				_set_weight(m, x, 1.0 if x == expression else 0.0)
		if slot == "Eyes":
			SDIris.look(m, get_look(), maxf(0, get_shape("Eyes", "Gaze_Apart")))
	if reshape: _soft_old = true


static func _set_weight(m: MeshInstance3D, shape: String, value: float) -> void:
	var i := m.find_blend_shape_by_name(shape)
	if i >= 0:
		m.set_blend_shape_value(i, value)


func _apply_warp(slot: String) -> void:
	if not _worn.has(slot) or _worn[slot].meshes.is_empty():
		return
	var w: Worn = _worn[slot]
	var brow := slot == "EyeBrow"
	var any := false
	for p: Array in (BROW_WARPS if brow else EYE_WARPS):
		any = any or get_shape(slot, p[1]) != 0
	var iris_part := -1
	var white := -1
	for i in w.full[0].get_surface_count():
		var n := w.full[0].surface_get_material(i).resource_name
		if _is_iris(n): iris_part = i
		elif n == "Sclera": white = i
	var whole := iris_part >= 0 and white >= 0 and not _cut_irises
	if whole and w.eyes.is_empty():
		w.eyes.append(SDIris.whole(w.full[0], iris_part, _head))
		var d := SDMeshData.read(w.eyes[0])
		SDIris.add_looks(d, iris_part, _head)
		w.eyes.append(d.write())
	if not any:
		w.meshes[0].mesh = w.eyes[1] if whole else w.full[0]
		return
	if w.warp == null or w.warp.is_whole() != whole:
		w.warp = SDFaceWarp.new(w.eyes[0] if whole else w.full[0], _head, brow, iris_part, white, whole)
	var up := get_shape(slot, "Warp_Up")
	w.meshes[0].mesh = w.warp.create({
		"up": up * (0.02 if not brow else 0.035 if up > 0 else 0.015),
		"spacing": get_shape(slot, "Warp_Spacing") * (0.025 if brow else 0.02),
		"angle": get_shape(slot, "Warp_Angle") * (30.0 if brow else 15.0),
		"lid": tan(deg_to_rad(get_shape(slot, "Warp_Lid") * 17)),
		"length": pow(1.7 if brow else 1.25, get_shape(slot, "Warp_Length")),
		"thickness": pow(3.0 if brow else 1.3, get_shape(slot, "Warp_Thickness")),
		"arch": 1 + get_shape(slot, "Warp_Arch") * 2,
	})


# ---------------------------------------------------------------- saving

## Everything chosen for this character. The Unity version writes and reads the same format.
func to_preset() -> Dictionary:
	var p := {"modules": [], "colors": [], "shapes": [], "iris": catalog.data.irises[iris].label,
		"pupil": "" if pupil < 0 else catalog.data.pupils[pupil].id, "expression": expression, "neck": neck, "armsDown": arms_down, "male": male}
	for slot: String in catalog.slots:
		p.modules.append({"slot": slot, "module": worn_id(slot)})
	for c: String in _colors:
		p.colors.append({"channel": c, "color": _colors[c].to_html(false).to_upper()})
	for k: String in _shapes:
		p.shapes.append({"key": k, "value": _shapes[k]})
	return p


## Parts that do not exist here fall back to the default of their slot.
func apply_preset(p: Dictionary) -> void:
	_colors.clear(); _shapes.clear()
	for c: Dictionary in p.get("colors", []):
		if Color.html_is_valid(c.color):
			_colors[c.channel] = Color.html(c.color)
	for s: Dictionary in p.get("shapes", []):
		_shapes[s.key] = clampf(s.value, -1, 1)
	iris = maxi(0, catalog.data.irises.find_custom(func(x: Dictionary) -> bool: return x.label == p.get("iris", "")))
	pupil = catalog.data.pupils.find_custom(func(x: Dictionary) -> bool: return x.id == p.get("pupil", ""))
	expression = p.get("expression", "")
	var worn := {}
	for m: Dictionary in p.get("modules", []):
		worn[m.slot] = m.module
	if not worn.has("EyeBrow") and worn.get("Eyes", "") != "":
		# Files saved while eyebrows were still part of the eyes.
		worn.EyeBrow = worn.Eyes.replace("Eyes_", "Brows_")
		if _colors.has("EyeBrowAndlash"):
			_colors.EyeBrow = _colors.EyeBrowAndlash
	neck = p.get("neck", 0.5); arms_down = p.get("armsDown", 0.8)
	male = p.get("male", false)
	for slot: String in catalog.slots:
		var i := catalog.default_for(slot, male)
		if worn.has(slot):
			i = catalog.find(slot, worn[slot])
			if i < 0 and worn[slot] != "":
				push_warning("No such part: " + worn[slot])
				i = catalog.default_for(slot, male)
		_attach(slot, i)
	_apply_body()
	_apply_colors()
	changed.emit()


## Another face and hairstyle; clothes and gear stay.
func randomize_look() -> void:
	for slot: String in catalog.slots:
		var count := catalog.modules(slot).size()
		if count == 0 or slot in ["HairBase", "Hat"] or slot in GARMENTS or slot in SDGear.SLOTS:
			continue
		if slot in BEARD_SLOTS and not male:
			_attach(slot, -1)      # still there to choose by hand
			continue
		var none: bool = catalog.slots[slot].optional and slot not in ["EarSide", "EyeBrow", "HairTie"] and randf() < 0.5
		_attach(slot, -1 if none else randi() % count)
	iris = randi() % catalog.data.irises.size()
	_colors[HAIR] = Color.from_hsv(randf(), randf_range(0.15, 0.7), randf_range(0.45, 1))
	_apply_colors()
	changed.emit()


## Triangles drawn now; skin hidden by clothes does not count.
func triangle_count() -> int:
	var corners := 0
	for m: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		if not m.visible:
			continue
		for s in m.mesh.get_surface_count():
			corners += (m.mesh as ArrayMesh).surface_get_array_index_len(s)
	return corners / 3


## Draw calls this character takes now. SDMerger.merge() makes a copy that takes far fewer.
func draw_count() -> int:
	return SDMerger.draw_count(skeleton)
