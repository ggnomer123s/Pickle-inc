extends RefCounted

var data: Dictionary

func _init() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))

func group(section: String) -> Dictionary:
	return data[section]

func row(section: String, id: String) -> Dictionary:
	return group(section).get(id, {})

func label(section: String, id: String, english: bool) -> String:
	var entry: Dictionary = row(section, id)
	return entry.name[int(english)] if not entry.is_empty() else id
