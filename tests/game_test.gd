extends SceneTree

const Game = preload("res://scripts/core/game.gd")
const Main = preload("res://scenes/main.tscn")
const MainScript = preload("res://scripts/ui/main.gd")
var failures := 0
var checks := 0
var path := "user://integration-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + description)

func run() -> void:
	var g := Game.new(path,1000,19)
	var s := g.state
	check(int(s.coins) == 150 and s.beds.size() == 4,"Starting economy")
	check(g.buy("seeds","garden") and int(s.coins) == 145,"Purchase and debit")
	check(not g.buy("seeds","gherkin") and int(s.coins) == 145,"Locked item leaves coins intact")
	check(not g.buy("seeds","garden",100),"Cannot overspend")
	check(Game.Farm.plant(s,g.catalog,0,"garden",g.now),"Plant starter crop")
	check(not Game.Farm.plant(s,g.catalog,0,"garden",g.now),"Occupied bed rejects planting")
	check(Game.Farm.water(s,0,g.now) and int(s.beds[0].end) == 1020,"Watering shortens growth")
	check(not Game.Farm.water(s,0,g.now),"Watering applies once")
	check(not Game.Farm.harvest(s,g.catalog,g.rng,0,g.now),"Harvest rejects unripe crop")
	check(g.persist(),"Save growing bed")
	g = Game.new(path,1021,19)
	s = g.state
	check(int(g.report.crops) == 3,"Offline growth counted at load")
	check(Game.Farm.harvest(s,g.catalog,g.rng,0,g.now),"Harvest after restart")
	var crop := Game.I.find(s,"crops","garden")
	check(int(crop.qty) == 3 and int(crop.quality) == 70,"Harvest yield and quality")
	check(not Game.I.take(s,crop,4) and int(crop.qty) == 3,"Reject negative stock")
	check(Game.Kitchen.recipe(g.catalog,["salt","garlic","water"],"garden") == "garlic","Recipe ignores ingredient order")
	check(Game.Kitchen.recipe(g.catalog,["water","lemon"],"garden") == "wild","Unknown mix yields experiment")
	var water := Game.I.find(s,"ingredients","water")
	check(not Game.Kitchen.start(s,g.catalog,int(crop.uid),3,["water","honey"],"jar",true,g.now) and int(water.qty) == 4,"Unavailable ingredient changes nothing")
	check(not Game.Kitchen.start(s,g.catalog,int(crop.uid),3,["water","water"],"jar",true,g.now),"Duplicate mix rejected")
	check(Game.Kitchen.start(s,g.catalog,int(crop.uid),3,["water","salt","garlic"],"jar",true,g.now),"Start brining")
	check(int(water.qty) == 3 and Game.I.find(s,"crops","garden").is_empty(),"Ingredients and harvest consumed")
	check(not Game.Kitchen.collect(s,0,g.now),"Unfinished batch cannot be collected")
	check(g.persist(),"Save active batch")
	g = Game.new(path,1100,20)
	s = g.state
	check(int(g.report.pickles) == 3,"Offline brining")
	check(Game.Kitchen.collect(s,0,g.now),"Collect completed batch")
	check(s.discoveries.has("recipes/garlic"),"Discover recipe")
	var pickles := Game.I.find(s,"recipes","garlic")
	check(int(pickles.quality) == 86,"Quality reflects harvest, recipe and time")
	check(Game.Market.find_buyer(s,g.catalog,pickles,1,g.level(),g.rng,g.now),"Generate matching buyer")
	var coins_before: int = s.coins
	check(Game.Market.haggle(s,99999,g.now) and s.buyer.counter and int(s.coins) == coins_before,"Counteroffer preserves money and goods")
	check(Game.Market.haggle(s,int(s.buyer.offer),g.now),"Agree to counteroffer")
	check(int(s.coins) > coins_before and int(pickles.qty) == 2 and int(s.reputation) == 2,"Trade grants coins and reputation once")
	check(not Game.Market.sell(s,g.now),"Cannot complete same trade twice")
	check(Game.Market.list_goods(s,g.catalog,pickles,2,20,g.now),"Reserve stock for listing")
	check(Game.I.get_lot(s,int(pickles.uid)).is_empty(),"Reserved lot absent from storage")
	check(g.persist(),"Save market listing")
	coins_before = s.coins
	g = Game.new(path,1300,21)
	s = g.state
	check(int(g.report.sold) == 2 and int(s.coins) == coins_before+20 and s.listings.is_empty(),"Offline listing settles exactly once")
	check(g.advance(1299).sold == 0 and g.now == 1300,"Backward clock does not repeat sales")
	check(g.buy("bed") and s.beds.size() == 5,"Buy farm expansion")
	check(g.persist(),"Save upgraded farm")
	check(g.persist(),"Rotate backup")
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string("corrupted")
	file.close()
	g = Game.new(path,1301,22)
	check(g.state.beds.size() == 5 and not g.state.discoveries.is_empty(),"Recover corrupted primary from backup")
	for ending: String in ["",".bak",".tmp",".bak.tmp"]:
		if FileAccess.file_exists(path+ending):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+ending))

	var screen: Control = Main.instantiate()
	screen.game.save.path = path
	root.add_child(screen)
	await process_frame
	for page: int in range(5):
		screen.switch_tab(page)
		check(screen.content.get_child_count() > 0,"Main tab %d renders" % page)
	screen.show_book()
	check(is_instance_valid(screen.modal),"Collection opens")
	screen.close_panel()
	screen.settings()
	check(is_instance_valid(screen.modal),"Settings opens")
	screen.close_panel()
	screen.game = Game.new(path,2000,19)
	screen.game.changed.connect(screen.render)
	screen.switch_tab(0)
	check(press(screen.content,"Посадить") and screen.game.state.tutorial == 1 and not is_instance_valid(screen.modal),"Active seed plants in one tap and advances tutorial")
	check(press(screen.content,"Обычный"),"Growing bed opens care panel")
	check(press(screen.modal,"Полить") and screen.game.state.beds[0].watered and screen.game.state.tutorial == 2,"Water through UI")
	screen.game.advance(2021)
	screen.render()
	check(press(screen.content,"Собрать") and screen.game.state.tutorial == 3,"Harvest through UI")
	screen.switch_tab(1)
	check(press(screen.content,"Начать засолку") and screen.game.state.batches.size() == 1,"Start batch through UI")
	screen.game.advance(2080)
	screen.render()
	check(press(screen.content,"Забрать партию") and screen.game.state.tutorial == 4,"Collect batch through UI")
	screen.switch_tab(3)
	check(press(screen.content,"Найти покупателя"),"Find buyer through UI")
	check(press(screen.content,"Принять") and int(screen.game.state.coins) > 150 and screen.game.state.tutorial == 5,"Accept sale through UI")
	screen.switch_tab(4)
	check(press(screen.content,"Купить · 5"),"Buy seeds through UI")
	screen.shop_page = 3
	screen.render()
	check(press(screen.content,"Купить · 55") and screen.game.state.tutorial == 6,"Purchase completes all six tutorial steps")
	screen.switch_tab(2)
	check(press(screen.content,"О предмете"),"Empty search shows inventory and opens item details")
	screen._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not is_instance_valid(screen.modal),"Android Back closes the sheet")
	screen._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(screen.tab == 0,"Android Back returns to the farm")
	screen.queue_free()
	await process_frame
	for ending: String in ["",".bak",".tmp",".bak.tmp"]:
		if FileAccess.file_exists(path+ending):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+ending))
	check_buffs()
	check_old_save()
	check_purple_story()
	await check_planting_gesture()
	await check_mobile_layout()
	print("%d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)


func press(parent: Node, title: String) -> bool:
	if not is_instance_valid(parent):
		return false
	for child: Node in parent.get_children():
		if child is Button and child.text == title and not child.disabled:
			child.pressed.emit()
			return true
		if press(child,title):
			return true
	return false


func check_mobile_layout() -> void:
	var full := Rect2i(0,0,1080,2340)
	var safe := Rect2i(0,72,1080,2220)
	check(MainScript.safe_insets(safe,full,Vector2(540,1170)).is_equal_approx(Vector4(0,36,0,24)), "Portrait cutout and navigation insets scale into Godot coordinates")
	var content_window := Rect2i(0,72,1080,2220)
	check(MainScript.safe_insets(safe,content_window,Vector2(540,1110)) == Vector4.ZERO, "System bars already outside the window are not counted twice")
	check(MainScript.safe_insets(Rect2i(),full,Vector2(540,1170)) == Vector4.ZERO, "Unavailable safe area preserves the normal margin")
	check(ProjectSettings.get_setting("display/window/handheld/orientation") == 1, "Android uses portrait orientation")
	check(ProjectSettings.get_setting("display/window/stretch/aspect") == "expand", "Mobile viewport expands to aspect ratio")
	check(ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch"), "Touch can use Godot Control input")

	var viewport := SubViewport.new()
	viewport.size = Vector2i(540,1170)
	root.add_child(viewport)
	var screen: Control = Main.instantiate()
	viewport.add_child(screen)
	await process_frame
	await process_frame
	var nav: Control = screen.root.get_child(-1)
	var buttons_fit: bool = nav.get_child_count() == 5 and nav.size.x <= screen.root.size.x
	for target: Button in nav.get_children():
		buttons_fit = buttons_fit and target.size.y >= 48 and target.size.x >= 48
	check(buttons_fit, "All five touch targets fit on a tall portrait viewport")
	viewport.queue_free()
	await process_frame

	# Send a real InputEventScreenTouch through the main viewport so the
	# project's touch-to-mouse setting and Godot Controls both participate.
	var touch_screen: Control = Main.instantiate()
	touch_screen.game.save.path = path
	root.add_child(touch_screen)
	await process_frame
	await process_frame
	var target: Button = touch_screen.root.get_child(-1).get_child(3)
	var touch := InputEventScreenTouch.new()
	touch.position = root.get_final_transform() * target.get_global_rect().get_center()
	touch.pressed = true
	Input.parse_input_event(touch)
	Input.flush_buffered_events()
	await process_frame
	var release := touch.duplicate() as InputEventScreenTouch
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	await process_frame
	check(touch_screen.tab == 3, "A synthetic screen touch opens the Market tab")
	touch_screen.switch_tab(4)
	await process_frame
	await process_frame
	var shop_scroll: ScrollContainer = touch_screen.scroller
	var on_button: Vector2 = root.get_final_transform() * shop_scroll.get_global_rect().get_center()
	var wallet: Control = touch_screen.find_child("CoinBalance",true,false)
	var coin_rect := wallet.get_global_rect()
	var nav_rect: Rect2 = touch_screen.root.get_child(-1).get_global_rect()
	var coins_before: int = touch_screen.game.state.coins
	var begin := InputEventScreenTouch.new()
	begin.position = on_button
	begin.pressed = true
	Input.parse_input_event(begin)
	Input.flush_buffered_events()
	var drag := InputEventScreenDrag.new()
	drag.position = on_button - Vector2(0,170)
	drag.relative = Vector2(0,-170)
	Input.parse_input_event(drag)
	Input.flush_buffered_events()
	await process_frame
	var dragged := shop_scroll.scroll_vertical
	begin = begin.duplicate()
	begin.position = drag.position
	begin.pressed = false
	Input.parse_input_event(begin)
	Input.flush_buffered_events()
	await process_frame
	check(dragged > 50 and int(touch_screen.game.state.coins) == coins_before, "Touch drag scrolls shop without buying")
	check(wallet.get_global_rect() == coin_rect and touch_screen.root.get_child(-1).get_global_rect() == nav_rect, "Wallet and navigation stay fixed while content scrolls")
	touch_screen.game.state.coins = 1234567890123
	touch_screen.render()
	await process_frame
	wallet = touch_screen.find_child("CoinBalance",true,false)
	check(wallet.get_line_count() == 1 and wallet.get_global_rect().end.x <= touch_screen.size.x, "Large balance remains readable on one line")
	touch_screen.queue_free()
	await process_frame


func check_buffs() -> void:
	var g := Game.new(path,9000,17)
	var state := g.state
	var base: int = state.coins
	check(g.buy_buff("brine"),"Purchase activates a timed buff")
	check(int(state.coins) < base and g.Buffs.active(state,"brine",g.now),"Buff purchase charges coins")
	check(g.buy_buff("brine") and g.Buffs.deadline(state,"brine") == g.now+1200,"Repeat extends within bounded duration")
	base = int(state.coins)
	check(not g.buy_buff("brine") and int(state.coins) == base,"At extension cap no coins are charged")
	check(g.buy_buff("growth") and g.Buffs.active(state,"brine",g.now),"Distinct buffs coexist")
	check(g.Buffs.duration_end(100,30,110) == 125,"Only boosted interval accelerates unfinished work")
	check(g.Buffs.duration_end(100,30,170) == 120,"Fully boosted work completes at 150 percent speed")
	state.buffs.growth.end = g.now+10
	check(g.Farm.plant(state,g.catalog,0,"garden",g.now) and int(state.beds[0].end) == g.now+25,"Plant deadline blends boosted and normal time")
	check(g.persist(),"Saved active boosts")
	var resumed := Game.new(path,9012,17)
	check(not resumed.Buffs.active(resumed.state,"growth",resumed.now) and resumed.Buffs.active(resumed.state,"brine",resumed.now),"Expired boost removed without removing live boosts")
	check(int(resumed.state.beds[0].end) == 9025,"Offline expiration preserves correct crop deadline")
	var plain := Game.new(path+"-plain",9200,17)
	plain.Farm.plant(plain.state,plain.catalog,0,"garden",plain.now)
	plain.advance(9210)
	check(plain.buy_buff("growth") and int(plain.state.beds[0].end) == 9224,"Activation accelerates only unfinished crop work")
	plain.I.add(plain.state,"crops","garden",3,60)
	var lot := plain.I.find(plain.state,"crops","garden")
	check(plain.Kitchen.start(plain.state,plain.catalog,int(lot.uid),3,["water","salt"],"jar",false,plain.now),"Prepare running batch")
	plain.advance(9215)
	plain.Buffs.activate(plain.state,plain.catalog,"brine","test",plain.now)
	check(int(plain.state.batches[0].end) == 9229,"Quick brine reschedules only remaining batch work")
	var price := plain.price("seeds","garden")
	plain.Buffs.activate(plain.state,plain.catalog,"discount","test",plain.now)
	check(plain.price("seeds","garden") < price,"Shop boost discounts purchases")
	for ending: String in ["",".bak"]:
		if FileAccess.file_exists(path+ending):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+ending))

