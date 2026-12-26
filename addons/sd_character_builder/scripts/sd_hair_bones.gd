class_name SDHairBones
extends RefCounted
## Finds the bones that let a part swing, and gives bones to hair that was modelled without: one chain for every clump of hanging hair,
## weighted softly by direction and height so that neighbouring strands never tear apart. All measures are metres of the standing character.

# spring, damping, weight, limit in degrees: see SDHairSwing.Chain
const TIED := [130.0, 0.35, 0.6, 32.0]      # the same for hair and tie, so that a ribbon stays on its hair
const EAR := [450.0, 0.25, 0.1, 10.0]
const BEARD := [170.0, 0.45, 0.4, 16.0]     # only long ones bring bones
const FEELS := {
	"HairFront": [420.0, 0.4, 0.15, 7.0], "HairSide": [200.0, 0.3, 0.5, 22.0], "HairBack": [150.0, 0.35, 0.5, 24.0],
	"HairTail": TIED, "HairTie": TIED, "HairExtra": [300.0, 0.22, 0.2, 18.0], "EarSide": EAR, "EarTop": EAR, "Tail": [110.0, 0.6, 0.15, 20.0],
	"Mustache": BEARD, "Beard": BEARD,
}
const THICK := {"Mustache": 0.035, "Beard": 0.035}      # a beard is thick and hangs over clothes
const HEAD := Vector3(0, 0.805, 0.033)
# From one ear over the face to the other.
const FRINGE := [[-110, -65], [-65, -35], [-35, -12], [-12, 12], [12, 35], [35, 65], [65, 110]]


class Clump:
	var angle := 0.0
	var top := 0.0
	var low := 0.0
	var joints := PackedVector3Array()
	var names := PackedStringArray()
	var first := 0      # number of its first bone in the skin


## Hair that got bones: the same for every character, so it is made once for each file.
class Made:
	var mesh: ArrayMesh
	var skin: Skin
	var clumps: Array[Clump] = []


static var _made := {}      # mesh of the file -> Made


## Prepares a part that was just put on the skeleton. own_bones = number of bones of the body itself.
static func hang(slot: String, m: MeshInstance3D, skeleton: Skeleton3D, own_bones: int, swing: SDHairSwing) -> void:
	if not FEELS.has(slot):
		return
	var own := {}
	for i in m.skin.get_bind_count():
		var b := skeleton.find_bone(m.skin.get_bind_name(i))
		if b >= own_bones:
			own[b] = i
	if not own.is_empty():
		_own_chains(slot, m, skeleton, own, swing)
		return
	if not _made.has(m.mesh):
		_made[m.mesh] = _make(slot, m)
	var made: Made = _made[m.mesh]
	if made.clumps.is_empty():
		return      # too short to swing
	var head := skeleton.find_bone("Head")
	for c in made.clumps:
		var bones := PackedInt32Array()
		for i in c.names.size():
			var b := skeleton.find_bone(c.names[i])
			var up := head if i == 0 else bones[i - 1]
			if b < 0:
				b = skeleton.add_bone(c.names[i])
				skeleton.set_bone_parent(b, up)
			skeleton.set_bone_rest(b, skeleton.get_bone_global_rest(up).affine_inverse() * Transform3D(Basis.IDENTITY, c.joints[i]))
			skeleton.reset_bone_pose(b)
			bones.append(b)
		swing.add(slot, bones, c.joints[-1] - c.joints[-2], FEELS[slot])
	m.mesh = made.mesh
	m.skin = made.skin


