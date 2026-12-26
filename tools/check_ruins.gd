extends SceneTree
## Pictures and checks of the 15 outfits of the ruined world (PA_): all sides, hats with other hair, ears and horns, builds, motions, mixtures.
## godot --path . --disable-vsync --script tools/check_ruins.gd -- <folder> [looks|hats|hair|builds|motions|mixed|checks] [PA_02,PA_12]

const CELL := Vector2i(240, 320)
const NEAR := Vector2i(200, 200)
const MALE: PackedStringArray = ["PA_02", "PA_05", "PA_07", "PA_10", "PA_11", "PA_12", "PA_15"]
const GIRL := {"HairFront": "HairFront_02_Straight", "HairBack": "HairBack_02_Bob", "Eyes": "Eyes_01_Lively", "EyeBrow": "Brows_01_Lively", "Mouth": "Mouth_01_Lively"}
const BOY := {"HairFront": "HairFront_10_SpikyUp", "Eyes": "Eyes_03_Sharp", "EyeBrow": "Brows_03_Sharp", "Mouth": "Mouth_03_Sharp"}
const HEADS := [
	{"HairFront": "HairFront_03_CenterPart", "HairBack": "HairBack_06_LongStraight", "EarSide": "Ears_01_ElfLong"},
	{"HairFront": "HairFront_02_Straight", "HairTail": "HairTwinTail_01", "EarTop": "Ears_20_CatTop"},
	{"HairFront": "HairFront_17_Blunt", "HairTail": "HairHighPonyTail_01", "Horn": "Horn_07_Ram"},
	{"HairFront": "HairFront_13_Pompadour", "HairBack": "HairBack_09_SpikyLayers", "EarSide": "Ears_12_AndroidPod"},
	{"HairFront": "HairFront_06_Messy", "HairBack": "HairBack_08_ShoulderWave", "EarSide": "Ears_25_CowSide", "Horn": "Horn_10_Cow", "Beard": "Beard_03_Dwarf"},
]

var view: SubViewport
var camera: Camera3D
var c: SDCharacter
var cells: Array[Image] = []
var sets := {}
var failed := 0
var only: PackedStringArray = []


func _initialize() -> void:
	_run()


func _check(what: String, ok: bool) -> void:
	if not ok: print("FAILED ", what)
	failed += int(not ok)


func dress(worn: Array, male := false) -> void:
	c.play_motion("")
	c.vinyl = false
	c.male = male
	c.reset_all()
	for w: Dictionary in worn:
		for slot: String in w:
			c.equip_id(slot, w[slot])
			_check("%s is there" % w[slot], w[slot] == "" or c.worn_id(slot) == w[slot])


func is_male(name: String) -> bool: return name.left(5) in MALE


func shot(yaws: Array) -> void:
	for y: float in yaws:
		c.rotation_degrees.y = y
		c.swing.settle()
		if c.vinyl: c.refresh_look()
		for i in 2: await RenderingServer.frame_post_draw
		cells.append(view.get_texture().get_image())


func sheet(path: String, columns: int) -> void:
	var one := cells[0].get_size()
	var all := Image.create(one.x * columns, one.y * ceili(cells.size() / float(columns)), false, cells[0].get_format())
	for i in cells.size(): all.blit_rect(cells[i], Rect2i(Vector2i.ZERO, one), Vector2i(i % columns, i / columns) * one)
	all.save_png(path)
	print(path, " ", cells.size())
	cells.clear()


func frame(near: bool) -> void:
	view.size = NEAR if near else CELL
	camera.position = Vector3(0, 0.84, 2.1) if near else Vector3(0, 0.55, 3.3)


func looks(folder: String) -> void:
	frame(false)
	var page := 0
	for name: String in sets:
		dress([BOY if is_male(name) else GIRL, sets[name]], is_male(name))
		await shot([0, 45, 90, 180, 270])
		if cells.size() == 25: await sheet(folder.path_join("ruins_looks_%d.png" % page), 5); page += 1


func hats(folder: String) -> void:
	frame(true)
	var page := 0
	for name: String in sets:
		for head: Dictionary in HEADS:
			dress([head, sets[name]], is_male(name))
			await shot([25, 155])
		if cells.size() >= 80 or name == sets.keys().back(): await sheet(folder.path_join("ruins_hats_%d.png" % page), 10); page += 1


## One hat over every hair of the app: fringes from the front, the back of the hair from behind and from the side, sides, tied hair.
func hair(folder: String) -> void:
	frame(true)
	var ids := {}
	for slot: String in ["HairFront", "HairBack", "HairTail", "HairSide"]:
		ids[slot] = c.catalog.modules(slot).map(func(m: Dictionary) -> String: return m.id)
	for name: String in sets:
		if only and name not in only: continue
		for h: String in ids.HairFront:
			dress([{"HairFront": h, "HairBack": "HairBack_02_Bob"}, sets[name]], is_male(name)); await shot([25])
		for h: String in ids.HairBack:
			dress([{"HairFront": "HairFront_02_Straight", "HairBack": h}, sets[name]], is_male(name)); await shot([155, 90])
		for h: String in ids.HairTail:
			dress([{"HairFront": "HairFront_02_Straight", "HairTail": h}, sets[name]], is_male(name)); await shot([155])
		for h: String in ids.HairSide:
			dress([{"HairFront": "HairFront_01_NoSide", "HairSide": h}, sets[name]], is_male(name)); await shot([25])
		await sheet(folder.path_join("ruins_hair_%s.png" % name), 12)


