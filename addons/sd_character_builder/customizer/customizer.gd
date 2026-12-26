class_name SDCustomizer
extends Control
## The character maker as a screen of its own. Everything is made from the catalog, so new parts show up by themselves.
## Drawn for a height of 1080 and scaled to the window.

## The number of this tool, shown at the bottom left. Keep it the same as on the store page.
const VERSION := "0.2.5"

enum Shot {BODY, FACE, FEET}
enum {HEAD, BODY, CLOTHES, GEAR, ACT, NO_GROUP = -1}

const GROUPS: PackedStringArray = ["머리", "바디", "의상", "장비", "동작"]
const SAVE_TAB := "저장"
const FIGHT_TAB := "전투"
const TAIL_YAW := 125.0        # tails are hidden behind the body from the front
const TABS := [      # group, label, camera, slots
	[HEAD, "헤어", Shot.BODY, ["HairFront", "HairSide", "HairBack", "HairTail", "HairTie", "HairExtra", "HairBase"]],
	[HEAD, "눈", Shot.FACE, ["Eyes"]], [HEAD, "눈썹", Shot.FACE, ["EyeBrow"]], [HEAD, "입", Shot.FACE, ["Mouth"]], [HEAD, "홍조", Shot.FACE, ["Blush"]],
	[HEAD, "수염", Shot.FACE, ["Mustache", "Beard"]],
	[HEAD, "귀", Shot.BODY, ["EarSide", "EarTop"]], [HEAD, "뿔", Shot.BODY, ["Horn"]],
	[BODY, "몸", Shot.BODY, []], [BODY, "날개", Shot.BODY, ["Wing"]], [BODY, "꼬리", Shot.BODY, ["Tail"]],
	[CLOTHES, "모자", Shot.BODY, ["Hat"]], [CLOTHES, "상의", Shot.BODY, ["Upper"]], [CLOTHES, "하의", Shot.BODY, ["Lower"]], [CLOTHES, "장갑", Shot.BODY, ["Hands"]],
	[CLOTHES, "신발", Shot.FEET, ["Shoes"]], [CLOTHES, "기본", Shot.BODY, ["Inner"]],
	# These stay in sight while they have no parts yet.
	[GEAR, "왼손", Shot.BODY, ["HandLeft"]], [GEAR, "오른손", Shot.BODY, ["HandRight"]], [GEAR, "등", Shot.BODY, ["Back"]], [GEAR, "허리", Shot.BODY, ["Waist"]],
	[ACT, "일상", Shot.BODY, []], [ACT, FIGHT_TAB, Shot.BODY, []],
	[NO_GROUP, SAVE_TAB, Shot.BODY, []],
]
const CHANNEL_LABELS := {
	"Face": "피부", "Swimsuit": "기본 의상", "Hair": "머리카락", "HairTie": "머리끈", "EyeBrowAndlash": "속눈썹", "EyeBrow": "눈썹", "EyelidLine": "눈꺼풀 선",
	"Sclera": "흰자", "Mustache": "콧수염", "Beard": "턱수염", "BeardTie": "수염 끈", "Blush": "홍조", "Horn": "뿔", "HornAccent": "뿔 포인트", "MechLight": "기계 밝은 부분", "MechDark": "기계 어두운 부분",
	"MechLamp": "램프", "EarFur": "귀 털", "EarInner": "귀 안쪽", "EarAccent": "귀 포인트", "WingMain": "날개", "WingSub": "날개 보조",
	"WingLine": "날개 선", "WingMembrane": "날개 막", "WingAccent": "날개 포인트", "TailMain": "꼬리", "TailSub": "꼬리 보조", "TailAccent": "꼬리 포인트",
	"ShoeMain": "신발 색1", "ShoeSub": "신발 색2", "ShoeLace": "신발 끈색",
}
const BODY_LABELS := [["어깨 너비", "Body_Shoulders"], ["가슴 볼륨", "Body_Chest"], ["허리 너비", "Body_Waist"], ["골반 너비", "Body_Hips"], ["발목 바깥 각도", "Body_Ankles"], ["근육량", "Body_Muscle"]]
const SKIN_COLORS := ["FFE9DC", "FBD9C6", "F0C2A6", "DDA27F", "B97C5A", "8A573D", "C9D6F2", "BFE3C4", "BCCBA9"]
const HAIR_COLORS := ["2B2630", "6B4433", "B97A45", "F7CD63", "F4EDE4", "A9B0C2", "E8587A", "FF9FC2", "8E6AD8", "4C7BE8", "55C7DE", "5DBB7A"]
const ANY_COLORS := ["FFFFFF", "9AA0B0", "2B2A3A", "E5484D", "FF8A3D", "FFC93D", "5DBB7A", "3FC1C9", "4C7BE8", "8E6AD8", "FF8FB8", "7A4B35"]
const BLUSH_COLORS := ["FF8A8A", "FF6B7F", "FF9FB8", "FF9A6B", "E0707F", "C98AE0"]
const DEMON_WHITE := Color("17101C")
const EXPRESSION_LABELS: PackedStringArray = ["기본", "웃음", "말하기", "슬픔", "눈 감기", "> <", "놀람"]
const DEFAULT_NAME := "내 캐릭터"