# The chains a part brought along.
static func _own_chains(slot: String, m: MeshInstance3D, skeleton: Skeleton3D, own: Dictionary, swing: SDHairSwing) -> void:
	var open: Array = own.keys().filter(func(b: int) -> bool: return not own.has(skeleton.get_bone_parent(b)))
	while not open.is_empty():
		var bones := PackedInt32Array()
		var b: int = open.pop_front()
		while b >= 0:
			bones.append(b)
			var next := -1
			for child in skeleton.get_bone_children(b):
				if not own.has(child): continue
				if next < 0: next = child
				else: open.append(child)
			b = next
		var last := skeleton.get_bone_global_rest(bones[-1])
		var tip := last.affine_inverse() * (last.origin * 2 - skeleton.get_bone_global_rest(bones[-2]).origin) if bones.size() > 1 else _far_end(m, own[bones[0]])
		if tip.length() > 1e-4:
			swing.add(slot, bones, tip, FEELS[slot], THICK.get(slot, 0.0))


# For a part with a single bone: the middle of what it moves lies half way.
static func _far_end(m: MeshInstance3D, bind: int) -> Vector3:
	var d := SDMeshData.read(m.mesh)
	var sum := Vector3.ZERO
	var n := 0
	for i in d.points.size():
		for j in 4:
			if d.bones[i][j] == bind and d.weights[i][j] > 0.5:
				sum += d.points[i]
				n += 1
	return Vector3.ZERO if n == 0 else m.skin.get_bind_pose(bind) * (sum / n) * 2


static func _make(slot: String, m: MeshInstance3D) -> Made:
	var made := Made.new()
	var d := SDMeshData.read(m.mesh)
	made.clumps = _clumps(slot, d.points)
	if made.clumps.is_empty():
		return made
	made.skin = m.skin.duplicate()
	var head := -1
	for i in made.skin.get_bind_count():
		if made.skin.get_bind_name(i) == "Head":
			head = i
	for k in made.clumps.size():
		var c := made.clumps[k]
		c.first = made.skin.get_bind_count()
		for i in c.joints.size() - 1:
			c.names.append("%s_%02d_%d" % [slot, k + 1, i + 1])
			made.skin.add_named_bind(c.names[i], Transform3D(Basis.IDENTITY, -c.joints[i]))

	var clumps := made.clumps
	for i in d.points.size():
		var other := false
		for j in 4:
			other = other or (d.bones[i][j] != head and d.weights[i][j] > 0.5)
		if other:
			continue      # moves with something else
		var share := {}
		var p := d.points[i]
		var angle := _angle(p, slot)
		var right := clumps.find_custom(func(c: Clump) -> bool: return c.angle >= angle)
		var left := maxi(0, right - 1)
		if right < 0:
			right = clumps.size() - 1
			left = right
		var mix := 1.0 if left == right else smoothstep(clumps[left].angle, clumps[right].angle, angle)
		var free := _loose(p) if slot == "HairTail" else 1.0
		if free < 1:
			share[head] = 1 - free
		_hang(share, clumps[left], p.y, (1 - mix) * free, head)
		_hang(share, clumps[right], p.y, mix * free, head)
		var most := share.keys().filter(func(b: int) -> bool: return share[b] > 0.002)
		most.sort_custom(func(a: int, b: int) -> bool: return share[a] > share[b])
		most = most.slice(0, 4)
		var sum := 0.0
		for b: int in most:
			sum += share[b]
		var nb := PackedInt32Array([0, 0, 0, 0])
		var nw := PackedFloat32Array([0, 0, 0, 0])
		for j in most.size():
			nb[j] = most[j]; nw[j] = share[most[j]] / sum
		d.bones[i] = nb; d.weights[i] = nw
	made.mesh = d.write()
	made.mesh.resource_name = m.mesh.resource_name
	return made


# The first bone takes over from the head along its length, each further one from the one before.
static func _hang(share: Dictionary, c: Clump, y: float, amount: float, head: int) -> void:
	if amount <= 0:
		return
	var n := c.names.size()
	var t := clampf((c.top - y) / (c.top - c.low) * n, 0, n - 0.001)
	var j := int(t)
	var f := smoothstep(0, 1, t - j)
	var above := head if j == 0 else c.first + j - 1
	share[above] = share.get(above, 0.0) + amount * (1 - f)
	share[c.first + j] = share.get(c.first + j, 0.0) + amount * f