func builds(folder: String) -> void:
	frame(false)
	var page := 0
	for name: String in sets:
		for male: bool in [false, true]:
			dress([BOY if male else GIRL, sets[name]], male)
			for v: float in [-1.0, 1.0]:
				for key: String in SDCharacter.BODY_SLIDERS:
					if key != "Body_Muscle": c.set_body(key, v)
				await shot([30, 200])
			c.clear_body(); c.set_body("Body_Muscle", 1); c.neck = 1
			await shot([330])
		if cells.size() >= 50: await sheet(folder.path_join("ruins_builds_%d.png" % page), 10); page += 1


func motions(folder: String) -> void:
	frame(false)
	var page := 0
	for name: String in sets:
		dress([BOY if is_male(name) else GIRL, sets[name]], is_male(name))
		for id: String in ["Run", "Squat", "Sit_Chair", "Sit_Ground", "Rifle_Aim"]:
			c.play_motion(id); c.show_motion_at(c.motion_length() * 0.4)
			await shot([30, 200])
		if cells.size() >= 50: await sheet(folder.path_join("ruins_motions_%d.png" % page), 10); page += 1


## Every top with the trousers and shoes of the next outfit, and pieces next to the plain clothes of today.
func mixed(folder: String) -> void:
	frame(false)
	var names := sets.keys()
	for i in names.size():
		var a: Dictionary = sets[names[i]]
		var b: Dictionary = sets[names[(i + 4) % names.size()]]
		var d: Dictionary = sets[names[(i + 9) % names.size()]]
		dress([GIRL, {"Upper": a.Upper, "Lower": b.Lower, "Shoes": d.Shoes}]); await shot([20, 200])
		dress([GIRL, {"Upper": a.Upper, "Lower": "Modern_04_Jeans_Lower", "Shoes": "Shoes_01_Sneaker"}]); await shot([20])
		dress([GIRL, {"Upper": "Modern_03_Tshirt_Upper", "Lower": a.Lower, "Shoes": "Shoes_01_Sneaker"}]); await shot([20])
		dress([GIRL, {"Upper": "Modern_03_Tshirt_Upper", "Lower": "Modern_05_Shorts_Lower", "Shoes": a.Shoes, "Hands": a.get("Hands", "")}]); await shot([20])
	await sheet(folder.path_join("ruins_mixed.png"), 15)


func checks(folder: String) -> void:
	frame(false)
	for slot: Dictionary in c.catalog.data.slots:
		for m: Dictionary in slot.modules:
			if "PA_" not in m.id: continue
			_check(m.id + " picture", ResourceLoader.exists("res://addons/sd_character_builder/" + m.thumbnail))
			for language in [SDWords.ENGLISH, SDWords.CHINESE, SDWords.JAPANESE]:
				SDWords.choose(language, false)
				for word: String in [m.label] + m.color_names.values():
					_check("%s: no translation of %s" % [language, word], SDWords.t(word) != word)
	SDWords.choose(SDWords.KOREAN, false)
	for name: String in sets:
		dress([GIRL, sets[name]], is_male(name))
		for slot: String in sets[name]:
			for channel: String in c.channels_of(slot):
				if channel.begins_with(slot + "/"): _check(channel + " of " + name + " has a name", c.outfit_color_name(channel) != channel.get_slice("/", 1))
		for soft: bool in [false, true]:
			c.vinyl = soft
			await shot([0])
			var j := SDMerger.merge(c)
			c.visible = false; j.visible = true
			for i in 3: await RenderingServer.frame_post_draw
			cells.append(view.get_texture().get_image())
			c.visible = true
			var off: float = cells[-2].compute_image_metrics(cells[-1], false).mean
			_check("%s merged, soft %s: off by %.3f" % [name, soft, off], off < 0.6)
			j.free()
		var file := folder.path_join("ruins.glb")
		_check(name + " GLB", SDExporter.write(c, name, file) == OK and FileAccess.get_file_as_bytes(file).size() > 100000)
		DirAccess.remove_absolute(file)
		print(name, " triangles ", c.triangle_count())
	await sheet(folder.path_join("ruins_merged.png"), 12)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	view = SubViewport.new()
	view.msaa_3d = Viewport.MSAA_4X; view.own_world_3d = true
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
	var form := RegEx.create_from_string("^(Hat_)?(PA_\\d+)")
	for slot: Dictionary in c.catalog.data.slots:
		for m: Dictionary in slot.modules:
			var found := form.search(m.id)
			if found: sets.get_or_add(found.get_string(2), {})[slot.id] = m.id
	_check("15 outfits", sets.size() == 15)
	if args.size() > 2: only = args[2].split(",")
	for name: String in ["looks", "hats", "hair", "builds", "motions", "mixed", "checks"]:
		if args.size() < 2 or name in args[1].split(","): await call(name, args[0])
	print("sets ", sets.size(), ", failed ", failed)
	quit(1 if failed else 0)
