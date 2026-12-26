extends SceneTree
## The small pictures on the cards of clothes, shoes, gloves and hats, framed and lit like those of the Unity version (ThumbnailBaker.cs).
## godot --path . --disable-vsync --script tools/make_thumbnails.gd -- <folder> <starts of the part names to draw ...>

# slot: camera turned to the right side of the character (degrees), its height, how far away it is
const FRAMES := {"Upper": [15, 0.50, 1.25], "Lower": [15, 0.24, 1.5], "Hands": [25, 0.42, 1.4], "Shoes": [35, 0.045, 0.95], "Hat": [25, 0.84, 1.5]}


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var view := SubViewport.new()
	view.size = Vector2i(256, 256); view.msaa_3d = Viewport.MSAA_8X; view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.92, 0.945, 0.98)
	view.add_child(world)
	var light := DirectionalLight3D.new()
	view.add_child(light)
	light.look_at_from_position(Vector3(-0.25, 0.6, 0.8), Vector3.ZERO)
	var camera := Camera3D.new()
	camera.fov = 24; camera.near = 0.05; camera.far = 20
	view.add_child(camera)
	var c := SDCharacter.new()
	view.add_child(c)
	await process_frame
	c.set_process(false)
	var n := 0
	for slot: String in FRAMES:
		var f: Array = FRAMES[slot]
		var at := Vector3(0, f[1] + 0.035, 0)
		camera.look_at_from_position(at + Vector3(0, 0, f[2]).rotated(Vector3.UP, deg_to_rad(-f[0])), at)
		for m: Dictionary in c.catalog.modules(slot):
			if not Array(args.slice(1)).any(func(start: String) -> bool: return m.id.begins_with(start)):
				continue
			c.male = m.get("male_only", false)
			c.reset_all()
			c.equip("HairBack", -1)
			c.equip_id(slot, m.id)
			c.swing.settle()
			for i in 2: await RenderingServer.frame_post_draw
			var picture := view.get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			picture.save_png(args[0].path_join(m.id + ".png"))
			n += 1
	print("thumbnails ", n)
	quit()
