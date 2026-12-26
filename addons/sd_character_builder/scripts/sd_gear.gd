class_name SDGear
extends RefCounted
## Holds a weapon, bag or other item on a hand, the back or the waist and moves it there.
## Items are plain meshes: the origin is the point that is held, Y up and Z to the front.
## How it lies in the slot by itself is set per part in the catalog: gear_move and gear_turn.

const SLOTS: PackedStringArray = ["HandLeft", "HandRight", "Back", "Waist"]
const SLIDERS := [["좌우 위치", "Gear_X"], ["위아래 위치", "Gear_Y"], ["앞뒤 위치", "Gear_Z"], ["앞뒤 기울기", "Gear_Tilt"], ["좌우 기울기", "Gear_Roll"], ["돌리기", "Gear_Turn"], ["크기", "Gear_Size"]]
## Points of the modelled pose in metres: both palms, the middle of the back and the left hip.
const PLACES := {"HandLeft": ["Left_Hand", Vector3(0.348, 0.588, 0.03)], "HandRight": ["Right_Hand", Vector3(-0.348, 0.588, 0.03)],
	"Back": ["Chest", Vector3(0, 0.53, -0.02)], "Waist": ["Hips", Vector3(0.14, 0.42, 0.05)]}
const REACH := 0.15            # metres at the end of the sliders
const LARGEST := 2.5           # times the size at the end of the slider
# Degrees for the first, middle and last joint.
const FINGER := [70.0, 85.0, 45.0]
const THUMB := [35.0, 30.0, 30.0]


static func bone_of(slot: String) -> String:
	return PLACES[slot][0]


## Where the item lies as seen from its bone. Every slider value runs from -1 to 1.
static func place(skeleton: Skeleton3D, slot: String, module: Dictionary, value: Callable) -> Transform3D:
	# Directions count for hanging arms: up stays up when the hand is down.
	var hang := deg_to_rad(SDCharacter.MAX_ARM_ANGLE) * (1 if slot == "HandLeft" else -1 if slot == "HandRight" else 0)
	var frame := Transform3D(Basis(Vector3.BACK, hang), PLACES[slot][1])
	var m: Array = module.gear_move
	var t: Array = module.gear_turn
	var move := Vector3(m[0], m[1], m[2]) + Vector3(value.call("Gear_X"), value.call("Gear_Y"), value.call("Gear_Z")) * REACH
	var turn := Basis.from_euler(Vector3(value.call("Gear_Tilt"), -value.call("Gear_Turn"), -value.call("Gear_Roll")) * PI) * Basis.from_euler(Vector3(t[0], t[1], t[2]) * PI / 180)
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone_of(slot))).affine_inverse() * frame * Transform3D(turn.scaled(Vector3.ONE * pow(LARGEST, value.call("Gear_Size"))), move)


## The middle of the palm as seen from the hand bone.
static func palm(skeleton: Skeleton3D, slot: String) -> Vector3:
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone_of(slot))).affine_inverse() * PLACES[slot][1]


## Closes the hand around the item. The palms face down in the modelled pose: fingers close downward, the thumb folds down across them.
static func grip(skeleton: Skeleton3D, slot: String) -> void:
	var side := "Left_" if slot == "HandLeft" else "Right_"
	var s := 1.0 if slot == "HandLeft" else -1.0
	for b in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(b)
		var part := 0 if n.ends_with("Proximal") else 1 if n.ends_with("Intermediate") else 2 if n.ends_with("Distal") else -1
		if part < 0 or not n.begins_with(side):
			continue
		var thumb := "Thumb" in n
		var axis := Vector3(1, 0.5 * s, -0.3 * s).normalized() if thumb else Vector3(0, 0, -s)
		axis = (skeleton.get_bone_global_rest(b).basis.orthonormalized().inverse() * axis).normalized()
		skeleton.set_bone_pose_rotation(b, skeleton.get_bone_rest(b).basis.get_rotation_quaternion() * Quaternion(axis, deg_to_rad((THUMB if thumb else FINGER)[part])))


