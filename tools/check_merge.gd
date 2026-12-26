extends SceneTree
## Compares characters with their merged copies, pixel by pixel, and measures what merging saves.
## godot --path . --disable-vsync --script tools/check_merge.gd -- <folder>

const CELL := Vector2i(300, 380)
const CAST := preload("res://tools/store_characters.gd").CAST

var view: SubViewport
var camera: Camera3D
var c: SDCharacter
var joined: SDMergedCharacter
var failed := 0
var cells: Array[Image] = []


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


## Puts a merged copy in place of the character, in the same motion.
func merge() -> void:
	joined = SDMerger.merge(c)
	c.visible = false
	if c.get_motion() != "":
		joined.play_motion(c.get_motion())
		joined.set_process(false)
		joined.show_motion_at(0.4)


## Takes the same picture of the parts and of the merged meshes.
func compare(what: String, yaws: Array, keep := false) -> void:
	for y: float in yaws:
		c.rotation_degrees.y = y
		var a := await shot()
		merge()
		var b := await shot()
		joined.free()
		c.visible = true
		var off := 0
		for py in a.get_height():
			for px in a.get_width():
				var d := a.get_pixel(px, py) - b.get_pixel(px, py)
				if maxf(absf(d.r), maxf(absf(d.g), absf(d.b))) > 0.03:
					off += 1
		if keep or off > 40:
			cells.append(a); cells.append(b)
		if off > 0:
			print(what, " ", y, ": ", off, " pixels differ")
		_check("%s %d looks the same" % [what, y], off <= 40)


func dress(one: Dictionary) -> void:
	c.reset_all()
	for slot: String in one.wear:
		c.equip_id(slot, one.wear[slot])
	c.set_color("Hair", Color(one.hair))
	c.set_iris(one.iris)


## 20 walking characters, before and after.
func measure() -> void:
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), true)
	var crowd: Array[SDCharacter] = []
	for i in 20:
		var d := SDCharacter.new()
		view.add_child(d)
		d.position = Vector3((i % 5 - 2) * 0.5, 0, -(i / 5))
		d.equip("Upper", i % 8); d.equip("Lower", i % 8)
		d.play_motion("Walk")
		crowd.append(d)
	c.visible = false
	var copies: Array[SDMergedCharacter] = []
	for round in 2:
		if round == 1:
			for d in crowd:
				copies.append(SDMerger.merge(d))
				copies[-1].play_motion("Walk")
				d.free()
		for i in 10: await process_frame
		var draw := 0.0
		var start := Time.get_ticks_usec()
		for i in 60:
			await process_frame
			draw += RenderingServer.viewport_get_measured_render_time_cpu(view.get_viewport_rid())
		var calls := 0
		for d in (copies if round else crowd): calls += d.draw_count()
		print("20 walking, ", "merged" if round else "parts", ": draw calls ", calls, ", drawing on the CPU %.2f ms, whole frame %.2f ms" % [draw / 60, (Time.get_ticks_usec() - start) / 60000.0])
	for d in copies: d.free()
	c.visible = true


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
	camera = Camera3D.new()
	camera.fov = 24
	camera.position = Vector3(0, 0.5, 3.1)
	view.add_child(camera)
	c = SDCharacter.new()
	c.hair_swing = false      # pictures of the same moment; check_hair.gd looks at the swinging
	view.add_child(c)
	await process_frame
	await _begin()


