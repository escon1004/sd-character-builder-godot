class_name SDCatalog
extends RefCounted
## List of every swappable part, read from catalog.json.

const ROOT := "res://addons/sd_character_builder/"

static var _shared: SDCatalog

var data: Dictionary
var slots: Dictionary = {}      # name -> slot, in the order of the file


static func shared() -> SDCatalog:
	if _shared == null:
		_shared = SDCatalog.new()
	return _shared


func _init() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "catalog.json"))
	for s: Dictionary in data.slots:
		slots[s.id] = s


func modules(slot: String) -> Array:
	return slots[slot].modules if slots.has(slot) else []


func find(slot: String, id: String) -> int:
	var list := modules(slot)
	for i in list.size():
		if list[i].id == id:
			return i
	return -1


func default_for(slot: String, male: bool) -> int:
	var s: Dictionary = slots[slot]
	return int(s.male_default) if male and int(s.male_default) >= 0 else int(s["default"])


static func fits_for(module: Dictionary, male: bool) -> bool:
	return not module.get("female_only", false) if male else not module.get("male_only", false)


static func model(name: String) -> PackedScene:
	return load(ROOT + "models/" + name + ".glb")


static func texture(path: String) -> Texture2D:
	return load(ROOT + path) if path != "" else null
