extends RefCounted

const VERSION := 2
var path := "user://pickle.json"

func read_slot(slot: String) -> Dictionary:
	if not FileAccess.file_exists(slot):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(slot)) != OK:
		return {}
	var envelope: Variant = parser.data
	if not envelope is Dictionary or not envelope.get("payload") is String:
		return {}
	var raw: String = envelope.payload
	if raw.sha256_text() != envelope.get("sha256"):
		return {}
	if parser.parse(raw) != OK:
		return {}
	var state: Variant = parser.data
	if not state is Dictionary or int(state.get("version", 0)) not in [1, VERSION]:
		return {}
	if not state.get("beds") is Array or state.beds.size() < 4 or not state.get("stock") is Array or int(state.get("coins", -1)) < 0:
		return {}
	return state

func load_game() -> Dictionary:
	var state := read_slot(path)
	if state.is_empty():
		state = read_slot(path + ".bak")
	return state

func write(state: Dictionary) -> bool:
	var raw := JSON.stringify(state)
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"payload":raw,"sha256":raw.sha256_text()}))
	file.flush()
	var result := file.get_error()
	file.close()
	if result != OK or read_slot(path + ".tmp").is_empty():
		return false
	var previous := ProjectSettings.globalize_path(path)
	if not read_slot(path).is_empty():
		var backup := previous + ".bak"
		if DirAccess.copy_absolute(previous,backup + ".tmp") != OK:
			return false
		if DirAccess.rename_absolute(backup + ".tmp",backup) != OK:
			return false
	return DirAccess.rename_absolute(previous + ".tmp",previous) == OK
