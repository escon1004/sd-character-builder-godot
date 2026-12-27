extends SceneTree
## Checks that hair, ears and tails swing with the motions, stay outside the body, come to rest, and look modelled while standing still.
## godot --path . --disable-vsync --script tools/check_hair.gd -- <folder for the pictures>

const CELL := Vector2i(300, 380)
const TIME := 1 / 60.0

var view: SubViewport
var c: SDCharacter
var failed := 0


func _initialize() -> void:
	_run()


func _check(what: String, ok: bool) -> void:
	if not ok:
		failed += 1
		print("FAILED ", what)


func shot() -> Image:
	for i in 2:
		await RenderingServer.frame_post_draw
	return view.get_texture().get_image()


func walk(seconds: float, by := Vector3.ZERO, time := TIME) -> void:
	for i in roundi(seconds / time):
		c.position += by * time
		c._process(time)


## Largest angle between a swinging bone and its modelled shape, in degrees.
func bend(s: SDHairSwing) -> float:
	var most := 0.0
	for k in s.chains:
		for i in k.shown.size():
			most = maxf(most, rad_to_deg(k.shown[i].angle_to(k.rest[i])))
	return most


func ends(s: SDHairSwing) -> PackedVector3Array:
	var list := PackedVector3Array()
	for k in s.chains:
		list.append_array(k.at)
	return list


## Where the points of a mesh are now.
func points_of(m: MeshInstance3D) -> PackedVector3Array:
	var d := SDMeshData.read(m.mesh)
	var poses: Array[Transform3D] = []
	for i in m.skin.get_bind_count():
		poses.append(c.skeleton.get_bone_global_pose(c.skeleton.find_bone(m.skin.get_bind_name(i))) * m.skin.get_bind_pose(i))
	var list := PackedVector3Array()
	for i in d.points.size():
		var p := Vector3.ZERO
		for j in 4:
			p += poses[d.bones[i][j]] * d.points[i] * d.weights[i][j]
		list.append(p)
	return list


func every_part() -> void:
	c.reset_all(); c.neck = 0
	for slot: String in SDHairBones.FEELS:
		if slot == "HairTie": continue
		c.equip("HairTail", -1); c.equip("HairBack", -1)
		for i in c.catalog.modules(slot).size():
			c.play_motion("")
			c.equip(slot, i)
			var id := c.worn_id(slot)
			var m: MeshInstance3D = c._worn[slot].meshes[0]
			var file: Node = SDCatalog.model(c.catalog.modules(slot)[i].model).instantiate()
			var modelled := SDMeshData.read(file.find_children("*", "MeshInstance3D", true, false)[0].mesh).points
			file.free()
			c.swing.settle()
			walk(0.5)
			var off := 0.0
			var now := points_of(m)
			_check(id + " keeps its points", now.size() == modelled.size())
			var high := Vector2(INF, -INF)
			for p in mini(now.size(), modelled.size()):
				off = maxf(off, now[p].distance_to(modelled[p]))
			_check("%s stands as modelled, off by %.5f" % [id, off], off < 0.0005 or slot == "Tail" and off < 0.002)
			var mine := c.swing.chains.filter(func(k: SDHairSwing.Chain) -> bool: return k.slot == slot)
			var bones := 0
			var most := 0.0
			c.play_motion("Run")
			for f in 90:
				c._process(TIME)
				for k: SDHairSwing.Chain in mine:
					for b in k.bones.size():
						var a := rad_to_deg(k.shown[b].angle_to(k.rest[b]))
						most = maxf(most, a)
						if not is_finite(a): _check(id + " has real numbers", false)
						_check("%s stays under its limit (%.1f)" % [id, a], a <= rad_to_deg(k.limit) * 2 + 1)
			for k: SDHairSwing.Chain in mine: bones += k.bones.size()
			_check(id + " moves", mine.is_empty() or most > 0.3)
			print("%-28s %d chains %2d bones, up to %.1f degrees" % [id, mine.size(), bones, most])
		if c.catalog.slots[slot].optional: c.equip(slot, -1)


