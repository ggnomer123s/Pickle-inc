extends RefCounted

const Secrets = preload("res://scripts/core/secrets.gd")
const Buffs = preload("res://scripts/core/buffs.gd")
const I = preload("res://scripts/core/inventory.gd")

static func beds(state: Dictionary, area := 1) -> Array:
	return state.get("tomato_beds",[]) if area == 2 else state.beds

static func plant(state: Dictionary, catalog: RefCounted, index: int, crop: String, now: int, area := 1) -> bool:
	var plot := beds(state,area)
	if index < 0 or index >= plot.size() or not plot[index].is_empty():
		return false
	var spec: Dictionary = catalog.row("crops", crop)
	if spec.is_empty() or (spec.get("family","cucumber") == "tomato") != (area == 2) or not I.take(state,I.find(state,"seeds",crop),1):
		return false
	var rate := 0.8 if state.event.id == "sun" else 1.0
	if state.get("greenhouse",false): rate *= 0.85
	if spec.get("trait","") == "sun" and state.event.id == "sun": rate *= 0.83
	var duration := maxi(1, roundi(float(spec.seconds) * rate))
	plot[index] = {"crop":crop,"start":now,"end":Buffs.duration_end(now,duration,Buffs.deadline(state,"growth")),"watered":false,"fertile":false}
	if state.irrigation:
		water(state,index,now,area)
	var pending: Array = state.get("auto_pending",[]) if area == 1 else []
	for entry: Variant in pending.duplicate():
		if int(entry) == index: pending.erase(entry)
	if area == 1: Secrets.planted(state,now)
	if spec.has("family"): state.xp = int(state.xp)+2
	return true

static func water(state: Dictionary, index: int, now: int, area := 1) -> bool:
	var plot := beds(state,area)
	if index < 0 or index >= plot.size(): return false
	var bed: Dictionary = plot[index]
	if bed.is_empty() or bed.watered or now >= int(bed.end):
		return false
	bed.watered = true
	var boost_end := Buffs.deadline(state,"growth")
	bed.end = Buffs.duration_end(now,Buffs.remaining(now,int(bed.end),boost_end)*0.65,boost_end)
	return true

static func fertilize(state: Dictionary, index: int, now: int, catalog: RefCounted = null, area := 1) -> bool:
	var plot := beds(state,area)
	if index < 0 or index >= plot.size(): return false
	var bed: Dictionary = plot[index]
	if bed.is_empty() or bed.fertile or now >= int(bed.end):
		return false
	if not I.take(state, I.find(state, "supplies", "fertilizer"), 1):
		return false
	bed.fertile = true
	if catalog != null:
		Buffs.activate(state,catalog,"yield","fertilizer",now)
	return true

static func harvest(state: Dictionary, catalog: RefCounted, rng: RandomNumberGenerator, index: int, now: int, area := 1) -> bool:
	var plot := beds(state,area)
	if index < 0 or index >= plot.size(): return false
	var bed: Dictionary = plot[index]
	if bed.is_empty() or now < int(bed.end):
		return false
	var crop: String = bed.crop
	var spec: Dictionary = catalog.row("crops", crop)
	var quality := mini(100, 52 + int(bed.watered)*18 + int(bed.fertile)*12 + int(state.soil)*5)
	var qty := int(spec.yield) + int(bed.fertile)
	var habit: String = spec.get("trait","")
	if habit == "wet" and bed.watered: quality += 8
	if (habit == "fertile" and bed.fertile) or (habit == "dry" and not bed.watered): qty += 1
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
		var variants: Array = spec.get("mutation_pool",["starlit","echo"] if crop == "purple" else ["giant","golden","ghost"])
		mutation = variants[rng.randi_range(0, variants.size()-1)]
	var variant: Dictionary = catalog.row("mutations",mutation)
	qty += mini(int(variant.get("yield_bonus",0)),int(state.capacity)-I.count(state)-qty)
	quality = mini(100,quality+int(variant.get("quality_bonus",0)))
	I.add(state, "crops", crop, qty, quality, mutation)
	if not mutation.is_empty():
		if not state.discoveries.has("mutations/" + mutation):
			state.discoveries["mutations/" + mutation] = now
			Buffs.activate(state,catalog,"luck","discovery",now)
		for lot: Dictionary in state.stock:
			if lot.mutation == mutation:
				lot.locked = true
	plot[index] = {}
	Secrets.harvest(state,bed,qty,mutation,now)
	if area == 1 and state.get("planter",false) and not str(state.get("auto_seed","")).is_empty():
		state.auto_pending.append(index)
		plant(state,catalog,index,state.auto_seed,now)
	state.xp = int(state.xp) + 12
	if not state.discoveries.has("crops/" + crop):
		state.discoveries["crops/" + crop] = now
		if crop != "garden":
			Buffs.activate(state,catalog,"premium","discovery",now)
	return true


static func uproot(state: Dictionary,index: int,area: int,save_seed: bool) -> bool:
	var plot := beds(state,area)
	if index < 0 or index >= plot.size(): return false
	var bed: Dictionary = plot[index]
	if bed.is_empty(): return false
	if save_seed and not I.add(state,"seeds",bed.crop,1): return false
	plot[index] = {}
	return true
