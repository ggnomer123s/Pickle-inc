extends SceneTree

const Game=preload("res://scripts/core/game.gd")
const Main=preload("res://scenes/main.tscn")
const Arcade=preload("res://scripts/world/minigames.gd")
const Overrides=preload("res://scripts/core/overrides.gd")
var path := "user://beyond-test-%d.json" % OS.get_process_id()
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(value: bool,message: String) -> void:
	checks+=1
	if not value:
		failures+=1
		printerr("FAIL: "+message)

func run() -> void:
	catalog()
	chapters_and_cooking()
	dig_and_tools()
	shopping()
	offline()
	backup()
	arcade()
	stress()
	await layout()
	for suffix: String in ["",".bak",".before-restore",".picklebackup",".broken",".progress",".progress.bak"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Beyond the Garden: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)

func fresh(at:=10000) -> RefCounted:
	return Game.new(path+".progress",at,17)

func catalog() -> void:
	var g:=fresh()
	var cucumbers:=0
	var tomatoes:=0
	var invalid: Array[String]=[]
	for id: String in g.catalog.group("crops"):
		var spec: Dictionary=g.catalog.row("crops",id)
		if spec.get("family","cucumber")=="tomato": tomatoes+=1
		else: cucumbers+=1
		if int(spec.seconds)<1 or int(spec.yield)<1 or int(spec.seed)<1 or int(spec.level)>g.World.MAX_LEVEL:
			invalid.append(id)
		for mutation: String in spec.get("mutation_pool",[]):
			if g.catalog.row("mutations",mutation).is_empty(): invalid.append(id+" "+mutation)
	for id: String in g.catalog.group("recipes"):
		var spec: Dictionary=g.catalog.row("recipes",id)
		for ingredient: String in spec.mix:
			if g.catalog.row("ingredients",ingredient).is_empty(): invalid.append(id+" "+ingredient)
		if spec.has("crop") and g.catalog.row("crops",spec.crop).is_empty(): invalid.append(id+" crop")
	check(invalid.is_empty(),"Cross-references and crop data valid: "+str(invalid))
	check(cucumbers==150 and tomatoes==100,"Catalog contains 150 cucumber and 100 tomato varieties")
	check(g.catalog.group("recipes").size()>=150 and g.catalog.group("mutations").size()>=50,"Mutation and recipe minima")
	check(g.catalog.group("techniques").size()==30 and g.catalog.group("vessels").size()>=15,"Techniques and vessels minima")
	check(g.catalog.group("themes").size()==25 and g.catalog.group("secrets").size()>=74 and Arcade.TITLES.size()==12,"Themes, new secrets and diverse arcade rules")
	for level: int in [1,9,10,11,50,100,200,250]:
		check(Game.World.level(Game.World.threshold(level))==level,"Level threshold %s" % level)

func chapters_and_cooking() -> void:
	var g:=fresh()
	var s: Dictionary=g.state
	check(not g.buy("seeds","tomato_river_trail"),"Tomato seeds behind campaign")
	check(not g.World.quest_claim(g),"Cannot claim unfinished campaign goal")
	s.production_total=3
	check(g.World.quest_claim(g),"First story letter")
	s.xp=g.World.threshold(8)
	s.reputation=6
	s.beds.append_array([{},{}])
	s.discoveries["recipes/garlic"]=g.now
	s.discoveries["recipes/forest"]=g.now
	check(g.World.quest_claim(g) and g.World.quest_claim(g) and s.chapter==2,"Campaign grants second farm and starter seeds")
	check(s.beds.size()==6 and s.tomato_beds.size()==4 and s.reputation==6,"Second farm preserves old holdings")
	check(not g.Farm.plant(s,g.catalog,0,"tomato_river_trail",g.now,1),"Tomato cannot be planted on cucumber farm")
	check(g.Farm.plant(s,g.catalog,0,"tomato_river_trail",g.now,2),"Plant second farm")
	check(g.Farm.water(s,0,g.now,2) and s.beds[0].is_empty(),"Second farm watering selects correct bed")
	g.advance(10400)
	check(g.Farm.harvest(s,g.catalog,g.rng,0,g.now,2),"Harvest second farm")
	var crop: Dictionary=g.I.find(s,"crops","tomato_river_trail")
	check(not crop.is_empty() and int(crop.quality)>=78,"Watering trait applies to active crop")
	check(g.Kitchen.start(s,g.catalog,int(crop.uid),1,["water","salt"],"jar",false,g.now,1,"sauce_base"),"Tomato sauce production starts")
	check(g.Kitchen.start(s,g.catalog,int(crop.uid),1,["water","salt"],"jar",false,g.now,1,"sauce_base")==false,"Occupied vessel stays reserved")
	s.coins=500
	check(g.buy("vessels","mini",2) and s.equipment.size()==3,"Own multiple units of one vessel")
	var other:=int(s.equipment[1].id)
	check(g.upgrade_equipment([other,other]) and int(s.equipment[1].level)==2,"Duplicate upgrade ID charged once")
	check(g.Kitchen.start(s,g.catalog,int(crop.uid),1,["water","salt"],"mini",false,g.now,other,"dry_base"),"Drying can run concurrently")
	g.advance(10500)
	check(g.Kitchen.collect_ready(s,g.catalog,g.now)==2,"Collect ready vessels in one action")
	var product: Dictionary=g.I.find(s,"recipes","tomato_plain_sauce")
	check(g.Market.find_buyer(s,g.catalog,product,1,g.level(),g.rng,g.now) and s.buyer.type=="sauce_chef","Tomato products attract chapter buyer")
	check(g.Market.sell(s,g.now) and int(s.tomato_sales)==1 and not s.trade_history.is_empty(),"Tomato trade advances story and records history")
	check(g.World.quest_claim(g),"Second chapter own quest")
	g.I.add(s,"recipes","classic",2,80,"","garden")
	g.I.add(s,"recipes","tomato_plain_sauce",2,80,"","tomato_river_trail")
	check(g.World.mixed_order(g) and not g.World.mixed_order(g),"Mixed order consumes both stocks and applies cooldown")

