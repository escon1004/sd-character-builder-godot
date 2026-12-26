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
const BODY_SLIDERS := {"Body_Shoulders": 0.6, "Body_Chest": -0.8, "Body_Waist": 0.6, "Body_Hips": -0.7, "Body_Ankles": 0.7}
## Sliders made of two opposite blend shapes: label, shape above 0, shape below 0.
const SHAPE_PAIRS := [
	["길이", "Ear_Longer", "Ear_Shorter"], ["위아래 각도", "Ear_Up", "Ear_Down"], ["뒤로 젖힘", "Ear_Back", "Ear_Forward"],
	["간격", "SpacingWide", "SpacingNarrow"], ["높이", "HeightUp", "HeightDown"], ["앞뒤", "DepthBack", "DepthFront"],
	["두께", "ThicknessUp", "ThicknessDown"], ["최대 두께", "MaxThicknessUp", "MaxThicknessDown"],
	["길이", "LengthUp", "LengthDown"], ["풍성함", "VolumeUp", "VolumeDown"],
]
## Done by moving the part along the skin of the face, see SDFaceWarp.
const EYE_WARPS := [["위아래", "Warp_Up"], ["좌우 간격", "Warp_Spacing"], ["눈 전체 각도", "Warp_Angle"], ["윗속눈썹 각도", "Warp_Lid"], ["너비", "Warp_Length"], ["세로 크기", "Warp_Thickness"]]
const BROW_WARPS := [["위아래", "Warp_Up"], ["좌우 간격", "Warp_Spacing"], ["각도", "Warp_Angle"], ["길이", "Warp_Length"], ["굵기", "Warp_Thickness"], ["휘어짐", "Warp_Arch"]]
## Done by turning bones.
const TAIL_BENDS := [["위아래 각도", "Bend_Angle"], ["위아래 휘어짐", "Bend_Curve"]]
const WING_SWING := ["앞뒤 각도", "Wing_Angle"]
const HAIR_SLOTS: PackedStringArray = ["HairBase", "HairFront", "HairSide", "HairBack", "HairTail", "HairTie", "HairExtra"]
const TUCKED: PackedStringArray = ["HairBase", "HairFront", "HairSide", "HairBack"]
const NEAR_HAT: PackedStringArray = ["HairBase", "HairFront", "HairSide", "HairBack", "HairTail", "HairTie", "HairExtra", "Horn", "EarSide", "EarTop"]
const MOTIONS := "res://addons/sd_character_builder/animations/motions.res"
const BREATH := 0.5               # seconds between two turns of a motion that does not loop
const MAX_ARM_ANGLE := 78.0
const MAX_NECK := 0.07
const SHOULDER_STEP := 0.009      # skin and joint each move this far


class Worn:
	var index := -1
	var meshes: Array[MeshInstance3D] = []
	var fitted: SDBodyShape      # clothes that follow the build of the body
	var full: Array[ArrayMesh] = []      # as in the file, before a hat or a slider changed them
	var warp: SDFaceWarp


class Tinted:
	var mesh: MeshInstance3D
	var material: ShaderMaterial
	var channel: String
	var original: Color


## A character saved in the customizer. It is put on when the scene starts.
@export_file("*.json") var preset := ""
## Joins the parts once the character stands: about 3 draw calls instead of about 25. For characters whose look stays the same, see merge().
@export var merge_on_start := false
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
var pupil := -1            ## -1 = the usual one of the eyes
var expression := ""

var _body: Node3D
var _torso: SDBodyShape
var _torso_numbers: PackedInt32Array
var _worn := {}            # slot -> Worn
var _colors := {}          # channel -> Color
var _shapes := {}          # key -> float
var _tinted: Array[Tinted] = []
var _body_colors := {}
var _head: SDFaceWarp.HeadSurface
var _hat: SDHatFit
var _own_bones := 0        # bones of the body itself, wings and tails come after them
var _standing := {}        # bone -> how it is turned in the standing pose, for bones a motion has to start from
var _wing_joints: Array = []
var _motion := {}
var _clip: Animation
var _tracks: Array = []
var _time := 0.0
var _beat := 0.0
var _merged: Array[MeshInstance3D] = []
var _parts_off: Array[MeshInstance3D] = []      # what the merged meshes stand for
static var _toon: Shader = preload("res://addons/sd_character_builder/shaders/sd_toon.gdshader")
static var _toon_clear: Shader = preload("res://addons/sd_character_builder/shaders/sd_toon_clear.gdshader")


func _ready() -> void:
	build()
	if preset != "":
		var p := SDPreset.read(preset)
		if p.is_empty():
			push_warning("Cannot read the character " + preset)
		else:
			apply_preset(p)
	if merge_on_start:
		merge()


