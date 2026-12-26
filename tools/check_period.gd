extends SceneTree
## Pictures of all outfits of past times: from the front and the back with the hat, squatting, running, on a male.
## godot --path . --disable-vsync --script tools/check_period.gd -- <folder>

const CELL := Vector2i(200, 260)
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
	await period(args[0])
	print("failed ", failed)
	quit(1 if failed else 0)


func period(folder: String) -> void:
	var sets := {}
	var form := RegEx.create_from_string("^(Hat_)?((CR|MD|RM|RY|SJ|SA|TK)_\\d+)")
	for slot: Dictionary in c.catalog.data.slots:
		for m: Dictionary in slot.modules:
			var found := form.search(m.id)
			if found: sets.get_or_add(found.get_string(2), {})[slot.id] = m.id
	var page := 0
	for name: String in sets:
		dress(sets[name])
		for slot: String in sets[name]: _check("%s %s" % [name, slot], c.worn_id(slot) == sets[name][slot])
		await shot([20, 200])
		c.play_motion("Squat"); c.show_motion_at(c.motion_length() * 0.5)
		await shot([20, 200])
		dress(sets[name], true)
		c.play_motion("Run"); c.show_motion_at(c.motion_length() * 0.25)
		await shot([90])
		if cells.size() == 100 or name == sets.keys().back():
			await sheet(folder.path_join("period_%d.png" % page), 10); page += 1
	print("sets ", sets.size())
