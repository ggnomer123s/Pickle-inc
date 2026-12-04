extends RefCounted

const Secrets = preload("res://scripts/core/secrets.gd")
const AREA_CLUES := ["mail","tools","equipment","wholesale","gems","research","park","orchard"]
const TRADE_PATRONS := ["neighbor","chef","collector","archivist","violet","baker","sauce_chef"]
const CULINARY := ["dry","sauce","paste","smoke","ferment","brine"]

static func unlock(state: Dictionary,key: String,condition: bool,now: int) -> void:
	if condition: Secrets.record(state,key,now)

static func update(game: RefCounted) -> void:
	var s: Dictionary=game.state
	var now: int=game.now
	var discovered: Dictionary=s.discoveries
	for key: String in AREA_CLUES:
		unlock(s,"town_"+key,s.city_visits.has(key),now)
	for key: String in TRADE_PATRONS:
		unlock(s,"trade_"+key,int(s.sales.get(key,0))>=(1 if key in ["violet","collector","archivist"] else 3),now)
	var known_methods: Dictionary={}
	var tomatoes:=0
	var cucumbers:=0
	for key: String in discovered:
		if key.begins_with("techniques/"):
			known_methods[game.catalog.row("techniques",key.get_slice("/",1)).get("method","brine")]=true
		elif key.begins_with("crops/"):
			if game.World.crop_family(game.catalog,key.get_slice("/",1))=="tomato": tomatoes+=1
			else: cucumbers+=1
	for key: String in CULINARY: unlock(s,"process_"+key,known_methods.has(key),now)
	var dig: Dictionary=s.dig
	unlock(s,"beyond_first_note",discovered.has("treasure/note"),now)
	unlock(s,"beyond_fossil",discovered.has("treasure/fossil"),now)
	unlock(s,"beyond_empty_zone",dig.tiles.size()>=16,now)
	unlock(s,"beyond_four_zones",int(dig.zone)==3,now)
	unlock(s,"beyond_chest",int(dig.opens)>0,now)
	unlock(s,"beyond_spades",s.tools_owned.size()>=4,now)
	unlock(s,"beyond_echo",s.tools_owned.has("echo"),now)
	unlock(s,"beyond_duet",discovered.has("recipes/garden_duet"),now)
	unlock(s,"beyond_glass",discovered.has("crops/glass_tomato"),now)
	unlock(s,"beyond_first_tomato",tomatoes>0,now)
	unlock(s,"beyond_tomato_circle",tomatoes>=12,now)
	unlock(s,"beyond_cucumber_circle",cucumbers>=25,now)
	unlock(s,"beyond_open_gate",int(s.chapter)>=2,now)
	unlock(s,"beyond_fair",int(s.chapter_step)==5,now)
	unlock(s,"beyond_order",int(s.mixed_orders)>0,now)
	unlock(s,"beyond_order_regular",int(s.mixed_orders)>=7,now)
	unlock(s,"beyond_ten_jars",s.equipment.size()>=10,now)
	unlock(s,"beyond_one_hundred",int(s.production_total)>=100,now)
	unlock(s,"beyond_rare_sheet",game.World.recipe_count(game)>=30,now)
	unlock(s,"beyond_twin_gardens",s.tomato_beds.size()>=8 and s.beds.size()>=8,now)
	unlock(s,"beyond_evening_theme",s.farm_theme=="moon",now)
	unlock(s,"beyond_rainbow",s.theme_owned.size()>=12,now)
	unlock(s,"beyond_arcade",s.minigames.size()>=6,now)
	unlock(s,"beyond_brine_record",int(s.minigames.get("brine",{}).get("best",0))==3,now)
	unlock(s,"beyond_lab_record",int(s.minigames.get("lab",{}).get("best",0))==3,now)
	unlock(s,"beyond_double_machine",s.automation.get("1",{}).get("enabled",false) and s.automation.get("2",{}).get("enabled",false),now)
	unlock(s,"beyond_reputation",int(s.reputation)>=40,now)
	unlock(s,"beyond_central_hall",s.city_visits.size()>=16,now)
	unlock(s,"beyond_moonfair",discovered.has("events/moon") and discovered.has("events/tomato_fair"),now)
	unlock(s,"beyond_billionaire",int(s.coins)>=100000,now)
