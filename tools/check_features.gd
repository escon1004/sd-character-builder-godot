extends SceneTree
## Picture sheets of sliders, hats and motions, to look at after a change.
## godot --path . --script tools/check_features.gd -- <folder> [sliders|hats|motions|gear|files]

const CELL := Vector2i(300, 380)
const BASE := {"HairFront": "HairFront_02_Straight", "HairBack": "HairBack_06_LongStraight", "Eyes": "Eyes_01_Lively", "EyeBrow": "Brows_01_Lively", "Mouth": "Mouth_01_Lively",
	"Upper": "Modern_02_Hoodie_Upper", "Lower": "Modern_04_Jeans_Lower", "Shoes": "Shoes_01_Sneaker"}

var view: SubViewport
var camera: Camera3D
var c: SDCharacter
var cells: Array[Image] = []


func _initialize() -> void:
	_run()


func dress(more := {}) -> void:
	c.reset_all()
	for w: Dictionary in [BASE, more]:
		for slot: String in w:
			c.equip_id(slot, w[slot])


func look(at_y: float, distance: float) -> void:
	camera.position = Vector3(0, at_y, distance)


func shot(yaws: Array) -> void:
	for y: float in yaws:
		c.rotation_degrees.y = y
		for i in 2:
			await RenderingServer.frame_post_draw
		cells.append(view.get_texture().get_image())


func sheet(path: String, columns: int) -> void:
	var rows := ceili(cells.size() / float(columns))
	var all := Image.create(CELL.x * columns, CELL.y * rows, false, cells[0].get_format())
	for i in cells.size():
		all.blit_rect(cells[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(i % columns, i / columns) * CELL)
	all.save_png(path)
	print(path, " ", cells.size())
	cells.clear()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0]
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
	if what in ["", "sliders"]: await sliders(folder)
	if what in ["", "hats"]: await hats(folder)
	if what in ["", "motions"]: await motions(folder)
	if what in ["", "gear"]: await gear(folder)
	if what in ["", "files"]: files(folder)
	quit()


func sliders(folder: String) -> void:
	look(0.5, 3.0)
	for v: float in [-1.0, 1.0]:
		dress({"Upper": "Modern_16_School_Upper", "Lower": "Modern_16_School_Skirt"})
		for k: String in SDCharacter.BODY_SLIDERS: c.set_body(k, v)
		await shot([0, 90, 180])
	c.clear_body()
	c.male = true
	await shot([0, 90, 180])
	c.male = false
	dress()
	for n in 2:
		c.neck = n; c.arms_down = n
		await shot([0])
	dress({"Wing": "Wing_11_FairyButterfly2", "Tail": c.catalog.modules("Tail")[0].id})
	for v: float in [-1.0, 1.0]:
		c.set_shape("Wing", "Wing_Angle", v); c.set_shape("Tail", "Bend_Angle", v); c.set_shape("Tail", "Bend_Curve", v)
		await shot([90, 180])
	await sheet(folder.path_join("sliders_body.png"), 8)
	look(0.8, 1.5)
	dress({"EarSide": "Ears_01_ElfLong", "Horn": c.catalog.modules("Horn")[0].id, "EarTop": "Ears_20_CatTop"})
	await shot([0])
	for slot: String in ["Eyes", "EyeBrow", "EarSide", "EarTop", "Horn", "HairBack"]:
		for s: Array in c.sliders_of(slot):
			for v: float in [-1.0, 1.0]:
				c.set_shape(slot, s[1], v)
				await shot([60 if slot == "HairBack" else 0])
				if slot in ["Eyes", "EyeBrow"] and v > 0 and s[1] in ["Warp_Lid", "Warp_Angle"]:
					c.set_expression("Blink"); await shot([0]); c.set_expression("")
			c.set_shape(slot, s[1], 0)
	await sheet(folder.path_join("sliders_face.png"), 10)


func hats(folder: String) -> void:
	look(0.8, 1.9)
	for hat: Dictionary in c.catalog.modules("Hat"):
		for hair: Array in [["HairBack_06_LongStraight", ""], ["HairBack_09_SpikyLayers", ""], ["", "HairTwinTail_01"]]:
			dress({"Hat": hat.id, "HairBack": hair[0], "HairTail": hair[1]})
			var start := Time.get_ticks_msec()
			c.equip_id("Hat", hat.id)
			var spent := Time.get_ticks_msec() - start
			if hair[0] == "HairBack_09_SpikyLayers":
				for slot: String in ["HairFront", "HairBack", "HairBase"]: c.set_shape(slot, "VolumeUp", 1)
			print(hat.id, " ", hair, " ", spent, " ms, triangles ", c.triangle_count())
			await shot([0, 90, 180])
	await sheet(folder.path_join("hats.png"), 9)


func gear(folder: String) -> void:
	look(0.5, 3.3)
	for slot: String in SDGear.SLOTS:
		for m: Dictionary in c.catalog.modules(slot):
			dress({slot: m.id})
			await shot([0, 90, 180])
	await sheet(folder.path_join("gear.png"), 6)
	for m: Dictionary in c.catalog.data.motions:
		if m.item == "":
			continue
		for hand: String in ["HandRight", "HandLeft"]:
			dress({hand: m.item})
			c.play_motion(m.id)
			c.set_process(false)
			for part: float in [0.0, 0.3, 0.45]:
				c.show_motion_at(c.motion_length() * part)
				await shot([25 if hand == "HandRight" else -25])
			c.show_motion_at(c.motion_length() * 0.45)
			await shot([90])
	c.play_motion("")
	c.set_process(true)
	await sheet(folder.path_join("gear_motions.png"), 8)


func motions(folder: String) -> void:
	look(0.5, 3.3)
	dress({"Wing": "Wing_11_FairyButterfly2", "HairBack": "HairBack_02_Bob"})
	for m: Dictionary in c.catalog.data.motions:
		c.play_motion(m.id)
		c.set_process(false)
		for part: float in [0.0, 0.25, 0.45]:
			c.show_motion_at(c.motion_length() * part)
			await shot([25])
		c.show_motion_at(c.motion_length() * 0.45)
		await shot([90])
	c.play_motion("")
	c.set_process(true)
	await sheet(folder.path_join("motions.png"), 12)


func files(folder: String) -> void:
	dress({"Hat": "Hat_01_Cap", "Wing": "Wing_11_FairyButterfly2", "Tail": c.catalog.modules("Tail")[0].id})
	c.male = true
	c.set_color("Hair", Color("8a5fc7")); c.set_iris(3); c.set_pupil(1); c.set_expression("Smile")
	c.set_shape("Eyes", "Warp_Up", 0.5); c.set_shape("HairBack", "LengthUp", -0.7); c.set_body("Body_Hips", 0.4)
	c.neck = 0.2
	var before := c.to_preset()
	SDPreset.save("_check", before)
	c.male = false
	c.reset_all()
	c.apply_preset(SDPreset.read(SDPreset.file_of("_check")))
	SDPreset.remove("_check")
	var after := c.to_preset()
	print("saved and loaded: ", "same" if JSON.stringify(before, "", true) == JSON.stringify(after, "", true) else "DIFFERENT")
	c.rotation_degrees.y = 0
	print("glb: ", error_string(SDExporter.write(c, "Check", folder.path_join("check.glb"))))
	c.randomize_look()
