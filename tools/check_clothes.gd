extends SceneTree
## Pictures of the clothes added in 0.2.2 in many builds, motions and mixtures, and checks of copies and files made from them.
## godot --path . --disable-vsync --script tools/check_clothes.gd -- <folder> [builds|motions|mixed|checks|light]

const CELL := Vector2i(260, 300)
const SETS := {
	"fatigues": {"Upper": "Modern_11_Fatigue_Upper", "Lower": "Modern_12_Fatigue_Lower", "Shoes": "Shoes_08_Boots"},
	"vest": {"Upper": "Modern_13_FatigueVest_Upper", "Lower": "Modern_12_Fatigue_Lower", "Shoes": "Shoes_01_Sneaker", "Hat": "Hat_12_BallisticCover"},
	"qipao": {"Upper": "Modern_14_Qipao_Full", "Shoes": "Shoes_10_HighHeel"},
}
const HEAD := {"HairFront": "HairFront_02_Straight", "HairBack": "HairBack_02_Bob", "Eyes": "Eyes_01_Lively", "EyeBrow": "Brows_01_Lively", "Mouth": "Mouth_01_Lively"}

var view: SubViewport
var camera: Camera3D
var c: SDCharacter
var cells: Array[Image] = []
var failed := 0


func _initialize() -> void:
	_run()


func _check(what: String, ok: bool) -> void:
	print("ok " if ok else "FAILED ", what)
	failed += int(not ok)


func dress(worn: Dictionary, male := false) -> void:
	c.play_motion("")
	c.vinyl = false
	c.male = male
	c.reset_all()
	for w: Dictionary in [HEAD, worn]:
		for slot: String in w: c.equip_id(slot, w[slot])


func shot(yaws: Array) -> void:
	for y: float in yaws:
		c.rotation_degrees.y = y
		c.swing.settle()
		if c.vinyl: c.refresh_look()
		for i in 2: await RenderingServer.frame_post_draw
		cells.append(view.get_texture().get_image())


