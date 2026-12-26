extends SceneTree
## Looks for holes at the edges of the basic clothes and for skin that comes through them, in motions, builds and boots.
## Skin is painted red, the basic clothes green, everything seen from behind blue: blue is a hole.
## godot --path . --disable-vsync --script tools/check_skin.gd -- <folder> [catalog.json of an older version to compare with]

const CELL := Vector2i(190, 220)
const MOTIONS := ["", "Pistol_Aim", "Rifle_Aim", "Crawl", "Walk", "Sit_Ground"]
const BUILDS := [0.0, -1.0, 1.0]
const EXTRA := [{}, {"Shoes": "Shoes_08_Boots"}, {"Lower": "Modern_07_Skirt_Lower"}, {"Shoes": "Shoes_13_Armor", "Lower": "Modern_05_Shorts_Lower"}]
const YAWS := [0.0, 60.0, 120.0, 180.0, 270.0]

var view: SubViewport
var camera: Camera3D
var c: SDCharacter
var old := {}
var now := {}
var failed := 0
var paints := {}


func _initialize() -> void:
	_run()


func _check(what: String, ok: bool) -> void:
	if not ok:
		failed += 1
		print("FAILED ", what)


func paint(color: Color) -> Material:
	if not paints.has(color):
		var front := StandardMaterial3D.new()
		front.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		front.albedo_color = color
		var back := front.duplicate() as StandardMaterial3D
		back.albedo_color = Color.BLUE
		back.cull_mode = BaseMaterial3D.CULL_FRONT
		if color != Color.WHITE: front.next_pass = back
		paints[color] = front
	return paints[color]


func shot() -> Image:
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()


## [red, green, blue] pixels
func count(picture: Image) -> Array:
	picture.convert(Image.FORMAT_RGB8)
	var d := picture.get_data()
	var n := [0, 0, 0]
	for i in range(0, d.size(), 3):
		if d[i] > 200 and d[i + 1] < 60: n[0] += 1
		elif d[i] < 60 and d[i + 1] > 200: n[1] += 1
		elif d[i] < 60 and d[i + 2] > 200: n[2] += 1
	return n


func dress(male: bool, extra: Dictionary, size: float, motion: String) -> void:
	c.male = male
	c.reset_all()
	for slot: String in extra: c.equip_id(slot, extra[slot])
	for key: String in SDCharacter.BODY_SLIDERS: c.set_body(key, size)
	c.play_motion(motion)
	if motion != "": c.show_motion_at(c.motion_length() * 0.4)
	camera.position = Vector3(0, 0.45, 3.2)


func colours() -> void:
	for m: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
		m.material_override = paint(Color.WHITE)
		if m.mesh == c._torso.mesh: m.material_override = paint(Color.RED)
	for m: MeshInstance3D in c._worn.Inner.meshes: m.material_override = paint(Color.GREEN)


func plain() -> void:
	for m: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false): m.material_override = null


