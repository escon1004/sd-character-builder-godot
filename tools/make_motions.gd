extends SceneTree
## Makes the 17 motions for the short SD build from the numbers below and saves them as bone animations.
## The numbers and rules are those of the Unity version (MotionMaker.cs), so everything here is counted in Unity's
## directions (X = right hand side of the character, Y = up, Z = front) and turned round when it is written.
## godot --headless --path . --script tools/make_motions.gd

const RATE := 30.0
const HANG := 78.0
const OUT := "res://addons/sd_character_builder/animations/motions.res"


class Foot:
	var v: PackedFloat32Array      # x, z, lift, pitch (toes down is positive), yaw
	func _init(x := 0.0, z := 0.0, lift := 0.0, pitch := 0.0, yaw := 0.0) -> void: v = [x, z, lift, pitch, yaw]
	func copy() -> Foot: return Foot.new(v[0], v[1], v[2], v[3], v[4])
	static func mix(a: Foot, b: Foot, k: float) -> Foot:
		var m := Foot.new()
		for i in 5: m.v[i] = lerpf(a.v[i], b.v[i], k)
		return m


class Arm:
	var at: Vector3                               # from the shoulder, X = outward
	var elbow := Vector3(0.35, -0.1, -1)          # where the elbow points
	var item := Quaternion.IDENTITY               # how the held item lies
	var holds := 0.0                              # 1 = the hand follows the item, 0 = it follows the lower arm
	var curl := 0.3
	func _init(x := 0.0, y := 0.0, z := 0.0, c := 0.3) -> void: at = Vector3(x, y, z); curl = c
	func copy() -> Arm:
		var a := Arm.new(at.x, at.y, at.z, curl)
		a.elbow = elbow; a.item = item; a.holds = holds
		return a
	func bent(x: float, y: float, z: float) -> Arm: var a := copy(); a.elbow = Vector3(x, y, z); return a
	func holding(q: Quaternion) -> Arm: var a := copy(); a.item = q; a.holds = 1; a.curl = 1; return a
	func loose() -> Arm: var a := copy(); a.holds = 0.25; return a
	func placed(p: Vector3) -> Arm: var a := copy(); a.at = p; return a
	static func mix(a: Arm, b: Arm, k: float) -> Arm:
		var m := a.copy()
		m.at = a.at.lerp(b.at, k); m.elbow = a.elbow.slerp(b.elbow, k); m.item = a.item.slerp(b.item, k)
		m.holds = lerpf(a.holds, b.holds, k); m.curl = lerpf(a.curl, b.curl, k)
		return m


class Body:
	var hip := Vector3.ZERO
	var hip_turn := Vector3.ZERO      # forward, to the right, tilt to the left
	var spine := Vector3.ZERO
	var head := Vector3.ZERO          # for itself, not on top of the spine
	var left := Foot.new()
	var right := Foot.new()
	var arm_l := Arm.new()
	var arm_r := Arm.new()
	var aims := false                 # the gun is placed from the right shoulder without turning with the chest, the left hand helps
	var support := Vector3.ZERO
	var support_turn := Quaternion.IDENTITY
	func copy() -> Body: var b := Body.mix(self, self, 0); return b
	static func mix(a: Body, b: Body, k: float) -> Body:
		var m := Body.new()
		m.hip = a.hip.lerp(b.hip, k); m.hip_turn = a.hip_turn.lerp(b.hip_turn, k); m.spine = a.spine.lerp(b.spine, k); m.head = a.head.lerp(b.head, k)
		m.left = Foot.mix(a.left, b.left, k); m.right = Foot.mix(a.right, b.right, k)
		m.arm_l = Arm.mix(a.arm_l, b.arm_l, k); m.arm_r = Arm.mix(a.arm_r, b.arm_r, k)
		m.aims = a.aims; m.support = a.support; m.support_turn = a.support_turn
		return m


# ---------------------------------------------------------------- helpers with Unity's rules

