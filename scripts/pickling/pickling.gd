extends RefCounted

const Secrets = preload("res://scripts/core/secrets.gd")
const Buffs = preload("res://scripts/core/buffs.gd")
const I = preload("res://scripts/core/inventory.gd")

const World = preload("res://scripts/world/world.gd")

static func recipe(catalog: RefCounted,mix: Array,crop: String,method := "brine") -> String:
	var canonical := mix.duplicate()
	canonical.sort()
	var family := World.crop_family(catalog,crop)
	for key: String in catalog.group("recipes"):
		var row: Dictionary = catalog.row("recipes",key)
		if key=="wild" or row.get("family","cucumber")!=family or row.get("method","brine")!=method or row.get("crop",crop)!=crop:
			continue
		var required: Array = row.mix.duplicate()
		required.sort()
		if required==canonical: return key
	return "wild" if family=="cucumber" else "tomato_plain_"+method

static func start(state: Dictionary,catalog: RefCounted,uid: int,qty: int,mix: Array,vessel: String,slow: bool,now: int,slot_id := 0,technique := "brine_base") -> bool:
	var chosen: Dictionary
	var active := {}
	for batch: Dictionary in state.batches: active[int(batch.get("slot",0))] = true
	for slot: Dictionary in state.get("equipment",[]):
		if slot.kind==vessel and (slot_id==0 or int(slot.id)==slot_id) and not active.has(int(slot.id)):
			chosen = slot
			break
	if chosen.is_empty(): return false
	var spec: Dictionary = catalog.row("vessels",vessel)
	var process: Dictionary = catalog.row("techniques",technique)
	if spec.is_empty() or process.is_empty() or World.level(int(state.xp))<int(process.level) or int(state.chapter)<int(process.chapter): return false
	var method: String = process.method
	var specialization: String = spec.get("method","")
	if not specialization.is_empty() and specialization!=method: return false
	var lot := I.get_lot(state,uid)
	var upgrades := int(chosen.level)-1
	if lot.is_empty() or lot.kind!="crops" or lot.locked or qty<1 or qty>int(spec.capacity)+upgrades or qty>int(lot.qty): return false
	if not state.buyer.is_empty() and int(state.buyer.uid)==uid and int(lot.qty)-qty<int(state.buyer.qty): return false
	if not mix.has("water"): return false
	var ingredients: Array[Dictionary] = []
	for id: String in mix:
		var ingredient := I.find(state,"ingredients",id)
		if ingredient.is_empty() or ingredients.has(ingredient): return false
		ingredients.append(ingredient)
	var id := recipe(catalog,mix,lot.id,method)
	var result: Dictionary = catalog.row("recipes",id)
	var companion: Dictionary
	if result.has("companion"):
		for candidate: Dictionary in state.stock:
			if candidate.kind=="crops" and not candidate.locked and World.crop_family(catalog,candidate.id)==result.companion:
				if not state.buyer.is_empty() and int(state.buyer.uid)==int(candidate.uid) and int(candidate.qty)<=int(state.buyer.qty): continue
				companion=candidate
				break
		if companion.is_empty(): return false
	var quality := clampi(int(lot.quality)+int(result.get("bonus",0))+int(spec.bonus)+(8 if slow else -5)+int(process.bonus)+upgrades*2,0,100)
	if Buffs.active(state,"quality",now): quality=mini(100,quality+15)
	var work := float(spec.seconds)*(2 if slow else 1)*float(process.speed)/(1.0+upgrades*0.055)
	var end := Buffs.duration_end(now,work,Buffs.deadline(state,"brine"))
	var batch_id := int(state.get("minigame_serial",1))
	state.minigame_serial = batch_id+1
	state.batches.append({"id":id,"crop":lot.id,"mutation":lot.mutation,"qty":qty,"quality":quality,"start":now,"end":end,"vessel":vessel,
		"slot":int(chosen.id),"technique":technique,"batch_id":batch_id,"mini_reward":false})
	I.take(state,lot,qty)
	if not companion.is_empty(): I.take(state,companion,1)
	for item: Dictionary in ingredients: I.take(state,item,1)
	var key := "techniques/"+technique
	if not state.discoveries.has(key): state.discoveries[key]=now
	return true

static func collect_ready(state: Dictionary,catalog: RefCounted,now: int) -> int:
	var collected := 0
	for index: int in range(state.batches.size()-1,-1,-1):
		if collect(state,index,now,catalog): collected+=1
	return collected

static func collect(state: Dictionary, index: int, now: int, catalog: RefCounted = null) -> bool:
	if index<0 or index>=state.batches.size(): return false
	var batch: Dictionary = state.batches[index]
	if int(batch.end) > now or not I.add(state, "recipes", batch.id, int(batch.qty), int(batch.quality), batch.mutation, batch.crop):
		return false
	state.batches.remove_at(index)
	state.production_total=int(state.get("production_total",0))+int(batch.qty)
	Secrets.batch(state,batch.id,int(batch.quality),now)
	var key: String = "recipes/" + batch.id
	if not state.discoveries.has(key):
		state.discoveries[key] = now
		if catalog != null and batch.id != "wild":
			Buffs.activate(state,catalog,"quality","discovery",now)
	state.xp = int(state.xp) + 18
	return true