const ACCENT := Color(0.36, 0.48, 0.98)
const INK := Color(0.18, 0.21, 0.33)
const PALE := Color("f3f6fb")
const SKY := Color("dbe7f5")
const PICTURE := Color("e9effa")
const TRACK := Color("dde5f1")
const PANEL := 760.0           # width of the right side
const PAGE := 580.0            # width of what scrolls

const FONTS := "res://addons/sd_character_builder/fonts/"
const SHOTS := {Shot.BODY: [0.50, 3.35], Shot.FACE: [0.80, 1.6], Shot.FEET: [0.15, 1.5]}

var character: SDCharacter
var merged: SDMergedCharacter      # shown in place of the character after "merge into one"
var yaw := 0.0

var _ui: Control
var _picture: TextureRect
var _view: SubViewport
var _camera: Camera3D
var _shot := Shot.BODY
var _zoom := 1.0
var _height := 0.5
var _distance := 3.35

var _tab := 0
var _last := {}                # the page each group was left on
var _shown_group := HEAD
var _page: VBoxContainer
var _scroll: ScrollContainer
var _bars := {}                # name -> Array of buttons
var _polygons: Label
var _open_picker := ""
var _lent := {}                # what the hands hold only for the motion: slot -> [now, before]
var _dirty := false
var _quiet := false            # keeps the slider under the pointer alive while it changes a colour
var _file_name := ""
var _message := ""
var _ask_delete := false
var _languages_open := false
var _medium: Font
var _bold: Font
var _knob: ImageTexture
var _knob_ring: ImageTexture


func _ready() -> void:
	_knob = _disc(36, ACCENT, 0)
	_knob_ring = _disc(36, Color.WHITE, 5)
	_file_name = SDWords.t(DEFAULT_NAME)
	for i in TABS.size():
		if not _last.has(TABS[i][0]):
			_last[TABS[i][0]] = i
	_make_view()
	_make_frame()
	resized.connect(_fit_window)
	_fit_window()
	character.changed.connect(_end_merged)
	character.changed.connect(func() -> void: _dirty = _dirty or not _quiet)
	open(0)


# ---------------------------------------------------------------- the character on the left

func _make_view() -> void:
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = SKY
	_view.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, -25, 0)
	_view.add_child(light)
	_camera = Camera3D.new()
	_camera.fov = 24
	_view.add_child(_camera)
	character = SDCharacter.new()
	_view.add_child(character)


func _on_view_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw += e.relative.x * 0.4
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom = clampf(_zoom + (-0.08 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.08), 0.45, 1.5)
	elif e is InputEventMagnifyGesture:
		_zoom = clampf(_zoom / e.factor, 0.45, 1.5)


func look(shot: Shot) -> void:
	_shot = shot
	_zoom = 1
	_dirty = true


func _process(delta: float) -> void:
	var k := 1 - exp(-10 * delta)
	_height = lerpf(_height, SHOTS[_shot][0], k)
	_distance = lerpf(_distance, SHOTS[_shot][1] * _zoom, k)
	character.rotation_degrees.y = yaw
	if merged: merged.rotation_degrees.y = yaw
	# Keep the character in frame in narrow windows.
	_camera.position = Vector3(0, _height, _distance * maxf(1, 0.85 * _view.size.y / _view.size.x))
	if _dirty:
		_dirty = false
		_rebuild()


func _fit_window() -> void:
	var k := minf(size.y / 1080, size.x / 1580)      # narrower than that the buttons would lie on each other
	if k <= 0:
		return
	_ui.scale = Vector2.ONE * k
	_ui.size = size / k
	var pixels := get_viewport().get_final_transform().get_scale().y * k      # as sharp as the window
	_view.size = Vector2i((_picture.size * pixels).max(Vector2(64, 64)))


## Small front picture of the character for the save list.
func snapshot(pixels := 256) -> Image:
	var small := SubViewport.new()
	small.size = Vector2i(pixels, pixels)
	small.msaa_3d = Viewport.MSAA_4X
	small.world_3d = _view.find_world_3d()
	small.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(small)
	var camera := Camera3D.new()
	camera.fov = _camera.fov
	small.add_child(camera)
	camera.global_transform = character.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.62, 2.6))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := small.get_texture().get_image()
	small.queue_free()
	return image


# ---------------------------------------------------------------- the frame

