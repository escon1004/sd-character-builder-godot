class_name SDPreset
extends RefCounted
## Saved characters: one JSON file and one picture each, in user://Characters.

const FOLDER := "user://Characters"


static func file_of(name: String) -> String: return FOLDER.path_join(name + ".json")
static func picture_of(name: String) -> String: return FOLDER.path_join(name + ".png")
static func exists(name: String) -> bool: return FileAccess.file_exists(file_of(name))


## Newest first.
static func names() -> PackedStringArray:
	var list: Array[String] = []
	for f in DirAccess.get_files_at(FOLDER) if DirAccess.dir_exists_absolute(FOLDER) else PackedStringArray():
		if f.get_extension() == "json":
			list.append(f.get_basename())
	list.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(file_of(a)) > FileAccess.get_modified_time(file_of(b)))
	return PackedStringArray(list)


static func save(name: String, preset: Dictionary, picture: Image = null) -> Error:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var f := FileAccess.open(file_of(name), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(preset, "    ", false))
	if picture:
		picture.save_png(picture_of(name))
	return OK


## Any path; empty if the file is missing or broken.
static func read(path: String) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return data if data is Dictionary else {}


static func remove(name: String) -> void:
	DirAccess.remove_absolute(file_of(name))
	if FileAccess.file_exists(picture_of(name)):
		DirAccess.remove_absolute(picture_of(name))


## A name that is safe as a file name, or "".
static func clean_name(name: String) -> String:
	var clean := ""
	for c in name:
		if c.unicode_at(0) >= 32 and c not in '<>:"/\\|?*':
			clean += c
	return clean.strip_edges().trim_prefix(".").trim_suffix(".")
