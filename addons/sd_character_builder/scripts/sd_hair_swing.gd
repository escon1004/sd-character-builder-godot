class_name SDHairSwing
extends RefCounted
## Lets hair, beards, ears and tails swing after the movements of the body, after whatever motion plays. Used by SDCharacter and SDMergedCharacter.
## Standing upright and still, everything has exactly its modelled shape. Works like HairSwing of the Unity version.

const STEP := 1 / 90.0
const JUMP := 1.0      # longer ways in one frame are no movement but a new place
const AIR := 0.3       # the rest of the damping moves along with the body
## Head and trunk, which hair cannot enter: bone, middle in the standing character, radius.
const BALLS := [
	["Head", Vector3(0, 0.805, 0.033), 0.168], ["UpperChest", Vector3(0, 0.565, 0.035), 0.085],
	["Spine", Vector3(0, 0.475, 0.045), 0.085], ["Hips", Vector3(0, 0.40, 0.045), 0.10],
]


## Bones one after the other, the first one hangs on the body.
class Chain:
	var slot := ""
	var bones := PackedInt32Array()
	var parent := -1
	var tip := Vector3.ZERO      # end of the last bone, in its own space
	var spring := 0.0            # pull back to the modelled shape, 1/s²
	var damping := 0.0           # 0 = swings for ever, 1 = comes back without swinging
	var weight := 0.0            # how much it hangs down when the head tilts, 0 to 1
	var limit := 0.0             # how far each bone may turn, radians
	var down := Vector3.DOWN     # of the standing character, in the space of the bone it hangs on
	var room := PackedFloat32Array()      # for every bone end and ball: how near it may come

	var rest: Array[Quaternion] = []
	var shown: Array[Quaternion] = []
	var at := PackedVector3Array()
	var speed := PackedVector3Array()
	var place := Vector3.ZERO
	var facing := Quaternion.IDENTITY
	var running := false
	var still := false           # has no room to swing, for example inside a helmet


var skeleton: Skeleton3D: set = _set_skeleton
var chains: Array[Chain] = []
var _ball_bones := PackedInt32Array()
var _ball_centers := PackedVector3Array()      # in the space of the bone


func _set_skeleton(s: Skeleton3D) -> void:
	skeleton = s
	chains.clear(); _ball_bones.clear(); _ball_centers.clear()
	for b: Array in BALLS:
		var i := s.find_bone(b[0])
		_ball_bones.append(i)
		_ball_centers.append(s.get_bone_global_rest(i).affine_inverse() * b[1])


## feel = [spring, damping, weight, limit in degrees], thick = how much further away from the body the part has to stay, in metres. Chains on bones that swing already are left out: a ribbon follows its hair.
func add(slot: String, bones: PackedInt32Array, tip: Vector3, feel: Array, thick := 0.0) -> void:
	for c in chains:
		if bones[0] in c.bones:
			return
	var c := Chain.new()
	c.slot = slot; c.bones = bones; c.tip = tip
	c.spring = feel[0]; c.damping = feel[1]; c.weight = feel[2]; c.limit = deg_to_rad(feel[3])
	c.parent = skeleton.get_bone_parent(bones[0])
	c.down = skeleton.get_bone_global_rest(c.parent).basis.inverse() * Vector3.DOWN
	for i in bones.size():
		var end := skeleton.get_bone_global_rest(bones[i + 1]).origin if i + 1 < bones.size() else skeleton.get_bone_global_rest(bones[i]) * tip
		for b: Array in BALLS:
			c.room.append(minf(b[2] + thick, end.distance_to(b[1]) - 0.001))      # never pushes the modelled shape
	chains.append(c)


func remove(slot: String) -> void:
	chains = chains.filter(func(c: Chain) -> bool: return c.slot != slot)


## The same chains for another skeleton with the same bones.
func copy_to(other: SDHairSwing) -> void:
	for c in chains:
		var n := Chain.new()
		for key: String in ["slot", "bones", "parent", "tip", "spring", "damping", "weight", "limit", "down", "room", "still"]:
			n.set(key, c.get(key))
		other.chains.append(n)


## Back to the modelled shape, for example to be measured or saved.
func rest() -> void:
	for c in chains:
		_rest(c)


## Keeps a part from swinging as long as it has no room.
func hold(slot: String, still: bool) -> void:
	for c in chains:
		if c.slot == slot and c.still != still:
			c.still = still
			c.running = false
			_rest(c)


func _rest(c: Chain) -> void:
	for i in c.shown.size():
		if _same(skeleton.get_bone_pose_rotation(c.bones[i]), c.shown[i]):
			skeleton.set_bone_pose_rotation(c.bones[i], c.rest[i])
			c.shown[i] = c.rest[i]


## Hangs still at once, for example after the character was put somewhere else.
func settle() -> void:
	for c in chains:
		c.running = false