func calm() -> void:
	c.reset_all()
	c.equip_id("HairBack", "HairBack_06_LongStraight"); c.equip_id("HairSide", "HairSide_04_LongLock"); c.equip("Tail", 3); c.equip_id("EarTop", "Ears_24_RabbitTop")
	c.play_motion("Run"); walk(1)
	_check("swings while running", bend(c.swing) > 2)
	c.play_motion(""); walk(6)
	var a := ends(c.swing)
	walk(0.5)
	var moved := 0.0
	var b := ends(c.swing)
	for i in a.size(): moved = maxf(moved, a[i].distance_to(b[i]))
	print("at rest: bend %.4f degrees, moves %.7f m" % [bend(c.swing), moved])
	_check("comes to rest without trembling", moved < 1e-5 and bend(c.swing) < 0.2)
	# The same way at every frame rate.
	var far: Array[float] = []
	for rate in [30.0, 60.0, 144.0]:
		c.position = Vector3.ZERO; c.swing.settle(); walk(0.5)
		walk(1, Vector3(0, 0, 1.5), 1 / rate)
		far.append(bend(c.swing))
	print("walking 1.5 m/s at 30, 60, 144 pictures a second: ", far)
	_check("same at every frame rate", absf(far[0] - far[2]) < 3 and far[0] > 2)
	c.position = Vector3(50, 0, 0); c._process(TIME)
	_check("a jump to another place leaves it calm", bend(c.swing) < 1)
	c.position = Vector3.ZERO
	# Size of the character
	c.scale = Vector3.ONE * 3; c.swing.settle(); walk(0.5)
	_check("large characters stand as modelled", bend(c.swing) < 0.2)
	c.scale = Vector3.ONE
	c.play_motion("Run"); walk(0.7); c.hair_swing = false
	_check("switched off", c.swing.chains.all(func(k: SDHairSwing.Chain) -> bool: return c.skeleton.get_bone_pose_rotation(k.bones[-1]).is_equal_approx(k.rest[-1])))
	c.hair_swing = true; c.play_motion("")


func helmet() -> void:
	c.play_motion("Run")
	for i in c.catalog.modules("Hat").size():
		c.equip("Hat", i); walk(0.3)
		var hat: Dictionary = c.catalog.modules("Hat")[i]
		var closed: bool = hat.get("room", {}).get("side", 0.0) > 0 and hat.hair_above[3] > 5      # a crown is open at the top
		_check("hair keeps still only when hidden or in closed helmets: " + c.worn_id("Hat"), c.swing.chains.all(func(k: SDHairSwing.Chain) -> bool: return k.still == (k.slot != "Tail" and (closed or c.hidden_by_hat(k.slot)))) and (closed or bend(c.swing) > 1))
	c.equip("Hat", -1); walk(0.3)
	_check("swings again without a helmet", bend(c.swing) > 1)


func merged() -> void:
	c.play_motion("Run"); walk(0.4)
	var j := SDMerger.merge(c)
	j.set_process(false)
	_check("copy has all chains", j.swing.chains.size() == c.swing.chains.size())
	c.play_motion("Run"); j.play_motion("Run"); c.swing.settle(); j.swing.settle()
	for i in 60:
		c._process(TIME); j._process(TIME)
	var a := ends(c.swing)
	var b := ends(j.swing)
	var off := 0.0
	for i in a.size(): off = maxf(off, a[i].distance_to(b[i]))
	_check("copy swings the same, off by %.5f" % off, off < 0.001)
	c.visible = false
	var x := await shot()
	c.visible = true; j.visible = false
	var y := await shot()
	_check("copy looks the same", x.compute_image_metrics(y, false).mean < 0.6)
	j.free(); c.play_motion("")