func check_old_save() -> void:
	var legacy := Game.new(path,9500,13)
	legacy.state.coins = 837
	legacy.state.xp = 36
	legacy.state.settings.dark = true
	legacy.Farm.plant(legacy.state,legacy.catalog,1,"garden",legacy.now)
	for key: String in ["buffs","milestones","tutorial"]:
		legacy.state.erase(key)
	legacy.state.settings.erase("haptics")
	check(legacy.persist(),"Write save in original 0.1 field layout")
	var updated := Game.new(path,9501,13)
	check(updated.state.coins == 837 and updated.state.beds[1].crop == "garden" and updated.state.settings.dark,"0.1 progress and settings survive upgrade")
	check(updated.state.tutorial == 6 and updated.state.buffs.is_empty() and updated.state.settings.haptics,"Missing 0.2 fields get safe defaults for an existing player")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func check_purple_story() -> void:
	var g := Game.new(path,10000,47)
	var s := g.state
	check(g.catalog.group("secrets").size() >= 20 and s.diamonds == 0,"At least twenty hidden discoveries, no starter rewards")
	check(not g.buy("seeds","purple") and not g.buy("ingredients","moon_salt"),"Secret goods unavailable before discovery")
	check(g.Secrets.lantern(s,g.now) == "hint" and g.Secrets.lantern(s,g.now) == "hint","Early clue is repeatable and does not grant items")
	g.Secrets.lantern(s,g.now)
	var first_diamonds: int = s.diamonds
	g.Secrets.lantern(s,g.now)
	check(first_diamonds == 1 and int(s.diamonds) == first_diamonds,"Lantern easter egg is awarded once")
	g.I.add(s,"crops","garden",3,80)
	var normal := g.I.find(s,"crops","garden")
	check(g.Kitchen.start(s,g.catalog,int(normal.uid),2,["water","dill","garlic","salt"],"jar",false,g.now),"Hidden recipe can be found through play")
	g.advance(10030)
	check(g.Kitchen.collect(s,0,g.now,g.catalog) and g.Secrets.story(s) == 1,"Collecting hidden recipe advances the story")
	var jar := g.I.find(s,"recipes","whisper")
	check(g.Market.find_buyer(s,g.catalog,jar,1,g.level(),g.rng,g.now) and s.buyer.type == "archivist","Story visitor deterministic with qualifying jar")
	check(g.Market.sell(s,g.now) and g.Secrets.story(s) == 2,"Completing the visitor's trade grants next clue")
	var capacity: int = s.capacity
	s.capacity = g.I.count(s)+2
	check(g.Secrets.lantern(s,g.now) == "space" and g.Secrets.story(s) == 2,"Full storage cannot lose either story item")
	s.capacity = capacity
	check(g.Secrets.lantern(s,g.now) == "gift" and not g.I.find(s,"ingredients","moon_salt").is_empty(),"Lantern awards unique ingredient and starter seed")
	check(g.Secrets.lantern(s,g.now) == "lit" and int(g.I.find(s,"seeds","purple").qty) == 1,"Story gift cannot be claimed twice")
	check(g.Farm.plant(s,g.catalog,0,"purple",g.now),"Starter secret seed can be planted")
	g.persist()
	g = Game.new(path,11000,47)
	s = g.state
	check(g.Secrets.story(s) == 3 and s.beds[0].crop == "purple","Story, seed and deadlines survive reopening")
	check(g.Farm.harvest(s,g.catalog,g.rng,0,g.now) and g.Secrets.story(s) == 4,"First violet harvest unlocks collection, theme and shop")
	check(g.available("seeds","purple") and g.buy("seeds","purple"),"Purple farming is repeatable after the story unlock")
	g.I.add(s,"crops","purple",3,90)
	var violet := g.I.find(s,"crops","purple")
	violet.locked = false
	check(g.Kitchen.start(s,g.catalog,int(violet.uid),2,["water","moon_salt"],"jar",false,g.now),"Purple brine requires the secret variety")
	g.advance(11030)
	check(g.Kitchen.collect(s,0,g.now,g.catalog) and s.discoveries.has("secrets/aurora"),"Purple brine has its own discovery")
	jar = g.I.find(s,"recipes","aurora")
	check(g.Market.find_buyer(s,g.catalog,jar,1,g.level(),g.rng,g.now) and s.buyer.type == "violet","Violet Collector buys purple stock")
	check(g.Market.sell(s,g.now) and s.discoveries.has("secrets/violet_sale"),"Violet Collector trade records an achievement")
	s.xp = 400
	s.coins = 2000
	check(g.buy("planter") and g.buy("greenhouse"),"High-level farm can buy greenhouse and auto planter")
	s.auto_seed = "garden"
	check(g.Farm.plant(s,g.catalog,0,"garden",g.now),"Plant a test bed before enabling automatic replant")
	g.advance(11070)
	check(g.Farm.harvest(s,g.catalog,g.rng,0,g.now) and s.beds[0].crop == "garden" and int(s.beds[0].start) == g.now,"Planter consumes a real seed and replants freed bed")
	remove_save()

