extends Node3D
## First look at the port: one dressed character, every slot can be swapped and recoloured. Drag turns, the wheel zooms.
## For checks: godot --path . -- --shots=<folder>

@export var font: Font

const OUTFIT := {"Upper": "Modern_02_Hoodie_Upper", "Lower": "Modern_04_Jeans_Lower", "Shoes": "Shoes_01_Sneaker"}
const SHOWN := ["HairFront", "HairSide", "HairBack", "HairTail", "Eyes", "EyeBrow", "Mouth", "Upper", "Lower", "Shoes"]

@onready var character: SDCharacter = $Character
@onready var camera: Camera3D = $Camera

var _colors: VBoxContainer
var _count: Label
var _zoom := 1.0


func _ready() -> void:
	for slot: String in OUTFIT:
		character.equip_id(slot, OUTFIT[slot])
	_make_panel()
	character.changed.connect(_refresh, CONNECT_DEFERRED)
	_refresh()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_take_shots(a.trim_prefix("--shots="))


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		character.rotation.y += e.relative.x * 0.007
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom = clampf(_zoom + (-0.08 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.08), 0.45, 1.5)
		camera.position = Vector3(0, lerpf(0.8, 0.5, clampf((_zoom - 0.45) / 0.55, 0, 1)), 3.35 * _zoom)


func _make_panel() -> void:
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 15
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.theme = theme
	panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -350
	add_child(panel)
	var scroll := ScrollContainer.new()
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	for slot: String in SHOWN:
		var row := HBoxContainer.new()
		box.add_child(row)
		var title := Label.new()
		title.text = character.catalog.slots[slot].label
		title.custom_minimum_size.x = 90
		row.add_child(title)
		var pick := OptionButton.new()
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.fit_to_longest_item = false
		pick.add_item("없음", 0)
		for i in character.catalog.modules(slot).size():
			pick.add_item(character.catalog.modules(slot)[i].label, i + 1)
		pick.select(character.get_equipped(slot) + 1)
		pick.item_selected.connect(func(i: int) -> void: character.equip(slot, i - 1))
		row.add_child(pick)
	var faces := HFlowContainer.new()
	box.add_child(faces)
	for x in SDCharacter.EXPRESSIONS:
		var b := Button.new()
		b.text = {"": "기본", "Smile": "웃음", "Talk": "말하기", "Sad": "슬픔", "Blink": "눈 감기", "O_O": "놀람"}.get(x, x)
		b.pressed.connect(character.set_expression.bind(x))
		faces.add_child(b)
	_count = Label.new()
	box.add_child(_count)
	_colors = VBoxContainer.new()
	box.add_child(_colors)


func _refresh() -> void:
	_count.text = "폴리곤 %d" % character.triangle_count()
	for c in _colors.get_children():
		_colors.remove_child(c)
		c.queue_free()
	var done := {}
	for slot: String in ["", "HairFront", "EyeBrow", "Upper", "Lower", "Shoes"]:
		for channel in character.channels_of(slot):
			if done.has(channel):
				continue
			done[channel] = true
			var row := HBoxContainer.new()
			var title := Label.new()
			title.text = _name_of(slot, channel)
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(title)
			var pick := ColorPickerButton.new()
			pick.color = character.get_color(channel)
			pick.edit_alpha = false
			pick.custom_minimum_size = Vector2(120, 26)
			pick.popup_closed.connect(func() -> void: character.set_color(channel, pick.color))
			row.add_child(pick)
			_colors.add_child(row)


func _name_of(slot: String, channel: String) -> String:
	var plain: String = {"Face": "피부", "Hair": "머리", "EyeBrow": "눈썹", "ShoeMain": "신발", "ShoeSub": "신발 밑창", "ShoeLace": "신발 끈"}.get(channel, channel)
	if "/" not in channel:
		return plain
	var m: Dictionary = character.catalog.modules(slot)[character.get_equipped(slot)]
	return character.catalog.slots[slot].label + " · " + m.get("color_names", {}).get(channel.get_slice("/", 1), channel.get_slice("/", 1))


# ---------------------------------------------------------------- checks

func _shot(folder: String, file: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(file + ".png"))


func _take_shots(folder: String) -> void:
	await _shot(folder, "screen")
	$Panel.visible = false
	for v: Array in [["front", 0], ["side", 90], ["back", 180]]:
		character.rotation_degrees.y = v[1]
		await _shot(folder, "a_" + v[0])
	character.equip_id("HairFront", "HairFront_07_Curtain")
	character.equip_id("HairBack", "")
	character.equip_id("HairTail", "HairTwinTail_01")
	character.equip_id("Eyes", "Eyes_01_Lively")
	character.equip_id("Upper", "Modern_16_School_Upper")
	character.equip_id("Lower", "Modern_16_School_Skirt")
	character.equip_id("Shoes", "Shoes_11_Loafer")
	character.set_color("Hair", Color("8a5fc7"))
	character.set_color("Upper/ClothSub", Color("c0392b"))
	character.set_expression("Smile")
	for v: Array in [["front", 0], ["side", 90], ["back", 180]]:
		character.rotation_degrees.y = v[1]
		await _shot(folder, "b_" + v[0])
	# The character of the Unity store picture, for a comparison.
	character.equip_id("HairFront", "HairFront_02_Straight")
	character.equip_id("EarTop", "Ears_20_CatTop")
	character.equip_id("Mouth", "Mouth_01_Lively")
	character.equip_id("EyeBrow", "Brows_03_Sharp")
	character.clear_color("Upper/ClothSub")
	character.set_color("Hair", Color("f0b8c6"))
	character.set_color("Face", Color("ffe9da"))
	character.set_iris(1)
	for v: Array in [["front", 0], ["side", 90], ["back", 180]]:
		character.rotation_degrees.y = v[1]
		await _shot(folder, "c_" + v[0])
	# Every part once: a file that does not load or fit shows up as an error.
	var worn := 0
	for slot: String in character.catalog.slots:
		var before := character.get_equipped(slot)
		for i in character.catalog.modules(slot).size():
			character.equip(slot, i)
			worn += 1
		character.equip(slot, before)
	print("parts worn: ", worn, ", bones: ", character.skeleton.get_bone_count())
	get_tree().quit()
