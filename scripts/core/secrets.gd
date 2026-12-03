extends RefCounted

const I = preload("res://scripts/core/inventory.gd")

static func record(state: Dictionary, id: String, now: int) -> bool:
	var key := "secrets/"+id
	if state.discoveries.has(key):
		return false
	state.discoveries[key] = now
	state.diamonds = int(state.get("diamonds",0)) + (5 if id == "purple" else 1)
	return true

static func story(state: Dictionary) -> int:
	return int(state.get("story",0))

static func lantern(state: Dictionary, now: int) -> String:
	var taps := int(state.get("lantern_taps",0))
	if taps < 3:
		state.lantern_taps = taps+1
		if taps == 2: record(state,"lantern",now)
	if story(state) < 2:
		return "hint"
	if story(state) > 2:
		return "lit"
	if I.count(state) + 3 > int(state.capacity):
		return "space"
	I.add(state,"seeds","purple",1)
	I.add(state,"ingredients","moon_salt",2)
	state.discoveries["ingredients/moon_salt"] = now
	state.story = 3
	record(state,"woken",now)
	return "gift"

static func planted(state: Dictionary, now: int) -> void:
	for bed: Dictionary in state.beds:
		if bed.is_empty(): return
	record(state,"full_patch",now)

static func harvest(state: Dictionary, bed: Dictionary, qty: int, mutation: String, now: int) -> void:
	if not bed.watered: record(state,"dry_harvest",now)
	if qty >= 8: record(state,"great_harvest",now)
	if bed.crop != "purple": return
	if story(state) < 4:
		state.story = 4
		record(state,"purple",now)
	if mutation in ["starlit","echo"]:
		record(state,mutation,now)

static func batch(state: Dictionary, id: String, quality: int, now: int) -> void:
	if id in ["wild","forest","gold_tea","whisper","aurora","nightfall"]:
		record(state,id,now)
	if id == "whisper" and story(state) == 0:
		state.story = 1
	if quality == 100: record(state,"perfect_jar",now)

static func visitor(state: Dictionary, id: String, now: int) -> void:
	if id == "violet": record(state,"violet_visit",now)

static func sale(state: Dictionary, id: String, now: int) -> void:
	if id == "archivist" and story(state) < 2:
		state.story = 2
		record(state,"message",now)
	if id == "violet": record(state,"violet_sale",now)

static func milestones(state: Dictionary, level: int, now: int) -> void:
	if level >= 10: record(state,"long_game",now)
	if state.get("greenhouse",false): record(state,"greenhouse",now)
	var heard: Dictionary = state.get("setting_traces",{})
	if heard.has("ambience") and heard.has("market"): record(state,"nature",now)
	if heard.has("ambience") and state.event.id == "moon": record(state,"rain",now)