## One frame of swinging.
func step(delta: float) -> void:
	if delta <= 0 or chains.is_empty() or not skeleton.is_inside_tree():
		return
	var world := skeleton.global_transform
	var scale := maxf(1e-5, world.basis.y.length())
	var balls := PackedVector3Array()
	for b in _ball_bones.size():
		balls.append(world * (skeleton.get_bone_global_pose(_ball_bones[b]) * _ball_centers[b]))
	# First read all, then write: every change makes the skeleton work out its bones again.
	var known := {}
	for c in chains:
		if not c.still and not known.has(c.parent):
			known[c.parent] = world * skeleton.get_bone_global_pose(c.parent)
	for c in chains:
		if not c.still:
			_move(c, known[c.parent], minf(delta, 0.1), scale, balls)


func _move(c: Chain, on: Transform3D, time: float, scale: float, balls: PackedVector3Array) -> void:
	var n := c.bones.size()
	if c.rest.is_empty():
		for b in c.bones:
			c.rest.append(skeleton.get_bone_pose_rotation(b))
			c.shown.append(c.rest[-1])
		c.at.resize(n); c.speed.resize(n)
	var place := on.origin
	var facing := on.basis.get_rotation_quaternion()
	var start := skeleton.get_bone_pose_position(c.bones[0]) * scale
	var offset := PackedVector3Array()      # from bone to bone at rest, seen from the bone it hangs on
	var lengths := PackedFloat32Array()
	var turn: Array[Quaternion] = []
	var q := Quaternion.IDENTITY
	for i in n:
		# Somebody else turned the bone since the last frame, for example a slider: swing around that.
		var now := skeleton.get_bone_pose_rotation(c.bones[i])
		if not _same(now, c.shown[i]):
			c.rest[i] = now
		q = q * c.rest[i]
		turn.append(q)
		offset.append(q * (skeleton.get_bone_pose_position(c.bones[i + 1]) if i + 1 < n else c.tip) * scale)
		lengths.append(offset[i].length())
	if not c.running or place.distance_squared_to(c.place) > JUMP * JUMP * scale * scale:
		c.running = true; c.place = place; c.facing = facing
		var p := place + facing * start
		for i in n:
			p += facing * offset[i]
			c.at[i] = p
			c.speed[i] = Vector3.ZERO

	var steps := ceili(time / STEP)
	var h := time / steps
	var brake := 1 + 2 * c.damping * sqrt(c.spring) * h
	var along := (place - c.place) / time * (1 - AIR)
	var heavy := 9.81 * c.weight * scale
	var near := cos(c.limit)
	var far := sin(c.limit)
	var count := balls.size()
	var spins: Array[Quaternion] = []
	spins.resize(n)
	for s in range(1, steps + 1):
		var share := s / float(steps)
		var spin := c.facing.slerp(facing, share)
		var joint := c.place.lerp(place, share) + spin * start
		var pull := (Vector3.DOWN - spin * c.down) * heavy
		for i in n:
			var length := lengths[i]
			var aim := spin * offset[i] / length
			var old := c.at[i]
			var v := (c.speed[i] - along) / brake + along      # stays calm at any frame rate
			v += (c.spring * (joint + aim * length - old) + pull) * h
			var way := (old + v * h - joint).normalized()
			var dot := aim.dot(way)
			if dot < near:
				var side := way - aim * dot
				way = aim * near + side / maxf(1e-6, side.length()) * far
			for b in count:
				var room := c.room[i * count + b] * scale
				if room <= 0:
					continue
				var off := joint + way * length - balls[b]
				if off.length_squared() < room * room:
					way = (balls[b] + off.normalized() * room - joint).normalized()
			c.at[i] = joint + way * length
			c.speed[i] = (c.at[i] - old) / h
			spin = _between(aim, way) * spin
			spins[i] = spin
			joint = c.at[i]
	c.place = place; c.facing = facing
	var above := facing.inverse()
	for i in n:
		var r := spins[i] * turn[i]
		skeleton.set_bone_pose_rotation(c.bones[i], (above * r).normalized())
		c.shown[i] = skeleton.get_bone_pose_rotation(c.bones[i])
		above = r.inverse()


# Written out because ready-made ones jump at very small angles, which would keep hair trembling for ever.
static func _between(a: Vector3, b: Vector3) -> Quaternion:
	var w := 1 + a.dot(b)
	if w < 1e-4:
		return Quaternion.IDENTITY
	var side := a.cross(b)
	return Quaternion(side.x, side.y, side.z, w).normalized()


static func _same(a: Quaternion, b: Quaternion) -> bool:
	return absf(a.x - b.x) + absf(a.y - b.y) + absf(a.z - b.z) + absf(a.w - b.w) < 1e-5
