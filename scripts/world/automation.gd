extends RefCounted

const MAX_STEPS := 220
const MAX_OFFLINE := 28800
const INTERVAL := 45

static func profile(game: RefCounted,area: int) -> Dictionary:
	var key := str(area)
	if not game.state.automation.has(key):
		game.state.automation[key] = {"enabled":false,"seed":"tomato_river_trail" if area==2 else "garden",
			"plant":true,"water":true,"fertilize":false,"harvest":true,"replant":true,"buy":false,"brew":false,"collect":true,"sell":false,"orders":false,
			"budget":20,"seed_reserve":2,"fertilizer_reserve":1,"fertilizer_limit":2,"min_quality":65,"min_price":12,"pause_full":true,"status":"idle","tracked":{}}
	return game.state.automation[key]

static func run(game: RefCounted,from: int,to: int) -> Dictionary:
	var report := {"ticks":0,"harvests":0,"batches":0,"sales":0}
	if game.level()<6 or game.state.automation.is_empty(): return report
	var cursor := maxi(maxi(from,to-MAX_OFFLINE),int(game.state.automation_at))
	var old_now: int = game.now
	if int(game.state.automation_at)<=0 and from==to: cursor=to-INTERVAL
	for step: int in range(MAX_STEPS):
		cursor += INTERVAL
		if cursor>to: break
		game.now = cursor
		if int(game.state.event.end)<=cursor: game.state.event={"id":"","end":0}
		report.ticks += 1
		for area: int in range(1,int(game.state.chapter)+1):
			var rules := profile(game,area)
			if not rules.enabled: continue
			tick(game,area,rules,report)
	game.state.automation_at = to if report.ticks>=MAX_STEPS else maxi(int(game.state.automation_at),cursor-INTERVAL)
	game.now = old_now
	return report

static func tick(game: RefCounted,area: int,rules: Dictionary,report: Dictionary) -> void:
	var state: Dictionary = game.state
	var seeds: String = rules.seed
	var day: int = game.now/86400
	if int(rules.get("day",-1))!=day:
		rules.day=day
		rules.spent=0
	var remaining_budget := maxi(0,int(rules.budget)-int(rules.spent))
	rules.status = "running"
	if rules.pause_full and game.I.count(state)>=int(state.capacity):
		rules.status="full"
		return
	if not game.available("seeds",seeds) or int(game.catalog.row("crops",seeds).get("level",999))>game.level():
		rules.status="locked"
		return
	var plot: Array = game.Farm.beds(state,area)
	var fertilizer_used := 0
	if rules.harvest:
		for index: int in range(plot.size()):
			if game.Farm.harvest(state,game.catalog,game.rng,index,game.now,area):
				report.harvests+=1
				rules.tracked[str(index)] = true
	for index: int in range(plot.size()):
		var bed: Dictionary = plot[index]
		if bed.is_empty() and rules.plant and (rules.replant or not rules.tracked.has(str(index))):
			var stock: Dictionary = game.I.find(state,"seeds",seeds)
			if int(stock.get("qty",0))<=int(rules.seed_reserve) and rules.buy and game.price("seeds",seeds)<=remaining_budget:
				var cost: int = game.price("seeds",seeds)
				if game.buy("seeds",seeds):
					rules.spent+=cost
					remaining_budget-=cost
					stock=game.I.find(state,"seeds",seeds)
			if int(stock.get("qty",0))>int(rules.seed_reserve):
				game.Farm.plant(state,game.catalog,index,seeds,game.now,area)
			else:
				rules.status="seeds"
		if rules.water: game.Farm.water(state,index,game.now,area)
		if rules.fertilize and fertilizer_used<int(rules.fertilizer_limit):
			var supply: Dictionary = game.I.find(state,"supplies","fertilizer")
			if not plot[index].is_empty() and not plot[index].fertile and int(plot[index].end)>game.now and int(supply.get("qty",0))<=int(rules.fertilizer_reserve) and rules.buy and game.price("supplies","fertilizer")<=remaining_budget:
				var cost: int = game.price("supplies","fertilizer")
				if game.buy("supplies","fertilizer"):
					rules.spent+=cost
					remaining_budget-=cost
					supply=game.I.find(state,"supplies","fertilizer")
			if int(supply.get("qty",0))>int(rules.fertilizer_reserve):
				if game.Farm.fertilize(state,index,game.now,game.catalog,area): fertilizer_used+=1
	for index: int in range(state.batches.size()-1,-1,-1):
		if not rules.collect: break
		if (game.World.crop_family(game.catalog,state.batches[index].crop)=="tomato")!=(area==2): continue
		if game.Kitchen.collect(state,index,game.now,game.catalog): report.batches+=1
	if rules.brew:
		var recipe_id: String = rules.get("recipe","classic" if area==1 else "tomato_plain_brine")
		var mix: Array = game.catalog.row("recipes",recipe_id).get("mix",[])
		if mix.is_empty(): mix=["water","salt"]
		var safe := true
		for ingredient: String in mix:
			if game.catalog.row("ingredients",ingredient).get("secret",false): safe=false
		for ingredient: String in mix:
			if not safe or not rules.buy or not game.I.find(state,"ingredients",ingredient).is_empty(): continue
			var cost: int = game.price("ingredients",ingredient)
			if cost<=remaining_budget and game.buy("ingredients",ingredient):
				remaining_budget-=cost
				rules.spent+=cost
		if safe:
			for lot: Dictionary in state.stock:
				var tomato: bool = game.World.crop_family(game.catalog,lot.id)=="tomato"
				if lot.kind=="crops" and tomato==(area==2) and not lot.locked and lot.mutation=="" and not game.catalog.row("crops",lot.id).get("secret",false):
					if game.Kitchen.start(state,game.catalog,int(lot.uid),mini(3,int(lot.qty)),mix,"jar",false,game.now): break
	if rules.sell:
		for lot: Dictionary in state.stock.duplicate():
			if lot.kind!="recipes" or lot.locked or lot.mutation!="" or int(lot.quality)<int(rules.min_quality): continue
			if (game.World.crop_family(game.catalog,lot.crop)=="tomato")!=(area==2): continue
			if game.catalog.row("recipes",lot.id).get("secret",false) or game.catalog.row("crops",lot.crop).get("secret",false): continue
			var fair: int = game.Market.value(state,game.catalog,lot,game.now)
			var ask := maxi(1,roundi(fair*0.83))
			if ask>=int(rules.min_price) and game.Market.list_goods(state,game.catalog,lot,1,ask,game.now):
				report.sales+=1
				break
	if rules.orders and area==2: game.World.mixed_order(game)
