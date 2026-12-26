extends SceneTree
## Pictures of dressed characters on a clear background for the store thumbnail.
## godot --path . --script tools/store_characters.gd ; then python tools/store_thumbnail.py <bold font>

const SKIN := "ffe9da"
const CAST := {
	"elf": {"yaw": 14, "wear": {"HairFront": "HairFront_03_CenterPart", "HairBack": "HairBack_06_LongStraight", "EarSide": "Ears_01_ElfLong", "Eyes": "Eyes_05_Gentle", "EyeBrow": "Brows_05_Gentle", "Mouth": "Mouth_05_Gentle", "Wing": "Wing_11_FairyButterfly2",
		"Upper": "Fantasy_04_Elf_Upper", "Lower": "Fantasy_04_Elf_Lower", "Shoes": "Fantasy_04_Elf_Feet"}, "hair": "f2dd9c", "iris": 2, "face": "Smile"},
	"knight": {"yaw": 10, "wear": {"HairFront": "HairFront_06_Messy", "HairBack": "HairBack_09_SpikyLayers", "Eyes": "Eyes_03_Sharp", "EyeBrow": "Brows_03_Sharp", "Mouth": "Mouth_03_Sharp",
		"Upper": "Fantasy_01_Plate_Upper", "Lower": "Fantasy_01_Plate_Lower", "Shoes": "Fantasy_01_Plate_Feet", "Hands": "Fantasy_01_Plate_Hands"}, "hair": "c84f3a", "iris": 3, "face": "Smile"},
	"school": {"yaw": 0, "wear": {"HairFront": "HairFront_02_Straight", "HairBack": "", "HairTail": "HairTwinTail_01", "EarTop": "Ears_20_CatTop", "Eyes": "Eyes_01_Lively", "EyeBrow": "Brows_01_Lively", "Mouth": "Mouth_01_Lively",
		"Upper": "Modern_16_School_Upper", "Lower": "Modern_16_School_Skirt", "Shoes": "Shoes_11_Loafer"}, "hair": "f0b8c6", "iris": 1, "face": "Smile"},
	"android": {"yaw": -10, "wear": {"HairFront": "HairFront_17_Blunt", "HairBack": "HairBack_02_Bob", "EarSide": "Ears_10_Android", "Eyes": "Eyes_00_Default", "Mouth": "Mouth_00_Default",
		"Upper": "SF_02_AndroidSuit_Upper", "Lower": "SF_02_AndroidSuit_Lower", "Shoes": "SF_02_AndroidSuit_Feet", "Hands": "SF_02_AndroidSuit_Hands"}, "hair": "8cc6e8", "iris": 0, "face": "Smile"},
	"hoodie": {"yaw": -14, "wear": {"HairFront": "HairFront_05_SideSwept", "HairBack": "HairBack_08_ShoulderWave", "Eyes": "Eyes_02_Calm", "EyeBrow": "Brows_02_Calm", "Mouth": "Mouth_02_Calm",
		"Upper": "Modern_02_Hoodie_Upper", "Lower": "Modern_05_Shorts_Lower", "Shoes": "Shoes_02_SneakerHigh"}, "hair": "6b4632", "iris": 5, "face": "Smile"},
}


func _initialize() -> void:
	_run()


func _run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1700, 1300)
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_8X
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, -25, 0)
	view.add_child(light)
	var camera := Camera3D.new()
	camera.fov = 24
	camera.position = Vector3(0, 0.52, 2.95)
	view.add_child(camera)
	var c := SDCharacter.new()
	view.add_child(c)
	await process_frame
	for name: String in CAST:
		var one: Dictionary = CAST[name]
		c.reset_all()
		for slot: String in one.wear:
			c.equip_id(slot, one.wear[slot])
		c.set_color("Hair", Color(one.hair))
		c.set_color("Face", Color(SKIN))
		c.set_iris(one.iris)
		c.set_expression(one.face)
		c.rotation_degrees.y = one.yaw
		for i in 3:
			await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png("res://store/%s.png" % name)
		print(name, " ", c.triangle_count())
	quit()
