extends RefCounted

const World = preload("res://scripts/world/world.gd")
const Arcade = preload("res://scripts/world/minigames.gd")
const Save = preload("res://scripts/saving/save.gd")
const Backup = preload("res://scripts/saving/documents.gd")

var ui: Control
var seed_offset := 0
var seed_filter := ""
var zone := 0
var automation_area := 1
var session: RefCounted
var batch_id := 0
var hard := false
var practice := false
var admin_group := "crops"
var admin_query := ""
var tool_query := ""
var zoom_town := false

func _init(screen: Control) -> void:
	ui = screen

func game() -> RefCounted:
	return ui.game

func say(ru: String,en: String) -> String:
	return ui.trx(ru,en)

func localized(values: Array) -> String:
	return values[int(game().state.settings.english)]

func owner() -> bool:
	return OS.has_feature("pickle_owner")

func more() -> void:
	ui.caption(ui.content,say("Путеводитель","Guide"),32)
	for index: int in range(7):
		ui.button(ui.content,say(ui.TAB_RU[index],ui.TAB_EN[index]),ui.switch_tab.bind(index))
	ui.button(ui.content,say("Кампания","Campaign"),quests)
	ui.button(ui.content,say("Центр автоматизации","Automation center"),automation)
	ui.button(ui.content,say("Уровни и награды","Levels and rewards"),progression)
	ui.button(ui.content,say("Темы фермы","Farm themes"),themes)
	ui.button(ui.content,say("Сохранения","Backups"),backups)

func town() -> void:
	ui.caption(ui.content,say("Город у садовой стены","Town by the garden wall"),32)
	var scene: Control = ui.painted_hero(ui.content,"market-square",207 if zoom_town else 154)
	var hours := int(game().now/3600)%24
	if hours<6 or hours>=19: scene.wash=Color(0.16,0.27,0.43,0.42)
	ui.button(ui.content,say("Уменьшить","Zoom out") if zoom_town else say("Увеличить","Zoom in"),func() -> void:
		zoom_town=not zoom_town
		ui.render())
	var grid := GridContainer.new()
	grid.columns=2 if zoom_town else 3
	grid.mouse_filter=Control.MOUSE_FILTER_PASS
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	ui.content.add_child(grid)
	var locations := [
		["mail","Почта","Post office","book",1,quests],
		["seeds","Семена","Seed shop","farm",1,shop.bind(0)],
		["fertilizer","Удобрения","Fertilizer shop","leaf",2,shop.bind(2)],
		["tools","Инструменты","Tool shop","growth",2,tools_panel],
		["equipment","Оборудование","Workshop","jar",2,equipment],
		["market","Рынок","Market","market",1,ui.switch_tab.bind(3)],
		["wholesale","Оптовый рынок","Wholesale","bulk",4,orders],
		["bank","Банк","Bank","coin",2,bank],
		["gems","Алмазная лавка","Diamond shop","gem",2,themes],
		["museum","Музей","Museum","book",1,ui.show_book],
		["restaurant","Ресторан Миры","Mira’s restaurant","shop",3,orders],
		["research","Лаборатория","Research lab","mutation",4,laboratory],
		["auto","Автоматизация","Automation","gear",6,automation],
		["arcade","Зал игр","Arcade","quality",2,games.bind(false)],
		["park","Городской парк","Park","farm",1,themes],
		["orchard","Томатный павильон","Tomato pavilion","jar",8,tomato_pavilion]
	]
	for spec: Array in locations:
		var area: VBoxContainer = ui.card(grid,ui.paper)
		area.get_parent().size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var building: Control = ui.artwork(area,"building",75 if zoom_town else 61)
		building.variant=spec[0]
		var action: Callable = spec[5]
		var key: String = spec[0]
		var target: Button = ui.button(area,say(spec[1],spec[2]),func() -> void:
			var visits: Dictionary = game().state.city_visits
			if not visits.has(key):
				visits[key]=game().now
				game().state.xp=int(game().state.xp)+6
				game().persist()
			action.call())
		target.disabled=game().level()<int(spec[4]) or (key=="orchard" and int(game().state.chapter)<2)
		if target.disabled:
			building.modulate=Color(0.54,0.57,0.57,0.7)
			ui.note(area,say("Уровень %d","Level %d") % int(spec[4]))

func shop(page: int) -> void:
	ui.close_panel()
	ui.shop_page=page
	ui.switch_tab(4)

func quests() -> void:
	var box: VBoxContainer=ui.open_panel(say("Почта и кампания","Letters and campaign"))
	var step := int(game().state.chapter_step)
	ui.note(box,say("Глава I · Огуречное королевство","Chapter I · Cucumber Kingdom") if step<3 else say("Глава II · Томатная империя","Chapter II · Tomato Empire"))
	if step<World.QUESTS.size():
		var quest: Dictionary=World.QUESTS[step]
		ui.caption(box,localized(quest.title),25)
		ui.note(box,localized(quest.line))
		ui.caption(box,localized(quest.goal),20)
		var claim: Button=ui.button(box,say("Завершить поручение","Finish the task"),func() -> void:
			ui.finish(World.quest_claim(game()),say("Письмо получено","Letter received"))
			quests(),true)
		claim.disabled=not World.quest_ready(game())
	else:
		ui.caption(box,say("Две фермы, один город","Two farms, one town"))
		ui.note(box,say("Ярмарка открыта. В лаборатории осталась старая опись.","The fair is open. An old record remains in the lab."))
	for index: int in range(step):
		ui.note(box,"✓ "+localized(World.QUESTS[index].title))

func orders() -> void:
	var box: VBoxContainer=ui.open_panel(say("Заказы ресторана","Restaurant orders"))
	ui.caption(box,say("Сборный заказ","Mixed order"))
	ui.note(box,say("Две огуречные и две томатные банки, качество не ниже 55%. Новый заказ через 6 минут.","Two cucumber jars and two tomato jars, quality 55% or higher. New order in six minutes."))
	ui.button(box,say("Отправить заказ","Fill order"),func() -> void: ui.finish(World.mixed_order(game()),say("Заказ доставлен","Order delivered")),true)
	for trade: Dictionary in game().state.trade_history.slice(-8):
		var name: String=ui.item("recipes",trade.item) if not game().catalog.row("recipes",trade.item).is_empty() else ui.item("crops",trade.item)
		ui.note(box,"%s ×%s · %s" % [name,trade.qty,trade.coins])