func dig_and_tools() -> void:
	var g:=fresh()
	var s: Dictionary=g.state
	s.xp=g.World.threshold(12)
	s.coins=3000
	check(g.World.buy_tool(g,"basic"),"Buy basic spade")
	check(g.Farm.plant(s,g.catalog,0,"garden",g.now),"Plant before uprooting")
	var before: int=g.I.find(s,"seeds","garden").qty
	check(g.Farm.uproot(s,0,1,false) and int(g.I.find(s,"seeds","garden").qty)==before,"Ordinary spade does not return seed")
	check(g.World.buy_tool(g,"silk") and g.Farm.plant(s,g.catalog,0,"garden",g.now),"Buy silk spade")
	s.capacity=g.I.count(s)
	check(not g.Farm.uproot(s,0,1,true) and not s.beds[0].is_empty(),"Full storage never destroys silk seed or plant")
	s.capacity=75
	check(g.Farm.uproot(s,0,1,true) and int(g.I.find(s,"seeds","garden").qty)==before,"Silk returns exactly one seed")
	check(not g.Farm.uproot(s,0,1,true),"Uprooting same tile twice is rejected")
	var reward: String=g.World.dig_tile(g,0,0)
	check(not reward.is_empty() and g.World.dig_tile(g,0,0).is_empty(),"Dig tile claimed once")
	check(g.World.expand_dig(g) and int(s.dig.zone)==1,"Expand dig plot")
	check(g.persist(),"Persist dig map")
	var reloaded:=fresh(12000)
	check(reloaded.World.dig_tile(reloaded,0,0).is_empty() and reloaded.state.dig.tiles["0/0"]==reward,"Tile result survives reload")
	for suffix: String in [".progress",".progress.bak"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))

func shopping() -> void:
	var g:=fresh()
	var s: Dictionary=g.state
	s.coins=1000
	var cart := [{"kind":"bed","id":"","qty":1},{"kind":"bed","id":"","qty":1},{"kind":"seeds","id":"garden","qty":10}]
	check(g.cart_total(cart)==180,"Cart sums increasing upgrades and stack purchase")
	check(g.purchase_cart(cart) and s.beds.size()==6 and int(s.coins)==820,"Cart debits exact total and delivers atomically")
	var invalid := [{"kind":"seeds","id":"garden","qty":2},{"kind":"seeds","id":"tomato_river_trail","qty":5}]
	var before := int(s.coins)
	check(not g.purchase_cart(invalid) and int(s.coins)==before,"Invalid cart is rolled back")
	var starting := int(s.coins)
	for index: int in range(8):
		var supply: Dictionary=g.I.find(s,"seeds","garden")
		if int(supply.get("qty",0))<1: g.buy("seeds","garden",1)
		g.Farm.plant(s,g.catalog,0,"garden",g.now)
		g.advance(g.now+60)
		g.Farm.harvest(s,g.catalog,g.rng,0,g.now)
		var crop: Dictionary=g.I.find(s,"crops","garden")
		if not crop.is_empty() and not crop.locked:
			g.Market.find_buyer(s,g.catalog,crop,1,g.level(),g.rng,g.now)
			g.Market.sell(s,g.now)
	check(int(s.coins)>starting and int(s.coins)<starting+160 and g.I.count(s)<=int(s.capacity),"Early economy supports bounded earnings with real crop costs")

func offline() -> void:
	var g:=fresh()
	simulate_profile(g)
	var budget:int=g.state.coins
	g.advance(g.now+7200)
	var rules: Dictionary=g.Automation.profile(g,1)
	check(int(g.state.coins)<=budget and budget-int(g.state.coins)<=int(rules.budget),"Offline purchases respect budget")
	check(g.I.count(g.state)<=int(g.state.capacity) and g.state.automation_at>10000,"Offline automation keeps stock bounded and cursor saved")
	check(int(g.state.production_total)>0,"Offline profile fills and collects batches")
	var snapshot: String=JSON.stringify(g.state.stock)
	g.advance(g.now)
	check(snapshot==JSON.stringify(g.state.stock),"Same timestamp does not repeat automated work")
	g.advance(g.now-300)
	check(snapshot==JSON.stringify(g.state.stock),"Clock rollback does not replay automation")

