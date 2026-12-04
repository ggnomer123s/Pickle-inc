extends SceneTree

const Main = preload("res://scenes/main.tscn")
const Title = preload("res://scenes/title.tscn")
const Game = preload("res://scripts/core/game.gd")
const Profiles = preload("res://scripts/saving/profiles.gd")

class OwnerPreview extends "res://scripts/ui/beyond_ui.gd":
	func owner() -> bool:
		return true

var viewport: SubViewport
var display_size := Vector2i(540,1170)
var output := "/workspace/scratch/pickle-art-review"
var english := false

func _initialize() -> void:
	call_deferred("render_all")

func render_all() -> void:
	var arguments:=OS.get_cmdline_user_args()
	if not arguments.is_empty(): output=arguments[0]
	if arguments.size()>1 and arguments[1]=="compact":
		display_size=Vector2i(540,960)
		english=true
	DirAccess.make_dir_recursive_absolute(output)
	viewport=SubViewport.new()
	viewport.size=display_size
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var startup: Control=Title.instantiate()
	startup.profiles=Profiles.new("user://art-audit")
	startup.profiles.preferences={"english":english,"motion":false}
	viewport.add_child(startup)
	for index: int in range(180):
		if startup.page=="title": break
		await process_frame
	await shot("01-title")
	startup.new_profile()
	await shot("02-new-profile")
	startup.sound.shutdown()
	startup.queue_free()
	await process_frame

	var screen: Control=Main.instantiate()
	screen.game=Game.new("user://art-audit-game.json",200000,18)
	var game: RefCounted=screen.game
	var s: Dictionary=game.state
	s.coins=23485
	s.diamonds=31
	s.xp=Game.World.threshold(17)+26
	s.tutorial=6
	s.chapter=2
	s.chapter_step=3
	s.tomato_beds=[{},{},{},{},{},{}]
	s.settings.english=english
	s.settings.motion=false
	s.discoveries["crops/garden"]=game.now
	s.discoveries["crops/long"]=game.now
	s.discoveries["crops/tomato_river_trail"]=game.now
	s.discoveries["recipes/garlic"]=game.now
	s.discoveries["recipes/tomato_plain_brine"]=game.now
	s.beds.append_array([{},{}])
	Game.Farm.plant(s,game.catalog,0,"garden",game.now-70)
	Game.Farm.plant(s,game.catalog,1,"garden",game.now-20)
	Game.Farm.water(s,1,game.now)
	Game.I.add(s,"seeds","tomato_river_trail",5)
	Game.Farm.plant(s,game.catalog,0,"tomato_river_trail",game.now-65,2)
	Game.I.add(s,"crops","garden",4,78)
	Game.I.add(s,"crops","tomato_river_trail",5,84)
	Game.I.add(s,"recipes","garlic",3,95,"","garden")
	Game.I.add(s,"ingredients","pepper",4)
	Game.World.buy_tool(game,"silk")
	Game.World.dig_tile(game,0,0)
	var lot:=Game.I.find(s,"crops","garden")
	Game.Kitchen.start(s,game.catalog,int(lot.uid),2,["water","salt","garlic"],"jar",true,game.now)
	viewport.add_child(screen)
	screen.beyond=OwnerPreview.new(screen)
	await shot("03-cucumber-farm")
	screen.select_area(2)
	await shot("04-tomato-farm")
	screen.select_area(1)
	screen.switch_tab(1)
	screen.mix=["water","dill","garlic"]
	screen.render()
	await shot("05-workshop")
	screen.switch_tab(2)
	await shot("06-inventory")
	var jar:=Game.I.find(s,"recipes","garlic")
	Game.Market.find_buyer(s,game.catalog,jar,1,game.level(),game.rng,game.now)
	screen.switch_tab(3)
	await shot("07-market")
	screen.switch_tab(4)
	await shot("08-shop")
	screen.switch_tab(5)
	await shot("09-town")
	screen.beyond.themes()
	await shot("10-diamond-shop")
	screen.close_panel()
	screen.switch_tab(6)
	await shot("11-dig")
	screen.show_book()
	await shot("12-collection")
	screen.beyond.automation()
	await shot("13-automation")
	screen.beyond.begin_game("bubble",false)
	await shot("14-minigame")
	screen.settings()
	await shot("15-settings")
	screen.beyond.developer()
	await shot("16-developer")
	screen.beyond.admin()
	await shot("17-admin")
	s.settings.ui_style="black"
	screen.close_panel()
	screen.switch_tab(0)
	await shot("18-amoled")
	screen.audio.shutdown()
	viewport.queue_free()
	for frame: int in range(8): await process_frame
	quit()

func shot(id: String) -> void:
	for index: int in range(4): await process_frame
	await RenderingServer.frame_post_draw
	var image:=viewport.get_texture().get_image()
	if image.save_png(output.path_join(id+".png"))!=OK:
		push_error("Screenshot failed: "+id)