func bank() -> void:
	var box: VBoxContainer=ui.open_panel(say("Городской банк","Town bank"))
	ui.caption(box,say("Монеты: %d","Coins: %d") % int(game().state.coins))
	ui.note(box,say("Алмазы: %d","Diamonds: %d") % int(game().state.diamonds))
	ui.note(box,say("Репутация: %d","Reputation: %d") % int(game().state.reputation))
	ui.button(box,say("История торговли","Trade history"),orders)
	ui.button(box,say("Резервные копии","Backups"),backups)

func laboratory() -> void:
	var box: VBoxContainer=ui.open_panel(say("Лаборатория растений","Plant research lab"))
	ui.note(box,say("В описи есть образцы семян, горшков и грунта из дальних грядок.","The record lists seeds, pots and soils from distant beds."))
	ui.button(box,say("Сверить находки с описью","Compare finds with the record"),func() -> void:
		ui.finish(World.secret_tomato(game()),say("Семя из описи найдено","The seed in the record was found")))
	ui.button(box,say("Журнал коллекции","Collection journal"),ui.show_book)

func tomato_pavilion() -> void:
	ui.close_panel()
	ui.select_area(2)
	ui.switch_tab(0)

func progression() -> void:
	var box: VBoxContainer=ui.open_panel(say("Уровни и награды","Levels and rewards"))
	var level: int=game().level()
	ui.caption(box,say("Уровень %d · %d XP","Level %d · %d XP") % [level,game().state.xp])
	for index: int in range(level+1,mini(level+15,World.MAX_LEVEL)+1):
		ui.note(box,say("Ур. %d · %d XP · %d монет%s","Lv. %d · %d XP · %d coins%s") % [index,World.threshold(index),5+index," + ◇" if index%5==0 else ""])

func themes() -> void:
	var box: VBoxContainer=ui.open_panel(say("Темы фермы","Farm themes"))
	ui.button(box,say("Декор фермы","Farm decorations"),decorations)
	for id: String in game().catalog.group("themes"):
		var spec: Dictionary=game().catalog.row("themes",id)
		var panel: VBoxContainer=ui.card(box,ui.paper)
		ui.caption(panel,localized(spec.name),20)
		var art: Control=ui.painted_hero(panel,"tomato-garden" if id=="tomato" else "cucumber-garden",105)
		art.motion=false
		art.wash=Color(Color.html(spec.land),0.32)
		var owned: bool=game().state.theme_owned.has(id)
		if not owned: ui.note(panel,say("Уровень %d · %d алмазов","Level %d · %d diamonds") % [spec.level,spec.cost])
		var action: Button=ui.button(panel,say("Выбрать","Apply") if owned else say("Открыть тему","Unlock theme"),func() -> void:
			ui.finish(World.buy_theme(game(),id),say("Тема применена","Theme applied"))
			themes())
		action.disabled=not owned and (game().level()<int(spec.level) or int(game().state.diamonds)<int(spec.cost))

func tools_panel() -> void:
	var box: VBoxContainer=ui.open_panel(say("Лопаты","Spades"))
	for id: String in World.TOOLS:
		if id=="echo" and not game().state.discoveries.has("treasure/fossil"): continue
		var spec: Dictionary=World.TOOLS[id]
		var panel: VBoxContainer=ui.card(box,ui.paper)
		var spade: Control=ui.artwork(panel,"spade",100)
		spade.variant=id
		ui.caption(panel,localized(spec.name))
		ui.note(panel,say("Ур. %d · грунт до %d · %d монет","Lv. %d · soil up to %d · %d coins") % [spec.level,spec.tier,spec.cost])
		if spec.silk: ui.note(panel,say("Возвращает семя при выкапывании.","Returns the original seed when uprooting."))
		var owns: bool=game().state.tools_owned.has(id)
		ui.button(panel,say("Взять","Equip") if owns else say("Купить","Buy"),func() -> void:
			var ok := true
			if owns: game().state.tool=id
			else: ok=World.buy_tool(game(),id)
			ui.finish(ok,say("Лопата выбрана","Spade equipped"))
			tools_panel())

func dig_page() -> void:
	ui.caption(ui.content,say("Огород · раскопки","Garden dig"),32)
	var dig: Dictionary=game().state.dig
	ui.note(ui.content,say("Текущий инструмент: %s","Equipped tool: %s") % (localized(World.TOOLS[game().state.tool].name) if not str(game().state.tool).is_empty() else say("нет","none")))
	ui.button(ui.content,say("Магазин лопат","Spade shop"),tools_panel)
	var actions: HBoxContainer=ui.row(ui.content)
	for index: int in range(int(dig.zone)+1):
		ui.button(actions,say("Зона %d","Zone %d") % (index+1),func() -> void:
			zone=index
			ui.render(),zone==index)
	var grid := GridContainer.new()
	grid.columns=4
	grid.mouse_filter=Control.MOUSE_FILTER_PASS
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	ui.content.add_child(grid)
	var russian := ["Земля","Песок","Глина","Камень","Чернозём","Древний","Кристалл","Лиловый"]
	for index: int in range(16):
		var ground := World.tile_soil(zone,index)
		var key := "%d/%d" % [zone,index]
		var patch: VBoxContainer=ui.card(grid,ui.paper)
		patch.get_parent().size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var soil: Control=ui.artwork(patch,"soil",50)
		soil.soil_index=ground
		if dig.tiles.has(key): soil.modulate=Color(0.67,0.61,0.47,0.64)
		var tile: Button=ui.button(patch,say(russian[ground],World.SOILS[ground]) if not dig.tiles.has(key) else "✓",func() -> void:
			var reward:=World.dig_tile(game(),zone,index)
			if not reward.is_empty(): ui.audio.effect("land","effects")
			var labels := {"coin":say("монеты","coins"),"seeds":say("семена","seeds"),"fertilizer":say("удобрение","fertilizer"),"chest":say("сундук","chest"),"diamond":say("алмаз","diamond"),"fossil":say("окаменелость","fossil"),"note":say("записка","note")}
			ui.finish(not reward.is_empty(),say("Находка: %s","Found: %s") % labels.get(reward,""))
			if not reward.is_empty():
				reward_panel(say("Находка: %s","Found: %s") % labels[reward],{"chest":"chest","note":"letter","seeds":"seed","fossil":"soil","fertilizer":"ingredient"}.get(reward,"chest")))
		tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tile.disabled=dig.tiles.has(key)
	if int(dig.zone)<3:
		ui.button(ui.content,say("Открыть участок · %d","Open a plot · %d") % (100*(int(dig.zone)+1)*(int(dig.zone)+1)),func() -> void:
			ui.finish(World.expand_dig(game()),say("Участок открыт","Plot unlocked")))
	ui.button(ui.content,say("Открыть сундук · %d","Open chest · %d") % int(dig.chests),func() -> void:
		var opened:=World.open_chest(game())
		if opened: ui.audio.effect("chest","effects")
		ui.finish(opened,say("Сундук открыт","Chest opened"))
		if opened: reward_panel(say("Сундук открыт","Chest opened"),"chest"))

