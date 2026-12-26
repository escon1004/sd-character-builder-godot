extends SceneTree
## A new hair colour must change the hair, and nothing on hats, clothes and gear.
## godot --headless --path . --script tools/check_colors.gd


func _initialize() -> void:
	_run()


func _colors_of(c: SDCharacter) -> Dictionary:
	var out := {}
	for t in c._tinted: out[t.channel] = c._resolve(t)
	return out


func _run() -> void:
	var c := SDCharacter.new()
	root.add_child(c)
	for i in 3: await process_frame
	var tried := 0
	var failed := 0
	for slot: String in ["Hat", "Upper", "Lower", "Shoes", "Hands", "HandRight", "Back", "Waist"]:
		for i in c.catalog.modules(slot).size():
			c.reset_all()
			c.equip(slot, i)
			var before := _colors_of(c)
			c.set_color(SDCharacter.HAIR, Color("2a2630"))
			var after := _colors_of(c)
			tried += 1
			if after.get("Hair") == before.get("Hair"):
				print("FAILED the hair keeps its colour with ", c.worn_id(slot)); failed += 1
			for channel: String in before:
				if channel.contains("/") and before[channel] != after.get(channel):
					print("FAILED ", c.worn_id(slot), " ", channel); failed += 1
	print("parts ", tried, " failed ", failed)
	quit(int(failed > 0))
