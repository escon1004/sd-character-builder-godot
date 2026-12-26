extends SceneTree
## Checks the muscles: alone, dressed, in both looks, with the full beard and the grey eyes, merged and saved. Takes pictures.
## godot --path . --disable-vsync --script tools/check_muscles.gd -- <folder> [checks]

const CELL := Vector2i(300, 340)
const BASE := {"HairFront": "HairFront_06_Messy", "HairBack": "HairBack_09_SpikyLayers", "Eyes": "Eyes_03_Sharp", "EyeBrow": "Brows_03_Sharp", "Mouth": "Mouth_01_Lively", "Lower": "Modern_04_Jeans_Lower", "Shoes": "Shoes_01_Sneaker"}
const TOP := {"Upper": "Modern_02_Hoodie_Upper"}
const FACE := [0.78, 1.25]
const WHOLE := [0.55, 2.3]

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


func dress(more := {}, male := true) -> void:
	c.vinyl = false
	c.male = male
	c.reset_all()
	for w: Dictionary in [BASE, more]:
		for slot: String in w: c.equip_id(slot, w[slot])


func shot(at: Array, yaws: Array) -> void:
	camera.position = Vector3(0, at[0], at[1])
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


func surfaces(j: Node) -> int:
	var n := 0
	for m: MeshInstance3D in j.find_children("*", "MeshInstance3D", true, false): n += m.mesh.get_surface_count()
	return n


func _run() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	view = SubViewport.new()
	view.size = CELL; view.msaa_3d = Viewport.MSAA_4X; view.own_world_3d = true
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
	camera = Camera3D.new(); camera.fov = 24
	view.add_child(camera)
	c = SDCharacter.new()
	view.add_child(c)
	await process_frame
	c.set_process(false)

	if "checks" not in OS.get_cmdline_user_args(): await pictures(folder)
	await checks(folder)
	print("failed ", failed)
	quit(1 if failed else 0)


func pictures(folder: String) -> void:
	for soft: bool in [false, true]:
		dress(TOP.merged({"Beard": "Beard_14_Full"})); c.vinyl = soft
		await shot(FACE, [0, 60, 180])
	await sheet(folder.path_join("full_beard.png"), 6)
	var t0 := Time.get_ticks_msec()
	for i in 10: c.set_body("Body_Muscle", 0.5 + i * 0.05)
	print("one step of the muscle slider: ", (Time.get_ticks_msec() - t0) / 10.0, " ms")
	for soft: bool in [false, true]:
		for v: float in [0.0, 0.5, 1.0]:
			dress(); c.vinyl = soft; c.set_body("Body_Muscle", v)
			await shot(WHOLE, [0, 45, 90, 180])
	await sheet(folder.path_join("muscle.png"), 12)
	var tops := c.catalog.modules("Upper")
	for i in range(0, tops.size(), maxi(1, tops.size() / 12)):
		dress({"Upper": tops[i].id}); c.set_body("Body_Muscle", 1)
		await shot(WHOLE, [30, 200])
	await sheet(folder.path_join("muscle_dressed.png"), 12)
	for id in ["스틸 회색", c.catalog.data.irises[0].label]:
		for eyes: String in ["Eyes_01_Lively", "Eyes_03_Sharp"]:
			dress(TOP.merged({"Eyes": eyes})); c.set_iris(c.catalog.data.irises.find_custom(func(x: Dictionary) -> bool: return x.label == id))
			for to: Vector2 in [Vector2.ZERO, Vector2(1, 0.5)]:
				c.look(to); await shot([0.8, 0.9], [0])
	await sheet(folder.path_join("steel.png"), 8)


func checks(folder: String) -> void:
	# At 0 nothing is left of either, also after they were used
	for soft: bool in [false, true]:
		dress(TOP.merged({"Beard": "Beard_10_Short"})); c.vinyl = soft
		await shot(WHOLE, [20])
		var j := SDMerger.merge(c); var plain := surfaces(j); j.free()
		c.set_body("Body_Muscle", 1)
		c.set_body("Body_Muscle", 0)
		await shot(WHOLE, [20])
		_check("back to 0, soft %s" % soft, cells[0].compute_image_metrics(cells[1], false).max == 0)
		j = SDMerger.merge(c); _check("merged at 0: %d surfaces" % surfaces(j), surfaces(j) == plain); j.free(); cells.clear()
		# Merged copy with both
		dress({"Beard": "Beard_14_Full"}); c.vinyl = soft
		c.set_body("Body_Muscle", 0.6)
		await shot(WHOLE, [0])
		j = SDMerger.merge(c); view.add_child(j) if j.get_parent() == null else null
		c.visible = false
		for i in 3: await RenderingServer.frame_post_draw
		cells.append(view.get_texture().get_image())
		c.visible = true
		print("merged with both: ", surfaces(j), " surfaces")
		_check("merged looks the same, soft %s: %.3f" % [soft, cells[0].compute_image_metrics(cells[1], false).mean], cells[0].compute_image_metrics(cells[1], false).mean < 0.6)
		j.free()
		await sheet(folder.path_join("merged_%s.png" % soft), 2)
	# Saved and loaded, exported. Loading puts the parts on in another order, which alone may change a few pixels where two of them touch.
	for v: float in [0.0, 0.4]:
		dress({"Beard": "Beard_14_Full"}); c.set_body("Body_Muscle", v)
		var before := c.to_preset()
		await shot(WHOLE, [0])
		for i in 2:
			c.reset_all(); c.apply_preset(before)
			await shot(WHOLE, [0])
		_check("saved and loaded: same choices", JSON.stringify(before, "", true) == JSON.stringify(c.to_preset(), "", true))
		var off := cells[0].compute_image_metrics(cells[1], false)
		_check("saved and loaded %s: off by %.5f, at most %d" % [v, off.mean, off.max], off.mean < 0.001)
		_check("loaded twice", cells[1].compute_image_metrics(cells[2], false).mean < 0.001)
		cells.clear()
	_check("GLB", SDExporter.write(c, "Muscles", folder.path_join("muscles.glb")) == OK)