# Seen from above, -180 to 180. The jump lies where the part has no hair: 0 is the face for the fringe and the back of the head for the rest.
static func _angle(p: Vector3, slot: String) -> float:
	return rad_to_deg(atan2(p.x - HEAD.x, (p.z - HEAD.z) * (1 if slot == "HairFront" else -1)))


# How far from the head: 0 = lies on it, 1 = hangs free.
static func _loose(p: Vector3) -> float:
	return smoothstep(0.19, 0.225, p.distance_to(HEAD))


static func _clumps(slot: String, points: PackedVector3Array) -> Array[Clump]:
	var list: Array[Clump] = []
	var all := Array(points)
	match slot:
		"HairBack":
			_fan(list, slot, all, -100, 100, 5, 0.74, 0.13, 0.18)
		"HairTail", "HairSide":
			var side := slot == "HairSide"
			var loose := all if side else all.filter(func(p: Vector3) -> bool: return _loose(p) > 0.5)
			if loose.size() >= 9:
				var top := 0.80
				if not side:
					top = -0.03 + loose.reduce(func(y: float, p: Vector3) -> float: return maxf(y, p.y), -INF)
				var sides := [loose.filter(func(p: Vector3) -> bool: return p.x < -0.03 and p.y < top), loose.filter(func(p: Vector3) -> bool: return p.x > 0.03 and p.y < top)]
				# One tail behind the head, or one on each side.
				if not side and loose.filter(func(p: Vector3) -> bool: return absf(p.x) < 0.03).size() > loose.size() / 5:
					sides = [loose.filter(func(p: Vector3) -> bool: return p.y < top)]
				for s: Array in sides:
					if s.size() > 8:
						_one(list, s, _angle(_mean(s), slot), top, 0.10 if side else top - 0.56, 0.16)      # buns end higher and stay as they are
		"HairFront":
			for f: Array in FRINGE:
				var s := all.filter(func(p: Vector3) -> bool: return p.y < 0.87 and _angle(p, slot) >= f[0] and _angle(p, slot) < f[1])
				if s.size() > 4:
					_one(list, s, (f[0] + f[1]) / 2.0, 0.87, 0.06, 1)
	list.sort_custom(func(a: Clump, b: Clump) -> bool: return a.angle < b.angle)
	return list


static func _fan(list: Array[Clump], slot: String, all: Array, from: float, to: float, count: int, top: float, least: float, joint: float) -> void:
	var hanging := all.filter(func(p: Vector3) -> bool: return p.y < top)
	if hanging.size() < 9:
		return
	var angles := hanging.map(func(p: Vector3) -> float: return _angle(p, slot))
	from = maxf(from, angles.min())
	to = minf(to, angles.max())
	var wide := (to - from) / count
	for k in count:
		var a := from + wide * (k + 0.5)
		var s := hanging.filter(func(p: Vector3) -> bool: return absf(_angle(p, slot) - a) < wide * 0.75)
		if s.size() > 4:
			_one(list, s, a, top, least, joint)


static func _one(list: Array[Clump], s: Array, angle: float, top: float, least: float, joint: float) -> void:
	var low: float = s.reduce(func(y: float, p: Vector3) -> float: return minf(y, p.y), INF)
	if top - low < least:
		return
	var n := 3 if top - low > joint * 1.5 else 2 if top - low > joint * 0.6 else 1
	var c := Clump.new()
	c.angle = angle; c.top = top; c.low = low
	var band := (top - low) / n
	for i in n + 1:
		var y := top - band * i
		var near := s.filter(func(p: Vector3) -> bool: return absf(p.y - y) < band * 0.5)
		var mid := _mean(s if near.is_empty() else near)
		c.joints.append(Vector3(mid.x, y, mid.z))
	list.append(c)


static func _mean(s: Array) -> Vector3:
	return s.reduce(func(a: Vector3, b: Vector3) -> Vector3: return a + b, Vector3.ZERO) / s.size()
