extends "res://tools/check_merge.gd"
## Zombies and worn-out clothes: undo, saving, both looks, merged copies, motions and every outfit as rags.
## godot --path . --disable-vsync --script tools/check_zombie.gd -- <folder>


func sheet(path: String, columns: int) -> void:
	var all := Image.create(CELL.x * columns, CELL.y * ceili(cells.size() / float(columns)), false, cells[0].get_format())
	for i in cells.size(): all.blit_rect(cells[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(i % columns, i / columns) * CELL)
	all.save_png(path)
	print(path, " ", cells.size())
	cells.clear()


func keep(yaws: Array) -> void:
	for y: float in yaws:
		c.rotation_degrees.y = y
		cells.append(await shot())


func soft_difference() -> int:
	c.rotation_degrees.y = 20
	var a := await shot()
	merge()
	var b := await shot()
	joined.free()
	c.visible = true
	var off := 0
	for py in a.get_height():
		for px in a.get_width():
			var d := a.get_pixel(px, py) - b.get_pixel(px, py)
			off += int(maxf(absf(d.r), maxf(absf(d.g), absf(d.b))) > 0.03)
	cells.append(a); cells.append(b)
	return off


func _text() -> String:
	var p := c.to_preset()
	for k: String in ["colors", "shapes"]: p[k].sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.values()[0] < b.values()[0])
	return JSON.stringify(p)


func _begin() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	c.set_process(false)
	# Undo gives everything back, also after pressing twice; without clothes a shirt and jeans are lent.
	var bare := _text()
	c.make_zombie(); c.make_zombie()
	_check("clothes to tear", c.worn_id("Upper") == "Modern_03_Tshirt_Upper" and c.worn_id("Lower") == "Modern_04_Jeans_Lower")
	c.make_zombie(false)
	_check("bare again", _text() == bare)
	dress(CAST.school)
	var before := _text()
	c.make_zombie()
	_check("keeps its clothes", c.worn_id("Upper") == CAST.school.wear.Upper)
	await keep([0, 40, 180])
	var dead := c.to_preset()
	c.make_zombie(false)
	_check("alive again", _text() == before)
	await keep([0])
	c.apply_preset(JSON.parse_string(JSON.stringify(dead)))
	_check("saved and loaded", c.wear > 0.79 and c.catalog.data.pupils[c.pupil].id == "dead")

	await compare("merged zombie", [20], true)
	# The soft look settles its shade per point when merged, so a few pixels always differ; wear must not add to that.
	c.vinyl = true
	var differ := []
	for wear: float in [0.0, 0.8]:
		c.wear = wear
		c.refresh_look()
		differ.append(await soft_difference())
	print("soft look, pixels that differ when merged: new clothes ", differ[0], ", rags ", differ[1])
	_check("rags in the soft look", differ[1] <= differ[0] + 60)
	c.vinyl = false
	c.reset_all(); c.make_zombie()
	for w: float in [0.0, 0.3, 0.6, 1.0]:
		c.wear = w
		await keep([15])
	await sheet(folder.path_join("zombie_look.png"), 6)

	c.wear = 0.8
	for id: String in ["Zombie_Idle", "Zombie_Walk", "Zombie_Claw", "Zombie_Lunge"]:
		c.play_motion(id)
		for k in 6:
			c.show_motion_at(c.motion_length() * k / 6)
			await keep([40])
		c.show_motion_at(0.4)      # the moment merge() shows
		await compare(id, [30])
	await sheet(folder.path_join("zombie_motions.png"), 6)
	c.play_motion("")

	view.size = CELL / 2; view.msaa_3d = Viewport.MSAA_4X
	for k: String in ["Upper", "Lower"]: c.equip(k, -1)
	var tops := c.catalog.modules("Upper")
	for i in tops.size():
		c.equip("Upper", i)
		c.equip("Lower", c.catalog.find("Lower", tops[i].id.replace("_Upper", "_Lower")))
		c.wear = 0.8
		var a := []
		for y: float in [0, 180]:
			c.rotation_degrees.y = y
			var one := await shot()
			one.resize(CELL.x / 2, CELL.y / 2)
			a.append(one)
		var two := Image.create(CELL.x, CELL.y / 2, false, a[0].get_format())
		two.blit_rect(a[0], Rect2i(Vector2i.ZERO, CELL / 2), Vector2i.ZERO); two.blit_rect(a[1], Rect2i(Vector2i.ZERO, CELL / 2), Vector2i(CELL.x / 2, 0))
		cells.append(two)
	var all := Image.create(CELL.x * 9, CELL.y / 2 * ceili(cells.size() / 9.0), false, cells[0].get_format())
	for i in cells.size(): all.blit_rect(cells[i], Rect2i(0, 0, CELL.x, CELL.y / 2), Vector2i(i % 9 * CELL.x, i / 9 * CELL.y / 2))
	all.save_png(folder.path_join("zombie_clothes.png"))
	print("outfits ", cells.size(), ", failed ", failed)
	quit(1 if failed else 0)
