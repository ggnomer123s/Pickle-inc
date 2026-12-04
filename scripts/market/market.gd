extends RefCounted

const World = preload("res://scripts/world/world.gd")
const Secrets = preload("res://scripts/core/secrets.gd")
const Buffs = preload("res://scripts/core/buffs.gd")
const I = preload("res://scripts/core/inventory.gd")
const MAX_PRICE := 1000000

static func value(state: Dictionary, catalog: RefCounted, lot: Dictionary, now := -1) -> int:
	var crop: String = lot.crop if lot.kind == "recipes" else lot.id
	var base := float(catalog.row("crops", crop).get("value", 1))
	if lot.kind == "recipes":
		var product: Dictionary=catalog.row("recipes",lot.id)
		var multiplier:=float(product.factor)
		if not product.get("secret",false) and not catalog.row("crops",crop).get("secret",false) and lot.mutation=="" and multiplier>2.15:
			multiplier=2.15+(multiplier-2.15)*0.80
		base*=multiplier
	base *= 0.5 + float(lot.quality)/100.0
	base *= float(catalog.row("mutations", lot.mutation).get("factor", 1.0))
	if state.event.id == "festival":
		base *= 1.25
	if state.event.id == "tomato_fair" and World.crop_family(catalog,crop)=="tomato": base *= 1.19
	var moment := int(state.get("saved",0)) if now < 0 else now
	if Buffs.active(state,"market",moment):
		base *= 1.25
	if lot.kind == "crops" and Buffs.active(state,"premium",moment):
		base *= 1.25
	return maxi(1, roundi(base))

static func find_buyer(state: Dictionary, catalog: RefCounted, lot: Dictionary, qty: int, level: int, rng: RandomNumberGenerator, now: int) -> bool:
	if lot.is_empty() or lot.kind not in ["crops","recipes"] or lot.locked or qty < 1 or qty > int(lot.qty) or not state.buyer.is_empty() or now < int(state.next_buyer):
		return false
	var id := "neighbor"
	if level >= 3 and not lot.mutation.is_empty() and rng.randf() < (0.55 if Buffs.active(state,"luck",now) else 0.28):
		id = "collector"
	elif level >= 2 and lot.kind == "recipes" and int(lot.quality) >= 60 and rng.randf() < 0.65:
		id = "chef"
	var crop: String = lot.crop if lot.kind == "recipes" else lot.id
	if crop == "purple" and Secrets.story(state) >= 4:
		id = "violet"
	elif lot.kind == "recipes" and lot.id == "whisper":
		id = "archivist"
	if World.crop_family(catalog,crop)=="tomato":
		id = "sauce_chef" if lot.kind=="recipes" else "baker"
	Secrets.visitor(state,id,now)
	var spec: Dictionary = catalog.row("buyers", id)
	if Buffs.active(state,"bulk",now) and rng.randf() < 0.70:
		qty = mini(int(lot.qty),qty+1)
	var trust:=minf(0.10,float(state.sales.get(id,0))*0.012)
	var fair := value(state, catalog, lot, now) * qty
	state.buyer = {"type":id,"uid":lot.uid,"qty":qty,"offer":maxi(1,roundi(fair*0.85)),"max":roundi(fair*(float(spec.factor)+minf(0.22,float(state.reputation)*0.006)+trust)),"family":World.crop_family(catalog,crop),"product":lot.id,"patience":int(spec.patience)+(2 if Buffs.active(state,"patience",now) else 0),"end":now+120,"counter":false}
	if not state.discoveries.has("buyers/" + id):
		state.discoveries["buyers/" + id] = now
	return true

static func sell(state: Dictionary, now: int) -> bool:
	var buyer: Dictionary = state.buyer
	if buyer.is_empty() or int(buyer.end) <= now:
		return false
	var lot := I.get_lot(state,int(buyer.uid))
	if lot.is_empty() or lot.locked or not I.take(state,lot,int(buyer.qty)):
		return false
	state.coins = int(state.coins) + int(buyer.offer)
	state.reputation = int(state.reputation) + (2 if int(lot.quality) >= 80 else 1)
	state.xp = int(state.xp) + 20
	var buyer_type: String = buyer.type
	state.sales[buyer_type] = int(state.sales.get(buyer_type,0)) + 1
	Secrets.sale(state,buyer_type,now)
	if buyer.get("family","cucumber")=="tomato" and lot.kind=="recipes":
		state.tomato_sales = int(state.get("tomato_sales",0))+1
	var history: Array = state.get("trade_history",[])
	history.append({"item":lot.id,"buyer":buyer_type,"qty":int(buyer.qty),"coins":int(buyer.offer),"time":now})
	if history.size()>80: history.pop_front()
	state.buyer = {}
	return true

static func haggle(state: Dictionary, ask: int, now: int) -> bool:
	var buyer: Dictionary = state.buyer
	if buyer.is_empty() or int(buyer.end) <= now or ask < 1 or ask > MAX_PRICE:
		return false
	if ask <= int(buyer.max):
		buyer.offer = ask
		return sell(state, now)
	buyer.patience = int(buyer.patience)-1
	if int(buyer.patience) <= 0:
		state.buyer = {}
		state.next_buyer = now + 5
	else:
		buyer.offer = mini(int(buyer.max), int(buyer.offer) + maxi(1, (int(buyer.max) - int(buyer.offer))/2))
		buyer.counter = true
		Secrets.record(state,"counter",now)
	return true

static func list_goods(state: Dictionary, catalog: RefCounted, lot: Dictionary, qty: int, price: int, now: int) -> bool:
	if lot.is_empty() or lot.kind not in ["crops","recipes"] or lot.locked or price < 1 or price > MAX_PRICE:
		return false
	if not state.buyer.is_empty() and int(state.buyer.uid) == int(lot.uid):
		return false
	if not I.take(state,lot,qty):
		return false
	var reserved := lot.duplicate()
	reserved.qty = qty
	var fair := value(state,catalog,reserved,now)*qty
	state.listings.append({"lot":reserved,"price":price,"fair":fair,"end":listing_end(price,fair,now)})
	return true

static func listing_end(price: int, fair: int, now: int) -> int:
	return now + clampi(roundi(45.0 * pow(float(price)/fair, 2.0)), 15, 7200) if price <= fair * 3 else 0

static func cancel_listing(state: Dictionary, index: int) -> bool:
	var lot: Dictionary = state.listings[index].lot
	if not I.add(state,lot.kind,lot.id,int(lot.qty),int(lot.quality),lot.mutation,lot.crop):
		return false
	state.listings.remove_at(index)
	return true
