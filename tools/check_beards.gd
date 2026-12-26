extends SceneTree
## Checks beards and the helmets that come down over the ears, and takes pictures of them.
## godot --path . --disable-vsync --script tools/check_beards.gd -- <folder> [checks|beards|helmets|motions]

const CELL := Vector2i(300, 340)
const BASE := {"HairFront": "HairFront_06_Messy", "HairBack": "HairBack_09_SpikyLayers", "Eyes": "Eyes_03_Sharp", "EyeBrow": "Brows_03_Sharp", "Upper": "Modern_02_Hoodie_Upper", "Lower": "Modern_04_Jeans_Lower", "Shoes": "Shoes_01_Sneaker"}
const HELMETS := ["Hat_10_Ballistic", "Hat_11_BallisticBlack", "Hat_12_BallisticCover"]

var view: SubViewport
var camera: Camera3D
var c: SDCharacter
var cells: Array[Image] = []
var failed := 0


func _initialize() -> void:
	_run()


func _check(what: String, ok: bool) -> void:
	if not ok:
		failed += 1
		print("FAILED ", what)


func dress(more := {}, male := true) -> void:
	c.male = male
	c.reset_all()
	for w: Dictionary in [BASE, more]:
		for slot: String in w: c.equip_id(slot, w[slot])


func shot(yaws: Array) -> void:
	for y: float in yaws:
		c.rotation_degrees.y = y
		c.swing.settle()      # turning round for the picture is no movement
		for i in 2: await RenderingServer.frame_post_draw
		cells.append(view.get_texture().get_image())


