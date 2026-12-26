extends SceneTree
## Writes the tracks make_motions.py worked out as animations: one library for the bones, one for the moving parts of items.
## godot --headless --path . --script tools/make_motions.gd -- <folder for temporary files>

const FOLDER := "res://addons/sd_character_builder/animations/"


func _initialize() -> void:
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0].path_join("tracks.json")))
	var motions := AnimationLibrary.new()
	var items := AnimationLibrary.new()
	for m: Dictionary in list:
		var clip := _clip(m)
		_track(clip, Animation.TYPE_POSITION_3D, "Skeleton3D:Hips", m.hips)
		for bone: String in m.bones:
			_track(clip, Animation.TYPE_ROTATION_3D, "Skeleton3D:" + bone, m.bones[bone])
		motions.add_animation(m.id, clip)
		if m.parts:
			clip = _clip(m)
			for who: String in m.parts:      # item = the hand that holds it, other = the other hand
				for part: String in m.parts[who]:
					var t: Array = m.parts[who][part]
					_track(clip, Animation.TYPE_POSITION_3D, who + ":" + part, t[0])
					_track(clip, Animation.TYPE_ROTATION_3D, who + ":" + part, t[1])
					_track(clip, Animation.TYPE_SCALE_3D, who + ":" + part, t[2])
			items.add_animation(m.id, clip)
	print(motions.get_animation_list().size(), " motions, ", items.get_animation_list().size(), " with moving parts")
	print("saved: ", error_string(ResourceSaver.save(motions, FOLDER + "motions.res", ResourceSaver.FLAG_COMPRESS)), " ", error_string(ResourceSaver.save(items, FOLDER + "item_motions.res", ResourceSaver.FLAG_COMPRESS)))
	quit()


static func _clip(m: Dictionary) -> Animation:
	var clip := Animation.new()
	clip.length = m.length
	clip.loop_mode = Animation.LOOP_LINEAR if m.loop else Animation.LOOP_NONE
	return clip


static func _track(clip: Animation, type: Animation.TrackType, path: String, points: Array) -> void:
	var t := clip.add_track(type)
	clip.track_set_path(t, path)
	for i in points[0].size():
		var v: Array = points[1][i]
		clip.track_insert_key(t, points[0][i], Quaternion(v[0], v[1], v[2], v[3]).normalized() if type == Animation.TYPE_ROTATION_3D else Vector3(v[0], v[1], v[2]))
