extends RefCounted

const Save = preload("res://scripts/saving/save.gd")
const LIMIT := 9
var prefix := "user://pickle"
var active := 0
var preferences: Dictionary = {}

func _init(path_prefix := "user://pickle") -> void:
	prefix=path_prefix
	var config:=ConfigFile.new()
	if config.load(prefix+"-profiles.cfg")==OK:
		active=clampi(int(config.get_value("menu","active",0)),0,LIMIT-1)
		var saved: Variant=config.get_value("menu","settings",{})
		if saved is Dictionary: preferences=saved

func path(slot: int) -> String:
	return prefix+".json" if slot==0 else "%s-profile-%d.json" % [prefix,slot+1]

func state(slot: int) -> Dictionary:
	if not valid(slot): return {}
	var save := Save.new()
	save.path=path(slot)
	return save.load_game()

func valid(slot: int) -> bool:
	return slot>=0 and slot<LIMIT

func first_empty() -> int:
	for slot: int in range(LIMIT):
		if not FileAccess.file_exists(path(slot)) and not FileAccess.file_exists(path(slot)+".bak"):
			return slot
	return -1

func last_played() -> int:
	if not state(active).is_empty(): return active
	var chosen:=-1
	var latest:=-1
	for slot: int in range(LIMIT):
		var snapshot:=state(slot)
		var time:=int(snapshot.get("saved",-1))
		if time>latest:
			chosen=slot
			latest=time
	return chosen

func select(slot: int) -> void:
	if valid(slot): active=slot
	persist()

func persist() -> void:
	var config:=ConfigFile.new()
	config.set_value("menu","active",active)
	config.set_value("menu","settings",preferences)
	config.save(prefix+"-profiles.cfg")
