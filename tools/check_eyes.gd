extends SceneTree
## Every pair of eyes looking in all directions, for the character and its merged copy.
## godot --path . --script tools/check_eyes.gd -- <folder>

const CELL := Vector2i(300, 170)
const WAYS := [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1), Vector2(-1, -1)]

var view: SubViewport


func _initialize() -> void:
	_run()


func shot() -> Image:
	for i in 2:
		await RenderingServer.frame_post_draw
	return view.get_texture().get_image()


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
	camera.fov = 9
	camera.position = Vector3(0, 0.74, 1.9)
	view.add_child(camera)
	var c := SDCharacter.new()
	c.hair_swing = false      # pictures of the same moment; check_hair.gd looks at the swinging
	view.add_child(c)
	await process_frame
	var failed := 0
	var count := c.catalog.modules("Eyes").size()
	var columns := WAYS.size() + 3
	var all := Image.create(CELL.x * columns, CELL.y * count, false, Image.FORMAT_RGBA8)
	for i in count:
		c.reset_all()
		c.equip("HairFront", -1); c.equip("Eyes", i); c.equip("Blush", i % 4)
		c.set_iris(i)
		for k in columns:
			c.rotation_degrees.y = 0
			c.set_expression("")
			c.clear_shapes("Eyes")
			c.look(WAYS[k] if k < WAYS.size() else Vector2(1, -0.5))
			if k == WAYS.size(): c.rotation_degrees.y = 50
			if k == WAYS.size() + 1: c.set_expression("O_O")
			if k == WAYS.size() + 2: c.set_shape("Eyes", "Warp_Angle", 1); c.set_shape("Eyes", "Warp_Lid", 1)
			var a := await shot()
			var m := SDMerger.merge(c)
			c.visible = false
			var b := await shot()
			m.free()
			c.visible = true
			var off := 0
			for y in CELL.y:
				for x in CELL.x:
					var d := a.get_pixel(x, y) - b.get_pixel(x, y)
					if maxf(absf(d.r), maxf(absf(d.g), absf(d.b))) > 0.05: off += 1
			if off > 20:
				failed += 1
				print("FAILED eyes ", i, " picture ", k, ": the merged copy differs in ", off, " pixels")
			a.convert(Image.FORMAT_RGBA8)
			all.blit_rect(a, Rect2i(Vector2i.ZERO, CELL), Vector2i(k, i) * CELL)
	all.save_png(OS.get_cmdline_user_args()[0].path_join("eyes.png"))
	print("failed ", failed)
	quit(1 if failed else 0)
