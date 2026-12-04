extends RefCounted

const I = preload("res://scripts/core/inventory.gd")
const MAX_LEVEL := 250
const SOILS := ["earth","sand","clay","rock","loam","ancient","crystal","violet"]
const TOOLS := {
	"basic":{"name":["Обычная лопата","Garden spade"],"cost":45,"level":2,"tier":1,"silk":false,"delay":16},
	"steel":{"name":["Стальная лопата","Steel spade"],"cost":165,"level":5,"tier":2,"silk":false,"delay":12},
	"silk":{"name":["Шёлковая лопата","Silk spade"],"cost":270,"level":8,"tier":2,"silk":true,"delay":12},
	"gold":{"name":["Золотая лопата","Golden spade"],"cost":1050,"level":16,"tier":3,"silk":true,"delay":8},
	"diamond":{"name":["Алмазная лопата","Diamond spade"],"cost":3200,"level":28,"tier":4,"silk":true,"delay":5},
	"echo":{"name":["Лопата эха","Echo spade"],"cost":8400,"level":45,"tier":5,"silk":true,"delay":4}
}
const DECOR := {"flowers":[["Клумба","Flowerbed"],38],"bench":[["Скамейка","Bench"],85],"lamp":[["Фонарь","Lantern"],100],"stone":[["Каменный знак","Stone marker"],135]}
const QUESTS := [
	{"title":["Письмо от Миры","A letter from Mira"],"line":["«Пекарне нужна первая банка. Угощение за мной!»","“The bakery needs its first jar. The treat is on me!”"],"goal":["Соберите любую партию солений.","Collect any batch of pickles."],"coins":75},
	{"title":["Сад за старой стеной","The garden beyond the wall"],"line":["Мира нашла старую карту. Чернила почему-то фиолетовые.","Mira found an old map. The ink is violet for some reason."],"goal":["Достигните уровня 4 и репутации 3.","Reach level 4 and reputation 3."],"coins":140},
	{"title":["Ключ от томатного двора","The courtyard key"],"line":["«Огород любит тех, кто умеет сохранять урожай до зимы».","“A garden favors those who can keep a harvest through winter.”"],"goal":["Уровень 8, репутация 6, шесть грядок и три открытых рецепта.","Level 8, reputation 6, six beds and three known recipes."],"coins":320},
	{"title":["Первый томатный сезон","The first tomato season"],"line":["Мира уже освободила полку рядом с хлебом.","Mira has cleared a shelf next to the bread."],"goal":["Соберите томаты, приготовьте томатный продукт и продайте его.","Harvest tomatoes, process them and sell a tomato product."],"coins":450},
	{"title":["Две фермы, один стол","Two gardens, one table"],"line":["Летняя ярмарка ждёт продукты из обоих садов.","The summer fair awaits produce from both gardens."],"goal":["Выполните смешанный городской заказ и откройте пять томатных рецептов.","Fill a mixed city order and discover five tomato recipes."],"coins":850}
]

static func defaults() -> Dictionary:
	return {"chapter":1,"chapter_step":0,"tomato_beds":[],"tomato_seed":"tomato_river_trail",
		"production_total":0,"tomato_sales":0,"mixed_orders":0,"city_visits":{},"town_order_at":0,
		"dig": {"zone":0,"tiles":{},"opens":0,"found":{},"next_seed":0,"chests":0},
		"tools_owned":[],"tool":"","theme_owned":["garden"],"farm_theme":"garden",
		"equipment":[],"equipment_serial":1,"technique":"brine_base","favorite_recipes":[],
		"automation":{},"automation_at":0,"minigames":{},"minigame_serial":1,
		"trade_history":[],"farm_decor":{},"test_save":false}

static func threshold(level: int) -> int:
	var previous := maxi(0,level-1)
	var extra := maxi(0,previous-9)
	return previous*60 + extra*(extra+1)*3