func _make_frame() -> void:
	for c in get_children():
		if c == _ui:
			remove_child(c)
			c.queue_free()
	_choose_fonts()
	_bars.clear()
	_ui = Control.new()
	_ui.theme = Theme.new()
	_ui.theme.default_font = _medium
	_ui.theme.default_font_size = 26
	add_child(_ui)

	_picture = TextureRect.new()
	_picture.texture = _view.get_texture()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = Control.MOUSE_FILTER_STOP
	_picture.gui_input.connect(_on_view_input)
	_put(_picture, _ui, Rect2(0, 0, -PANEL, 0), Vector2.ZERO, Vector2.ONE)

	_put(_label("캐릭터 꾸미기", 44, _bold), _ui, Rect2(48, 44, 600, 60))
	_polygons = _label("", 26)
	_put(_polygons, _ui, Rect2(48, 190, 500, 40))
	var version := _label("", 18)
	version.text = "v" + VERSION
	version.modulate.a = 0.75
	_put(version, _ui, Rect2(48, 1046, 200, 26))

	_bar("gender", ["여자", "남자"], func(i: int) -> void: character.male = i == 1, Rect2(48, 120, 106, 56), Vector2(116, 0))
	var right := Control.new()
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(right, _ui, Rect2(-PANEL, 0, 0, 0), Vector2(1, 0), Vector2(1, 0))
	_bar("view", ["전신", "얼굴", "부드럽게"], _on_view, Rect2(-386, 44, 106, 56), Vector2(116, 0), right)
	var names: Array = [SDWords.NAMES[SDWords.current()] + (" ▲" if _languages_open else " ▼")]
	if _languages_open:
		names.append_array(SDWords.NAMES)
	_bar("language", names, func(i: int) -> void: _on_language(i - 1), Rect2(-190, 120, 162, 56), Vector2(0, 62), right)
	var middle := Control.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(middle, _ui, Rect2(-PANEL / 2, 0, -PANEL / 2, 0), Vector2(0.5, 0), Vector2(0.5, 0))
	_bar("expression", EXPRESSION_LABELS, func(i: int) -> void: character.set_expression(SDCharacter.EXPRESSIONS[i]), Rect2(-394, 988, 104, 56), Vector2(114, 0), middle)

	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _box(PALE, 0))
	_put(panel, _ui, Rect2(-PANEL, 0, PANEL, 0), Vector2(1, 0), Vector2.ONE)
	var white := Panel.new()
	white.add_theme_stylebox_override("panel", _box(Color.WHITE, 0))
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(white, panel, Rect2(124, 104, 0, 0), Vector2.ZERO, Vector2.ONE)
	var wide := (720.0 - 12 * (GROUPS.size() - 1)) / GROUPS.size()
	_bar("group", GROUPS, func(i: int) -> void: open(_last[i]), Rect2(12, 20, wide, 74), Vector2(wide + 12, 0), panel)
	_bars["tab"] = []
	for i in TABS.size():
		if TABS[i][0] != NO_GROUP:
			var b := _button(TABS[i][1], Vector2(100, 74))
			b.pressed.connect(open.bind(i))
			panel.add_child(b)
			_bars.tab.append(b)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_put(_scroll, panel, Rect2(152, 116, PAGE, 848))
	_page = VBoxContainer.new()
	_page.custom_minimum_size.x = PAGE
	_page.add_theme_constant_override("separation", 12)
	_scroll.add_child(_page)
	_bar("bottom", ["랜덤", "처음으로", "저장"], _on_bottom, Rect2(152, 988, 184, 68), Vector2(198, 0), panel)


func _on_view(i: int) -> void:
	if i == 2:
		_end_merged()
		character.vinyl = not character.vinyl
	else:
		look(i as Shot)


func _on_bottom(i: int) -> void:
	if i == 0:
		character.randomize_look()
	elif i == 1:
		_open_picker = ""
		yaw = 0
		character.reset_all()
	else:
		open(TABS.size() - 1)


func _on_language(i: int) -> void:
	_languages_open = not _languages_open
	if i >= 0:
		set_language(i)
	else:
		_make_frame()
		_fit_window()
		_rebuild()


func set_language(language: int, remember := true) -> void:
	var unnamed := _file_name == SDWords.t(DEFAULT_NAME)
	SDWords.choose(language, remember)
	if unnamed:
		_file_name = SDWords.t(DEFAULT_NAME)
	_languages_open = false; _message = ""; _ask_delete = false
	_make_frame()
	_fit_window()
	_rebuild()


func _choose_fonts() -> void:
	var usual: Font = load(FONTS + "NotoSansKR-Medium.ttf")
	var other := {SDWords.CHINESE: "NotoSansCJKsc-Regular.otf", SDWords.JAPANESE: "NotoSansCJKjp-Regular.otf"}
	var file: String = other.get(SDWords.current(), "")
	_bold = load(FONTS + "NotoSansKR-Bold.ttf")
	# The other languages have their own names in the language list, and names of characters can be in any of them.
	var all: Array[Font] = []
	for f: String in ["NotoSansKR-Medium.ttf", "NotoSansCJKsc-Regular.otf", "NotoSansCJKjp-Regular.otf"]:
		all.append(load(FONTS + f))
	var plain := FontVariation.new()
	plain.base_font = load(FONTS + file) if file else usual
	plain.fallbacks = all
	_medium = plain
	var heavy := FontVariation.new()
	heavy.base_font = plain.base_font if file else _bold
	heavy.variation_embolden = 0.5 if file else 0.0
	heavy.fallbacks = all
	_bold = heavy