## Swaps left and right of the pose shown now; the first bones belong to the body.
static func mirror(skeleton: Skeleton3D, bones: int) -> void:
	var turned: Array[Basis] = []
	for b in bones:
		turned.append(skeleton.get_bone_global_pose(b).basis.orthonormalized() * skeleton.get_bone_global_rest(b).basis.orthonormalized().inverse())
	var hips := skeleton.find_bone("Hips")
	var p := skeleton.get_bone_global_pose(hips).origin
	for b in bones:      # parents come before their children
		var n := skeleton.get_bone_name(b)
		var other := skeleton.find_bone(n.replace("Left_", "Right_") if n.begins_with("Left_") else n.replace("Right_", "Left_"))
		var q := flip(turned[other if other >= 0 else b].get_rotation_quaternion())
		turn(skeleton, b, Basis(q) * skeleton.get_bone_global_rest(b).basis.orthonormalized())
	var up := skeleton.get_bone_parent(hips)
	p.x = -p.x
	skeleton.set_bone_pose_position(hips, p if up < 0 else skeleton.get_bone_global_pose(up).affine_inverse() * p)


static func flip(q: Quaternion) -> Quaternion:
	return Quaternion(q.x, -q.y, -q.z, q.w)


## Gives a bone a direction in the space of the skeleton.
static func turn(skeleton: Skeleton3D, bone: int, basis: Basis) -> void:
	var up := skeleton.get_bone_parent(bone)
	var over := Basis.IDENTITY if up < 0 else skeleton.get_bone_global_pose(up).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(bone, (over.inverse() * basis).get_rotation_quaternion())


## Two-handed motions: the free hand follows the gun, wherever the sliders put it and however large it is.
static func support(skeleton: Skeleton3D, gun: Transform3D, motion: Dictionary, free: String, flipped: bool) -> void:
	var side := "Left_" if free == "HandLeft" else "Right_"
	var hand := skeleton.find_bone(side + "Hand")
	var m: Array = motion.support_move
	var t: Array = motion.support_turn
	var move := Vector3(-m[0] if flipped else m[0], m[1], m[2])
	var lie := Basis.from_euler(Vector3(t[0], t[1], t[2]) * PI / 180).get_rotation_quaternion()
	if flipped:
		lie = flip(lie)
	var way := gun.basis.orthonormalized() * Basis(lie) * skeleton.get_bone_global_rest(hand).basis.orthonormalized()
	reach(skeleton, skeleton.find_bone(side + "UpperArm"), skeleton.find_bone(side + "LowerArm"), hand, gun * move - way * palm(skeleton, free))
	turn(skeleton, hand, way)


## Bends an arm so that the wrist reaches the target; the elbow stays on its side.
static func reach(skeleton: Skeleton3D, upper: int, lower: int, hand: int, target: Vector3) -> void:
	var from := skeleton.get_bone_global_pose(upper).origin
	var joint := skeleton.get_bone_global_pose(lower).origin
	var elbow := joint - from
	var way := target - from
	var a := elbow.length()
	var b := (skeleton.get_bone_global_pose(hand).origin - joint).length()
	var d := clampf(way.length(), absf(a - b) + 0.001, (a + b) * 0.999)
	way = way.normalized()
	var side := elbow.slide(way).normalized()
	var along := (a * a + d * d - b * b) / (2 * d)
	var bend := way * along + side * sqrt(maxf(0, a * a - along * along))
	turn(skeleton, upper, Basis(Quaternion(elbow.normalized(), bend.normalized())) * skeleton.get_bone_global_pose(upper).basis.orthonormalized())
	joint = skeleton.get_bone_global_pose(lower).origin
	var now := (skeleton.get_bone_global_pose(hand).origin - joint).normalized()
	turn(skeleton, lower, Basis(Quaternion(now, (from + way * d - joint).normalized())) * skeleton.get_bone_global_pose(lower).basis.orthonormalized())