static func wave(u: float, turns := 1.0, shift := 0.0) -> float: return sin((u * turns + shift) * TAU)
static func ease_(k: float) -> float: return k * k * (3 - 2 * k)
static func part(u: float, a: float, b: float) -> float: return ease_(clampf((u - a) / (b - a), 0, 1))
static func axis(degrees: float, a: Vector3) -> Quaternion: return Quaternion(a.normalized(), deg_to_rad(degrees))
static func euler(x: float, y: float, z: float) -> Quaternion: return axis(y, Vector3.UP) * axis(x, Vector3.RIGHT) * axis(z, Vector3.BACK)
static func look(forward: Vector3, up: Vector3) -> Quaternion:
	var z := forward.normalized()
	var x := up.cross(z).normalized()
	return Basis(x, z.cross(x), z).get_rotation_quaternion()
static func blade(x: float, y: float, z: float, ex: float, ey: float, ez: float) -> Quaternion: return look(Vector3(ex, ey, ez), Vector3(x, y, z))


# ---------------------------------------------------------------- the motions

func stand() -> Body:
	var b := Body.new()
	b.hip = Vector3(0, -0.012, 0); b.left = Foot.new(-0.005, 0, 0, 0, -6); b.right = Foot.new(0.005, 0, 0, 0, 6)
	b.arm_l = Arm.new(0.075, -0.215, 0.015); b.arm_r = b.arm_l.copy()
	return b


## Goes through poses at the given times with a soft start and stop at each.
func keys(list: Array) -> Callable:
	return func(u: float) -> Body:
		for i in range(1, list.size()):
			if u <= list[i][0]:
				return Body.mix(list[i - 1][1], list[i][1], ease_(clampf(inverse_lerp(list[i - 1][0], list[i][0], u), 0, 1)))
		return list[-1][1]


func idle(u: float) -> Body:
	var b := stand()
	var breath := wave(u)
	b.hip += Vector3(0.004 * wave(u, 1, 0.2), -0.004 - 0.004 * breath, 0)
	b.spine = Vector3(-1.5 * breath, 0, 0); b.head = Vector3(1.5 * wave(u, 1, -0.12), 0, 2 * wave(u, 1, 0.1))
	b.arm_l.at += Vector3(0.006 * breath, 0.004 * breath, 0); b.arm_r.at = b.arm_l.at
	return b


func walk_foot(u: float, side: float, step: float) -> Foot:
	const under := 0.028      # the ankles stand a little behind the hip joints
	u = fposmod(u, 1)
	if u < 0.5:
		var k := u * 2
		return Foot.new(-0.012 * side, under + lerpf(step, -step, k), 0, lerpf(-22, 0, k * 4) if k < 0.25 else lerpf(0, 32, clampf(inverse_lerp(0.7, 1, k), 0, 1)), 4 * side)
	var s := (u - 0.5) * 2
	return Foot.new(-0.012 * side, under + lerpf(-step, step, ease_(s)), 0.045 * sin(s * PI), lerpf(32, -22, ease_(s)), 4 * side)


func swing_arm(f: float) -> Arm: return Arm.new(0.07 - 0.02 * absf(f), -0.205 + 0.035 * f * f, 0.02 + 0.12 * f)


func walk(u: float) -> Body:
	var c := cos(u * TAU)
	var s := wave(u)
	var b := Body.new()
	b.hip = Vector3(0.012 * s, -0.013 - 0.009 * cos(u * 2 * TAU), 0); b.hip_turn = Vector3(2, -9 * c, 3 * s); b.spine = Vector3(2, 19 * c, -5 * s)
	b.head = Vector3(2 + 2 * cos((u - 0.08) * 2 * TAU), 2 * c, 3 * wave(u, 1, -0.08))
	b.right = walk_foot(u, 1, 0.105); b.left = walk_foot(u + 0.5, -1, 0.105); b.arm_r = swing_arm(-c); b.arm_l = swing_arm(c)
	return b


func run_foot(u: float, side: float) -> Foot:
	const down := 0.36
	const front := 0.125
	const back := -0.13
	u = fposmod(u, 1)
	if u < down:
		var k := u / down
		return Foot.new(-0.02 * side, lerpf(front, back, k), 0, lerpf(-6, 45, part(k, 0.35, 1)), 3 * side)
	var s := (u - down) / (1 - down)
	var early := s < 0.35
	var z := lerpf(back, back - 0.03, ease_(s / 0.35)) if early else lerpf(back - 0.03, front, ease_((s - 0.35) / 0.65))
	return Foot.new(-0.02 * side, z, 0.125 * pow(maxf(0, sin(pow(s, 0.8) * PI)), 1.1), lerpf(45, 80, ease_(s / 0.35)) if early else lerpf(80, -6, ease_((s - 0.35) / 0.65)), 3 * side)