func simulate_profile(g: RefCounted) -> void:
	var s: Dictionary=g.state
	s.xp=g.World.threshold(7)
	s.coins=600
	var p: Dictionary=g.Automation.profile(g,1)
	p.enabled=true
	p.buy=true
	p.brew=true
	p.budget=48
	p.fertilize=true
	p.fertilizer_limit=1
	p.seed_reserve=2
	g.I.add(s,"supplies","fertilizer",3)
	s.automation_at=g.now

func backup() -> void:
	var g:=Game.new(path,23000,17)
	g.state.coins=765
	g.state.chapter=2
	g.state.tomato_beds=[{},{},{},{}]
	check(g.persist() and g.save.export_document(path+".picklebackup",g.state),"Write independent backup file")
	g.state.coins=250
	g.persist()
	var bad:=FileAccess.open(path+".broken",FileAccess.WRITE)
	bad.store_string("not a backup")
	bad.close()
	check(not g.import_progress(path+".broken") and int(g.state.coins)==250,"Invalid backup never replaces progress")
	check(g.import_progress(path+".picklebackup") and int(g.state.coins)==765 and g.state.tomato_beds.size()==4,"Restore independent backup preserves both farms")
	check(int(g.save.read_slot(path+".before-restore").coins)==250,"Current progress backed up before replace")
	var old: Dictionary=g.state.duplicate(true)
	old.version=2
	old.xp=2400
	old.erase("equipment")
	old.erase("tomato_beds")
	old.erase("chapter")
	check(g.save.write(old),"Prepare v2 fixture")
	g=Game.new(path,24000,17)
	check(g.level()==41 and g.state.equipment.size()==1 and g.state.chapter==1 and int(g.state.coins)==765,"Migration preserves legacy level, jar, chapter and wallet")
	check(Overrides.valid(g.catalog.data,{"crops":{"garden":{"seconds":55}}}) and not Overrides.valid(g.catalog.data,{"crops":{"garden":{"seconds":0}}}),"Owner editor rejects invalid configuration values")

func arcade() -> void:
	var g:=fresh()
	for id: String in Arcade.TITLES:
		var round:=Arcade.new(id,31,false)
		for index: int in range(round.max_rounds):
			round.act(0)
		check(round.finished and round.points<=round.max_rounds,"Mini-game %s ends with bounded scoring" % id)
	var game:=Arcade.new("sort",33,false)
	for index: int in range(game.max_rounds): game.act(game.target%3)
	check(Arcade.reward(g,game,0) and not Arcade.reward(g,game,0),"Mini-game cannot pay a second time")
	var second:=Arcade.new("sort",34,false)
	for index: int in range(second.max_rounds): second.act(second.target%3)
	check(not Arcade.reward(g,second,0),"Separate replay respects reward cooldown")

func layout() -> void:
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(540,1170)
	root.add_child(viewport)
	var screen: Control=Main.instantiate()
	screen.game=fresh(46000)
	viewport.add_child(screen)
	for index: int in [5,6,7]:
		screen.switch_tab(index)
		await process_frame
		check(screen.content.get_child_count()>3 and screen.root.size.x<=viewport.size.x,"New tab %d fits mobile portrait" % index)
	screen.beyond.backups()
	await process_frame
	check(is_instance_valid(screen.modal),"Backup controls open")
	screen.beyond.automation()
	screen.beyond.games(false)
	screen.beyond.begin_game("bubble",false)
	await process_frame
	check(is_instance_valid(screen.modal) and screen.beyond.session.kind=="bubble","Mini-game modal launches")
	check(not screen.beyond.owner(),"Public runtime does not enable owner tools")
	viewport.queue_free()
	await process_frame

func stress() -> void:
	var g:=fresh(57000)
	var s: Dictionary=g.state
	s.xp=g.World.threshold(200)
	s.capacity=5000
	s.chapter=2
	s.beds.clear()
	for index: int in range(120):
		s.beds.append({})
		s.tomato_beds.append({})
	for index: int in range(239): g.add_equipment("jar")
	for index: int in range(600):
		g.I.add(s,"crops","garden",1,index%101,"",str(index))
	check(s.equipment.size()==240 and s.stock.size()>=600,"Large inventories and vessel counts supported in state")
	var original: String=g.save.encode(s)
	check(not g.save.decode(original).is_empty(),"Large state round-trips through validated envelope")
	g.Automation.profile(g,1).enabled=true
	g.Automation.profile(g,2).enabled=true
	s.automation_at=g.now
	g.advance(g.now+60*60*24*30)
	check(int(g.state.automation_at)==g.now and g.I.count(s)<=s.capacity,"Large farm with month away reaches simulation cap without overfilling")