func uproot_confirm(index: int,area: int) -> void:
	var returns: bool=World.TOOLS[game().state.tool].silk
	var box: VBoxContainer=ui.open_panel(say("Выкопать растение?","Uproot this plant?"))
	ui.note(box,say("Семя будет возвращено на склад.","The seed will return to storage.") if returns else say("Семя будет потеряно.","The seed will be lost."))
	ui.button(box,say("Выкопать","Uproot"),func() -> void:
		ui.finish(game().Farm.uproot(game().state,index,area,returns),say("Грядка освобождена","Bed cleared")),true)

func seed_page(parent: Node) -> Array:
	var available := []
	for id: String in game().catalog.group("crops"):
		if not game().available("seeds",id): continue
		var name: String=ui.item("crops",id)
		if seed_filter.is_empty() or name.to_lower().contains(seed_filter.to_lower()):
			available.append(id)
	seed_offset=clampi(seed_offset,0,maxi(0,(available.size()-1)/12))
	var search := LineEdit.new()
	search.custom_minimum_size.y=45
	search.placeholder_text=say("Поиск и Enter","Search and Enter")
	search.text=seed_filter
	search.text_submitted.connect(func(value: String) -> void:
		seed_filter=value
		seed_offset=0
		ui.render())
	parent.add_child(search)
	ui.pager(parent,seed_offset+1,maxi(1,ceili(available.size()/12.0)),func() -> void:
		seed_offset-=1
		ui.render(),func() -> void:
		seed_offset+=1
		ui.render())
	return available.slice(seed_offset*12,seed_offset*12+12)

func buy_many(kind: String,id: String,title: String) -> void:
	var box: VBoxContainer=ui.open_panel(title)
	var amount: SpinBox=ui.quantity(box,100)
	amount.value=1
	var units: HBoxContainer=ui.row(box)
	for count: int in [1,10,50,100]:
		ui.button(units,"×%d" % count,func() -> void: amount.value=count)
	var progress := kind in ["bed","storage","tomato_bed","soil"]
	var bundle := func(count: int) -> Array:
		var result := []
		if progress:
			for index: int in range(count): result.append({"kind":kind,"id":id,"qty":1})
		else: result.append({"kind":kind,"id":id,"qty":count})
		return result
	ui.button(units,"MAX",func() -> void:
		var low:=0
		var high:=100
		while low<high:
			var mid: int=(low+high+1)/2
			if game().cart_total(bundle.call(mid))>=0: low=mid
			else: high=mid-1
		amount.value=maxi(1,low))
	var price: Label=ui.note(box,"")
	var purchase: Button=ui.button(box,say("Купить","Buy"),func() -> void:
		ui.finish(game().purchase_cart(bundle.call(int(amount.value))),say("Закупка завершена","Purchase complete")),true)
	var refresh := func() -> void:
		var total: int=game().cart_total(bundle.call(int(amount.value)))
		price.text=say("Всего: %d монет","Total: %d coins") % total if total>=0 else say("Недостаточно места, денег или доступных улучшений.","Not enough space, coins or available upgrades.")
		purchase.disabled=total<0
	refresh.call()
	amount.value_changed.connect(func(_value: float) -> void: refresh.call())
	ui.button(box,say("В корзину","Add to cart"),func() -> void:
		ui.shop_cart.append_array(bundle.call(int(amount.value)))
		cart())

func cart() -> void:
	var box: VBoxContainer=ui.open_panel(say("Корзина","Cart"))
	var lines := {}
	for entry: Dictionary in ui.shop_cart:
		var key: String=str(entry.kind)+"/"+str(entry.id)
		lines[key]=int(lines.get(key,0))+int(entry.qty)
	for key: String in lines:
		var kind:=key.get_slice("/",0)
		var id:=key.get_slice("/",1)
		var group: String={"seeds":"crops","ingredients":"ingredients","vessels":"vessels"}.get(kind,"")
		ui.note(box,"%s × %d" % [ui.item(group,id) if not group.is_empty() else kind,lines[key]])
	var total: int=game().cart_total(ui.shop_cart)
	ui.note(box,say("Всего: %d","Total: %d") % total if total>=0 else say("Корзина превышает бюджет или доступные места.","Cart exceeds budget or space."))
	var pay: Button=ui.button(box,say("Оплатить корзину","Pay for cart"),func() -> void:
		var ok: bool=game().purchase_cart(ui.shop_cart)
		if ok: ui.shop_cart.clear()
		ui.finish(ok,say("Корзина оплачена","Cart paid")),true)
	pay.disabled=ui.shop_cart.is_empty() or total<0
	ui.button(box,say("Очистить корзину","Clear cart"),func() -> void:
		ui.shop_cart.clear()
		cart())

func technique_picker(parent: Node) -> void:
	var picker := OptionButton.new()
	picker.fit_to_longest_item=false
	picker.custom_minimum_size.y=48
	var ids: Array[String]=[]
	for id: String in game().catalog.group("techniques"):
		var spec: Dictionary=game().catalog.row("techniques",id)
		picker.add_item("%s · %d" % [localized(spec.name),spec.level])
		picker.set_item_disabled(ids.size(),game().level()<int(spec.level) or int(game().state.chapter)<int(spec.chapter))
		ids.append(id)
	picker.select(maxi(0,ids.find(game().state.technique)))
	picker.item_selected.connect(func(index: int) -> void:
		game().state.technique=ids[index]
		game().persist())
	parent.add_child(picker)