func run_arm(f: float) -> Arm: return Arm.mix(Arm.new(0.075, -0.115, -0.09, 0.9), Arm.new(-0.005, -0.065, 0.145, 0.9), clampf(f * 0.5 + 0.5, 0, 1)).bent(0.5, -0.35, -1)


func run(u: float) -> Body:
	var c := cos((u - 0.05) * TAU)
	var s := wave(u, 1, -0.02)
	var bounce := cos((u - 0.18) * 2 * TAU)
	var b := Body.new()
	b.hip = Vector3(0.006 * s, -0.014 - 0.024 * bounce, 0.01); b.hip_turn = Vector3(10, -12 * c, 3 * s); b.spine = Vector3(7, 28 * c, -5 * s)
	b.head = Vector3(5 + 3 * cos((u - 0.24) * 2 * TAU), 0, 2 * s)
	b.right = run_foot(u, 1); b.left = run_foot(u + 0.5, -1); b.arm_r = run_arm(-c); b.arm_l = run_arm(c)
	return b


func jump() -> Callable:
	var crouch := stand(); crouch.hip = Vector3(0, -0.115, -0.03); crouch.hip_turn = Vector3(22, 0, 0); crouch.spine = Vector3(20, 0, 0); crouch.head = Vector3(12, 0, 0)
	crouch.arm_l = Arm.new(0.07, -0.14, -0.14, 0.7); crouch.arm_r = crouch.arm_l
	var push := stand(); push.hip = Vector3(0, 0.035, 0.01); push.spine = Vector3(-6, 0, 0); push.head = Vector3(-8, 0, 0); push.left.v[3] = 40; push.right.v[3] = 40
	push.arm_l = Arm.new(0.09, 0.13, 0.10, 0.2).bent(1, -0.3, 0); push.arm_r = push.arm_l
	var air := push.copy(); air.hip = Vector3(0, 0.24, 0.01); air.spine = Vector3(6, 0, 0); air.head = Vector3(4, 0, 0)
	air.left = Foot.new(-0.01, 0.03, 0.275, 25, -6); air.right = Foot.new(0.01, -0.06, 0.295, 40, 6); air.arm_l = Arm.new(0.16, 0.10, 0.05, 0.1).bent(1, -0.4, -0.2); air.arm_r = air.arm_l
	var land := stand(); land.hip = Vector3(0, 0.01, 0); land.left.v[3] = 18; land.right.v[3] = 18; land.arm_l = Arm.new(0.18, 0.03, 0.04, 0.1); land.arm_r = land.arm_l
	var sink := crouch.copy(); sink.hip.y = -0.10; sink.arm_l = Arm.new(0.14, -0.12, 0.09); sink.arm_r = sink.arm_l
	return keys([[0, stand()], [0.20, crouch], [0.29, push], [0.46, air], [0.62, land], [0.72, sink], [1, stand()]])


## Four beats: hips from side to side, both hands swing overhead with them.
func dance1(u: float) -> Body:
	var side := sin(u * 2 * TAU)
	var bounce := absf(sin(u * 4 * TAU))
	var high := 0.5 + 0.5 * cos(u * TAU)
	var arm := func(s: float) -> Arm: return Arm.mix(Arm.new(0.10 + 0.03 * s * side, -0.09 + 0.03 * bounce, 0.13, 0.8), Arm.new(0.13 + 0.055 * s * side, 0.12 - 0.05 * s * side, 0.07, 0.1), high).bent(1, -0.7, -0.2)
	var b := Body.new()
	b.hip = Vector3(0.035 * side, -0.048 + 0.026 * bounce, 0); b.hip_turn = Vector3(0, 8 * side, 7 * side); b.spine = Vector3(0, -6 * side, -15 * side); b.head = Vector3(3 * bounce, 6 * side, 10 * side)
	b.left = Foot.new(-0.035, 0, 0, 28 * maxf(0, side), -14); b.right = Foot.new(0.035, 0, 0, 28 * maxf(0, -side), 14); b.arm_r = arm.call(1.0); b.arm_l = arm.call(-1.0)
	return b