func sheet(path: String, columns: int) -> void:
	var all := Image.create(CELL.x * columns, CELL.y * ceili(cells.size() / float(columns)), false, cells[0].get_format())
	for i in cells.size(): all.blit_rect(cells[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(i % columns, i / columns) * CELL)
	all.save_png(path)
	print(path, " ", cells.size())
	cells.clear()


func builds(folder: String) -> void:
	for name: String in SETS:
		for male: bool in [false, true]:
			dress(SETS[name], male)
			await shot([0, 90, 180])
			c.vinyl = true; await shot([30]); c.vinyl = false
			for v: float in [-1.0, 1.0]:
				for key: String in SDCharacter.BODY_SLIDERS:
					if key != "Body_Muscle": c.set_body(key, v)
				await shot([20, 200])
			c.clear_body(); c.set_body("Body_Muscle", 1)
			await shot([20, 200])
	await sheet(folder.path_join("clothes_builds.png"), 10)


func motions(folder: String) -> void:
	for name: String in SETS:
		for male: bool in [false, true]:
			dress(SETS[name], male)
			for id: String in ["Sit_Ground", "Sit_Chair", "Run", "Squat", "Rifle_Aim"]:
				if c.catalog.data.motions.find_custom(func(m: Dictionary) -> bool: return m.id == id) < 0:
					_check("motion " + id, false); continue
				c.play_motion(id); c.show_motion_at(c.motion_length() * 0.4)
				await shot([25, 205])
	await sheet(folder.path_join("clothes_motions.png"), 10)


func mixed(folder: String) -> void:
	var list := [["Modern_11_Fatigue_Upper", "Modern_04_Jeans_Lower"], ["Modern_11_Fatigue_Upper", "Modern_05_Shorts_Lower"], ["Modern_11_Fatigue_Upper", "Modern_07_Skirt_Lower"], ["Modern_13_FatigueVest_Upper", "Modern_04_Jeans_Lower"], ["Modern_13_FatigueVest_Upper", "Modern_16_School_Skirt"],
		["Modern_02_Hoodie_Upper", "Modern_12_Fatigue_Lower"], ["Modern_03_Tshirt_Upper", "Modern_12_Fatigue_Lower"], ["Fantasy_01_Plate_Upper", "Modern_12_Fatigue_Lower"], ["Modern_14_Qipao_Full", ""], ["", "Modern_12_Fatigue_Lower"]]
	for pair: Array in list:
		for shoes: String in ["Shoes_08_Boots", "Shoes_13_Armor"]:
			dress({"Upper": pair[0], "Lower": pair[1], "Shoes": shoes}, pair[0] in ["Fantasy_01_Plate_Upper", ""])
			_check("%s with %s" % pair, c.worn_id("Upper") == pair[0] and c.worn_id("Lower") == pair[1])
			await shot([20, 200])
	await sheet(folder.path_join("clothes_mixed.png"), 10)


func checks(folder: String) -> void:
	dress(SETS.fatigues); c.equip_id("Upper", "Modern_14_Qipao_Full")
	_check("the qipao takes the place of trousers", c.get_equipped("Lower") < 0)
	c.equip_id("Lower", "Modern_12_Fatigue_Lower")
	_check("trousers take the place of the qipao", c.worn_id("Upper") != "Modern_14_Qipao_Full")
	for name: String in SETS:
		for soft: bool in [false, true]:
			dress(SETS[name]); c.vinyl = soft
			for slot: String in ["Upper", "Lower", "Hat"]:
				for channel: String in c.channels_of(slot):
					if channel.begins_with(slot + "/"):
						c.set_color(channel, Color.MAGENTA)
						_check(name + " " + channel, c.get_color(channel).is_equal_approx(Color.MAGENTA) and c.outfit_color_name(channel) != channel.get_slice("/", 1))
						c._colors.erase(channel)
			c._apply_colors()
			await shot([0])
			var j := SDMerger.merge(c)
			c.visible = false; j.visible = true
			for i in 3: await RenderingServer.frame_post_draw
			cells.append(view.get_texture().get_image())
			c.visible = true
			var off: float = cells[-2].compute_image_metrics(cells[-1], false).mean
			_check("%s merged, soft %s: off by %.3f" % [name, soft, off], off < 0.6)
			j.free()
		_check(name + " GLB", SDExporter.write(c, name, folder.path_join(name + ".glb")) == OK)
	await sheet(folder.path_join("clothes_merged.png"), 6)


## The parts that got fewer triangles. Run it in an old and a new project with two folders, then compare the pictures.
func light(folder: String) -> void:
	for worn: Dictionary in [{"Hat": "Hat_10_Ballistic"}, {"Hat": "Hat_11_BallisticBlack"}, {"Hat": "Hat_12_BallisticCover"}, {"Lower": "Modern_16_School_Skirt"}, {"Lower": "Modern_17_Soccer_Lower"}, {"Lower": "Modern_18_Basketball_Lower"}, {"Lower": "Modern_19_Baseball_Lower"}]:
		dress({"Upper": "Modern_03_Tshirt_Upper", "Lower": "Modern_04_Jeans_Lower", "Shoes": "Shoes_01_Sneaker"}.merged(worn, true))
		var n := 0
		for m: MeshInstance3D in c._worn[worn.keys()[0]].meshes:
			for s in m.mesh.get_surface_count(): n += m.mesh.surface_get_array_index_len(s) / 3
		print(worn.values()[0], " triangles ", n)
		await shot([0, 90, 180])
		if worn.has("Lower"):
			c.play_motion("Squat"); c.show_motion_at(c.motion_length() * 0.4)
		else:
			c.vinyl = true
		await shot([30])
	await sheet(folder.path_join("light.png"), 7)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var what := args[1] if args.size() > 1 else ""
	view = SubViewport.new()
	view.size = CELL; view.msaa_3d = Viewport.MSAA_4X; view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("dce7f5")
	view.add_child(world)
	var light_from := DirectionalLight3D.new()
	light_from.rotation_degrees = Vector3(-38, -25, 0)
	view.add_child(light_from)
	camera = Camera3D.new(); camera.fov = 24; camera.position = Vector3(0, 0.5, 2.5)
	view.add_child(camera)
	c = SDCharacter.new()
	view.add_child(c)
	await process_frame
	c.set_process(false)
	for name: String in ["builds", "motions", "mixed", "checks", "light"]:
		if what in ["", name]: await call(name, args[0])
	print("failed ", failed)
	quit(1 if failed else 0)