func _begin() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	for name: String in CAST:
		dress(CAST[name])
		var parts := c.draw_count()
		var start := Time.get_ticks_usec()
		merge()
		print(name, ": draw calls ", parts, " -> ", joined.draw_count(), ", merging took ", (Time.get_ticks_usec() - start) / 1000, " ms")
		_check(name + " needs few draw calls", joined.draw_count() <= 5)
		joined.free(); c.visible = true
		await compare(name, [0, 90, 180], true)

	dress(CAST.school)
	for x in SDCharacter.EXPRESSIONS:
		c.set_expression(x)
		await compare("expression '%s'" % x, [0], true)
	c.set_expression("")
	merge()
	for x in ["Blink", "O_O", ""]:      # set on the copy itself
		c.set_expression(x); joined.set_expression(x)
		c.visible = true; joined.visible = false
		var a := await shot()
		c.visible = false; joined.visible = true
		var b := await shot()
		_check("expression set on the copy: " + x, a.compute_image_metrics(b, false).max < 200 and a.compute_image_metrics(b, false).mean < 0.05)
	# The copy stands on its own.
	var before := await shot()
	c.set_color("Hair", Color.RED); c.equip("Shoes", 3); c.set_iris(5)
	c.visible = false
	_check("changes of the source leave the copy alone", before.get_data() == (await shot()).get_data())
	joined.play_motion("Walk"); joined.play_motion("")
	_check("stands again after a motion", before.get_data() == (await shot()).get_data())
	joined.free(); c.visible = true

	# Everything that changes shape: build, sliders, warped eyes, hats, wings, tail, male, gear, motions.
	dress(CAST.elf)
	c.male = true
	c.set_body("Body_Waist", -0.8); c.set_body("Body_Hips", 0.9)
	for slot: String in ["Eyes", "EyeBrow", "EarSide", "HairBack", "HairFront", "Wing"]:
		for p: Array in c.sliders_of(slot):
			c.set_shape(slot, p[1], 0.7)
	await compare("sliders", [0, 120], true)
	dress(CAST.knight)
	c.equip("HandRight", c.catalog.find("HandRight", c.catalog.modules("HandRight")[0].id))
	c.equip("Back", 1); c.equip("Tail", 2)
	for m: Dictionary in c.catalog.data.motions:
		c.play_motion(m.id)
		c.set_process(false)
		c.show_motion_at(0.4)
		await compare(m.id, [25], m.id in ["Walk", "Run"])
	# Gear in every place, in either hand, moved and resized.
	for item: Array in [["HandRight", 0], ["HandLeft", 0], ["HandRight", 2], ["HandLeft", 2], ["HandRight", 3], ["HandLeft", 3]]:
		dress(CAST.hoodie)
		c.equip(item[0], item[1]); c.set_shape(item[0], "Gear_Size", 0.3); c.set_shape(item[0], "Gear_Tilt", 0.1)
		c.equip("Waist", 0)
		for id in ["Sword_Slash", "Pistol_Aim", "Rifle_Aim"]:
			c.play_motion(id); c.show_motion_at(0.4)
			await compare("%s %s %s" % [c.worn_id(item[0]), item[0], id], [30], id == "Rifle_Aim")
	c.play_motion(""); c.set_process(true)
	for i in c.catalog.modules("Hat").size():
		dress(CAST.hoodie)
		c.equip("Hat", i)
		await compare("hat %d" % i, [20], i < 2)
	# See-through parts: blush under a glass visor, and the skin of a wing.
	dress(CAST.android)
	var seen := {}
	for slot: String in ["Blush", "Hat", "Wing"]:
		for i in c.catalog.modules(slot).size():
			c.equip(slot, i)
			for t in c._tinted:
				if SDCharacter.is_clear(t.material) and not seen.has(t.material.resource_name):
					seen[t.material.resource_name] = true
					await compare("clear " + t.material.resource_name, [15, 200], true)
					merge(); print("draw calls with ", t.material.resource_name, " ", joined.draw_count()); joined.free(); c.visible = true
	_check("all see-through materials seen", seen.has("HatVisor") and seen.has("WingMembrane") and seen.size() > 2)

	seed(7)
	for i in 12:
		c.randomize_look()
		for slot: String in ["Upper", "Lower", "Shoes", "Hands"]:
			c.equip(slot, randi() % c.catalog.modules(slot).size())
		await compare("random %d" % i, [randf_range(-60, 60)], i < 3)

	await measure()
	var rows := ceili(cells.size() / 10.0)
	var all := Image.create(CELL.x * 10, CELL.y * rows, false, cells[0].get_format())
	for i in cells.size():
		all.blit_rect(cells[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(i % 10, i / 10) * CELL)
	all.save_png(folder.path_join("merge.png"))
	print("pictures ", cells.size(), ", failed ", failed)
	quit(1 if failed else 0)