func remove_save() -> void:
	for suffix: String in ["",".bak"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))

func check_planting_gesture() -> void:
	var screen: Control = Main.instantiate()
	screen.game = Game.new(path,13000,41)
	screen.game.state.tutorial = 6
	root.add_child(screen)
	await process_frame
	await process_frame
	var gesture: Node = screen.content.find_children("*","Node",true,false).filter(func(n: Node) -> bool: return n.get_script() == preload("res://scripts/ui/bed_gesture.gd")).front()
	var pane: ScrollContainer = screen.scroller
	pane.scroll_vertical = 280
	await process_frame
	var first: Vector2 = gesture.targets[0].get_global_rect().get_center()
	var next: Vector2 = gesture.targets[1].get_global_rect().get_center()
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = first
	gesture._input(touch)
	var drag := InputEventScreenDrag.new()
	drag.position = first - Vector2(0,40)
	gesture._input(drag)
	touch.pressed = false
	gesture._input(touch)
	check(screen.game.state.beds[0].is_empty(),"Vertical movement before hold never consumes seeds")
	touch.pressed = true
	gesture._input(touch)
	gesture._process(0.4)
	drag.position = next
	gesture._input(drag)
	touch.pressed = false
	touch.position = next
	gesture._input(touch)
	await process_frame
	check(not screen.game.state.beds[0].is_empty() and not screen.game.state.beds[1].is_empty(),"Hold then sweep plants each crossed bed")
	check(int(screen.game.I.find(screen.game.state,"seeds","garden").qty) == 8,"Sweep consumes one seed per unique bed")
	screen.queue_free()
	await process_frame
	remove_save()
