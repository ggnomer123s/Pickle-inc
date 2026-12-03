extends RefCounted
signal changed

const Secrets = preload("res://scripts/core/secrets.gd")
const Buffs = preload("res://scripts/core/buffs.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const I = preload("res://scripts/core/inventory.gd")
const Farm = preload("res://scripts/farming/farm.gd")
const Kitchen = preload("res://scripts/pickling/pickling.gd")
const Market = preload("res://scripts/market/market.gd")
const Save = preload("res://scripts/saving/save.gd")
const XP_PER_LEVEL := 60

var catalog := Catalog.new()
var save := Save.new()
var rng := RandomNumberGenerator.new()
var state: Dictionary
var now: int
var report: Dictionary
var clock_override := -1
var save_failed := false
var offline_buffs_changed := false
var wall_anchor := 0
var monotonic_anchor := 0

func _init(path := "user://pickle.json", test_time := -1, seed_value := -1) -> void:
	save.path = path
	clock_override = test_time
	wall_anchor = int(Time.get_unix_time_from_system())
	monotonic_anchor = Time.get_ticks_msec()
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	now = read_time()
	state = new_state()
	var loaded := save.load_game()
	if not loaded.is_empty():
		# Defaults supply fields introduced after v1.
		state.merge(loaded,true)
		if not loaded.has("tutorial") and int(state.xp) > 0:
			state.tutorial = 6
		state.version = Save.VERSION
		var defaults: Dictionary = new_state().settings
		defaults.merge(state.settings,true)
		state.settings = defaults
		now = maxi(now,int(state.saved))
		if clock_override < 0:
			wall_anchor = now
		for bed: Dictionary in state.beds:
			if not bed.is_empty() and not bed.has("fertile"):
				bed.fertile = false
		report = advance(now, int(state.saved))
	else:
		I.add(state,"seeds","garden",10)
		for ingredient: String in ["water","salt","garlic","dill"]:
			I.add(state,"ingredients",ingredient,4)
			state.discoveries["ingredients/" + ingredient] = now

func new_state() -> Dictionary:
	return {"version":Save.VERSION,"saved":now,"coins":150,"xp":0,"reputation":0,"capacity":75,"beds":[{},{},{},{}],"soil":0,"irrigation":false,"serial":1,"stock":[],"vessels":["jar"],"batches":[],"buyer":{},"sales":{},"listings":[],"next_buyer":0,"event":{"id":"","end":0},"next_event":now+180,"discoveries":{"recipes/classic":now},"buffs":{},"tutorial":0,"milestones":{},"story":0,"diamonds":0,"lantern_taps":0,"plant_seed":"garden","planter":false,"auto_seed":"","auto_pending":[],"greenhouse":false,"setting_traces":{},"settings":{"english":false,"dark":false,"motion":true,"sound":true,"haptics":true,"purple":false,"master":0.8,"music":0.45,"effects":0.75,"ambience":0.5,"interface":0.65}}

func read_time() -> int:
	return clock_override if clock_override >= 0 else wall_anchor + maxi(0, (Time.get_ticks_msec() - monotonic_anchor)/1000)

func level() -> int:
	return 1 + int(state.xp)/XP_PER_LEVEL

func persist() -> bool:
	state.saved = now
	save_failed = not save.write(state)
	return not save_failed

func commit() -> void:
	Secrets.milestones(state,level(),now)
	var reward_level := int(state.milestones.get("level",1))
	if level() > reward_level:
		state.milestones.level = level()
		Buffs.activate(state,catalog,"growth","level",now)
	var trade_count := 0
	for buys: Variant in state.sales.values():
		trade_count += int(buys)
	if trade_count >= 5 and not state.milestones.has("five_sales"):
		state.milestones.five_sales = now
		Buffs.activate(state,catalog,"market","achievement",now)
	if int(state.sales.get("chef",0)) > int(state.milestones.get("chef_orders",0)):
		state.milestones.chef_orders = state.sales.chef
		Buffs.activate(state,catalog,"patience","order",now)
	persist()
	changed.emit()

func advance(target: int, since := -1) -> Dictionary:
	now = maxi(now,target)
	offline_buffs_changed = Buffs.expire(state,now)
	if auto_replant():
		offline_buffs_changed = true
	var result := {"crops":0,"pickles":0,"sold":0,"coins":0}
	if since >= 0:
		for bed: Dictionary in state.beds:
			if not bed.is_empty() and int(bed.end) > since and int(bed.end) <= now:
				result.crops += int(catalog.row("crops",bed.crop).yield) + int(bed.fertile)
		for batch: Dictionary in state.batches:
			if int(batch.end) > since and int(batch.end) <= now:
				result.pickles += int(batch.qty)
	for index: int in range(state.listings.size()-1,-1,-1):
		var offer: Dictionary = state.listings[index]
		if int(offer.end) > 0 and int(offer.end) <= now:
			result.sold += int(offer.lot.qty)
			result.coins += int(offer.price)
			state.coins = int(state.coins) + int(offer.price)
			state.xp = int(state.xp) + 12
			state.listings.remove_at(index)
	if not state.buyer.is_empty() and int(state.buyer.end) <= now:
		state.buyer = {}
	if int(state.event.end) <= now:
		state.event = {"id":"","end":0}
	if now >= int(state.next_event):
		var ids: Array = ["sun","festival","sale","mutation"]
		if Secrets.story(state) >= 4: ids.append("moon")
		var id: String = ids[rng.randi_range(0,ids.size()-1)]
		start_event(id)
	return result

func start_event(id: String) -> void:
	state.event = {"id":id,"end":now+int(catalog.row("events",id).seconds)}
	state.next_event = int(state.event.end)+rng.randi_range(180,320)
	if id == "mutation":
		Buffs.activate(state,catalog,"mutation","event",now)
	if not state.discoveries.has("events/" + id):
		state.discoveries["events/" + id] = now

func price(kind: String, id: String) -> int:
	var base := base_price(kind,id)
	return maxi(1,roundi(base*0.8)) if base > 0 and Buffs.active(state,"discount",now) else base

func buy_buff(id: String) -> bool:
	var cost := price("buffs",id)
	if cost < 1 or int(state.coins) < cost or not Buffs.activate(state,catalog,id,"shop",now):
		return false
	state.coins = int(state.coins)-cost
	return true

func tutorial_action(action: int) -> void:
	if int(state.tutorial) == action:
		state.tutorial = action+1

func base_price(kind: String, id: String) -> int:
	match kind:
		"buffs": return int(catalog.row("buffs",id).get("price",-1))
		"seeds": return int(catalog.row("crops",id).seed)
		"ingredients": return maxi(1,roundi(float(catalog.row("ingredients",id).price)*(0.75 if state.event.id == "sale" else 1.0)))
		"supplies": return 9
		"vessels": return int(catalog.row("vessels",id).cost)
		"bed": return 55+(state.beds.size()-4)*20
		"storage": return 65+(int(state.capacity)-75)*2
		"soil": return 70+int(state.soil)*35
		"irrigation": return 115
		"greenhouse": return 460
		"planter": return 650
	return -1

func buy(kind: String, id := "", qty := 1) -> bool:
	var price_each: int
	match kind:
		"seeds":
			var crop: Dictionary = catalog.row("crops",id)
			if crop.is_empty() or int(crop.level) > level() or not available(kind,id): return false
		"ingredients":
			if catalog.row(kind,id).is_empty() or not available(kind,id): return false
		"supplies":
			if id != "fertilizer": return false
		"vessels":
			var spec: Dictionary = catalog.row(kind,id)
			if spec.is_empty() or state.vessels.has(id) or int(spec.level) > level(): return false
		"bed":
			if state.beds.size() >= 12: return false
		"soil":
			if int(state.soil) >= 5: return false
		"irrigation":
			if state.irrigation or level() < 3: return false
		"planter":
			if state.planter or level() < 6: return false
		"greenhouse":
			if state.greenhouse or level() < 4: return false
		"storage": pass
		_: return false
	price_each = price(kind,id)
	if qty < 1 or qty > 100 or int(state.coins) < price_each*qty or (qty != 1 and kind not in ["seeds","ingredients","supplies"]):
		return false
	match kind:
		"seeds","ingredients","supplies":
			if not I.add(state,kind,id,qty): return false
			if kind == "ingredients" and not state.discoveries.has("ingredients/" + id):
				state.discoveries["ingredients/" + id] = now
		"vessels": state.vessels.append(id)
		"bed": state.beds.append({})
		"storage": state.capacity = int(state.capacity)+25
		"soil": state.soil = int(state.soil)+1
		"irrigation": state.irrigation = true
		"greenhouse": state.greenhouse = true
		"planter": state.planter = true
	state.coins = int(state.coins)-price_each*qty
	return true

func available(kind: String, id: String) -> bool:
	return Secrets.story(state) >= 4 if kind == "seeds" and id == "purple" else Secrets.story(state) >= 3 if kind == "ingredients" and id == "moon_salt" else true

func auto_replant() -> bool:
	if not state.planter or str(state.auto_seed).is_empty():
		return false
	var planted := false
	for index: Variant in state.auto_pending.duplicate():
		if Farm.plant(state,catalog,int(index),state.auto_seed,now):
			planted = true
	return planted