static func level(xp: int) -> int:
	var lo := 1
	var hi := MAX_LEVEL
	while lo < hi:
		var mid := (lo+hi+1)/2
		if threshold(mid) <= xp: lo = mid
		else: hi = mid-1
	return lo

static func crop_family(catalog: RefCounted,id: String) -> String:
	return catalog.row("crops",id).get("family","cucumber")

static func unlocked(game: RefCounted,id: String) -> bool:
	var spec: Dictionary = game.catalog.row("crops",id)
	if spec.get("family","cucumber") == "tomato" and int(game.state.chapter)<2: return false
	if id == "glass_tomato": return game.state.discoveries.has("crops/glass_tomato")
	return true

static func detect(game: RefCounted,group: String,id: String) -> void:
	var key := group+"/"+id
	if not game.state.discoveries.has(key):
		game.state.discoveries[key] = game.now

static func recipe_count(game: RefCounted,family := "") -> int:
	var total := 0
	for key: String in game.state.discoveries:
		if not key.begins_with("recipes/") or key == "recipes/wild": continue
		var id := key.get_slice("/",1)
		if family.is_empty() or game.catalog.row("recipes",id).get("family","cucumber") == family: total += 1
	return total

static func quest_ready(game: RefCounted) -> bool:
	var state: Dictionary = game.state
	match int(state.chapter_step):
		0: return int(state.production_total)>0 or recipe_count(game)>1
		1: return game.level()>=4 and int(state.reputation)>=3
		2: return game.level()>=8 and int(state.reputation)>=6 and state.beds.size()>=6 and recipe_count(game)>=3
		3: return int(state.tomato_sales)>0 and recipe_count(game,"tomato")>0
		4: return int(state.mixed_orders)>0 and recipe_count(game,"tomato")>=5
	return false

static func quest_claim(game: RefCounted) -> bool:
	if not quest_ready(game): return false
	var state: Dictionary = game.state
	var step := int(state.chapter_step)
	if step == 2:
		if not I.add(state,"seeds","tomato_river_trail",6): return false
		state.chapter = 2
		state.tomato_beds = [{},{},{},{}]
		state.theme_owned.append("tomato")
	state.chapter_step = step+1
	state.coins = int(state.coins)+int(QUESTS[step].coins)
	state.xp = int(state.xp)+65+step*25
	state.diamonds = int(state.diamonds)+2
	detect(game,"story",str(step))
	return true

static func mixed_order(game: RefCounted) -> bool:
	var state: Dictionary = game.state
	if int(state.chapter)<2 or game.now<int(state.town_order_at): return false
	var cucumber: Dictionary
	var tomato: Dictionary
	for lot: Dictionary in state.stock:
		if lot.kind != "recipes" or lot.locked or int(lot.qty)<2 or int(lot.quality)<55: continue
		if not state.buyer.is_empty() and int(state.buyer.uid)==int(lot.uid): continue
		if crop_family(game.catalog,lot.crop)=="tomato": tomato=lot
		else: cucumber=lot
	if tomato.is_empty() or cucumber.is_empty(): return false
	var pay: int = (game.Market.value(state,game.catalog,tomato,game.now)+game.Market.value(state,game.catalog,cucumber,game.now))*2+22
	I.take(state,tomato,2)
	I.take(state,cucumber,2)
	state.coins = int(state.coins)+pay
	state.xp = int(state.xp)+56
	state.reputation = int(state.reputation)+2
	state.mixed_orders = int(state.mixed_orders)+1
	state.town_order_at = game.now+360
	return true

static func buy_tool(game: RefCounted,id: String) -> bool:
	var spec: Dictionary = TOOLS.get(id,{})
	var state: Dictionary = game.state
	if spec.is_empty() or state.tools_owned.has(id) or game.level()<int(spec.level) or int(state.coins)<int(spec.cost): return false
	if id == "echo" and not state.discoveries.has("treasure/fossil"): return false
	state.coins = int(state.coins)-int(spec.cost)
	state.tools_owned.append(id)
	state.tool = id
	detect(game,"tools",id)
	return true