## Opens a page: a number of TABS.
func open(index: int) -> void:
	var was_tail: bool = "Tail" in TABS[_tab][3]
	var is_tail: bool = "Tail" in TABS[index][3]
	if is_tail and not was_tail and yaw == 0: yaw = TAIL_YAW
	elif was_tail and not is_tail and yaw == TAIL_YAW: yaw = 0
	_tab = index
	if TABS[index][0] == NO_GROUP and _lent:
		_play({})      # save what was chosen, not what a motion borrowed
	if TABS[index][0] != NO_GROUP:
		_last[TABS[index][0]] = index
	_open_picker = ""; _message = ""; _ask_delete = false
	_end_merged()
	look(TABS[index][2])
	_dirty = false
	_rebuild()
	_scroll.set_deferred("scroll_vertical", 0)      # after the one _rebuild() has asked for


# ---------------------------------------------------------------- pages

func _rebuild() -> void:
	# While saving, the pages of the last group stay in reach.
	var group: int = TABS[_tab][0]
	if group != NO_GROUP:
		_shown_group = group
	var y := 116.0
	for i in _bars.tab.size():
		var b: Button = _bars.tab[i]
		b.visible = TABS[i][0] == _shown_group
		if b.visible:
			b.position = Vector2(12, y)
			y += 84
		_paint(b, i == _tab)
	for i in GROUPS.size(): _paint(_bars.group[i], i == group)
	for i in EXPRESSION_LABELS.size(): _paint(_bars.expression[i], SDCharacter.EXPRESSIONS[i] == character.expression)
	for i in 2:
		_paint(_bars.view[i], i == _shot)
		_paint(_bars.view[2], character.vinyl)
		_paint(_bars.gender[i], (i == 1) == character.male)
	for i in _bars.language.size(): _paint(_bars.language[i], i > 0 and i - 1 == SDWords.current())
	_paint(_bars.bottom[0], true)
	_paint(_bars.bottom[1], false, PALE)
	_paint(_bars.bottom[2], group == NO_GROUP, PALE)
	var count := str(character.triangle_count())
	_polygons.text = SDWords.t("폴리곤: {0}", count if count.length() < 4 else count.insert(count.length() - 3, ","))

	var at := _scroll.scroll_vertical
	for c in _page.get_children():
		_page.remove_child(c)
		c.queue_free()
	_space(0)
	if TABS[_tab][1] == SAVE_TAB: _saves()
	elif group == ACT: _motions(TABS[_tab][1] == FIGHT_TAB)
	else: _parts(TABS[_tab])
	_space(12)
	_scroll.set_deferred("scroll_vertical", at)


func _parts(tab: Array) -> void:
	var slots: Array = tab[3]
	# The main colour of these tabs sits on top, the horn accent under the cards so that they stay in place.
	var shown: Array = []
	var horns: PackedStringArray = character.channels_of("Horn") if "Horn" in slots else PackedStringArray()
	if "HairFront" in slots:
		_colors("Hair"); shown.append("Hair")
	if "Horn" in horns:
		_colors("Horn"); shown.append("Horn")
	if "Upper" in slots or "Lower" in slots: _wear()
	for slot: String in slots: _modules(slot)
	if "HornAccent" in horns:
		_colors("HornAccent"); shown.append("HornAccent")
	for slot: String in slots:
		var sliders := character.sliders_of(slot)
		if sliders.is_empty(): continue
		_heading("{0} 조절", tab[1] if slots.size() == 1 else character.catalog.slots[slot].label)
		for s: Array in sliders:
			_slider(s[0], -1, 1, character.get_shape(slot, s[1]), func(v: float) -> void: character.set_shape(slot, s[1], v))
		_wide("조절 되돌리기", character.clear_shapes.bind(slot))
	if slots.is_empty():
		_heading("체형")
		for s: Array in BODY_LABELS:
			var lo := 0.0 if s[1] == "Body_Muscle" else -1.0
			_slider(s[0], lo, 1, character.get_body(s[1]), func(v: float) -> void: character.set_body(s[1], v))
		_wide("체형 되돌리기", character.clear_body)
		_heading("좀비")
		_wide("좀비로 만들기", character.make_zombie)
		_wide("원래대로", character.make_zombie.bind(false))
		_wear()
		_heading("자세")
		_slider("목 길이", 0, 1, character.neck, func(v: float) -> void: character.neck = v)
		_slider("팔 내리기", 0, 1, character.arms_down, func(v: float) -> void: character.arms_down = v)
	if "Eyes" in slots:
		_irises()

	var channels: Array = []
	for slot: String in (slots if slots else [""]):
		for c in character.channels_of(slot):
			if c not in channels: channels.append(c)
	# Files list their materials in any order: main colour first, then the second, then the laces.
	if channels.any(func(c: String) -> bool: return "/" in c):
		var order := [[], [], [], []]
		for c: String in channels:
			order[0 if c.ends_with("Main") else 1 if c.ends_with("Sub") else 2 if c.ends_with("Accent") else 3].append(c)
		channels = order[0] + order[1] + order[2] + order[3]
	for first: String in ["Sclera", "ShoeMain"]:
		if first in channels:
			channels.erase(first)
			channels.push_front(first)
	for c: String in channels:
		# Skin belongs to the body tab.
		if c in shown or (not CHANNEL_LABELS.has(c) and character.outfit_color_name(c) == "") or (c == "Face" and slots):
			continue
		_colors(c)