func sheet(path: String, columns: int) -> void:
	var all := Image.create(CELL.x * columns, CELL.y * ceili(cells.size() / float(columns)), false, cells[0].get_format())
	for i in cells.size(): all.blit_rect(cells[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(i % columns, i / columns) * CELL)
	all.save_png(path)
	print(path, " ", cells.size())
	cells.clear()


func corners(slot: String) -> int:
	var n := 0
	for m: MeshInstance3D in c._worn[slot].meshes:
		for s in m.mesh.get_surface_count(): n += (m.mesh as ArrayMesh).surface_get_array_index_len(s)
	return n


func checks(folder: String) -> void:
	_check("14 moustaches, 12 beards", c.catalog.modules("Mustache").size() == 14 and c.catalog.modules("Beard").size() == 12)
	for slot: String in SDCharacter.BEARD_SLOTS:
		for m: Dictionary in c.catalog.modules(slot):
			dress({slot: m.id})
			_check(m.id + " worn", c.worn_id(slot) == m.id and c._worn[slot].meshes.size() == 1)
			var sliders := 0 if "Stubble" in m.id or m.id == "Beard_14_Full" else 5      # stubble lies on the skin and has none, the full beard was made without
			_check("%s has %d sliders" % [m.id, c.sliders_of(slot).size()], c.sliders_of(slot).size() == sliders)
			_check(m.id + " channels " + str(c.channels_of(slot)), slot in c.channels_of(slot) and Array(c.channels_of(slot)).all(func(x: String) -> bool: return SDCustomizer.CHANNEL_LABELS.has(x)))
			c.set_color("Hair", Color.RED)
			_check(m.id + " follows the hair", c.get_color(slot).is_equal_approx(Color.RED))
			c.set_color(slot, Color.BLUE)
			_check(m.id + " own colour", c.get_color(slot).is_equal_approx(Color.BLUE) and c.get_color("Hair").is_equal_approx(Color.RED))
	c.male = false
	for i in 30:
		c.randomize_look()
		_check("no random beard on females", c.get_equipped("Beard") < 0 and c.get_equipped("Mustache") < 0)
	c.equip("Beard", 0)
	_check("females can choose one", c.get_equipped("Beard") == 0)
	c.male = true
	var seen := 0
	for i in 30:
		c.randomize_look(); seen += int(c.get_equipped("Beard") >= 0)
	_check("random beards on males", seen > 3 and seen < 28)
	# Saved and loaded
	dress({"Mustache": "Mustache_07_GuanYu", "Beard": "Beard_07_GuanYu", "Hat": HELMETS[2]})
	c.set_shape("Beard", "TallUp", 0.6); c.set_color("Beard", Color("a9b0c2"))
	var before := c.to_preset()
	c.reset_all(); c.apply_preset(before)
	_check("saved and loaded", JSON.stringify(before, "", true) == JSON.stringify(c.to_preset(), "", true))
	# Ears: cut under the helmet, whole again without it
	for ear: Dictionary in c.catalog.modules("EarSide"):
		dress({"EarSide": ear.id})
		var whole := corners("EarSide")
		for hat: String in HELMETS:
			c.equip_id("Hat", hat)
			var room := SDHairRoom.new(c._worn_hat().ear_room)
			var far := 0.0
			if not c.hidden_by_hat("EarSide"):
				for m: MeshInstance3D in c._worn.EarSide.meshes:
					var d := SDMeshData.read(m.mesh)
					for f in d.faces:
						for i in f: far = maxf(far, room.out(d.points[i]))
			_check("%s inside %s: %.4f" % [ear.id, hat, far], far < 1.001)
		print(ear.id, ": corners ", whole, " -> ", corners("EarSide"), "" if not c.hidden_by_hat("EarSide") else " hidden")
		c.equip("Hat", -1)
		_check(ear.id + " whole again", corners("EarSide") == whole and c._worn.EarSide.meshes[0].visible)
		for hat: String in ["Hat_01_Cap", "Hat_SF_01_PowerSuit"]:
			c.equip_id("Hat", hat)
			_check(ear.id + " not cut by " + hat, corners("EarSide") == whole)
	# A copy and a file
	dress({"Mustache": "Mustache_03_Dwarf", "Beard": "Beard_03_Dwarf", "Hat": HELMETS[0]})
	c.set_process(false)
	var j := SDMerger.merge(c)
	_check("copy has the beard chains", j.swing.chains.filter(func(k: SDHairSwing.Chain) -> bool: return k.slot in SDCharacter.BEARD_SLOTS).size() == c.swing.chains.filter(func(k: SDHairSwing.Chain) -> bool: return k.slot in SDCharacter.BEARD_SLOTS).size())
	c.rotation = Vector3.ZERO; camera.position = Vector3(0, 0.75, 1.9)
	await shot([0]); c.visible = false; j.visible = true
	await shot([0])
	_check("copy looks the same", cells[0].compute_image_metrics(cells[1], false).mean < 0.6)
	cells.clear(); j.free(); c.visible = true
	_check("GLB", SDExporter.write(c, "Beard", folder.path_join("beard.glb")) == OK)
	c.set_process(true)


func beards(folder: String) -> void:
	camera.position = Vector3(0, 0.72, 1.7)
	for slot: String in SDCharacter.BEARD_SLOTS:
		for m: Dictionary in c.catalog.modules(slot):
			dress({slot: m.id})
			c.swing.settle()
			await shot([0, 90, 180])
	await sheet(folder.path_join("beards.png"), 9)
	for pair: Array in [["07_GuanYu", "07_GuanYu"], ["03_Dwarf", "03_Dwarf"], ["13_Wizard", "13_Wizard"], ["09_Stubble", "09_Stubble"]]:
		var worn := {"Mustache": "Mustache_" + pair[0], "Beard": "Beard_" + pair[1]}
		for hat: String in ["", "Hat_05_WitchDroop", "Hat_10_Ballistic", "Hat_SF_01_PowerSuit"]:
			dress(worn.merged({"Hat": hat}), "Witch" not in hat)
			await shot([20])
		dress(worn); c.vinyl = true; c.refresh_look()
		await shot([20, 90])
		c.vinyl = false
		for v: float in [-1.0, 1.0]:
			dress(worn)
			for slot: String in SDCharacter.BEARD_SLOTS:
				for s: Array in c.sliders_of(slot): c.set_shape(slot, s[1], v)
			await shot([20])
	await sheet(folder.path_join("beards_more.png"), 8)


func helmets(folder: String) -> void:
	camera.position = Vector3(0, 0.78, 1.7)
	for hat: String in HELMETS:
		dress({"Hat": hat}); await shot([0, 90, 180])
	for look: Array in [["HairBack_06_LongStraight", "", "HairSide_04_LongLock", "Ears_00_Human"], ["HairBack_02_Bob", "", "", "Ears_01_ElfLong"], ["HairBack_12_AiryBob", "", "HairSide_01_Cheek", "Ears_02"],
			["", "HairTwinTail_01", "", "Ears_00_Human"], ["", "HairLowPonyTail_01", "", "Ears_03"], ["", "HairLowBunTail_01", "", "Ears_04"], ["HairBack_08_ShoulderWave", "", "HairSide_04_LongLock", "Ears_10"], ["", "HairSingleBraidTail_01", "", "Ears_01_ElfLong"], ["HairBack_09_SpikyLayers", "", "", "Ears_01_ElfLong"]]:
		var ear := ""
		for m: Dictionary in c.catalog.modules("EarSide"):
			if m.id.begins_with(look[3]): ear = m.id
		for volume in 2:
			dress({"Hat": HELMETS[0], "HairBack": look[0], "HairTail": look[1], "HairSide": look[2], "EarSide": ear}, false)
			if volume:
				for slot: String in SDCharacter.HAIR_SLOTS: c.set_shape(slot, "VolumeUp", 1)
			await shot([0, 90, 180])
	await sheet(folder.path_join("helmets.png"), 9)


func motions(folder: String) -> void:
	c.set_process(false)
	for id: String in ["01_Noble", "03_Dwarf", "04_ZhangFei", "07_GuanYu", "08_Mesopotamian", "13_Wizard"]:
		dress({"Mustache": "Mustache_" + id, "Beard": "Beard_" + id, "Hat": HELMETS[2] if id == "03_Dwarf" else "", "HairBack": "HairBack_06_LongStraight"})
		camera.position = Vector3(0, 0.6, 2.5)
		for way: Array in [["Run", 1.2, 0.0], ["Run", 1.2, 90.0], ["Dance_01", 1.4, 30.0], ["Sword_Slash", 0.6, 30.0], ["Crouch_Idle", 1.0, 90.0], ["", 3.0, 90.0]]:
			c.position = Vector3.ZERO; c.rotation = Vector3.ZERO
			c.play_motion(""); c.swing.settle(); c._process(0.01)
			c.play_motion(way[0])
			for f in int(way[1] * 60):
				if way[0] == "Run": c.position.z += 2.0 / 60
				c._process(1 / 60.0)
			c.position = Vector3.ZERO
			await shot([way[2]])
	c.set_process(true)
	await sheet(folder.path_join("beard_motions.png"), 6)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var what := args[1] if args.size() > 1 else ""
	view = SubViewport.new()
	view.size = CELL
	view.msaa_3d = Viewport.MSAA_4X
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("dce7f5")
	view.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, -25, 0)
	view.add_child(light)
	camera = Camera3D.new()
	camera.fov = 24
	view.add_child(camera)
	c = SDCharacter.new()
	view.add_child(c)
	await process_frame
	if what in ["", "checks"]: await checks(args[0])
	if what in ["", "beards"]: await beards(args[0])
	if what in ["", "helmets"]: await helmets(args[0])
	if what in ["", "motions"]: await motions(args[0])
	print("failed ", failed)
	quit(1 if failed else 0)
