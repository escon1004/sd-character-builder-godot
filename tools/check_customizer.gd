extends SceneTree
## Presses the buttons of the customizer with real mouse events and looks at what happens.
## godot --path . --script tools/check_customizer.gd -- <folder>

const NAME := "zz check"
var app: SDCustomizer
var failed := 0


func _initialize() -> void:
	_run()


func _frames(n := 3) -> void:
	for i in n: await process_frame


func _click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e.pressed = down
		e.position = at; e.global_position = at
		root.push_input(e, true)      # both in one frame: in between, Godot may notice that the real mouse is elsewhere
	await _frames()


func _press(korean: String, inside := "") -> void:
	var text := SDWords.t(korean, inside)
	for b: Button in app.find_children("*", "Button", true, false):
		var own := b.text.replace("\n", " ")
		for l in b.find_children("*", "Label", true, false): own += l.text.replace("\n", " ")
		if own == text and b.is_visible_in_tree():
			if app._scroll.is_ancestor_of(b):
				app._scroll.ensure_control_visible(b)
				await _frames()
			await _click(b.get_global_transform_with_canvas() * (b.size / 2))
			return
	_check("button " + text, false)


func _check(what: String, ok: bool) -> void:
	print("ok   " if ok else "FAIL ", what)
	if not ok: failed += 1


func _shot(name: String) -> void:
	await _frames(20)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join("check_%s.png" % name))


