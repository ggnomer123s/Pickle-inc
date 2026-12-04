extends RefCounted

const VERSION := 3
const MAX_BYTES := 8000000
var path := "user://pickle.json"

func encode(state: Dictionary) -> String:
	var payload := JSON.stringify(state)
	return JSON.stringify({"payload":payload,"sha256":payload.sha256_text()})

func read_slot(slot: String) -> Dictionary:
	var file := FileAccess.open(slot,FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return {}
	return decode(file.get_as_text())

func decode(content: String) -> Dictionary:
	if content.length() > MAX_BYTES:
		return {}
	var parser := JSON.new()
	if parser.parse(content) != OK:
		return {}
	var envelope: Variant = parser.data
	if not envelope is Dictionary or not envelope.get("payload") is String:
		return {}
	var raw: String = envelope.payload
	if raw.sha256_text() != envelope.get("sha256") or parser.parse(raw) != OK:
		return {}
	var state: Variant = parser.data
	if not state is Dictionary or not number(state.get("version"),1,VERSION):
		return {}
	return state if validate(state) else {}

func number(value: Variant, minimum: float, maximum: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floorf(float(value)) and float(value) >= minimum and float(value) <= maximum

func valid_beds(plot: Variant) -> bool:
	if not plot is Array or plot.size() > 240: return false
	for bed: Variant in plot:
		if not bed is Dictionary: return false
		if not bed.is_empty() and (not bed.get("crop") is String or not number(bed.get("end"),0,1e12) or not number(bed.get("start"),0,1e12) or not bed.get("watered") is bool): return false
	return true

func validate(state: Dictionary) -> bool:
	if not number(state.get("coins"),0,9e15) or not number(state.get("saved",0),0,1e12) or not number(state.get("xp",0),0,9e12):
		return false
	if not valid_beds(state.get("beds")) or state.beds.size() < 4 or not valid_beds(state.get("tomato_beds",[])):
		return false
	var stock: Variant = state.get("stock")
	if not stock is Array or stock.size() > 8000: return false
	var used := {}
	var total := 0
	for lot: Variant in stock:
		if not lot is Dictionary or not number(lot.get("uid"),1,9e12) or not number(lot.get("qty"),1,1000000): return false
		for field: String in ["kind","id","crop","mutation"]:
			if not lot.get(field) is String: return false
		if not number(lot.get("quality"),0,100) or not lot.get("locked") is bool: return false
		if used.has(int(lot.uid)): return false
		used[int(lot.uid)] = true
		total += int(lot.qty)
	if total > int(state.get("capacity",75)) or not number(state.get("serial",1),1,9e12): return false
	for field: String in ["settings","buyer","discoveries","sales","buffs","event","automation","quests","dig"]:
		if state.has(field) and not state[field] is Dictionary: return false
	for field: String in ["batches","vessels","listings","equipment","auto_pending"]:
		if state.has(field) and not state[field] is Array: return false
	var serial := int(state.get("serial",1))
	for uid: int in used:
		if uid>=serial: return false
	if state.has("chapter") and not number(state.chapter,1,2): return false
	if state.has("chapter_step") and not number(state.chapter_step,0,5): return false
	var buyer: Dictionary=state.get("buyer",{})
	if not buyer.is_empty():
		if not number(buyer.get("uid"),1,9e12) or not used.has(int(buyer.uid)) or not number(buyer.get("qty"),1,1e6) or not number(buyer.get("offer"),1,9e12) or not buyer.get("type") is String or not number(buyer.get("end"),0,1e12): return false
	for batch: Variant in state.get("batches",[]):
		if not batch is Dictionary or not batch.get("id") is String or not batch.get("vessel") is String or not batch.get("crop") is String or not batch.get("mutation") is String: return false
		if not number(batch.get("end"),0,1e12) or not number(batch.get("start"),0,1e12) or not number(batch.get("qty"),1,1e6) or not number(batch.get("quality"),0,100): return false
	var vessel_ids: Dictionary={}
	for slot: Variant in state.get("equipment",[]):
		if not slot is Dictionary or not slot.get("kind") is String or not number(slot.get("id"),1,9e12) or not number(slot.get("level"),1,10): return false
		if vessel_ids.has(int(slot.id)): return false
		vessel_ids[int(slot.id)]=true
	for offer: Variant in state.get("listings",[]):
		if not offer is Dictionary or not offer.get("lot") is Dictionary or not number(offer.get("price"),1,9e12) or not number(offer.get("end"),0,1e12): return false
		if not number(offer.lot.get("qty"),1,1e6) or not offer.lot.get("id") is String: return false
	return true

func load_game() -> Dictionary:
	var state := read_slot(path)
	return read_slot(path+".bak") if state.is_empty() else state

func export_document(slot: String,state: Dictionary) -> bool:
	if not validate(state): return false
	var file := FileAccess.open(slot,FileAccess.WRITE)
	if file == null: return false
	file.store_string(encode(state))
	file.flush()
	return file.get_error() == OK

func restore(state: Dictionary) -> bool:
	if not validate(state): return false
	var previous := ProjectSettings.globalize_path(path)
	if not read_slot(path).is_empty() and DirAccess.copy_absolute(previous,previous+".before-restore") != OK:
		return false
	return write(state)

func write(state: Dictionary) -> bool:
	if not export_document(path+".tmp",state) or read_slot(path+".tmp").is_empty(): return false
	var previous := ProjectSettings.globalize_path(path)
	if not read_slot(path).is_empty():
		var backup := previous+".bak"
		if DirAccess.copy_absolute(previous,backup+".tmp") != OK or DirAccess.rename_absolute(backup+".tmp",backup) != OK: return false
	return DirAccess.rename_absolute(previous+".tmp",previous) == OK
