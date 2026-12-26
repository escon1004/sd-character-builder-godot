extends SceneTree
## Pictures of the customizer for the store and for checks.
## godot --path . --resolution 1920x1080 --script tools/store_screens.gd -- <folder> [language 0-3] [name of one picture]

const SMILE := {"expression": "Smile", "skin": "ffe9da"}
const LOOKS := {
	"school": {"wear": {"HairFront": "HairFront_02_Straight", "HairBack": "", "HairTail": "HairTwinTail_01", "EarTop": "Ears_20_CatTop", "Eyes": "Eyes_01_Lively", "EyeBrow": "Brows_03_Sharp", "Mouth": "Mouth_01_Lively", "Upper": "Modern_16_School_Upper", "Lower": "Modern_16_School_Skirt", "Shoes": "Shoes_11_Loafer"}, "hair": "f0b8c6", "iris": 1},
	"witch": {"wear": {"HairFront": "HairFront_03_CenterPart", "HairBack": "HairBack_08_ShoulderWave", "Hat": "Hat_05_WitchDroop", "Eyes": "Eyes_05_Gentle", "EyeBrow": "Brows_05_Gentle", "Mouth": "Mouth_01_Lively", "Upper": "Fantasy_03_Witch_Upper", "Lower": "Fantasy_03_Witch_Lower", "Shoes": "Fantasy_03_Witch_Feet"}, "hair": "b39ae8", "iris": 4},
	"hoodie": {"wear": {"HairFront": "HairFront_17_Blunt", "HairBack": "HairBack_02_Bob", "Eyes": "Eyes_01_Lively", "EyeBrow": "Brows_01_Lively", "Mouth": "Mouth_01_Lively", "Upper": "Modern_02_Hoodie_Upper", "Lower": "Modern_04_Jeans_Lower", "Shoes": "Shoes_01_Sneaker"}, "hair": "8cc6e8", "iris": 0},
	"elf": {"wear": {"HairFront": "HairFront_03_CenterPart", "HairBack": "HairBack_06_LongStraight", "EarSide": "Ears_01_ElfLong", "Eyes": "Eyes_05_Gentle", "EyeBrow": "Brows_05_Gentle", "Mouth": "Mouth_05_Gentle", "Wing": "Wing_11_FairyButterfly2", "Upper": "Fantasy_04_Elf_Upper", "Lower": "Fantasy_04_Elf_Lower", "Shoes": "Fantasy_04_Elf_Feet"}, "hair": "f2dd9c", "iris": 2},
	"knight": {"male": true, "wear": {"HairFront": "HairFront_06_Messy", "HairBack": "HairBack_09_SpikyLayers", "Eyes": "Eyes_03_Sharp", "EyeBrow": "Brows_03_Sharp", "Mouth": "Mouth_03_Sharp", "Upper": "Fantasy_01_Plate_Upper", "Lower": "Fantasy_01_Plate_Lower", "Shoes": "Fantasy_01_Plate_Feet", "Hands": "Fantasy_01_Plate_Hands", "HandRight": "Gear_01_Sword", "HandLeft": "Gear_02_Shield"}, "hair": "c84f3a", "iris": 3},
}
# picture, look, page, motion, part of the motion
const SCREENS := [["1_hair", "school", "헤어"], ["2_hats", "witch", "모자"], ["3_eyes", "hoodie", "눈"], ["4_ears", "elf", "귀"], ["5_body", "knight", "몸"], ["6_motions", "hoodie", "일상", "Dance_01", 0.05], ["7_combat", "knight", "전투", "Sword_Slash", 0.45], ["8_save", "school", "저장"], ["9_gear", "knight", "오른손"]]


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	SDWords.choose(int(args[1]) if args.size() > 1 else SDWords.ENGLISH, false)
	var app := load("res://addons/sd_character_builder/customizer/customizer.tscn").instantiate() as SDCustomizer
	if app == null:
		quit(1)
		return
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	root.position = Vector2i(-4000, 0)      # out of the way of whoever sits at this computer
	root.add_child(app)
	for i in 5: await process_frame
	root.size = Vector2i(1920, 1080)
	for i in 3: await process_frame
	for s: Array in SCREENS:
		if args.size() > 2 and s[0] != args[2]:
			continue
		var c := app.character
		var look: Dictionary = LOOKS[s[1]]
		c.play_motion("")
		c.male = look.get("male", false)
		c.reset_all()
		for slot: String in look.wear: c.equip_id(slot, look.wear[slot])
		if s[0] == "7_combat": c.equip_id("HandLeft", "")      # the shield would hide the sword
		c.set_color("Hair", Color(look.hair)); c.set_color("Face", Color(SMILE.skin)); c.set_iris(look.iris); c.set_expression(SMILE.expression)
		for i in SDCustomizer.TABS.size():
			if SDCustomizer.TABS[i][1] == s[2]: app.open(i)
		c.set_process(s.size() < 4)
		if s.size() > 3:
			c.play_motion(s[3])
			c.show_motion_at(c.motion_length() * s[4])
		app._height = SDCustomizer.SHOTS[app._shot][0]; app._distance = SDCustomizer.SHOTS[app._shot][1]
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png(args[0].path_join("screenshot_%s.png" % s[0]))
		print(s[0], " ", image.get_size())
	quit()