## Twist: knees and shoulders turn against each other while the fists go up and down.
func dance2(u: float) -> Body:
	var t := sin(u * 2 * TAU)
	var bounce := cos(u * 4 * TAU)
	var slow := wave(u)
	var arm := func(s: float) -> Arm: return Arm.new(0.065, -0.075 + 0.085 * s * t, 0.13 - 0.02 * s * t, 0.95).bent(1, -0.6, -0.3)
	var b := Body.new()
	b.hip = Vector3(0.018 * slow, -0.062 - 0.014 * bounce, -0.01); b.hip_turn = Vector3(6, 24 * t, 0); b.spine = Vector3(4, -44 * t, 5 * slow); b.head = Vector3(4 + 3 * bounce, -5 * t, 8 * slow)
	b.left = Foot.new(-0.03, 0, 0, 10 + 8 * bounce, -8 + 22 * t); b.right = Foot.new(0.03, 0, 0, 10 + 8 * bounce, 8 + 22 * t); b.arm_r = arm.call(1.0); b.arm_l = arm.call(-1.0)
	return b


func hello() -> Callable:
	var up := func(tilt: float) -> Body:
		var b := stand(); b.hip.x = -0.012; b.hip_turn = Vector3(0, 0, -3); b.spine = Vector3(-2, -6, 6); b.head = Vector3(0, 0, -8)
		b.arm_r = Arm.new(0.16 + 0.05 * tilt, 0.10 - 0.045 * tilt, 0.07, 0).bent(0.8, -1, 0.1)
		return b
	return keys([[0, stand()], [0.18, up.call(-0.6)], [0.32, up.call(1.0)], [0.46, up.call(-1.0)], [0.60, up.call(1.0)], [0.74, up.call(-0.6)], [1, stand()]])


func guard() -> Body:
	var b := stand(); b.hip = Vector3(0, -0.045, -0.005); b.hip_turn = Vector3(4, 18, 0); b.spine = Vector3(5, 6, 0); b.head = Vector3(3, 0, 0)
	b.left = Foot.new(-0.02, 0.07); b.right = Foot.new(0.025, -0.06, 0, 0, 32)
	b.arm_r = Arm.new(0.05, -0.125, 0.10).bent(0.7, -0.4, -1).holding(blade(0.55, 0.75, 0.42, 0, -0.5, 0.8))
	b.arm_l = Arm.new(-0.015, -0.09, 0.15).bent(1, 0.2, -0.9).holding(euler(0, -10, 0))
	return b


func sword_idle(u: float) -> Body:
	var b := guard()
	var w := wave(u)
	b.hip.y -= 0.005 * w; b.spine.x -= 1.5 * w; b.arm_r.at.y += 0.005 * w; b.arm_l.at.y += 0.004 * w
	return b


func slash() -> Callable:
	var lift := guard(); lift.hip = Vector3(0.005, -0.035, -0.035); lift.hip_turn = Vector3(-2, 30, 0); lift.spine = Vector3(-6, 24, -6); lift.head = Vector3(2, 4, 0)
	lift.arm_r = Arm.new(0.10, 0.115, 0.005).bent(1, 0.1, -0.5).holding(blade(0.25, 0.6, -0.75, 0.1, 0.75, 0.6)); lift.arm_l.at = Vector3(-0.015, -0.08, 0.15)
	var cut := guard(); cut.hip = Vector3(-0.005, -0.065, 0.045); cut.hip_turn = Vector3(10, 0, 0); cut.spine = Vector3(12, -14, 4); cut.head = Vector3(6, 0, 0)
	cut.left = Foot.new(-0.02, 0.12); cut.right = Foot.new(0.02, -0.07, 0, 22, 25)
	cut.arm_r = Arm.new(0.0, -0.02, 0.215).bent(1, -0.5, -0.2).holding(blade(-0.1, 0.25, 0.95, -0.35, -0.9, 0.2)); cut.arm_l = Arm.new(0.09, -0.13, 0.03).bent(1, -0.3, -0.8).holding(euler(0, -55, 0)).loose()
	var low := cut.copy(); low.hip = Vector3(-0.01, -0.08, 0.05); low.hip_turn = Vector3(14, -14, 0); low.spine = Vector3(16, -30, 6); low.head = Vector3(8, -4, 0)
	low.arm_r = Arm.new(-0.10, -0.15, 0.13).bent(1, -0.2, 0.1).holding(blade(-0.75, -0.35, 0.5, -0.4, -0.75, -0.5))
	var draw := guard(); draw.arm_l = cut.arm_l; draw.arm_r = Arm.new(0.10, -0.10, 0.13).bent(0.8, -0.4, -0.9).holding(blade(0.6, 0.35, 0.7, 0, -0.8, 0.4))
	return keys([[0, guard()], [0.30, lift], [0.40, cut], [0.50, low], [0.62, low], [0.80, draw], [1, guard()]])


