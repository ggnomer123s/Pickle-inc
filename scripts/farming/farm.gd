extends RefCounted

const Secrets = preload("res://scripts/core/secrets.gd")
const Buffs = preload("res://scripts/core/buffs.gd")
const I = preload("res://scripts/core/inventory.gd")

static func plant(state: Dictionary, catalog: RefCounted, index: int, crop: String, now: int) -> bool:
	if index < 0 or index >= state.beds.size() or not state.beds[index].is_empty():
		return false
	var spec: Dictionary = catalog.row("crops", crop)
	if spec.is_empty() or not I.take(state, I.find(state, "seeds", crop), 1):
		return false
	var rate := 0.8 if state.event.id == "sun" else 1.0
	if state.get("greenhouse",false): rate *= 0.85
	var duration := maxi(1, roundi(float(spec.seconds) * rate))
	state.beds[index] = {"crop":crop,"start":now,"end":Buffs.duration_end(now,duration,Buffs.deadline(state,"growth")),"watered":false,"fertile":false}
	if state.irrigation:
		water(state, index, now)
	var pending: Array = state.get("auto_pending",[])
	for entry: Variant in pending.duplicate():
		if int(entry) == index: pending.erase(entry)
	Secrets.planted(state,now)
	return true

static func water(state: Dictionary, index: int, now: int) -> bool:
	var bed: Dictionary = state.beds[index]
	if bed.is_empty() or bed.watered or now >= int(bed.end):
		return false
	bed.watered = true
	var boost_end := Buffs.deadline(state,"growth")
	bed.end = Buffs.duration_end(now,Buffs.remaining(now,int(bed.end),boost_end)*0.65,boost_end)
	return true

static func fertilize(state: Dictionary, index: int, now: int, catalog: RefCounted = null) -> bool:
	var bed: Dictionary = state.beds[index]
	if bed.is_empty() or bed.fertile or now >= int(bed.end):
		return false
	if not I.take(state, I.find(state, "supplies", "fertilizer"), 1):
		return false
	bed.fertile = true
	if catalog != null:
		Buffs.activate(state,catalog,"yield","fertilizer",now)
	return true

static func harvest(state: Dictionary, catalog: RefCounted, rng: RandomNumberGenerator, index: int, now: int) -> bool:
	var bed: Dictionary = state.beds[index]
	if bed.is_empty() or now < int(bed.end):
		return false
	var crop: String = bed.crop
	var spec: Dictionary = catalog.row("crops", crop)
	var quality := mini(100, 52 + int(bed.watered)*18 + int(bed.fertile)*12 + int(state.soil)*5)
	var qty := int(spec.yield) + int(bed.fertile)
	if Buffs.active(state,"yield",now):
		qty = ceili(qty*1.25)
	if bed.watered and Buffs.active(state,"water",now):
		quality = mini(100,quality+15)
	if I.count(state) + qty > int(state.capacity):
		return false
	var mutation := ""
	var chance := 0.02 + int(state.soil)*0.01 + int(bed.fertile)*0.08
	if state.event.id == "mutation":
		chance += 0.15
	if Buffs.active(state,"mutation",now):
		chance *= 2.0
	if rng.randf() < chance:
		var variants: Array = ["starlit","echo"] if crop == "purple" else ["giant","golden","ghost"]
		mutation = variants[rng.randi_range(0, variants.size()-1)]
	I.add(state, "crops", crop, qty, quality, mutation)
	if not mutation.is_empty():
		if not state.discoveries.has("mutations/" + mutation):
			state.discoveries["mutations/" + mutation] = now
			Buffs.activate(state,catalog,"luck","discovery",now)
		for lot: Dictionary in state.stock:
			if lot.mutation == mutation:
				lot.locked = true
	state.beds[index] = {}
	Secrets.harvest(state,bed,qty,mutation,now)
	if state.get("planter",false) and not str(state.get("auto_seed","")).is_empty():
		state.auto_pending.append(index)
		plant(state,catalog,index,state.auto_seed,now)
	state.xp = int(state.xp) + 12
	if not state.discoveries.has("crops/" + crop):
		state.discoveries["crops/" + crop] = now
		if crop != "garden":
			Buffs.activate(state,catalog,"premium","discovery",now)
	return true