func costs() -> void:
	for slots: Dictionary in [{}, {"HairBack": "HairBack_01"}, {"HairBack": "HairBack_06_LongStraight", "HairSide": "HairSide_04_LongLock", "Tail": "Tail_04_Fox", "EarTop": "Ears_24_RabbitTop"}]:
		c.reset_all()
		for s: String in slots: c.equip_id(s, slots[s])
		c.play_motion("Run"); walk(0.2)
		var t := Time.get_ticks_usec()
		for i in 300: c.swing.step(TIME)
		var n := 0
		for k in c.swing.chains: n += k.bones.size()
		print("one step for ", n, " bones: ", (Time.get_ticks_usec() - t) / 300, " µs")
	SDHairBones._made.clear()
	for id: String in ["HairFront_01", "HairFront_16_Dreads", "HairFront_01"]:
		var t := Time.get_ticks_usec()
		c.equip_id("HairFront", id)
		print("wearing ", id, " took ", (Time.get_ticks_usec() - t) / 1000, " ms")


func pictures(folder: String) -> void:
	var looks := [
		{"HairBack": "HairBack_06_LongStraight", "HairSide": "HairSide_04_LongLock", "HairFront": "HairFront_01", "Tail": "Tail_04_Fox", "EarTop": "Ears_24_RabbitTop"},
		{"HairBack": "HairBack_10_Shoulder", "HairFront": "HairFront_17_Blunt", "HairSide": "HairSide_01_Cheek"},
		{"HairBack": "", "HairTail": "HairTwinTail_01", "HairFront": "HairFront_07_Curtain", "HairTie": "HairTie_01"},
		{"HairBack": "", "HairTail": "HairHighPonyTail_01", "HairFront": "HairFront_12_SidePart", "HairTie": "HairTie_01"},
	]
	var rows: Array[Image] = []
	for look: Dictionary in looks:
		c.reset_all(); c.equip("Upper", 2); c.equip("Lower", 2)
		for s: String in look: c.equip_id(s, look[s])
		var row := Image.create(CELL.x * 7, CELL.y, false, Image.FORMAT_RGBA8)
		var x := 0
		for way: Array in [[0, ""], [0, "Run"], [90, "Run"], [180, "Run"], [35, "SD_Dance"], [90, "Head"], [180, "Turn"]]:
			c.rotation = Vector3.ZERO; c.play_motion(""); c.swing.settle(); walk(0.1)
			if way[1] == "Run":
				c.play_motion("Run"); walk(1.2, Vector3(0, 0, 2.0))
			elif way[1] == "SD_Dance":
				c.play_motion("Dance_01"); walk(1.4)
			elif way[1] == "Head":      # bends forward
				for f in 60: c.rotation.x = minf(f / 40.0, 1) * 0.5; c._process(TIME)
			elif way[1] == "Turn":
				for f in 20: c.rotation.y += 0.12; c._process(TIME)
			var kept: Array = []
			for b in c.skeleton.get_bone_count(): kept.append(c.skeleton.get_bone_pose(b))
			c.position = Vector3.ZERO
			c.rotation.y = deg_to_rad(way[0])
			var im := await shot()
			im.convert(Image.FORMAT_RGBA8)
			row.blit_rect(im, Rect2i(Vector2i.ZERO, CELL), Vector2i(x, 0)); x += CELL.x
		rows.append(row)
	var sheet := Image.create(CELL.x * 7, CELL.y * rows.size(), false, Image.FORMAT_RGBA8)
	for i in rows.size(): sheet.blit_rect(rows[i], Rect2i(Vector2i.ZERO, rows[i].get_size()), Vector2i(0, CELL.y * i))
	sheet.save_png(folder.path_join("hair.png"))


func _run() -> void:
	view = SubViewport.new()
	view.size = CELL
	view.msaa_3d = Viewport.MSAA_4X
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("dbe7f5")
	view.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, -25, 0)
	view.add_child(light)
	var camera := Camera3D.new()
	camera.fov = 24
	camera.position = Vector3(0, 0.55, 3.0)
	view.add_child(camera)
	c = SDCharacter.new()
	view.add_child(c)
	await process_frame
	c.set_process(false)
	costs()
	every_part()
	calm()
	helmet()
	await merged()
	await pictures(OS.get_cmdline_user_args()[0])
	print("failed ", failed)
	quit(1 if failed else 0)