func thrust() -> Callable:
	var back := guard(); back.hip = Vector3(0, -0.05, -0.045); back.hip_turn = Vector3(2, 34, 0); back.spine = Vector3(0, 26, 0); back.head = Vector3(3, 2, 0)
	back.arm_r = Arm.new(0.07, -0.10, -0.055).bent(0.5, 0, -1).holding(blade(0, 0.05, 1, 0, -1, 0.05)); back.arm_l = Arm.new(0.05, -0.10, 0.12).bent(1, -0.2, -0.9).holding(euler(0, -50, 0))
	var hit := guard(); hit.hip = Vector3(0, -0.075, 0.06); hit.hip_turn = Vector3(10, -4, 0); hit.spine = Vector3(12, -30, 0); hit.head = Vector3(6, 0, 0)
	hit.left = Foot.new(-0.02, 0.14); hit.right = Foot.new(0.02, -0.07, 0, 30, 20); hit.arm_l = Arm.new(0.09, -0.12, -0.01).bent(1, -0.2, -1).holding(euler(0, -60, 0)).loose()
	hit.arm_r = Arm.new(-0.005, -0.035, 0.225).bent(1, -0.6, 0).holding(blade(0, 0.05, 1, 0, -1, 0.05))
	return keys([[0, guard()], [0.34, back], [0.46, hit], [0.60, hit], [0.80, back], [1, guard()]])


func block(u: float) -> Body:
	var b := guard()
	var breath := wave(u)
	b.hip = Vector3(0, -0.07 - 0.004 * breath, 0.005); b.hip_turn = Vector3(10, 24, 0); b.spine = Vector3(8 - breath, 0, 0); b.head = Vector3(8, 0, 0)
	b.arm_l = Arm.new(-0.035, -0.018 + 0.003 * breath, 0.186).bent(1, 0.1, -0.9).holding(euler(-4, 2, 0))
	b.arm_r = Arm.new(0.07, -0.14, 0.0).bent(0.6, 0, -1).holding(blade(0.45, 0.75, 0.45, 0, -0.5, 0.8))
	return b


func block_hit() -> Callable:
	var hit := block(0); hit.hip += Vector3(0, -0.012, -0.05); hit.hip_turn.x = -4; hit.spine.x = -8; hit.head = Vector3(12, 0, 5); hit.arm_l.at = Vector3(-0.035, -0.025, 0.145); hit.left.v[3] = -14
	return keys([[0, block(0)], [0.22, hit], [0.38, hit], [1, block(0)]])


func hurt() -> Callable:
	var hit := stand(); hit.hip = Vector3(0, -0.04, -0.055); hit.hip_turn = Vector3(-8, -8, 0); hit.spine = Vector3(-16, -14, 6); hit.head = Vector3(-16, -10, 12)
	hit.left = Foot.new(-0.02, 0.02, 0, -18, -8); hit.right = Foot.new(0.02, -0.12, 0, 12, 14); hit.arm_l = Arm.new(0.15, -0.08, 0.10, 0.1); hit.arm_r = Arm.new(0.17, -0.06, 0.07, 0.1)
	var fold := stand(); fold.hip = Vector3(0, -0.065, -0.05); fold.hip_turn = Vector3(12, 0, 0); fold.spine = Vector3(16, 0, 0); fold.head = Vector3(18, 0, -4)
	fold.left = Foot.new(-0.02, 0.02, 0, 0, -8); fold.right = Foot.new(0.02, -0.12, 0, 10, 14); fold.arm_l = Arm.new(0.03, -0.14, 0.12, 0.6); fold.arm_r = fold.arm_l
	return keys([[0, stand()], [0.16, hit], [0.30, hit], [0.55, fold], [1, stand()]])