func favorite_mix(uid: int,mix: Array) -> void:
	var lot: Dictionary=game().I.get_lot(game().state,uid)
	if lot.is_empty(): return
	var process: Dictionary=game().catalog.row("techniques",game().state.technique)
	var id: String=game().Kitchen.recipe(game().catalog,mix,lot.id,process.method)
	if not game().state.discoveries.has("recipes/"+id): return
	if game().state.favorite_recipes.has(id): game().state.favorite_recipes.erase(id)
	else: game().state.favorite_recipes.append(id)
	ui.finish(true,say("Избранное обновлено","Favorites updated"))

func collect_all() -> void:
	var count: int=game().Kitchen.collect_ready(game().state,game().catalog,game().now)
	ui.finish(count>0,say("Собрано партий: %d","Collected batches: %d") % count,true,3)

func equipment() -> void:
	var box: VBoxContainer=ui.open_panel(say("Производственные ёмкости","Production vessels"))
	ui.note(box,say("Ёмкости: %d · занято: %d","Vessels: %d · occupied: %d") % [game().state.equipment.size(),game().state.batches.size()])
	ui.button(box,say("Магазин оборудования","Equipment shop"),shop.bind(3))
	ui.button(box,say("Запустить свободные ёмкости","Start all free vessels"),start_all,true)
	var selected: Array[int]=[]
	var checks: Array[CheckBox]=[]
	for slot: Dictionary in game().state.equipment:
		var field := CheckBox.new()
		field.custom_minimum_size.y=46
		field.text="%s #%d · %d/10" % [ui.item("vessels",slot.kind),slot.id,slot.level]
		field.disabled=int(slot.level)>=10
		field.toggled.connect(func(value: bool) -> void:
			if value: selected.append(int(slot.id))
			else: selected.erase(int(slot.id)))
		box.add_child(field)
		checks.append(field)
	ui.button(box,say("Отметить все","Select all"),func() -> void:
		for field: CheckBox in checks:
			if not field.disabled: field.button_pressed=true)
	ui.button(box,say("Улучшить выбранные","Upgrade selected"),func() -> void:
		var confirm: VBoxContainer=ui.open_panel(say("Улучшение ёмкостей","Upgrade vessels"))
		var total:=0
		for slot: Dictionary in game().state.equipment:
			if selected.has(int(slot.id)): total+=32*int(slot.level)*int(slot.level)
		ui.note(confirm,say("Стоимость: %d монет","Cost: %d coins") % total)
		ui.button(confirm,say("Подтвердить","Confirm"),func() -> void:
			ui.finish(game().upgrade_equipment(selected),say("Ёмкости улучшены","Vessels upgraded")),true))

func start_all() -> void:
	var count:=0
	var uid: int=ui.selected_lot
	if uid<=0:
		for lot: Dictionary in game().state.stock:
			if lot.kind=="crops" and not lot.locked:
				uid=int(lot.uid)
				break
	for slot: Dictionary in game().state.equipment:
		var lot: Dictionary=game().I.get_lot(game().state,uid)
		if lot.is_empty(): break
		var qty:=mini(int(lot.qty),int(game().catalog.row("vessels",slot.kind).capacity)+int(slot.level)-1)
		if game().Kitchen.start(game().state,game().catalog,uid,qty,ui.mix,slot.kind,ui.slow,game().now,int(slot.id),game().state.technique): count+=1
	ui.finish(count>0,say("Запущено партий: %d","Batches started: %d") % count)

