class_name SDMotionPlayer
extends RefCounted
## Moves the bones of a character: motions of the catalog, hands closed around gear, beating wings.
## Used by SDCharacter and SDMergedCharacter.

const MOTIONS := "res://addons/sd_character_builder/animations/motions.res"
const BREATH := 0.5               # seconds between two turns of a motion that does not loop

var skeleton: Skeleton3D
var own_bones := 0                # bones of the body itself, wings and tails come after them
var standing := {}                # bone -> how it is turned in the standing pose, for bones a motion has to start from
var wing_joints: Array = []       # [bone, turn at rest, axis, share, delay]
var held := {}                    # HandLeft, HandRight -> [id of the item, how it lies on its bone]

var _motion := {}
var _clip: Animation
var _tracks: Array = []
var _time := 0.0
var _beat := 0.0


## The motion played now, "" = none.
func current() -> String:
	return _motion.get("id", "")


func length() -> float:
	return _clip.length if _clip else 0.0


## Starts a motion of the catalog; the skeleton has to be in the standing pose. "" stops it.
func play(id: String) -> void:
	_motion = {}; _clip = null; _tracks.clear(); _time = 0
	for m: Dictionary in SDCatalog.shared().data.motions:
		if m.id == id:
			_motion = m
			_clip = (load(MOTIONS) as AnimationLibrary).get_animation(id)
	if _clip:
		for t in _clip.get_track_count():
			var n := _clip.track_get_path(t).get_concatenated_subnames()
			var b := skeleton.find_bone(n)
			_tracks.append([t, b, _clip.track_get_type(t) == Animation.TYPE_POSITION_3D, skeleton.get_bone_rest(b).basis.get_rotation_quaternion().inverse(), n])
		show_at(0)
	elif id != "":
		push_warning("No such motion: " + id)


func show_at(seconds: float) -> void:
	_time = seconds
	_show()


func step(delta: float) -> void:
	if _clip == null:
		return
	_time += delta
	_beat += delta / maxf(0.1, _motion.flap_time)
	if _clip.loop_mode != Animation.LOOP_NONE:
		_time = fmod(_time, _clip.length)
	elif _time > _clip.length + BREATH:
		_time = 0      # motions that do not loop start again after a short rest
	_show()


func close_hands() -> void:
	for slot: String in held:
		SDGear.grip(skeleton, slot)


func _show() -> void:
	if _clip == null:
		return
	var at := minf(_time, _clip.length)
	for t: Array in _tracks:
		if t[2]:
			skeleton.set_bone_pose_position(t[1], _clip.position_track_interpolate(t[0], at))
		else:
			var q := _clip.rotation_track_interpolate(t[0], at)
			if standing.has(t[4]):
				q = q * t[3] * standing[t[4]]      # heels and turned out ankles stay
			skeleton.set_bone_pose_rotation(t[1], q)
	var hand: String = _motion.hand
	var other := "HandLeft" if hand == "HandRight" else "HandRight"
	var flipped := not _holds(hand) and _holds(other)      # held in the other hand, the motion is mirrored
	if flipped:
		SDGear.mirror(skeleton, own_bones)
		hand = other
		other = _motion.hand
	close_hands()
	if _motion.has("support_move") and _holds(hand) and not held.has(other):
		var gun: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(SDGear.bone_of(hand))) * held[hand][1]
		SDGear.support(skeleton, gun, _motion, other, flipped)
	for j: Array in wing_joints:
		skeleton.set_bone_pose_rotation(j[0], Quaternion(j[2], sin(_beat * TAU - j[4]) * deg_to_rad(_motion.flap_angle) * j[3]) * j[1])


# The hand holds the item this motion is made for.
func _holds(hand: String) -> bool:
	return _motion.item != "" and held.has(hand) and held[hand][0] == _motion.item