## Both hands on the grip, sights at the height of the eyes. kick 0..1 = recoil.
func pistol(kick: float) -> Body:
	var b := stand(); b.hip = Vector3(0, -0.032, -0.012 * kick); b.hip_turn = Vector3(4, 0, 0); b.spine = Vector3(4 - 4 * kick, 0, 0); b.head = Vector3(15, 0, -7)
	b.right = Foot.new(0.025, -0.02, 0, 0, 14); b.left = Foot.new(-0.025, 0.04, 0, 0, -4); b.aims = true
	b.arm_r = Arm.new(-0.022, 0.014 + 0.035 * kick, 0.262 - 0.03 * kick).bent(1, -0.35, 0).holding(euler(-22 * kick, 0, 0))
	b.arm_l = Arm.new(0, 0, 0.2, 0.85).bent(0.8, -1, 0)
	b.support = Vector3(-0.016, -0.022, 0.012); b.support_turn = look(Vector3.UP, Vector3.LEFT)
	return b


func pistol_aim(u: float) -> Body:
	var b := pistol(0); b.hip.y -= 0.003 * wave(u); b.arm_r.at.y += 0.004 * wave(u); return b


## Stock against the right shoulder, cheek down to look through the scope.
func rifle(kick: float) -> Body:
	var b := stand(); b.hip = Vector3(0, -0.036, -0.012 * kick); b.hip_turn = Vector3(5, 28, 0); b.spine = Vector3(5 - 4 * kick, 42, 0); b.head = Vector3(14 - 2 * kick, 0, -13)
	b.left = Foot.new(-0.01, 0.075); b.right = Foot.new(0.025, -0.045, 0, 0, 38); b.aims = true
	b.arm_r = Arm.new(0.05, -0.016, 0.226 - 0.016 * kick).bent(1, -0.15, -0.2).holding(euler(-3 * kick, 0, 0)); b.arm_l = Arm.new(0, 0, 0.2, 0.7).bent(0.5, -1, 0)
	b.support = Vector3(0, 0.028, 0.124); b.support_turn = axis(-62, Vector3.UP) * axis(160, Vector3.BACK)
	return b


func rifle_aim(u: float) -> Body:
	var b := rifle(0); b.hip.y -= 0.003 * wave(u); b.spine.x += wave(u); return b


# ---------------------------------------------------------------- from a pose to the bones

var names: PackedStringArray
var parents: PackedInt32Array
var number := {}
var rest: Array[Transform3D] = []        # in the space of the character
var rest_local: Array[Transform3D] = []
var local: Array[Transform3D] = []
var fingers: Array = []


static func mirror(t: Transform3D) -> Transform3D:
	var q := t.basis.get_rotation_quaternion()
	return Transform3D(Basis(Quaternion(q.x, -q.y, -q.z, q.w)), Vector3(-t.origin.x, t.origin.y, t.origin.z))


func load_rig() -> void:
	var body := SDCatalog.model(SDCatalog.shared().data.body).instantiate()
	var s: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	for i in s.get_bone_count():
		names.append(s.get_bone_name(i)); parents.append(s.get_bone_parent(i)); number[names[i]] = i
		rest.append(mirror(s.get_bone_global_rest(i)))
		rest_local.append(rest[i] if parents[i] < 0 else rest[parents[i]].affine_inverse() * rest[i])
	body.free()
	for i in names.size():
		var p := 0 if names[i].ends_with("Proximal") else 1 if names[i].ends_with("Intermediate") else 2 if names[i].ends_with("Distal") else -1
		if p < 0: continue
		var left := names[i].begins_with("Left_")
		var thumb := "Thumb" in names[i]
		var x := 1.0 if left else -1.0
		var a := rest[i].basis.inverse() * (Vector3(1, -0.5 * x, 0.3 * x).normalized() if thumb else Vector3.BACK * x)
		fingers.append([i, a, [35.0, 30.0, 30.0][p] if thumb else [70.0, 85.0, 45.0][p], left])


func now(bone: String) -> Transform3D:
	var i: int = number[bone]
	var t := local[i]
	while parents[i] >= 0:
		i = parents[i]
		t = local[i] * t
	return t


# d is the turn against the modelled pose, in the space of the character.
func turn(bone: String, d: Quaternion) -> void:
	var i: int = number[bone]
	var above := Basis.IDENTITY if parents[i] < 0 else now(names[parents[i]]).basis
	local[i].basis = (above.inverse() * Basis(d) * rest[i].basis).orthonormalized()


