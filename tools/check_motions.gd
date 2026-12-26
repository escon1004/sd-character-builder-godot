extends "res://tools/check_features.gd"
## Picture sheets of the motions with their items, to look at after a change: four moments from the front, then the side and the back.
## godot --path . --script tools/check_motions.gd -- <folder> [first motion] [number of motions] [left = in the other hand]


func gear(folder: String) -> void:
	var args := OS.get_cmdline_user_args()
	var first := int(args[2]) if args.size() > 2 else 0
	var list: Array = c.catalog.data.motions.slice(first, first + (int(args[3]) if args.size() > 3 else 8))
	var left := args.size() > 4 and args[4] == "left"
	camera.position = Vector3(0, 0.55, 3.9)
	for m: Dictionary in list:
		var other := "HandLeft" if m.hand == "HandRight" else "HandRight"
		var items := {}
		if m.item: items[other if left else m.hand] = m.item
		if m.other: items[m.hand if left else other] = m.other
		dress(items)
		c.set_process(false)
		c.play_motion(m.id)
		for part: float in [0.0, 0.25, 0.45, 0.7]:
			c.show_motion_at(c.motion_length() * part)
			await shot([-25 if left else 25])
		c.show_motion_at(c.motion_length() * 0.45)
		await shot([90, 180])
	print(list.map(func(m: Dictionary) -> String: return m.id))
	await sheet(folder.path_join("motions_%03d%s.png" % [first, "_left" if left else ""]), 12)
	c.free()
