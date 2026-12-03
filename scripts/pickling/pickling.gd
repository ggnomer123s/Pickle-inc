extends RefCounted

const Secrets = preload("res://scripts/core/secrets.gd")
const Buffs = preload("res://scripts/core/buffs.gd")
const I = preload("res://scripts/core/inventory.gd")

static func recipe(catalog: RefCounted, mix: Array, crop: String) -> String:
	var canonical := mix.duplicate()
	canonical.sort()
	for key: String in catalog.group("recipes"):
		var row: Dictionary = catalog.row("recipes", key)
		var required: Array = row.mix.duplicate()
		required.sort()
		if key != "wild" and required == canonical and row.get("crop", crop) == crop:
			return key
	return "wild"

static func start(state: Dictionary, catalog: RefCounted, uid: int, qty: int, mix: Array, vessel: String, slow: bool, now: int) -> bool:
	if state.batches.size() >= state.vessels.size() or not state.vessels.has(vessel):
		return false
	for batch: Dictionary in state.batches:
		if batch.vessel == vessel:
			return false
	var spec: Dictionary = catalog.row("vessels", vessel)
	var lot := I.get_lot(state, uid)
	if lot.is_empty() or lot.kind != "crops" or lot.locked or qty < 1 or qty > int(spec.capacity) or qty > int(lot.qty):
		return false
	if not state.buyer.is_empty() and int(state.buyer.uid) == uid:
		if int(lot.qty) - qty < int(state.buyer.qty):
			return false
	if not mix.has("water"):
		return false
	var ingredients: Array[Dictionary] = []
	for id: String in mix:
		var ingredient := I.find(state, "ingredients", id)
		if ingredient.is_empty() or ingredients.has(ingredient):
			return false
		ingredients.append(ingredient)
	var id := recipe(catalog, mix, lot.id)
	var quality := clampi(int(lot.quality) + int(catalog.row("recipes", id).bonus) + int(spec.bonus) + (8 if slow else -5), 0, 100)
	if Buffs.active(state,"quality",now):
		quality = mini(100,quality+15)
	var end := Buffs.duration_end(now,int(spec.seconds)*(2 if slow else 1),Buffs.deadline(state,"brine"))
	state.batches.append({"id":id,"crop":lot.id,"mutation":lot.mutation,"qty":qty,"quality":quality,"start":now,"end":end,"vessel":vessel})
	I.take(state, lot, qty)
	for item: Dictionary in ingredients:
		I.take(state, item, 1)
	return true

static func collect(state: Dictionary, index: int, now: int, catalog: RefCounted = null) -> bool:
	var batch: Dictionary = state.batches[index]
	if int(batch.end) > now or not I.add(state, "recipes", batch.id, int(batch.qty), int(batch.quality), batch.mutation, batch.crop):
		return false
	state.batches.remove_at(index)
	Secrets.batch(state,batch.id,int(batch.quality),now)
	var key: String = "recipes/" + batch.id
	if not state.discoveries.has(key):
		state.discoveries[key] = now
		if catalog != null and batch.id != "wild":
			Buffs.activate(state,catalog,"quality","discovery",now)
	state.xp = int(state.xp) + 18
	return true