func _wear() -> void:
	_heading("헤진 옷")
	_slider("헤진 정도", 0, 1, character.wear, func(v: float) -> void: character.wear = v)


func _modules(slot: String) -> void:
	var list := character.catalog.modules(slot)
	if list.is_empty() or (slot == "HairTie" and character.get_equipped("HairTail") < 0):
		return
	_heading("{0} (모자를 쓴 동안 숨김)" if character.hidden_by_hat(slot) else "{0}", character.catalog.slots[slot].label)
	var grid := _grid()
	var worn := character.get_equipped(slot)
	if slot == "HairTie" and worn > 0 and not character.tie_fits(worn):
		worn = 0
	if character.catalog.slots[slot].optional:
		_card(grid, SDWords.t("없음"), null, worn < 0, character.equip.bind(slot, -1))
	for i in list.size():
		var m: Dictionary = list[i]
		if not SDCatalog.fits_for(m, character.male) or (slot == "HairTie" and not character.tie_fits(i)):
			continue
		var picture: String = m.male_thumbnail if character.male and m.has("male_thumbnail") else m.thumbnail
		_card(grid, SDWords.t(m.label), SDCatalog.texture(picture), worn == i, character.equip.bind(slot, i))


func _irises() -> void:
	var pupils: Array = character.catalog.data.pupils
	if pupils:
		_heading("눈동자 모양")
		var grid := _grid()
		_card(grid, SDWords.t("기본"), character.iris_picture(-1), character.pupil < 0, character.set_pupil.bind(-1))
		for i in pupils.size():
			_card(grid, SDWords.t(pupils[i].label), character.iris_picture(i), character.pupil == i, character.set_pupil.bind(i))
	if character.can_change_iris():
		_heading("눈동자 색")
		var row := _swatches()
		var list: Array = character.catalog.data.irises
		for i in list.size():
			_swatch(row, Color(list[i].swatch[0], list[i].swatch[1], list[i].swatch[2]), "", i == character.iris, character.set_iris.bind(i))


func _colors(channel: String) -> void:
	var name := character.outfit_color_name(channel)
	_heading("{0}" if channel.begins_with("Shoe") else "{0} 색", name if name else CHANNEL_LABELS[channel])
	var row := _swatches()
	var custom := character.has_custom_color(channel)
	var now := character.get_color(channel)
	_swatch(row, Color.WHITE, "원래", not custom, func() -> void:
		_open_picker = ""
		character.clear_color(channel))
	if channel == "Sclera":
		_swatch(row, DEMON_WHITE, "마족", custom and _near(now, DEMON_WHITE), character.set_color.bind(channel, DEMON_WHITE))
	var colors: Array = [] if channel == "Sclera" else SKIN_COLORS if channel == "Face" else HAIR_COLORS if channel in ["Hair", "EyeBrow", "Mustache", "Beard", "EarFur"] else BLUSH_COLORS if channel == "Blush" else ANY_COLORS
	for hex: String in colors:
		var c := Color(hex)
		_swatch(row, c, "", custom and _near(now, c), character.set_color.bind(channel, c))
	_swatch(row, Color.WHITE, "직접", _open_picker == channel, func() -> void:
		_open_picker = "" if _open_picker == channel else channel
		_dirty = true)
	if _open_picker == channel:
		_picker(channel, now)


