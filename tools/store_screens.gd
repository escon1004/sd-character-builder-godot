extends SceneTree
## Pictures of the customizer for the readmes, the store and for checks.
## godot --path . --resolution 1920x1080 --script tools/store_screens.gd -- <folder> [language 0-3] [names of pictures, with commas between them]

const LOOKS := {      # set: every part whose name starts like this. wear: single parts, "" takes one off
	"biker": {"set": "PA_14_Biker", "wear": {"Hat": "", "HairBase": "HairBase_07_Nape", "HairFront": "HairFront_25_ThreePartWing", "HairBack": "HairBack_16_FlickBob", "Eyes": "Eyes_01_Lively", "EyeBrow": "Brows_03_Sharp", "Mouth": "Mouth_01_Lively"}, "hair": "a075d0", "iris": 10},
	"mechanic": {"set": "PA_13_Mechanic", "wear": {"HairBase": "HairBase_07_Nape", "HairFront": "HairFront_24_ThreePart", "HairBack": "HairBack_15_FlippedBob", "Eyes": "Eyes_01_Lively", "EyeBrow": "Brows_01_Lively", "Mouth": "Mouth_01_Lively"}, "hair": "d73c41", "iris": 3},
	"priestess": {"set": "PA_04_RelicPriestess", "wear": {"Hat": "", "HairBase": "HairBase_07_Nape", "HairFront": "HairFront_26_BroadFringe", "HairBack": "HairBack_17_PointedBob", "Eyes": "Eyes_05_Gentle", "EyeBrow": "Brows_05_Gentle", "Mouth": "Mouth_05_Gentle"}, "hair": "d7d5e3", "iris": 6},
	"hacker": {"male": true, "set": "PA_10_RuinHacker", "wear": {"Hat": "", "HairBase": "HairBase_07_Nape", "HairFront": "HairFront_23_LongSweep", "HairBack": "HairBack_14_SharpSides", "HandRight": "Gear_29_BeamSaber", "Eyes": "Eyes_03_Sharp", "EyeBrow": "Brows_03_Sharp", "Mouth": "Mouth_03_Sharp"}, "hair": "5fa0e6", "iris": 2},
	"samurai": {"male": true, "set": "SJ_01_SamuraiNavy", "wear": {"HairFront": "HairFront_06_Messy", "HairBack": "HairBack_09_SpikyLayers", "Waist": "Gear_07_Katana", "Eyes": "Eyes_03_Sharp", "EyeBrow": "Brows_03_Sharp", "Mouth": "Mouth_03_Sharp"}, "hair": "2a2630", "iris": 7},
	"elf": {"set": "Fantasy_04_Elf", "wear": {"HairFront": "HairFront_03_CenterPart", "HairBack": "HairBack_06_LongStraight", "EarSide": "Ears_01_ElfLong", "Eyes": "Eyes_05_Gentle", "EyeBrow": "Brows_05_Gentle", "Mouth": "Mouth_05_Gentle", "Wing": "Wing_11_FairyButterfly2"}, "hair": "f2dd9c", "iris": 2},
	"driver": {"male": true, "set": "PA_11_Driver", "wear": {"Upper": "", "HairBase": "HairBase_02_Short", "HairFront": "HairFront_27_JaggedLine", "HairBack": "HairBack_18_SpikyShort", "Eyes": "Eyes_01_Lively", "EyeBrow": "Brows_03_Sharp", "Mouth": "Mouth_01_Lively"}, "hair": "4a4a55", "iris": 5, "skin": "f0c2a6", "body": {"Body_Muscle": 1.0}},
	"general": {"male": true, "set": "TK_01_Green", "wear": {"Hat": "", "HairFront": "HairFront_03_CenterPart", "HairBack": "HairBack_06_LongStraight", "Mustache": "Mustache_07_GuanYu", "Beard": "Beard_07_GuanYu", "HandRight": "Gear_38_GreenDragon", "Eyes": "Eyes_03_Sharp", "EyeBrow": "Brows_03_Sharp", "Mouth": "Mouth_03_Sharp"}, "hair": "2a2630", "iris": 7},
	"keeper": {"set": "PA_02_WaterKeeper", "wear": {"HairFront": "HairFront_03_CenterPart", "HairBack": "HairBack_08_ShoulderWave", "Eyes": "Eyes_01_Lively", "EyeBrow": "Brows_05_Gentle", "Mouth": "Mouth_05_Gentle"}, "hair": "6b4433", "iris": 1, "skin": "dda27f"},
	"princess": {"set": "RY_03_Princess", "wear": {"HairFront": "HairFront_03_CenterPart", "HairBack": "HairBack_05_LongWave", "Eyes": "Eyes_05_Gentle", "EyeBrow": "Brows_05_Gentle", "Mouth": "Mouth_05_Gentle"}, "hair": "f2d27a", "iris": 0},
	"office": {"male": true, "set": "Modern_01_Suit", "wear": {"HairBase": "HairBase_02_Short", "HairFront": "HairFront_29_StarTuft", "HairBack": "HairBack_20_WideFlicks", "Shoes": "Shoes_04_Dress", "Mouth": "Mouth_08_Menhera"}, "hair": "6b4433", "iris": 11, "zombie": true},
}
# page: the label of the tab. slot: its worn part is scrolled into sight. at: part of the motion. turn: degrees. zoom: above 1 = farther away
const SCREENS := {
	"1_hair": {"look": "biker", "page": "헤어", "slot": "HairFront", "motion": "Proud", "at": 0.5, "turn": 10},
	"2_hats": {"look": "samurai", "page": "모자", "slot": "Hat", "motion": "Proud", "at": 0.5, "turn": -20, "zoom": 1.1},
	"3_eyes": {"look": "priestess", "page": "눈", "turn": 8},
	"4_ears": {"look": "elf", "page": "귀", "zoom": 1.12},
	"5_body": {"look": "driver", "page": "몸", "motion": "Cheer", "at": 0.4},
	"6_motions": {"look": "keeper", "page": "일상", "motion": "Water", "at": 0.4, "turn": -22},
	"7_combat": {"look": "hacker", "page": "전투", "motion": "Sword_Combo", "at": 0.36, "turn": -20},
	"8_save": {"look": "princess", "page": "저장", "motion": "Heart", "at": 0.6},
	"9_gear": {"look": "general", "page": "오른손", "slot": "HandRight", "motion": "Spear_Idle", "at": 0.3, "turn": 25},
	"10_outfits": {"look": "mechanic", "page": "상의", "slot": "Upper", "motion": "Wave", "at": 0.3, "turn": 10, "zoom": 1.07},
	"11_zombie": {"look": "office", "page": "몸", "motion": "Zombie_Lunge", "at": 0.5, "turn": 15, "scroll": 300},
}
const STEP := 1 / 60.0

