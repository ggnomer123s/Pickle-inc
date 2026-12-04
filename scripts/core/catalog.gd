extends RefCounted

var data: Dictionary

func _init() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
	var expansion: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/beyond.json"))
	for section: String in expansion:
		if not data.has(section): data[section] = {}
		data[section].merge(expansion[section],true)
	var overlay := preload("res://scripts/core/overrides.gd")
	overlay.apply(data,overlay.read())

func group(section: String) -> Dictionary:
	return data[section]

func row(section: String, id: String) -> Dictionary:
	return group(section).get(id, {})

func label(section: String, id: String, english: bool) -> String:
	var entry: Dictionary = row(section, id)
	return entry.name[int(english)] if not entry.is_empty() else id