func automation() -> void:
	var box: VBoxContainer=ui.open_panel(say("Центр автоматизации","Automation center"))
	if game().level()<6:
		ui.note(box,say("Профили открываются на 6-м уровне.","Profiles unlock at level 6."))
		return
	if int(game().state.chapter)>=2:
		var tabs: HBoxContainer=ui.row(box)
		for area: int in [1,2]:
			ui.button(tabs,say("Огурцы","Cucumbers") if area==1 else say("Томаты","Tomatoes"),func() -> void:
				automation_area=area
				automation(),automation_area==area)
	var rules: Dictionary=game().Automation.profile(game(),automation_area)
	var flow: VBoxContainer=ui.card(box,ui.accent)
	ui.caption(flow,say("Цепочка производства","Production flow"),23)
	var track: HBoxContainer=ui.row(flow)
	for id: String in ["farm","water","yield","jar","market"]:
		var icon:=TextureRect.new()
		icon.texture=ui.icon(id)
		icon.modulate=ui.ink
		icon.custom_minimum_size.y=34
		icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
		track.add_child(icon)
	ui.note(flow,say("Семена → уход → урожай → партия → продажа","Seeds → care → harvest → batch → sale"))
	ui.note(flow,say("Грядки: %d · партий в очереди: %d","Beds: %d · batches queued: %d") % [game().Farm.beds(game().state,automation_area).size(),game().state.batches.size()])
	var status: Dictionary={"idle":say("Ожидает запуска","Idle"),"running":say("Работает","Running"),"full":say("Склад заполнен","Storage full"),"seeds":say("Не хватает семян сверх резерва","Seeds below reserve"),"locked":say("Сорт пока недоступен","Variety locked")}
	ui.note(box,status.get(rules.status,""))
	var labels: Dictionary={"enabled":say("Включить профиль","Enable profile"),"plant":say("Посадка","Plant"),"water":say("Полив","Water"),"fertilize":say("Удобрение","Fertilize"),"harvest":say("Сбор урожая","Harvest"),"replant":say("Повторная посадка","Replant"),"buy":say("Закупка запасов","Buy supplies"),"brew":say("Засолка","Brine"),"collect":say("Сбор партий","Collect batches"),"sell":say("Выставлять товары","List products"),"orders":say("Городские заказы","Town orders"),"pause_full":say("Пауза при полном складе","Pause when storage is full")}
	for key: String in labels:
		var button := CheckButton.new()
		button.text=labels[key]
		button.button_pressed=rules[key]
		button.custom_minimum_size.y=44
		button.toggled.connect(func(value: bool) -> void:
			if key=="enabled":
				game().advance(game().read_time())
				game().state.automation_at=game().now
			rules[key]=value
			game().persist())
		box.add_child(button)
	var seed_ids: Array[String]=[]
	var seed_picker:=OptionButton.new()
	seed_picker.fit_to_longest_item=false
	seed_picker.custom_minimum_size.y=48
	for id: String in game().catalog.group("crops"):
		var spec: Dictionary=game().catalog.row("crops",id)
		if (spec.get("family","cucumber")=="tomato")!=(automation_area==2) or not game().available("seeds",id) or int(spec.level)>game().level(): continue
		seed_ids.append(id)
		seed_picker.add_item(localized(spec.name))
	seed_picker.select(maxi(0,seed_ids.find(rules.seed)))
	seed_picker.item_selected.connect(func(index: int) -> void:
		rules.seed=seed_ids[index]
		game().persist())
	box.add_child(seed_picker)
	var recipes:=OptionButton.new()
	recipes.fit_to_longest_item=false
	var recipe_ids: Array[String]=["classic" if automation_area==1 else "tomato_plain_brine"]
	recipes.add_item(say("Обычная засолка","Standard brine"))
	for id: String in game().state.favorite_recipes:
		var spec: Dictionary=game().catalog.row("recipes",id)
		if spec.get("method","brine")=="brine" and (spec.get("family","cucumber")=="tomato")==(automation_area==2) and not spec.get("secret",false):
			recipe_ids.append(id)
			recipes.add_item(localized(spec.name))
	recipes.select(maxi(0,recipe_ids.find(rules.get("recipe",""))))
	recipes.item_selected.connect(func(index: int) -> void:
		rules.recipe=recipe_ids[index]
		game().persist())
	box.add_child(recipes)
	var amounts: Dictionary={"budget":say("Дневной бюджет","Daily budget"),"seed_reserve":say("Резерв семян","Seed reserve"),"fertilizer_reserve":say("Резерв удобрений","Fertilizer reserve"),"fertilizer_limit":say("Доз за цикл","Fertilizer doses per cycle"),"min_quality":say("Минимальное качество","Minimum quality"),"min_price":say("Минимальная цена","Minimum price")}
	for key: String in amounts:
		ui.note(box,amounts[key])
		var field: SpinBox=ui.quantity(box,100 if key=="min_quality" else 10000)
		field.min_value=0
		field.value=rules[key]
		field.value_changed.connect(func(value: float) -> void:
			rules[key]=int(value)
			game().persist())

func backups() -> void:
	var box: VBoxContainer=ui.open_panel(say("Резервные копии","Save backups"))
	ui.note(box,say("Выберите общую папку, например «Документы». Копия внутри приложения исчезнет при удалении игры.","Choose a shared folder such as Documents. A copy kept inside the app disappears on uninstall."))
	ui.button(box,say("Экспортировать сохранение","Export a backup"),export_backup,true)
	ui.button(box,say("Открыть и восстановить","Open and restore"),import_backup)
	ui.button(box,say("Папка автоматических копий","Automatic backup folder"),choose_folder)
	var settings: Dictionary=game().state.settings
	if not str(settings.get("backup_folder","")).is_empty():
		ui.button(box,say("Создать копию сейчас","Back up now"),func() -> void:
			maybe_backup(true)
			backups())
		ui.button(box,say("Отключить автоматические копии","Disable automatic copies"),func() -> void:
			settings.erase("backup_folder")
			game().persist()
			backups())
	if settings.has("backup_error"): ui.note(box,say("Папка недоступна. Выберите её снова.","Backup folder unavailable. Select it again."))
	for entry: Dictionary in settings.get("backup_history",[]):
		var stamp:=Time.get_datetime_string_from_unix_time(int(entry.time),true)
		ui.note(box,stamp)
		if OS.get_name()=="Android":
			ui.button(box,say("Поделиться копией","Share backup"),func() -> void:
				if not Backup.share(entry.slot): ui.finish(false,"",false))
		ui.button(box,say("Проверить копию","Preview backup"),restore_preview.bind(entry.slot))
	for index: int in range(1,4):
		var slot:="user://profile-backup-%d.picklebackup" % index
		var pair: HBoxContainer=ui.row(box)
		ui.button(pair,say("Записать слот %d","Write slot %d") % index,func() -> void:
			var confirm: VBoxContainer=ui.open_panel(say("Перезаписать слот?","Overwrite this slot?"))
			ui.button(confirm,say("Записать","Write"),func() -> void:
				ui.finish(game().save.export_document(slot,game().state),say("Слот записан","Slot written")),true))
		ui.button(pair,say("Открыть %d","Open %d") % index,restore_preview.bind(slot))

func picker(mode: int,title: String,name: String,action: Callable) -> void:
	var error:=Backup.select(title,mode,name,func(ok: bool,paths: PackedStringArray,_filter: int) -> void:
		if ok and not paths.is_empty(): action.call(paths[0]))
	if error!=OK:
		var dialog:=FileDialog.new()
		dialog.use_native_dialog=true
		dialog.access=FileDialog.ACCESS_FILESYSTEM
		dialog.file_mode=mode
		dialog.title=title
		dialog.current_file=name
		dialog.filters=PackedStringArray(["*.picklebackup ; Pickle backup"])
		dialog.file_selected.connect(func(path: String) -> void:
			action.call(path)
			dialog.queue_free())
		dialog.dir_selected.connect(func(path: String) -> void:
			action.call(path)
			dialog.queue_free())
		dialog.canceled.connect(dialog.queue_free)
		ui.add_child(dialog)
		dialog.popup_centered_ratio(0.8)

func export_backup() -> void:
	picker(FileDialog.FILE_MODE_SAVE_FILE,say("Сохранить копию","Save backup"),"Pickle-Inc.picklebackup",func(slot: String) -> void:
		game().advance(game().read_time())
		game().persist()
		var ok: bool=game().save.export_document(slot,game().state)
		if ok: store_backup(slot)
		ui.finish(ok,say("Копия записана","Backup written"),false)
		backups())