func _run() -> void:
	var fresh := not FileAccess.file_exists(SDWords.FILE)
	SDWords.choose(SDWords.KOREAN, false)
	app = load("res://addons/sd_character_builder/customizer/customizer.tscn").instantiate() as SDCustomizer
	if app == null:
		quit(1)
		return
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	root.position = Vector2i(-4000, 0)
	DisplayServer.window_set_input_event_callback(func(_e: InputEvent) -> void: pass)      # the real mouse must not mix with the presses made here
	root.add_child(app)
	await _frames(5)
	var c := app.character
	await _press("남자"); _check("male", c.male)
	await _press("여자"); _check("female", not c.male)
	await _press("웃음"); _check("smile", c.expression == "Smile")
	await _press("얼굴"); _check("face shot", app._shot == SDCustomizer.Shot.FACE)
	await _press("전신"); _check("body shot", app._shot == SDCustomizer.Shot.BODY)
	await _press("직접"); _check("picker open", app._open_picker == "Hair")
	var bar: HSlider = app._page.find_children("*", "HSlider", true, false)[0]
	await _click(bar.get_global_transform_with_canvas() * Vector2(bar.size.x * 0.6, bar.size.y / 2))
	_check("hue bar colours the hair", c.has_custom_color("Hair"))
	_check("picker stays", is_instance_valid(bar) and bar.is_inside_tree())
	await _shot("picker")
	await _press("바디")
	var s: HSlider = app._page.find_children("*", "HSlider", true, false)[0]
	await _click(s.get_global_transform_with_canvas() * Vector2(s.size.x * 0.9, s.size.y / 2))
	_check("shoulders", c.get_body("Body_Shoulders") > 0.5)
	await _press("체형 되돌리기"); _check("shoulders back", c.get_body("Body_Shoulders") == 0)
	await _press("꼬리"); _check("tail turns", app.yaw == SDCustomizer.TAIL_YAW)
	await _press("의상"); _check("turned back", app.yaw == 0)
	await _press("모자")
	await _press("베레모"); _check("beret", c.get_equipped("Hat") >= 0)
	await _press("장비")
	await _press("방패"); _check("shield in the left hand", c.worn_id("HandLeft") == "Gear_02_Shield")
	await _press("오른손")
	await _press("검"); _check("sword in the right hand", c.worn_id("HandRight") == "Gear_01_Sword")
	_check("gear sliders and colours", c.sliders_of("HandRight").size() == 7 and c.has_method("channels_of") and "HandRight/GearMain" in c.channels_of("HandRight"))
	await _shot("gear")
	await _press("동작")
	await _press("걷기"); _check("walk", c.get_motion() != "")
	await _press("정지"); _check("stop", c.get_motion() == "")
	# A motion lends its item and gives back what was held before.
	await _press("전투")
	await _press("활 쏘기"); _check("bow lent", c.worn_id("HandLeft") == "Gear_15_Bow" and c.worn_id("HandRight") == "Gear_16_Arrow" and c.get_motion() == "Bow_Shoot")
	await _shot("fight")
	await _press("정지"); _check("own things back", c.worn_id("HandLeft") == "Gear_02_Shield" and c.worn_id("HandRight") == "Gear_01_Sword")
	await _press("베기"); _check("own sword used", c._player.held.HandRight[0] == "Gear_01_Sword" and app._lent.is_empty())
	await _press("베기"); _check("pressing again stops", c.get_motion() == "")
	await _press("수류탄 던지기"); _check("grenade lent", c.worn_id("HandRight") == "Gear_27_Grenade")
	await _press("저장"); _check("nothing lent is saved", c.worn_id("HandRight") == "Gear_01_Sword" and c.get_motion() == "")
	await _press("동작")
	await _press("부드럽게"); _check("soft look", c.vinyl); await _frames(60); await _shot("soft")
	await _press("부드럽게"); _check("toon again", not c.vinyl)
	for wear: Array in [["Upper", "Modern_02_Hoodie_Upper"], ["Lower", "Modern_04_Jeans_Lower"], ["Shoes", "Shoes_01_Sneaker"]]: c.equip_id(wear[0], wear[1])
	var top := c.get_equipped("Upper")
	for i in 8:
		await _press("랜덤")
		await _press(["머리", "바디", "의상", "장비", "동작"][i % 5])
	_check("random leaves clothes and gear", c.get_equipped("Upper") == top and c.worn_id("HandRight") == "Gear_01_Sword")
	for i in SDCustomizer.TABS.size():
		app.open(i)
		await _frames(1)
	await _press("저장")
	app._file_name = NAME; app._dirty = true
	await _frames()
	await _press("저장하기"); await _frames(10)
	_check("saved", SDPreset.exists(NAME) and FileAccess.file_exists(SDPreset.picture_of(NAME)))
	var before := JSON.stringify(c.to_preset())
	await _shot("saved")
	await _press("하나로 합치기"); _check("merged", app.merged != null and not c.visible and app.merged.draw_count() < 10); await _shot("merged")
	await _press("합치기 풀기"); _check("not merged", app.merged == null and c.visible)
	await _press("하나로 합치기"); await _press("슬픔"); _check("a change ends merging", app.merged == null and c.visible)
	await _press("웃음")
	await _press("GLB로 내보내기")
	var made := SDExporter.folder().path_join(NAME)
	_check("GLB written", FileAccess.file_exists(made.path_join(NAME + ".glb")))
	for f in DirAccess.get_files_at(made): DirAccess.remove_absolute(made.path_join(f))
	DirAccess.remove_absolute(made)
	await _press("처음으로"); _check("reset", JSON.stringify(c.to_preset()) != before)
	await _press(NAME); _check("loaded", JSON.stringify(c.to_preset()) == before)
	await _press("'{0}' 삭제", NAME); _check("asks first", SDPreset.exists(NAME))
	await _press("정말 삭제할까요? 한 번 더 누르면 지워집니다"); _check("deleted", not SDPreset.exists(NAME))
	app.open(7)
	for turn: Array in [["front", 0], ["side", 90], ["back", 180]]:
		app.yaw = turn[1]
		await _shot(turn[0])
	app.yaw = 0
	app.open(0)
	await _press("한국어 ▼"); await _shot("languages")
	await _press("日本語"); _check("Japanese", SDWords.current() == SDWords.JAPANESE); await _shot("ja")
	app.set_language(SDWords.CHINESE, false); app.open(7); await _shot("zh")
	root.size = Vector2i(1000, 900); await _shot("narrow")
	SDWords.choose(SDWords.KOREAN, false)
	if fresh: DirAccess.remove_absolute(SDWords.FILE)      # leave no chosen language behind
	print("failed: ", failed)
	quit(1 if failed else 0)