func build() -> void:
	unmerge()
	if _body:
		_body.free()
	_worn.clear(); _tinted.clear(); _body_colors.clear()
	_body = SDCatalog.model(catalog.data.body).instantiate()
	add_child(_body)
	skeleton = _body.find_children("*", "Skeleton3D", true, false)[0]
	_own_bones = skeleton.get_bone_count()
	for m: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		if m.name == "RoundBody":
			_torso = SDBodyShape.new(m.mesh)
			_torso_numbers = _torso.point_numbers()
			m.mesh = _torso.mesh
			_torso.apply(_current_build())
		elif m.name == "Head_Base":
			_head = SDFaceWarp.HeadSurface.new(m.mesh)
		_set_up_materials(m, "")
	for t in _tinted:
		_body_colors[t.channel] = t.original
	reset_all()


## Default parts, original colours, neutral face. Male or female stays as chosen.
func reset_all() -> void:
	unmerge()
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
	unmerge()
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
		m.name = slot
		m.skeleton = NodePath("..")
		if slot in SDGear.SLOTS:      # hangs on one bone, _place_gear says how
			m.skin = Skin.new()
			m.skin.add_named_bind(SDGear.bone_of(slot), Transform3D.IDENTITY)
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
	source.free()


func _detach(slot: String) -> void:
	if not _worn.has(slot):
		return
	var w: Worn = _worn[slot]
	_worn.erase(slot)
	var gone := _tinted.filter(func(t: Tinted) -> bool: return t.mesh in w.meshes)
	_tinted = _tinted.filter(func(t: Tinted) -> bool: return t.mesh not in w.meshes)
	for m in w.meshes:
		m.mesh = null      # first the mesh, then its materials: the other way round the renderer looks for materials that are gone
		skeleton.remove_child(m)
		m.queue_free()
	gone.clear()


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
	if hat.get("room", {}).get("side", 0.0) > 0:
		room = SDHairRoom.new(hat.room)      # a closed helmet cuts all hair to its room, other hats tuck the loose hair in
	elif hat and _hat == null:
		_hat = SDHatFit.new(_worn.Hat.full[0], Vector4(hat.hair_above[0], hat.hair_above[1], hat.hair_above[2], hat.hair_above[3]), _vector(hat.pivot))
	for near: String in _worn:
		if near not in NEAR_HAT or (slot != "Hat" and near != slot):
			continue
		var w: Worn = _worn[near]
		var hidden := hidden_by_hat(near)
		for i in w.meshes.size():
			w.meshes[i].visible = not hidden
			if near in HAIR_SLOTS:
				var mesh := w.full[i]
				if not hidden and room: mesh = room.cut(mesh)
				elif not hidden and hat and near in TUCKED: mesh = _hat.tuck(mesh)
				w.meshes[i].mesh = mesh
		if near in HAIR_SLOTS:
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
	unmerge()
	_shapes[key] = clampf(value, -1, 1)
	_apply_body()


func clear_body() -> void:
	for key: String in BODY_SLIDERS:
		_shapes.erase(key)
	_apply_body()
	changed.emit()


func _current_build() -> Dictionary:
	var chest := maxf(_body_value("Body_Chest"), -1.2)      # flatter than this caves in
	return {
		"shoulders": _body_value("Body_Shoulders") * SHOULDER_STEP, "chest": chest * (0.32 if chest < 0 else 0.022),
		"waist": _body_value("Body_Waist") * 0.14, "hips": _body_value("Body_Hips") * 0.16,
	}


func _apply_body() -> void:
	unmerge()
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
	_close_hands()
	_standing.clear()
	for n: String in ["Left_Foot", "Right_Foot"]:
		_standing[n] = skeleton.get_bone_pose_rotation(skeleton.find_bone(n))


func _close_hands() -> void:
	for slot: String in ["HandLeft", "HandRight"]:
		if _worn.has(slot):
			SDGear.grip(skeleton, slot)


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
	_wing_joints.clear()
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
		_wing_joints.append([b, skeleton.get_bone_pose_rotation(b), axis.normalized(), 1.0 if part == 0 else 0.55, part * 0.8])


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
	return _motion.get("id", "")


## Plays a motion of the catalog again and again; "" stops it.
func play_motion(id: String) -> void:
	_motion = {}; _clip = null; _tracks.clear(); _time = 0
	_apply_pose()
	for m: Dictionary in catalog.data.motions:
		if m.id == id:
			_motion = m
			_clip = (load(MOTIONS) as AnimationLibrary).get_animation(id)
	if _clip:
		for t in _clip.get_track_count():
			var n := _clip.track_get_path(t).get_concatenated_subnames()
			var b := skeleton.find_bone(n)
			_tracks.append([t, b, _clip.track_get_type(t) == Animation.TYPE_POSITION_3D, skeleton.get_bone_rest(b).basis.get_rotation_quaternion().inverse(), n])
		show_motion_at(0)
	elif id != "":
		push_warning("No such motion: " + id)
	changed.emit()


