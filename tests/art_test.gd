extends SceneTree

const ArtStyle=preload("res://scripts/ui/skin.gd")
const Gallery=preload("res://scripts/ui/gallery.gd")
const Title=preload("res://scenes/title.tscn")
const Main=preload("res://scenes/main.tscn")
const Profiles=preload("res://scripts/saving/profiles.gd")
const Game=preload("res://scripts/core/game.gd")

var checks:=0
var failures:=0
var prefix:="user://art-test-"+str(OS.get_process_id())

func _initialize() -> void:
	call_deferred("run")

func check(value: bool,description: String) -> void:
	checks+=1
	if not value:
		failures+=1
		printerr("FAIL: "+description)

func run() -> void:
	resources()
	await profiles()
	await layout()
	print("Art & Interface: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)

func resources() -> void:
	var catalog:=Game.Catalog.new()
	var atlas:=Gallery.texture("cultivars")
	var occupied: Dictionary={}
	var bad: Array[String]=[]
	for id: String in catalog.group("crops"):
		var cell:=Gallery.region(id)
		if not cell.has_area() or cell.end.x>atlas.get_width() or cell.end.y>atlas.get_height() or occupied.has(cell): bad.append(id)
		occupied[cell]=true
	check(bad.is_empty() and occupied.size()==250,"All existing cultivars have unique in-bounds atlas entries")
	for key: String in ["cucumber-garden","tomato-garden","market-square","workshop","portrait-neighbor","portrait-chef","portrait-collector","portrait-archivist","portrait-violet","portrait-baker","portrait-sauce_chef","jar","barrel","seed","spade","chest","letter","pot"]:
		check(Gallery.texture(key)!=null,"Texture exists and loads: "+key)
	for key: String in ["chest0","win0","level0","page0","market_air","kitchen_air","tomato_score","town_score"]:
		var stream:=load("res://assets/audio/"+key+".ogg") as AudioStreamOggVorbis
		check(stream!=null and stream.get_length()>0,"Audio imports and has samples: "+key)
	for mode: String in ["","black","night","neon","terminal","snow","zen"]:
		var palette:=ArtStyle.palette({"ui_style":mode})
		check(palette.paper!=palette.ink and ArtStyle.theme(palette).default_font!=null,"Theme contrast and named font for "+mode)
	check(ArtStyle.palette({"dark":true}).paper!=ArtStyle.palette({"dark":false}).paper,"Previous light and dark choices still map to themes")
	var target:=Gallery.fit(Rect2(0,0,400,100),Vector2(80,80))
	check(target==Rect2(150,0,100,100),"Square artwork is fitted without distortion")

func profiles() -> void:
	var slots:=Profiles.new(prefix)
	var real:=Game.new(slots.path(0),5000,16)
	real.state.coins=281
	real.state.chapter=2
	real.state.tomato_beds=[{},{},{},{}]
	check(real.persist(),"Legacy-path save is valid")
	check(slots.first_empty()==1 and slots.last_played()==0,"Legacy save is offered instead of being overwritten")
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(540,960)
	root.add_child(viewport)
	var menu: Control=Title.instantiate()
	menu.profiles=slots
	viewport.add_child(menu)
	for frame: int in range(300):
		if menu.page=="title": break
		await process_frame
	check(menu.page=="title" and menu.play!=null,"Threaded world load reaches the main menu")
	if menu.play==null:
		viewport.queue_free()
		await process_frame
		return
	menu.start(1,false,"Second garden")
	await process_frame
	check(is_instance_valid(menu.current_game),"New profile starts the existing game")
	check(menu.current_game.game.state.farm_name=="Second garden" and Game.new(slots.path(1)).state.chapter==1,"New game uses its own profile")
	check(Game.new(slots.path(0)).state.coins==281 and Game.new(slots.path(0)).state.chapter==2,"New game preserves existing wallet and second farm")
	menu.return_title()
	await process_frame
	check(menu.page=="title" and slots.last_played()==1,"Returning to menu selects the active profile")
	viewport.queue_free()
	await process_frame
	for name: String in [slots.path(0),slots.path(1),slots.path(1)+".bak",prefix+"-profiles.cfg"]:
		if FileAccess.file_exists(name): DirAccess.remove_absolute(ProjectSettings.globalize_path(name))

func layout() -> void:
	var screen: Control=Main.instantiate()
	screen.game=Game.new(prefix+"-ui.json",31000,5)
	screen.game.state.tutorial=6
	screen.game.state.settings.english=true
	screen.game.state.coins=182273244777
	Game.I.add(screen.game.state,"crops","garden",5,90)
	var view:=SubViewport.new()
	view.size=Vector2i(540,960)
	root.add_child(view)
	view.add_child(screen)
	screen.switch_tab(2)
	await process_frame
	await process_frame
	var numbers: Label=screen.find_child("CoinBalance",true,false)
	check(numbers.get_line_count()==1 and numbers.get_rect().size.x>0,"Large coin value stays horizontal")
	var given:=Game.I.find(screen.game.state,"crops","garden")
	screen.stock_selection=true
	screen.toggle_stock(int(given.uid))
	screen.protect_selected()
	check(given.locked and int(given.qty)==5,"Bulk inventory protection changes lock only")
	screen.graphics_panel()
	check(is_instance_valid(screen.modal),"Graphics options open for a known save")
	screen.close_panel()
	screen.visual_themes()
	screen._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not is_instance_valid(screen.modal),"Android Back closes a newly styled dialog")
	var pager: HBoxContainer=screen.pager(screen.content,1,21,func() -> void: pass,func() -> void: pass)
	await process_frame
	check(pager.get_child(1).get_line_count()==1 and pager.get_child(0).disabled,"Page number stays on one line and disables the unavailable arrow")
	screen.switch_tab(1)
	await process_frame
	check(screen.content.size.x<=screen.scroller.size.x+1,"Workshop fits the compact portrait viewport")
	view.queue_free()
	await process_frame
	if FileAccess.file_exists(prefix+"-ui.json"): DirAccess.remove_absolute(ProjectSettings.globalize_path(prefix+"-ui.json"))