## Covers of the older version, and no skin going inwards.
func use(which: Dictionary) -> void:
	for m: Dictionary in c.catalog.modules("Inner"):
		if which.has(m.id): m.covers = which[m.id]
	c._hide_skin()
	if which == old and not old.is_empty():
		c._torso.sink(PackedByteArray()); c._torso.reapply()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	view = SubViewport.new()
	view.size = CELL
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
	camera.fov = 22
	view.add_child(camera)
	c = SDCharacter.new()
	c.hair_swing = false
	view.add_child(c)
	await process_frame
	c.set_process(false)      # both versions in the same moment of a motion
	for m: Dictionary in c.catalog.modules("Inner"): now[m.id] = m.covers
	if args.size() > 1:
		for s: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(args[1])).slots:
			if s.id == "Inner":
				for m: Dictionary in s.modules: old[m.id] = m.covers
	# The file holds the same skin
	var usual := c.arms_down
	dress(false, {"Shoes": "Shoes_08_Boots"}, 0, "")
	_check("GLB written", SDExporter.write(c, "Skin", args[0].path_join("skin.glb")) == OK)
	var state := GLTFState.new()
	var reader := GLTFDocument.new()
	_check("GLB read", reader.append_from_file(args[0].path_join("skin.glb"), state) == OK)
	var file := reader.generate_scene(state)
	c.arms_down = 0      # files stand in a T-pose
	colours()
	for m: MeshInstance3D in file.find_children("*", "MeshInstance3D", true, false):
		m.material_override = paint(Color.RED if String(m.name).begins_with("RoundBody") else Color.GREEN if String(m.name).begins_with("Inner") else Color.WHITE)
	for y: float in YAWS:
		c.rotation_degrees.y = y; file.rotation_degrees.y = y
		var a := count(await shot())
		c.visible = false; view.add_child(file)
		var b := count(await shot())
		view.remove_child(file); c.visible = true
		print("parts and file [skin, basic clothes, seen from behind] ", a, " ", b)
		_check("same skin in the file", range(3).all(func(i: int) -> bool: return absi(a[i] - b[i]) <= 8))
	c.arms_down = usual
	file.free()
	if args.size() > 2: print("failed ", failed); quit(); return
	var worst: Array = []
	var all := [[0, 0, 0], [0, 0, 0]]
	for male in [false, true]:
		for extra: Dictionary in EXTRA:
			for size: float in BUILDS:
				for motion: String in MOTIONS:
					dress(male, extra, size, motion)
					var n := [[0, 0, 0], [0, 0, 0]]
					for way in (2 if old else 1):
						use(old if way else now)
						colours()
						for y: float in YAWS:
							c.rotation_degrees.y = y
							var k := count(await shot())
							for i in 3: n[way][i] += k[i]; all[way][i] += k[i]
					worst.append([n[0][2] - n[1][2], n[0], n[1], male, extra, size, motion])
					use(now)
	print("new, older version [skin, basic clothes, seen from behind]: ", all)
	worst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for w: Array in worst.slice(0, 6): print(w)
	if old: _check("no new holes", worst[0][0] < 12)

	# Boots on and off again change the skin back
	dress(false, {}, 0, "")
	var before := c._torso.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	c.equip_id("Shoes", "Shoes_08_Boots"); c.equip_id("Inner", "Inner_02_Briefs"); c.equip("Shoes", -1); c.equip_id("Inner", "Inner_01_Swimsuit")
	_check("the same skin again after changing", before == c._torso.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])

	# Pictures: older version, new, merged copy
	plain()
	view.size = Vector2i(420, 420); view.msaa_3d = Viewport.MSAA_4X
	var cells: Array[Image] = []
	for look: Array in [[{"Lower": "Modern_04_Jeans_Lower"}, "Pistol_Aim", [0.0, 50.0, 90.0]], [{"Lower": "Modern_07_Skirt_Lower", "Shoes": "Shoes_08_Boots"}, "Crawl", [0.0, 60.0, 90.0]], [{"Lower": "Modern_07_Skirt_Lower", "Shoes": "Shoes_08_Boots"}, "Walk", [20.0, 90.0, 180.0]]]:
		for way in ([1, 0, 2] if old else [0, 2]):
			dress(false, look[0], 0, look[1])
			camera.position = Vector3(0, 0.35 if look[1] == "Crawl" else 0.52, 2.0)
			use(old if way == 1 else now)
			var shown: Node3D = c
			if way == 2:
				var j := SDMerger.merge(c)
				if j.get_parent() == null: view.add_child(j)
				j.play_motion(look[1]); j.set_process(false); j.show_motion_at(c.motion_length() * 0.4)
				c.visible = false; shown = j
			for y: float in look[2]:
				shown.rotation_degrees.y = y
				await shot()
				cells.append(await shot())
			if way == 2:
				for i in 3: _check("merged looks the same " + look[1], cells[-1 - i].compute_image_metrics(cells[-4 - i], false).mean < 0.5)
				shown.free(); c.visible = true
	var columns := 9 if old else 6
	var sheet := Image.create(420 * columns, 420 * 3, false, cells[0].get_format())
	for i in cells.size(): sheet.blit_rect(cells[i], Rect2i(0, 0, 420, 420), Vector2i(i % columns, i / columns) * 420)
	sheet.save_png(args[0].path_join("skin.png"))
	print("failed ", failed)
	quit(1 if failed else 0)