# Hue, strength and brightness bars plus a colour code box, all kept in step.
func _picker(channel: String, now: Color) -> void:
	var hsv := [now.h, now.s, now.v]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_page.add_child(row)
	var preview := Panel.new()
	preview.custom_minimum_size = Vector2(120, 60)
	row.add_child(preview)
	var box := _text_box(row)
	box.max_length = 7
	var bars: Array[HSlider] = []
	var show_all := func() -> void:
		var c := Color.from_hsv(hsv[0], hsv[1], hsv[2])
		preview.add_theme_stylebox_override("panel", _box(c, 16))
		if not box.has_focus(): box.text = "#" + c.to_html(false).to_upper()
		for k in bars.size():
			var g: Gradient = bars[k].get_node("Colors").texture.gradient
			var steps := 6 if k == 0 else 1
			for i in steps + 1:
				var x := float(i) / steps
				g.set_color(i, Color.from_hsv(minf(x, 0.9999), 1, 1) if k == 0 else Color.from_hsv(hsv[0], x, hsv[2]) if k == 1 else Color.from_hsv(hsv[0], hsv[1], x))
	for k in 3:
		var s := _slider(["색상", "진하기", "밝기"][k], 0, 1, hsv[k], func(v: float) -> void:
			hsv[k] = minf(v, 0.9999) if k == 0 else v
			_quiet = true
			character.set_color(channel, Color.from_hsv(hsv[0], hsv[1], hsv[2]))
			_quiet = false
			show_all.call())
		var g := Gradient.new()
		var steps := 6 if k == 0 else 1
		for i in steps + 1:
			if i < 2: g.set_offset(i, float(i) / steps)
			else: g.add_point(float(i) / steps, Color.WHITE)
		var t := GradientTexture1D.new()
		t.gradient = g
		var colors := TextureRect.new()
		colors.name = "Colors"
		colors.texture = t
		colors.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		colors.show_behind_parent = true
		colors.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.add_child(colors)
		colors.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
		colors.offset_top = -10; colors.offset_bottom = 10
		s.add_theme_stylebox_override("slider", StyleBoxEmpty.new())
		for icon: String in ["grabber", "grabber_highlight"]:
			s.add_theme_icon_override(icon, _knob_ring)
		bars.append(s)
	var typed := func(text: String) -> void:
		text = text.strip_edges().trim_prefix("#")
		if text.length() == 6 and text.is_valid_hex_number(): character.set_color(channel, Color(text))
		else: _dirty = true      # not a colour code: show the current one again
	box.text_submitted.connect(typed)
	box.focus_exited.connect(func() -> void: if box.is_inside_tree(): typed.call(box.text))
	show_all.call()


# Two buttons side by side below each heading; pressing the one that plays now stops it.
func _motions(fight: bool) -> void:
	_heading("동작 재생")
	var stop := _wide("정지", _play.bind({}))
	if character.get_motion() == "":
		stop.disabled = true
		stop.modulate.a = 0.5
	var grid: GridContainer
	var group := ""
	for m: Dictionary in character.catalog.data.motions:
		if m.fight != fight:
			continue
		if not grid or m.group != group:
			group = m.group
			if group: _heading(group)
			grid = GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 14)
			grid.add_theme_constant_override("v_separation", 14)
			_page.add_child(grid)
		var on: bool = character.get_motion() == m.id
		var b := _button(m.label, Vector2(283, 68))
		_paint(b, on, PALE)
		b.pressed.connect(_play.bind({} if on else m))
		grid.add_child(b)


# A motion with a weapon or tool gets it if the character holds nothing like it; afterwards the hands get their own things back.
func _play(m: Dictionary) -> void:
	for slot: String in _lent:
		if character.get_equipped(slot) == _lent[slot][0]:
			character.equip(slot, _lent[slot][1])
	_lent.clear()
	if m and m.item != "":
		var other := "HandLeft" if m.hand == "HandRight" else "HandRight"
		if not character.holds(m.hand, m.item) and not character.holds(other, m.item):
			_lend(m.hand, m.item)
			_lend(other, m.other)
	character.play_motion(m.id if m else "")


func _lend(slot: String, item: String) -> void:
	var i := character.catalog.find(slot, item)
	if i >= 0:
		_lent[slot] = [i, character.get_equipped(slot)]
		character.equip(slot, i)


