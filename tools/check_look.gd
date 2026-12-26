extends "res://tools/check_merge.gd"
## The soft look next to the toon look, and merged: pictures to look at, how long it takes, and that switching back changes nothing.
## godot --path . --disable-vsync --script tools/check_look.gd -- <folder>


func _begin() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	for who: String in ["hoodie", "elf", "knight", "android", "witch", "school"]:
		if not CAST.has(who): continue
		dress(CAST[who])
		if who == "hoodie": c.equip_id("HandRight", "Gear_29_BeamSaber")
		c.set_process(false)
		for near: bool in [false, true]:
			camera.position = Vector3(0, 0.8 if near else 0.52, 1.5 if near else 3.2)
			for y: float in ([0, 35] if near else [0, 90, 180]):
				c.rotation_degrees.y = y
				await shot()      # the camera has just moved
				var toon := await shot()
				c.vinyl = true
				var start := Time.get_ticks_usec()
				c.refresh_look()
				var spent := (Time.get_ticks_usec() - start) / 1000.0
				var soft := await shot()
				start = Time.get_ticks_usec()
				joined = SDMerger.merge(c); c.visible = false
				var joining := (Time.get_ticks_usec() - start) / 1000.0
				var one := await shot()
				if y == 0: print(who, " shade ", spent, " ms, merging ", joining, " ms, draw calls ", joined.draw_count())
				joined.free(); c.visible = true
				c.vinyl = false
				var again := await shot()
				_check("%s %d toon again, %d pixels differ" % [who, y, _off(toon, again)], _off(toon, again) == 0)
				cells.append_array([toon, soft, one])
				var off := 0.0
				for py in range(0, soft.get_height(), 3):
					for px in range(0, soft.get_width(), 3):
						var d := soft.get_pixel(px, py) - one.get_pixel(px, py)
						off = maxf(off, maxf(absf(d.r), maxf(absf(d.g), absf(d.b))))
				print(who, " ", y, " largest difference when merged ", snappedf(off, 0.01))
	# In the background, as in a game, and with the head moving.
	c.vinyl = true; c.set_process(true); c.play_motion("Dance_01")
	var frames := 0
	var worst := 0
	while c._soft == null or c._soft.volume == null or frames < 60:
		var t := Time.get_ticks_usec(); c._process(0.016); worst = maxi(worst, Time.get_ticks_usec() - t)
		await process_frame
		frames += 1
	print("frames ", frames, ", longest step ", worst / 1000.0, " ms")
	c.set_process(false); cells.append(await shot())
	var columns := 15
	var rows := ceili(cells.size() / float(columns))
	var all := Image.create(CELL.x * columns, CELL.y * rows, false, cells[0].get_format())
	for i in cells.size():
		all.blit_rect(cells[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(i % columns, i / columns) * CELL)
	all.save_png(folder.path_join("look.png"))
	print("failed ", failed)
	quit(failed)


func _off(a: Image, b: Image) -> int:
	var n := 0
	for y in a.get_height():
		for x in a.get_width():
			if a.get_pixel(x, y) != b.get_pixel(x, y): n += 1
	return n