## Shows one moment of the motion played now, in seconds.
func show_motion_at(seconds: float) -> void:
	_time = seconds
	_show_motion()


func _process(delta: float) -> void:
	if _clip == null:
		return
	_time += delta
	_beat += delta / maxf(0.1, _motion.flap_time)
	if _clip.loop_mode != Animation.LOOP_NONE:
		_time = fmod(_time, _clip.length)
	elif _time > _clip.length + BREATH:
		_time = 0      # motions that do not loop start again after a short rest
	_show_motion()


func _show_motion() -> void:
	var at := minf(_time, _clip.length)
	for t: Array in _tracks:
		if t[2]:
			skeleton.set_bone_pose_position(t[1], _clip.position_track_interpolate(t[0], at))
		else:
			var q := _clip.rotation_track_interpolate(t[0], at)
			if _standing.has(t[4]):
				q = q * t[3] * _standing[t[4]]      # heels and turned out ankles stay
			skeleton.set_bone_pose_rotation(t[1], q)
	var hand: String = _motion.hand
	var other := "HandLeft" if hand == "HandRight" else "HandRight"
	var flipped := not _holds(hand) and _holds(other)      # held in the other hand, the motion is mirrored
	if flipped:
		SDGear.mirror(skeleton, _own_bones)
		hand = other
		other = _motion.hand
	_close_hands()
	if _motion.has("support_move") and _holds(hand) and not _worn.has(other):
		var gun: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(SDGear.bone_of(hand))) * _worn[hand].meshes[0].skin.get_bind_pose(0)
		SDGear.support(skeleton, gun, _motion, other, flipped)
	for j: Array in _wing_joints:
		skeleton.set_bone_pose_rotation(j[0], Quaternion(j[2], sin(_beat * TAU - j[4]) * deg_to_rad(_motion.flap_angle) * j[3]) * j[1])


# The hand holds the item this motion is made for.
func _holds(hand: String) -> bool:
	return _motion.item != "" and worn_id(hand) == _motion.item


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
	unmerge()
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
	if slot == "Eyes": list.append_array(EYE_WARPS)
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
	_apply_shapes(slot)
	if slot in HAIR_SLOTS and key == "VolumeUp":
		_grow_hat()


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
	_show_expression()
	changed.emit()


func _apply_shapes(slot: String, reshape := true) -> void:
	if reshape:
		unmerge()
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
	for m: MeshInstance3D in _worn[slot].meshes:
		for p: Array in SHAPE_PAIRS:
			var v := get_shape("HairTail" if slot == "HairTie" else slot, p[1])
			_set_weight(m, p[1], maxf(0, v))
			_set_weight(m, p[2], maxf(0, -v))
		for x in EXPRESSIONS:
			if x != "":
				_set_weight(m, x, 1.0 if x == expression else 0.0)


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
	if not any:
		w.meshes[0].mesh = w.full[0]
		return
	if w.warp == null:
		var iris_part := -1
		var white := -1
		for i in w.full[0].get_surface_count():
			var n := w.full[0].surface_get_material(i).resource_name
			if _is_iris(n): iris_part = i
			elif n == "Sclera": white = i
		w.warp = SDFaceWarp.new(w.full[0], _head, brow, iris_part, white)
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


# ---------------------------------------------------------------- merging

## Joins all parts into a few meshes, so that many characters can be on screen. Motions, expressions, neck and arms go on working.
## Any other change goes back to the parts by itself; merge again when it is done. Takes a moment, so do it while loading.
func merge() -> void:
	if is_merged() or skeleton == null:
		return
	for m: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		if m.visible and m.mesh and m.skin:
			_parts_off.append(m)
	_merged = SDMerger.merge(_parts_off, skeleton)
	for m in _parts_off:
		m.visible = false
		m.skeleton = NodePath()      # else the skeleton would go on moving them
	for m in _merged:
		skeleton.add_child(m)
		m.skeleton = NodePath("..")
	_show_expression()
	changed.emit()


## Back to the single parts.
func unmerge() -> void:
	if not is_merged():
		return
	for m in _merged:
		skeleton.remove_child(m)
		m.queue_free()
	_merged = []
	for m in _parts_off:
		m.skeleton = m.get_path_to(skeleton)
		m.visible = true
	_parts_off = []


func is_merged() -> bool:
	return not _merged.is_empty()


## Draw calls this character takes now.
func draw_count() -> int:
	var count := 0
	for m: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		if m.visible and m.mesh:
			count += m.mesh.get_surface_count()
	return count


func _show_expression() -> void:
	for m in _merged:
		for x in EXPRESSIONS:
			if x != "":
				_set_weight(m, x, 1.0 if x == expression else 0.0)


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