func import_backup() -> void:
	picker(FileDialog.FILE_MODE_OPEN_FILE,say("Открыть копию","Open backup"),"",restore_preview)

func restore_preview(slot: String) -> void:
	var state: Dictionary=game().save.read_slot(slot)
	var box: VBoxContainer=ui.open_panel(say("Проверка копии","Backup preview"))
	if state.is_empty():
		ui.note(box,say("Файл недоступен, повреждён или версия не поддерживается.","File unavailable, damaged or from an unsupported version."))
		return
	ui.note(box,say("Дата: %s · монеты: %d · глава: %d","Date: %s · coins: %d · chapter: %d") % [Time.get_datetime_string_from_unix_time(int(state.get("saved",0)),true),state.coins,state.get("chapter",1)])
	ui.note(box,say("Текущий прогресс будет заменён. Перед заменой сохраняется локальная копия.","Current progress will be replaced. A local copy is kept before replacing it."))
	ui.button(box,say("Подтвердить восстановление","Confirm restore"),func() -> void:
		var ok: bool=game().import_progress(slot)
		if ok:
			ui.area=1
			ui.bed_page=0
			ui.last_harvest=-1
			ui.shop_cart.clear()
			ui.jar_slot=0
			ui.selected_lot=-1
		ui.finish(ok,say("Сохранение восстановлено","Progress restored")),true)

func choose_folder() -> void:
	picker(FileDialog.FILE_MODE_OPEN_DIR,say("Папка резервных копий","Backup folder"),"",func(path: String) -> void:
		var retained:=Backup.retain_folder(path)
		if retained:
			game().state.settings.backup_folder=path
			game().state.settings.erase("backup_error")
			maybe_backup(true)
		else:
			game().state.settings.backup_error=true
		game().persist()
		backups())

func store_backup(slot: String) -> void:
	var settings: Dictionary=game().state.settings
	var records: Array=settings.get("backup_history",[])
	records.push_front({"slot":slot,"time":game().now})
	settings.backup_history=records.slice(0,8)
	settings.last_backup=game().now
	game().persist()

func maybe_backup(force := false) -> void:
	var settings: Dictionary=game().state.settings
	var folder:=str(settings.get("backup_folder",""))
	if folder.is_empty() or (not force and game().now-int(settings.get("last_backup_attempt",0))<86400): return
	settings.last_backup_attempt=game().now
	var slot:=Backup.in_folder(folder,"Pickle-%s.picklebackup" % str(game().now))
	if slot.is_empty() or not game().save.export_document(slot,game().state):
		settings.backup_error=true
		game().persist()
		return
	settings.erase("backup_error")
	store_backup(slot)

func games(kitchen: bool) -> void:
	var box: VBoxContainer=ui.open_panel(say("Зал мини-игр","Arcade"))
	var difficulty:=CheckButton.new()
	difficulty.text=say("Сложный режим","Hard mode")
	difficulty.button_pressed=hard
	difficulty.toggled.connect(func(value: bool) -> void: hard=value)
	box.add_child(difficulty)
	var ids: Array=Arcade.COOK if kitchen else Arcade.TITLES.keys()
	for id: String in ids:
		var record: Dictionary=game().state.minigames.get(id,{})
		ui.button(box,"%s · %d" % [localized(Arcade.TITLES[id]),int(record.get("best",0))],game_intro.bind(id,kitchen))

func game_intro(id: String,kitchen: bool) -> void:
	var box: VBoxContainer=ui.open_panel(localized(Arcade.TITLES[id]))
	ui.note(box,say("Можно сначала попробовать без награды. Правила будут рядом с игровым полем.","Try a practice round without a reward. The rules appear beside the board."))
	ui.button(box,say("Играть","Play"),begin_game.bind(id,kitchen),true)
	ui.button(box,say("Тренировка","Practice"),begin_game.bind(id,false,true))

func begin_game(id: String,kitchen: bool,training := false) -> void:
	batch_id=0
	practice=training
	if kitchen:
		for batch: Dictionary in game().state.batches:
			if not batch.get("mini_reward",false) and int(batch.end)>game().now:
				batch_id=int(batch.get("batch_id",0))
				break
	session=Arcade.new(id,randi(),hard)
	game_board()