func _saves() -> void:
	_heading("이름")
	var box := _text_box(_page)
	box.max_length = 20
	box.placeholder_text = SDWords.t("캐릭터 이름")
	box.text = _file_name
	var named := func(text: String) -> void:
		text = SDPreset.clean_name(text)
		if text == _file_name: return
		if text != "": _file_name = text
		_ask_delete = false
		_dirty = true
	box.text_submitted.connect(named)
	box.focus_exited.connect(func() -> void: if box.is_inside_tree(): named.call(box.text))

	var exists := SDPreset.exists(_file_name)
	_paint(_wide("덮어쓰기" if exists else "저장하기", save_character), true)
	_wide("GLB로 내보내기", func() -> void:
		var path := SDExporter.glb(character, _file_name)
		_say("GLB: " + path if path else SDWords.t("실패했습니다: {0}", SDExporter.folder())))
	_wide("합치기 풀기" if merged else "하나로 합치기", func() -> void:
		var parts := character.draw_count()
		if merged:
			_say(SDWords.t("그리기 횟수: {0}", "%d → %d" % [merged.draw_count(), parts]))
			_end_merged()
		else:
			merged = SDMerger.merge(character)
			character.visible = false
			_say(SDWords.t("그리기 횟수: {0}", "%d → %d" % [parts, merged.draw_count()])))
	_wide("내보낸 폴더 열기", func() -> void:
		DirAccess.make_dir_recursive_absolute(SDExporter.folder())
		OS.shell_open(SDExporter.folder())
		_say(""))
	if _message:
		var l := _label("", 19)
		l.text = _message
		l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		l.custom_minimum_size.x = PAGE
		_page.add_child(l)

	var names := SDPreset.names()
	if names.is_empty():
		return
	_heading("저장한 캐릭터")
	var grid := _grid()
	for n in names:
		var picture: Texture2D = null
		if FileAccess.file_exists(SDPreset.picture_of(n)):
			var image := Image.load_from_file(SDPreset.picture_of(n))
			if image: picture = ImageTexture.create_from_image(image)
		_card(grid, n, picture, n == _file_name, func() -> void:
			_file_name = n
			var p := SDPreset.read(SDPreset.file_of(n))
			if p: character.apply_preset(p)
			_say(SDWords.t("불러왔습니다: {0}" if p else "실패했습니다: {0}", n)))
	if exists:
		var b := _wide("정말 삭제할까요? 한 번 더 누르면 지워집니다" if _ask_delete else "'{0}' 삭제", func() -> void:
			if not _ask_delete:
				_say("")
				_ask_delete = true
				return
			SDPreset.remove(_file_name)
			_say(SDWords.t("삭제했습니다: {0}", _file_name)), _file_name)
		if _ask_delete: b.add_theme_color_override("font_color", Color("d5383d"))


## Saves the character under the name in the box, with a picture.
func save_character() -> void:
	_end_merged()
	var picture: Image = await snapshot()
	var error := SDPreset.save(_file_name, character.to_preset(), picture)
	_say(SDWords.t("저장했습니다: {0}", _file_name) if error == OK else SDWords.t("실패했습니다: {0}", error_string(error)))


# Any change is made on the character itself.
func _end_merged() -> void:
	if merged:
		merged.queue_free()
		merged = null
		character.visible = true
		_dirty = true


func _say(message: String) -> void:
	_message = message
	_ask_delete = false
	_dirty = true


# ---------------------------------------------------------------- pieces

static func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.02


static func _put(c: Control, parent: Control, place: Rect2, from := Vector2.ZERO, to := Vector2.ZERO) -> void:
	parent.add_child(c)
	c.anchor_left = from.x; c.anchor_top = from.y; c.anchor_right = to.x; c.anchor_bottom = to.y
	c.offset_left = place.position.x; c.offset_top = place.position.y
	# Between two anchors the second pair is the distance from the far edge, otherwise it is the size.
	c.offset_right = place.size.x if from.x != to.x else place.position.x + (place.size.x if place.size.x > 0 else 0.0)
	c.offset_bottom = place.size.y if from.y != to.y else place.position.y + place.size.y


static func _box(color: Color, radius: int, border := 0, border_color := Color.WHITE) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(radius)
	b.corner_detail = 12
	b.set_border_width_all(border)
	b.border_color = border_color
	return b


static func _disc(size: int, color: Color, hole: int) -> ImageTexture:
	var image := Image.create(size * 2, size * 2, false, Image.FORMAT_RGBA8)      # twice as fine as needed at 1080
	for y in size * 2:
		for x in size * 2:
			var d := Vector2(x + 0.5 - size, y + 0.5 - size).length()
			var a := clampf(size - d, 0, 1)
			if hole: a *= clampf(d - (size - hole * 2), 0, 1)
			image.set_pixel(x, y, Color(color, a))
	image.generate_mipmaps()
	var t := ImageTexture.create_from_image(image)
	t.set_size_override(Vector2i(size, size))
	return t


func _label(korean: String, font_size: int, font: Font = null) -> Label:
	var l := Label.new()
	l.text = SDWords.t(korean)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", INK)
	if font: l.add_theme_font_override("font", font)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