func way(a: String, b: String) -> Vector3: return rest[number[b]].origin - rest[number[a]].origin
func at(bone: String) -> Vector3: return rest[number[bone]].origin


# Bends two bones so that the end reaches the target; returns how the lower one is turned.
func reach(upper: String, lower: String, end: String, target: Vector3, pole: Vector3, rest_pole: Vector3) -> Quaternion:
	var from := now(upper).origin
	var w := target - from
	var a := way(upper, lower).length()
	var b := way(lower, end).length()
	var d := clampf(w.length(), absf(a - b) + 0.01, (a + b) * 0.998)
	w = w.normalized()
	pole = (pole - w * pole.dot(w)).normalized()
	var along := (a * a - b * b + d * d) / (2 * d)
	var joint := from + w * along + pole * sqrt(maxf(0, a * a - along * along))
	var tip := from + w * d
	turn(upper, look(joint - from, pole) * look(way(upper, lower), rest_pole).inverse())
	var turned := look(tip - joint, pole) * look(way(lower, end), rest_pole).inverse()
	turn(lower, turned)
	return turned


static func grip(side: float) -> Vector3: return Vector3(0.348 * side, 0.588, 0.03)
static func q3(t: Vector3) -> Quaternion: return euler(t.x, t.y, t.z)


func take(p: Body, item_r: Quaternion, item_l: Quaternion) -> void:
	local = rest_local.duplicate()
	var hips := q3(p.hip_turn)
	local[number["Hips"]].origin = at("Hips") + p.hip
	turn("Hips", hips)
	var bend := q3(p.spine)
	var head := q3(p.head)
	turn("Spine", hips * Quaternion.IDENTITY.slerp(bend, 0.33)); turn("Chest", hips * Quaternion.IDENTITY.slerp(bend, 0.67))
	var chest := hips * bend
	turn("UpperChest", chest); turn("Neck", chest.slerp(head, 0.5)); turn("Head", head)
	leg("Left_", p.left); leg("Right_", p.right)
	for f: Array in fingers:
		local[f[0]].basis = rest_local[f[0]].basis * Basis(axis(f[2] * (p.arm_l if f[3] else p.arm_r).curl, f[1]))
	var gun := hand("Right_", p.arm_r, Quaternion.IDENTITY if p.aims else chest, 1, item_r, not p.aims)
	if not p.aims:
		hand("Left_", p.arm_l, chest, -1, item_l, true)
	else:
		var front := gun + p.arm_r.item * p.support
		var h := p.arm_r.item * p.support_turn
		reach("Left_UpperArm", "Left_LowerArm", "Left_Hand", front - h * (grip(-1) - at("Left_Hand")), chest * Vector3(-p.arm_l.elbow.x, p.arm_l.elbow.y, p.arm_l.elbow.z), Vector3.FORWARD)
		turn("Left_Hand", h)


func leg(side: String, f: Foot) -> void:
	var ankle := at(side + "Foot")
	var contact := Vector3(0, -ankle.y, 0.055 if f.v[3] > 0 else -0.035)
	var yaw := axis(f.v[4], Vector3.UP)
	var t := yaw * axis(f.v[3], Vector3.RIGHT)
	var target := ankle + Vector3(f.v[0], f.v[2], f.v[1]) + yaw * contact - t * contact
	reach(side + "UpperLeg", side + "LowerLeg", side + "Foot", target, axis(f.v[4] * 0.7, Vector3.UP) * Vector3.BACK, Vector3.BACK)
	turn(side + "Foot", t)


# The head is wide: hands that would go into it move out along its surface.
func out_of_head(side: String) -> Vector3:
	const center := Vector3(0, 0.755, 0.07)
	const size := Vector3(0.21, 0.195, 0.22)
	var h := now("Head")
	var t := h.basis * rest[number["Head"]].basis.inverse()
	var most := Vector3.ZERO
	for i in names.size():
		var up := i
		while up >= 0 and names[up] != side + "Hand": up = parents[up]
		if up < 0: continue
		var p := t.inverse() * (now(names[i]).origin - h.origin) + at("Head") - center
		var k := (p / size).length()
		if k < 1 and p.length() * (1 / k - 1) > most.length(): most = t * p * (1 / k - 1)
	return most