func game_board() -> void:
	var id: String=session.kind
	var box: VBoxContainer=ui.open_panel(localized(Arcade.TITLES[id]))
	if session.finished:
		var paid:=Arcade.reward(game(),session,batch_id) if not practice else false
		var reward_card: VBoxContainer=ui.card(box,ui.accent)
		var trophy: Control=ui.artwork(reward_card,"chest",120)
		ui.soft_enter(trophy,0.24)
		if paid: ui.audio.effect("win","effects")
		ui.note(reward_card,say("Очки: %d из %d","Score: %d of %d") % [session.points,session.max_rounds])
		ui.note(box,say("Награда получена","Reward earned") if paid else say("Тренировка закончена","Practice complete") if practice else say("Сейчас награды нет","No reward this round"))
		game().commit()
		ui.button(box,say("В зал игр","Back to arcade"),games.bind(false))
		return
	var instructions: Dictionary={
		"brine":say("Остановите шкалу около середины.","Stop the meter near the center."),
		"catch":say("Ловите подсвеченный ингредиент, если это не пустая ячейка (0).","Catch the lit ingredient unless the tile is empty (0)."),
		"sort":say("Выберите корзину с остатком от деления числа на 3.","Pick the basket matching the number modulo 3."),
		"heat":say("Поддерживайте температуру в средней зоне.","Keep the heat in the middle range."),
		"pack":say("Вместимость банки 12. Банка меняется каждые два хода.","Jar capacity is 12. The jar changes every two moves."),
		"bubble":say("Лопните пузырёк нужного номера.","Pop a bubble with the target number."),
		"memory":say("Запомните последовательность и повторите её.","Memorize the sequence and repeat it."),
		"water":say("Полейте самую сухую грядку: большее число означает сухую землю.","Water the driest bed: the largest number is the driest."),
		"harvest":say("Соберите плод в подсвеченной ячейке.","Catch the fruit in the lit tile."),
		"path":say("Продолжайте путь по номерам, начиная с отмеченного.","Follow the numbered path, starting from the marked tile."),
		"bargain":say("Предложите разумную цену: выше оценки, но не намного.","Offer a fair price: just above the appraisal."),
		"lab":say("Сложите числа и выберите остаток при делении на 6.","Add the numbers and select the remainder modulo 6.")}
	var board: VBoxContainer=ui.card(box,ui.accent)
	var scene_key: String={"brine":"jar","catch":"ingredient","sort":"jar","heat":"barrel","pack":"jar","bubble":"jar","memory":"seed","water":"bed","harvest":"crop","path":"soil","bargain":"buyer","lab":"bottle"}.get(id,"crop")
	var art: Control=ui.artwork(board,scene_key if scene_key!="bottle" else "ingredient",100)
	art.variant="chef" if scene_key=="buyer" else "dill" if id=="catch" else "garden"
	ui.note(board,instructions[id])
	ui.soft_enter(board,0.17)
	ui.caption(box,say("Ход %d/%d · счёт %d","Move %d/%d · score %d") % [session.round+1,session.max_rounds,session.points])
	var hint: Label=ui.note(box,"")
	match id:
		"heat": hint.text=str(session.meter)
		"pack": hint.text=say("Заполнено %d/12","Filled %d/12") % session.meter
		"bubble","sort","path": hint.text=say("Цель: %d","Target: %d") % session.target
		"bargain": hint.text=say("Оценка: %d","Appraisal: %d") % (20+int(session.target)*4)
		"lab": hint.text="%d + %d + %d" % [session.target,session.board[0],session.board[1]]
		"memory":
			if session.round==0:
				hint.text=str(session.board)
				var live_session:=session
				ui.get_tree().create_timer(2.4 if not hard else 1.5).timeout.connect(func() -> void:
					if is_instance_valid(hint) and live_session==session: hint.text="••••••")
	var grid:=GridContainer.new()
	grid.columns=3
	grid.mouse_filter=Control.MOUSE_FILTER_PASS
	box.add_child(grid)
	var labels: Array=[]
	match id:
		"brine":
			var bar:=ProgressBar.new()
			bar.custom_minimum_size.y=25
			box.add_child(bar)
			var update:=func() -> void:
				if is_instance_valid(bar): bar.value=session.phase()
			ui.live.append(update)
			labels=[say("Стоп","Stop")]
		"catch","bubble","water": labels=session.board
		"heat": labels=[say("Холод","Cool"),say("Держать","Hold"),say("Нагреть","Heat")]
		"sort": labels=[0,1,2]
		"pack": labels=[3,5,8,9,11,12]
		"bargain": labels=[10,20,30,40,50,60]
		_: labels=[0,1,2,3,4,5]
	for index: int in range(labels.size()):
		var action: Button=ui.button(grid,str(labels[index]),func() -> void:
			session.act(index)
			ui.audio.effect("bubble" if id=="bubble" else "tab","interface")
			game_board(),true)
		action.custom_minimum_size=Vector2(92,54)
		if id in ["catch","harvest"]:
			var update:=func() -> void:
				if is_instance_valid(action): action.text=("● " if session.catch_index()==index else "○ ")+str(labels[index])
			ui.live.append(update)
			update.call()

func navigation() -> void:
	var box: VBoxContainer=ui.open_panel(say("Настроить вкладки","Customize tabs"))
	var options: Dictionary=game().state.settings
	var nav: Array=options.get("nav",[0,1,2,3,4]).duplicate()
	ui.note(box,say("Панель: %s","Preview: %s") % str(nav.map(func(id: Variant) -> String: return say(ui.TAB_RU[int(id)],ui.TAB_EN[int(id)]))))
	for index: int in range(7):
		var strip: HBoxContainer=ui.row(box)
		var present:=nav.find(index)
		ui.button(strip,say(ui.TAB_RU[index],ui.TAB_EN[index]),func() -> void:
			if present>=0 and nav.size()>1: nav.remove_at(present)
			elif present<0 and nav.size()<5: nav.append(index)
			options.nav=nav
			game().commit()
			navigation())
		if present>=0:
			ui.button(strip,"↑",func() -> void:
				if present>0:
					nav.remove_at(present)
					nav.insert(present-1,index)
					options.nav=nav
					game().commit()
					navigation())
			ui.button(strip,say("Значок","Icon"),func() -> void:
				var icons: Dictionary=options.get("nav_icons",{})
				var values:=["farm","jar","shop","book","gem","growth"]
				icons[str(index)]=values[(values.find(icons.get(str(index),""))+1)%values.size()]
				options.nav_icons=icons
				game().commit()
				navigation())
	ui.button(box,say("Иконки / подписи","Icons / labels"),func() -> void:
		options.icon_nav=not options.get("icon_nav",false)
		game().commit()
		navigation())
	ui.button(box,say("Сбросить настройки вкладок","Reset tabs"),func() -> void:
		options.erase("nav")
		options.erase("icon_nav")
		options.erase("nav_icons")
		game().commit()
		navigation())

func dev_action(action: Callable) -> void:
	if not owner(): return
	game().state.test_save=true
	action.call()
	game().commit()
	developer()