# The largest writing that fits, on one line or broken into two.
func _fit(text: String, room: Vector2, largest: int) -> Array:
	for size in range(largest, 11, -1):
		if _medium.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= room.x:
			return [text, size]
		if _medium.get_height(size) * 1.9 <= room.y:
			for i in text.length():
				if text[i] == " " and _medium.get_string_size(text.left(i), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= room.x and _medium.get_string_size(text.substr(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= room.x:
					return [text.left(i) + "\n" + text.substr(i + 1), size]
	return [text, 12]


func _button(korean: String, size: Vector2, inside := "") -> Button:
	var b := Button.new()
	b.custom_minimum_size = size
	b.size = size
	b.clip_text = true
	b.focus_mode = Control.FOCUS_NONE
	var fitted := _fit(SDWords.t(korean, inside), size - Vector2(6, 4), 26)
	b.text = fitted[0]
	b.add_theme_font_size_override("font_size", fitted[1])
	b.add_theme_constant_override("line_spacing", -8)
	_paint(b, false)
	return b


func _paint(b: Button, on: bool, plain := Color.WHITE) -> void:
	var c := ACCENT if on else plain
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, _box(c.darkened(0.04 if state == "hover" else 0.1 if state == "pressed" else 0.0), 20))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(state, Color.WHITE if on else INK)


func _bar(name: String, labels: Array, pressed: Callable, first: Rect2, step: Vector2, parent: Control = _ui) -> void:
	_bars[name] = []
	for i in labels.size():
		var b := _button(labels[i], first.size)
		b.position = first.position + step * i
		b.pressed.connect(pressed.bind(i))
		(parent if parent else _ui).add_child(b)
		_bars[name].append(b)


func _space(height: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = height
	_page.add_child(c)


func _heading(korean: String, inside := "") -> void:
	if _page.get_child_count() > 1: _space(0)
	var l := _label("", 26, _bold)
	l.text = SDWords.t(korean, SDWords.t(inside))
	l.custom_minimum_size.y = 36
	_page.add_child(l)


func _wide(korean: String, pressed: Callable, inside := "") -> Button:
	var b := _button(korean, Vector2(PAGE, 64), inside)
	_paint(b, false, PALE)
	b.pressed.connect(pressed)
	_page.add_child(b)
	return b


func _text_box(parent: Control) -> LineEdit:
	var box := LineEdit.new()
	box.custom_minimum_size.y = 60
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_color_override("font_color", INK)
	box.add_theme_color_override("font_placeholder_color", Color(INK, 0.5))
	box.add_theme_color_override("caret_color", INK)
	for state: String in ["normal", "focus"]:
		var s := _box(PALE, 16, 3 if state == "focus" else 0, ACCENT)
		s.content_margin_left = 20; s.content_margin_right = 20
		box.add_theme_stylebox_override(state, s)
	parent.add_child(box)
	return box


func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 13)
	g.add_theme_constant_override("v_separation", 12)
	_page.add_child(g)
	return g


func _card(grid: GridContainer, text: String, picture: Texture2D, selected: bool, pressed: Callable) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(135, 170)
	b.focus_mode = Control.FOCUS_NONE
	_paint(b, selected)
	b.pressed.connect(pressed)
	grid.add_child(b)
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", _box(PICTURE, 16))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(frame, b, Rect2(6, 6, 123, 122))
	if picture:
		var t := TextureRect.new()
		t.texture = picture
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_put(t, frame, Rect2(0, 0, 123, 122))
	var fitted := _fit(text, Vector2(129, 36), 22)
	var l := _label("", fitted[1])
	l.text = fitted[0]
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", Color.WHITE if selected else INK)
	l.clip_text = true
	_put(l, b, Rect2(2, 130, 131, 38))


func _swatches() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 8
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	_page.add_child(g)
	return g


func _swatch(row: GridContainer, c: Color, korean: String, selected: bool, pressed: Callable) -> void:
	var b := _button(korean, Vector2(62, 62))
	var fitted := _fit(SDWords.t(korean), Vector2(60, 24), 18)
	b.text = fitted[0]
	b.add_theme_font_size_override("font_size", fitted[1])
	b.clip_text = false
	for state: String in ["normal", "hover", "pressed"]:
		var ring := _box(c, 31, 5, ACCENT if selected else Color(0.80, 0.84, 0.91) if state == "normal" else Color(0.65, 0.72, 0.86))
		ring.set_content_margin_all(0)      # the word may lie on the ring
		b.add_theme_stylebox_override(state, ring)
	if c.get_luminance() < 0.4:
		for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(state, Color.WHITE)
	b.pressed.connect(pressed)
	row.add_child(b)


func _slider(korean: String, low: float, high: float, value: float, moved: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 50
	row.add_theme_constant_override("separation", 10)
	_page.add_child(row)
	var fitted := _fit(SDWords.t(korean), Vector2(140, 50), 24)
	var l := _label("", fitted[1])
	l.text = fitted[0]
	l.custom_minimum_size.x = 140
	l.size_flags_vertical = Control.SIZE_FILL
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = low; s.max_value = high; s.step = 0.001
	s.set_value_no_signal(value)
	s.scrollable = false
	s.focus_mode = Control.FOCUS_NONE
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_FILL
	var track := _box(TRACK, 6)
	track.content_margin_top = 6; track.content_margin_bottom = 6
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", StyleBoxEmpty.new())
	s.add_theme_stylebox_override("grabber_area_highlight", StyleBoxEmpty.new())
	for icon: String in ["grabber", "grabber_highlight"]:
		s.add_theme_icon_override(icon, _knob)
	s.value_changed.connect(moved)
	row.add_child(s)
	return s