static func expand_dig(game: RefCounted) -> bool:
	var dig: Dictionary = game.state.dig
	var next := int(dig.zone)+1
	var price := 100*next*next
	if next>3 or game.level()<4*next or int(game.state.coins)<price: return false
	game.state.coins = int(game.state.coins)-price
	dig.zone = next
	return true

static func tile_soil(zone: int,index: int) -> int:
	return mini(7,zone*2+index%3)

static func dig_tile(game: RefCounted,zone: int,index: int) -> String:
	var state: Dictionary = game.state
	var dig: Dictionary = state.dig
	var key := "%d/%d" % [zone,index]
	var tool: Dictionary = TOOLS.get(state.tool,{})
	if zone<0 or zone>int(dig.zone) or index<0 or index>=16 or dig.tiles.has(key) or tool.is_empty(): return ""
	var soil := tile_soil(zone,index)
	var tier := 1+soil/2
	if int(tool.tier)<tier or game.now<int(dig.get("ready_at",0)): return ""
	var roll := posmod(hash("pickle-garden:%s:%d" % [key,int(dig.next_seed)]),100)
	var reward := "coin"
	if roll<17:
		if not I.add(state,"seeds","garden",2): return ""
		reward = "seeds"
	elif roll<28:
		if not I.add(state,"supplies","fertilizer",1): return ""
		reward = "fertilizer"
	elif roll<36:
		dig.chests = int(dig.chests)+1
		reward = "chest"
	elif roll<43:
		state.diamonds = int(state.diamonds)+1
		reward = "diamond"
	elif roll<51 and soil>=2:
		reward = "fossil"
	elif roll<60 and soil>=4:
		reward = "note"
	else:
		state.coins = int(state.coins)+10+soil*7
	dig.tiles[key] = reward
	dig.ready_at = game.now+int(tool.delay)
	dig.found[reward] = int(dig.found.get(reward,0))+1
	state.xp = int(state.xp)+8+soil*2
	detect(game,"treasure",reward)
	return reward

static func open_chest(game: RefCounted) -> bool:
	var dig: Dictionary = game.state.dig
	if int(dig.chests)<1: return false
	dig.chests = int(dig.chests)-1
	dig.opens = int(dig.opens)+1
	game.state.coins = int(game.state.coins)+45+int(dig.opens)*3
	game.state.diamonds = int(game.state.diamonds)+1
	return true

static func buy_theme(game: RefCounted,id: String) -> bool:
	var spec: Dictionary = game.catalog.row("themes",id)
	if spec.is_empty(): return false
	if not game.state.theme_owned.has(id):
		if game.level()<int(spec.level) or int(game.state.diamonds)<int(spec.cost): return false
		game.state.diamonds = int(game.state.diamonds)-int(spec.cost)
		game.state.theme_owned.append(id)
	game.state.farm_theme = id
	detect(game,"themes",id)
	return true

static func secret_tomato(game: RefCounted) -> bool:
	if int(game.state.chapter_step)<5 or not game.state.discoveries.has("treasure/fossil") or game.state.discoveries.has("story/glass_seed"): return false
	if not I.add(game.state,"seeds","glass_tomato",1): return false
	detect(game,"story","glass_seed")
	return true


static func set_decor(game: RefCounted,area: int,slot: int,id: String) -> bool:
	if area<1 or area>int(game.state.chapter) or slot<0 or slot>2: return false
	var key := "%d/%d" % [area,slot]
	var prev: String=game.state.farm_decor.get(key,"")
	if id==prev: return false
	if id.is_empty():
		game.state.farm_decor.erase(key)
		return true
	if not DECOR.has(id) or int(game.state.coins)<int(DECOR[id][1]): return false
	game.state.coins=int(game.state.coins)-int(DECOR[id][1])
	game.state.farm_decor[key]=id
	return true