var app: SDCustomizer


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	SDWords.choose(int(args[1]) if args.size() > 1 else SDWords.ENGLISH, false)
	app = load("res://addons/sd_character_builder/customizer/customizer.tscn").instantiate() as SDCustomizer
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
	for n: String in SCREENS:
		if args.size() > 2 and n not in args[2].split(","):
			continue
		var s: Dictionary = SCREENS[n]
		app._play({})
		app.character.set_process(true)
		_dress(LOOKS[s.look])
		app.yaw = s.get("turn", 0)
		for i in SDCustomizer.TABS.size():
			if SDCustomizer.TABS[i][1] == s.page: app.open(i)
		_pose(s.get("motion", ""), s.get("at", 0.0))
		app._height = SDCustomizer.SHOTS[app._shot][0]; app._zoom = s.get("zoom", 1.0); app._distance = SDCustomizer.SHOTS[app._shot][1] * app._zoom
		for i in 4: await process_frame
		app._scroll.scroll_vertical = s.scroll if s.has("scroll") else _place_of(s.get("slot", ""), s.get("motion", ""))
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png(args[0].path_join("screenshot_%s.png" % n))
		print(n, " ", image.get_size(), " ", app.character.triangle_count(), " triangles")
	quit()


func _dress(look: Dictionary) -> void:
	var c := app.character
	c.make_zombie(false)
	c.clear_body()
	c.male = look.get("male", false)
	c.reset_all()
	for slot: String in c.catalog.slots:
		for m: Dictionary in c.catalog.modules(slot):
			if m.id.trim_prefix("Hat_").begins_with(look.set + "_") or m.id == "Hat_" + look.set:
				c.equip_id(slot, m.id)
				break
	for slot: String in look.wear: c.equip_id(slot, look.wear[slot])
	c.set_color("Hair", Color(look.hair)); c.set_color("Face", Color(look.get("skin", "ffe9da"))); c.set_iris(look.iris)
	for key: String in look.get("body", {}): c.set_body(key, look.body[key])
	c.set_expression("" if look.has("zombie") else "Smile")
	if look.has("zombie"): c.make_zombie()


# Plays up to the moment of the picture, so that hair and clothes hang as they would, and holds still there.
func _pose(motion: String, at: float) -> void:
	var c := app.character
	if motion == "":
		return
	for m: Dictionary in c.catalog.data.motions:
		if m.id == motion: app._play(m)
	c.set_process(false)
	c.rotation_degrees.y = app.yaw
	c.swing.settle()
	for i in roundi(c.motion_length() * at / STEP): c._process(STEP)


# How far to scroll so that the worn part or the motion played stands in the middle.
func _place_of(slot: String, motion: String) -> int:
	var c := app.character
	var cards := 0
	var place := 0
	var word := ""
	if slot != "":
		cards = 1 if c.catalog.slots[slot].optional else 0
		for i in c.catalog.modules(slot).size():
			if i == c.get_equipped(slot): place = cards
			if SDCatalog.fits_for(c.catalog.modules(slot)[i], c.male): cards += 1
	elif motion != "":
		for m: Dictionary in c.catalog.data.motions:
			if m.id == motion: word = SDWords.t(m.label)
	for g: Node in app._page.get_children():
		if g is not GridContainer: continue
		var card: Control = null
		if slot != "" and g.columns == 4 and g.get_child_count() == cards: card = g.get_child(place)
		elif word != "" and g.columns == 2:
			for b: Button in g.get_children():
				if b.text.replace("\n", " ") == word: card = b
		if card: return maxi(0, roundi(g.position.y + card.position.y + card.size.y / 2 - app._scroll.size.y / 2))
	return 0