# Returns where the held item is.
func hand(side: String, a: Arm, chest: Quaternion, s: float, item: Quaternion, clear: bool) -> Vector3:
	var out := func(v: Vector3) -> Vector3: return chest * Vector3(v.x * s, v.y, v.z)
	var target: Vector3 = now(side + "UpperArm").origin + out.call(a.at)
	var held := a.item * item.inverse() * axis(HANG * s, Vector3.BACK).inverse()
	for i in 9:
		var arm := reach(side + "UpperArm", side + "LowerArm", side + "Hand", target, out.call(a.elbow), Vector3.FORWARD)
		turn(side + "Hand", arm.slerp(held, a.holds))
		if not clear: break
		var push := out_of_head(side)
		if push.length() < 0.0005: break
		target = now(side + "Hand").origin + push
	return now(side + "Hand").origin + held * (grip(s) - at(side + "Hand"))


# ---------------------------------------------------------------- to animations

func _initialize() -> void:
	load_rig()
	var list := [
		["Idle", 2.4, true, idle], ["Walk", 0.8, true, walk], ["Run", 0.55, true, run], ["Jump", 1.1, false, jump()],
		["Dance_01", 2.0, true, dance1], ["Dance_02", 1.8, true, dance2], ["Wave", 1.7, false, hello()],
		["Sword_Idle", 1.6, true, sword_idle], ["Sword_Slash", 0.85, false, slash()], ["Sword_Thrust", 0.8, false, thrust()],
		["Shield_Block", 1.4, true, block], ["Shield_BlockHit", 0.5, false, block_hit()], ["Damage", 0.7, false, hurt()],
		["Pistol_Aim", 1.6, true, pistol_aim], ["Pistol_Shoot", 0.4, false, keys([[0, pistol(0)], [0.15, pistol(1)], [0.7, pistol(0)], [1, pistol(0)]])],
		["Rifle_Aim", 1.6, true, rifle_aim], ["Rifle_Shoot", 0.3, false, keys([[0, rifle(0)], [0.2, rifle(1)], [0.8, rifle(0)], [1, rifle(0)]])],
	]
	var library := AnimationLibrary.new()
	for m: Array in list:
		var clip := Animation.new()
		clip.length = m[1]
		clip.loop_mode = Animation.LOOP_LINEAR if m[2] else Animation.LOOP_NONE
		clip.step = 1 / RATE
		var n := maxi(6, roundi(m[1] * RATE))
		var frames: Array = []
		for f in n + 1:
			take(m[3].call(0.0 if m[2] and f == n else float(f) / n), item_turn(m[0], false), item_turn(m[0], true))
			frames.append(local)
		for i in names.size():
			if frames.all(func(x: Array) -> bool: return x[i].is_equal_approx(rest_local[i])): continue
			var still := frames.all(func(x: Array) -> bool: return x[i].is_equal_approx(frames[0][i]))
			if names[i] == "Hips":
				var t := clip.add_track(Animation.TYPE_POSITION_3D)
				clip.track_set_path(t, "Skeleton3D:Hips")
				for f in n + 1: clip.position_track_insert_key(t, m[1] * f / n, mirror(frames[f][i]).origin)
			var t := clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(t, "Skeleton3D:" + names[i])
			for f in ([0] if still else range(n + 1)): clip.rotation_track_insert_key(t, m[1] * f / n, mirror(frames[f][i]).basis.get_rotation_quaternion())
		library.add_animation(m[0], clip)
		print(m[0], " ", n + 1, " frames, ", clip.get_track_count(), " tracks")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	print("saved: ", error_string(ResourceSaver.save(library, OUT, ResourceSaver.FLAG_COMPRESS)))
	quit()


# How each kind of item lies in the hand, from the test models of the Unity version.
func item_turn(motion: String, left: bool) -> Quaternion:
	var t: Vector3 = ITEM_TURNS.Shield if left else ITEM_TURNS.get(motion.get_slice("_", 0), ITEM_TURNS.Sword)
	return euler(t.x, t.y, t.z)


const ITEM_TURNS := {"Sword": Vector3(75, 0, 0), "Shield": Vector3(0, 270, 290), "Pistol": Vector3(80, 180, 180), "Rifle": Vector3(83, 180, 180)}