func developer() -> void:
	if not owner(): return
	var box: VBoxContainer=ui.open_panel("Developer Menu")
	var monitor: VBoxContainer=ui.card(box,ui.accent)
	ui.caption(monitor,"Live diagnostics",24)
	ui.note(monitor,"FPS %s · static %s MiB · nodes %s" % [Engine.get_frames_per_second(),roundi(Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0),Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	var search:=LineEdit.new()
	search.placeholder_text="Search / Enter"
	search.text=tool_query
	search.text_submitted.connect(func(value: String) -> void:
		tool_query=value
		developer())
	box.add_child(search)
	var commands := {
		"Wallet: +2500 coins":func() -> void: game().state.coins=int(game().state.coins)+2500,
		"Wallet: +40 diamonds":func() -> void: game().state.diamonds=int(game().state.diamonds)+40,
		"Inventory: +10 garden seeds":func() -> void: game().I.add(game().state,"seeds","garden",10),
		"Inventory: +10 tomato seeds":func() -> void: game().I.add(game().state,"seeds","tomato_river_trail",10),
		"Experience: +5 levels":func() -> void: game().state.xp=World.threshold(mini(World.MAX_LEVEL,game().level()+5)),
		"Time: +1 hour":func() -> void:
			game().wall_anchor+=3600
			game().advance(game().now+3600),
		"Time: finish crops and batches":func() -> void:
			for bed: Dictionary in game().state.beds+game().state.tomato_beds:
				if not bed.is_empty(): bed.end=game().now
			for batch: Dictionary in game().state.batches: batch.end=game().now,
		"Testing: add treasure chest":func() -> void: game().state.dig.chests+=1,
		"Testing: mutation event":func() -> void: game().start_event("mutation"),
		"Testing: market buff":func() -> void: game().Buffs.activate(game().state,game().catalog,"market","debug",game().now)}
	for title: String in commands:
		if tool_query.is_empty() or title.to_lower().contains(tool_query.to_lower()):
			ui.button(box,title,dev_action.bind(commands[title]))
	ui.button(box,"Diagnostics: save and automation",func() -> void:
		var info: VBoxContainer=ui.open_panel("Diagnostics")
		ui.note(info,JSON.stringify({"test_save":game().state.test_save,"automation":game().state.automation,"save_valid":game().save.validate(game().state),"batches":game().state.batches.size(),"stock":game().state.stock.size()},"  ")))
	ui.button(box,"Testing: mini-games",games.bind(false))

func admin_gate() -> void:
	if not owner(): return
	var box: VBoxContainer=ui.open_panel("Admin Panel")
	ui.note(box,say("Изменения применяются к конфигурации этой локальной сборки.","Changes apply to this build’s local configuration."))
	ui.button(box,say("Открыть редактор","Open editor"),admin,true)

func admin() -> void:
	if not owner(): return
	var helper:=preload("res://scripts/core/overrides.gd")
	var box: VBoxContainer=ui.open_panel("Admin Panel")
	var groups: Array=helper.LIMITS.keys()
	var filter:=OptionButton.new()
	for group: String in groups: filter.add_item(group)
	filter.select(groups.find(admin_group))
	filter.item_selected.connect(func(index: int) -> void:
		admin_group=groups[index]
		admin())
	box.add_child(filter)
	var search:=LineEdit.new()
	search.text=admin_query
	search.placeholder_text="Search ID / Enter"
	search.text_submitted.connect(func(value: String) -> void:
		admin_query=value
		admin())
	box.add_child(search)
	var count:=0
	for id: String in game().catalog.group(admin_group):
		if not admin_query.is_empty() and not id.contains(admin_query): continue
		ui.button(box,"%s · %s" % [ui.item(admin_group,id),id],admin_edit.bind(id))
		count+=1
		if count>=25: break
	ui.button(box,"Backups",backups)
	ui.button(box,"Export configuration",picker.bind(FileDialog.FILE_MODE_SAVE_FILE,"Export configuration","pickle-config.json",func(path: String) -> void:
		ui.finish(helper.write(helper.read(),path),"Configuration exported",false)))
	ui.button(box,"Import configuration",picker.bind(FileDialog.FILE_MODE_OPEN_FILE,"Import configuration","",func(path: String) -> void:
		var values:=helper.read(path)
		var confirm: VBoxContainer=ui.open_panel("Apply imported configuration?")
		ui.note(confirm,"%d groups" % values.size())
		ui.button(confirm,"Apply",func() -> void:
			if not values.is_empty() and helper.valid(game().catalog.data,values) and helper.write(values): game().catalog=game().Catalog.new()
			admin(),true)))
	ui.button(box,"Reset defaults",func() -> void:
		var confirm: VBoxContainer=ui.open_panel("Reset local overrides?")
		ui.button(confirm,"Reset",func() -> void:
			if helper.write({}): game().catalog=game().Catalog.new()
			admin(),true))

func admin_edit(id: String) -> void:
	if not owner(): return
	var helper:=preload("res://scripts/core/overrides.gd")
	var box: VBoxContainer=ui.open_panel(id)
	var preview: String={"crops":"crop","ingredients":"ingredient","mutations":"crop","recipes":"jar","vessels":"barrel","buyers":"buyer","themes":"farm"}.get(admin_group,"letter")
	var art: Control=ui.artwork(box,preview,132)
	art.variant=id
	var fields: Dictionary={}
	for field: String in helper.LIMITS[admin_group]:
		ui.note(box,field)
		var interval: Array=helper.LIMITS[admin_group][field]
		var input:=SpinBox.new()
		input.min_value=float(interval[0])
		input.max_value=float(interval[1])
		input.step=0.05 if field in ["speed","factor"] else 1
		input.value=float(game().catalog.row(admin_group,id).get(field,interval[0]))
		input.custom_minimum_size.y=44
		box.add_child(input)
		fields[field]=input
	ui.button(box,"Apply",func() -> void:
		var values:=helper.read()
		if not values.has(admin_group): values[admin_group]={}
		values[admin_group][id]={}
		for field: String in fields: values[admin_group][id][field]=fields[field].value
		if helper.valid(game().catalog.data,values) and helper.write(values):
			game().catalog=game().Catalog.new()
		admin(),true)

func decorations() -> void:
	var box: VBoxContainer=ui.open_panel(say("Декор фермы","Farm decorations"))
	for slot: int in range(3):
		var row: VBoxContainer=ui.card(box,ui.paper)
		ui.caption(row,say("Участок %d","Plot %d") % (slot+1))
		for id: String in World.DECOR:
			var spec: Array=World.DECOR[id]
			ui.button(row,"%s · %d" % [localized(spec[0]),spec[1]],func() -> void:
				ui.finish(World.set_decor(game(),ui.area,slot,id),say("Декор установлен","Decoration placed"))
				decorations())
		ui.button(row,say("Убрать","Remove"),func() -> void:
			ui.finish(World.set_decor(game(),ui.area,slot,""),say("Декор убран","Decoration removed"))
			decorations())

func reward_panel(title: String,subject: String) -> void:
	var box: VBoxContainer=ui.open_panel(title)
	var stage: VBoxContainer=ui.card(box,ui.accent)
	var object: Control=ui.artwork(stage,subject,170)
	ui.soft_enter(object,0.25)
	ui.caption(stage,title,24)
