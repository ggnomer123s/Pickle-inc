extends Control

const Game = preload("res://scripts/core/game.gd")
const Profiles = preload("res://scripts/saving/profiles.gd")
const ArtStyle = preload("res://scripts/ui/skin.gd")
const PanelScene = preload("res://scripts/ui/painted_scene.gd")
const Gallery = preload("res://scripts/ui/gallery.gd")
const Sound = preload("res://scripts/ui/garden_audio.gd")
const Scroll = preload("res://scripts/ui/touch_scroll.gd")
const GAME_PATH := "res://scenes/main.tscn"
const BRAND = preload("res://assets/art/mark.svg")

var profiles := Profiles.new()
var play: PackedScene
var current_game: Control
var sound: Node
var scene: Control
var stack: VBoxContainer
var fills: ProgressBar
var starter: TextureRect
var page := ""
var palette: Dictionary

func _ready() -> void:
	if profiles.preferences.is_empty():
		var previous: Dictionary=profiles.state(profiles.last_played()).get("settings",{})
		for key: String in ["english","dark","sound","music","master","ambience","interface","motion","particles","ui_style"]:
			if previous.has(key): profiles.preferences[key]=previous[key]
	sound=Sound.new()
	add_child(sound)
	resized.connect(adjust)
	loading()
	var status:=ResourceLoader.load_threaded_request(GAME_PATH)
	if status!=OK:
		play=load(GAME_PATH) as PackedScene
		show_title()

func lang(ru: String,en: String) -> String:
	return en if profiles.preferences.get("english",false) else ru

func _process(_delta: float) -> void:
	if is_instance_valid(current_game) or play!=null or page!="loading": return
	var progress: Array=[]
	var state:=ResourceLoader.load_threaded_get_status(GAME_PATH,progress)
	if not progress.is_empty():
		fills.value=float(progress[0])*100.0
		starter.modulate=Color(1,1,1,0.2+float(progress[0])*0.8)
	if state==ResourceLoader.THREAD_LOAD_LOADED:
		play=ResourceLoader.load_threaded_get(GAME_PATH) as PackedScene
		show_title()
	elif state in [ResourceLoader.THREAD_LOAD_INVALID_RESOURCE,ResourceLoader.THREAD_LOAD_FAILED]:
		label(stack,lang("Не удалось загрузить игру","The game could not be loaded"),22)
		set_process(false)

func layout(next: String, chapters := 1) -> void:
	page=next
	if is_instance_valid(scene):
		remove_child(scene)
		scene.queue_free()
	palette=ArtStyle.palette(profiles.preferences,chapters)
	theme=ArtStyle.theme(palette)
	scene=Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scene)
	var color:=ColorRect.new()
	color.color=palette.bg
	color.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.add_child(color)
	var painting:=PanelScene.new()
	painting.art="tomato-garden" if chapters==2 else "cucumber-garden"
	painting.shade=0.72
	painting.motion=profiles.preferences.get("motion",true)
	painting.particles=profiles.preferences.get("particles",true)
	painting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.add_child(painting)
	var wrapper:=MarginContainer.new()
	wrapper.name="Safe"
	scene.add_child(wrapper)
	wrapper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroller:=Scroll.new()
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroller.scroll_deadzone=12
	wrapper.add_child(scroller)
	stack=VBoxContainer.new()
	stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical=Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation",10)
	scroller.add_child(stack)
	adjust()
	sound.configure(profiles.preferences,true,"",chapters,false,0)

func card(parent: Node,color: Color) -> VBoxContainer:
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",ArtStyle.flat(color,22,16,palette.line,5))
	parent.add_child(panel)
	var contents:=VBoxContainer.new()
	contents.add_theme_constant_override("separation",9)
	panel.add_child(contents)
	return contents

func label(parent: Node,value: String,font_size: int,color:=Color.TRANSPARENT) -> Label:
	var node:=Label.new()
	node.text=value
	node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	node.add_theme_font_size_override("font_size",font_size)
	if font_size>=24: node.add_theme_font_override("font",ArtStyle.DISPLAY)
	node.add_theme_color_override("font_color",palette.ink if color==Color.TRANSPARENT else color)
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node

func action(parent: Node,title: String,run: Callable,main := false) -> Button:
	var button:=Button.new()
	button.text=title
	ArtStyle.button(button,palette,main)
	parent.add_child(button)
	button.pressed.connect(func() -> void:
		sound.effect("click","interface")
		run.call())
	return button

func space(amount: int) -> void:
	var spacer:=Control.new()
	spacer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	spacer.custom_minimum_size.y=amount
	stack.add_child(spacer)

func brand_block() -> void:
	var marker:=TextureRect.new()
	marker.texture=BRAND
	marker.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	marker.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	marker.custom_minimum_size.y=112
	marker.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_child(marker)
	var name:=label(stack,"Pickle Inc.",58,Color("#FFF5D8"))
	name.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	name.add_theme_constant_override("outline_size",8)
	name.add_theme_color_override("font_outline_color",Color("#29442E"))
	var sub:=label(stack,lang("Сад. Рассол. Истории.","Tend. Preserve. Discover."),18,Color("#FFF3D7"))
	sub.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_constant_override("outline_size",5)
	sub.add_theme_color_override("font_outline_color",Color("#29442E"))

func loading() -> void:
	layout("loading")
	space(115)
	brand_block()
	var box:=card(stack,palette.paper)
	starter=TextureRect.new()
	starter.texture=Gallery.texture("cucumber")
	starter.custom_minimum_size.y=87
	starter.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	starter.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(starter)
	fills=ProgressBar.new()
	fills.custom_minimum_size.y=12
	box.add_child(fills)
	var tips: Array[String]=[lang("Полив ускоряет рост.","Watering speeds growth."),lang("На почте ждут письма от соседей.","Your neighbors leave letters at the post office."),lang("Для каждой банки найдётся покупатель. Некоторые долго торгуются.","Every jar has a buyer. Some just like to haggle.")]
	label(box,tips[randi_range(0,tips.size()-1)],17,palette.muted)

func show_title() -> void:
	var continued:=profiles.last_played()
	var snapshot:=profiles.state(continued)
	layout("title",int(snapshot.get("chapter",1)))
	space(clampi(int(size.y*0.12),70,142))
	brand_block()
	space(11)
	var box:=card(stack,palette.paper)
	var play_button:=action(box,lang("Продолжить","Continue"),func() -> void: start(continued),true)
	play_button.disabled=continued<0
	if continued>=0:
		label(box,lang("Уровень %d · Глава %d","Level %d · Chapter %d") % [Game.World.level(int(snapshot.xp)),int(snapshot.get("chapter",1))],17,palette.muted).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	action(box,lang("Новая игра","New game"),new_profile)
	action(box,lang("Загрузить сохранение","Load save"),show_profiles)
	var pair:=HBoxContainer.new()
	pair.add_theme_constant_override("separation",8)
	box.add_child(pair)
	action(pair,lang("Настройки","Settings"),settings)
	action(pair,lang("Об игре","About"),about)
	space(14)

func show_profiles() -> void:
	layout("profiles")
	space(30)
	var box:=card(stack,palette.paper)
	label(box,lang("Фермы","Farm profiles"),31)
	var count:=0
	for id: int in range(Profiles.LIMIT):
		var s:=profiles.state(id)
		if s.is_empty(): continue
		count+=1
		var row:=card(box,palette.soft)
		var paint:=PanelScene.new()
		paint.art="tomato-garden" if int(s.get("chapter",1))==2 else "cucumber-garden"
		paint.motion=false
		paint.custom_minimum_size.y=95
		row.add_child(paint)
		label(row,str(s.get("farm_name",lang("Ферма %d","Farm %d") % (id+1))),23)
		var chapter:=int(s.get("chapter",1))
		label(row,lang("Ур. %d · глава %d · рецептов %d","Lv. %d · Chapter %d · Recipes %d") % [Game.World.level(int(s.xp)),chapter,s.discoveries.keys().filter(func(key: Variant) -> bool: return str(key).begins_with("recipes/")).size()],16)
		label(row,Time.get_datetime_string_from_unix_time(int(s.saved),true),15,palette.muted)
		action(row,lang("Открыть","Open"),start.bind(id),true)
	if count==0: label(box,lang("Сохранений ещё нет.","No saved farms yet."),18)
	var empty:=profiles.first_empty()
	if empty>=0: action(box,lang("Импортировать файл в отдельный профиль","Import file into a separate profile"),start.bind(empty,true))
	action(box,lang("Назад","Back"),show_title)

func new_profile() -> void:
	layout("new")
	space(45)
	var box:=card(stack,palette.paper)
	label(box,lang("Новая ферма","New farm"),31)
	var vacant:=profiles.first_empty()
	if vacant<0:
		label(box,lang("Все слоты заняты.","All profile slots are occupied."),19)
	else:
		var name:=LineEdit.new()
		name.placeholder_text=lang("Название фермы","Farm name")
		name.max_length=34
		name.custom_minimum_size.y=50
		box.add_child(name)
		action(box,lang("Начать","Start"),func() -> void: start(vacant,false,name.text.strip_edges()),true)
	action(box,lang("Назад","Back"),show_title)

func start(id: int,import_file := false,farm_name := "") -> void:
	if play==null or not profiles.valid(id): return
	if is_instance_valid(current_game): return
	current_game=play.instantiate()
	current_game.game=Game.new(profiles.path(id))
	if profiles.state(id).is_empty():
		for key: String in profiles.preferences: current_game.game.state.settings[key]=profiles.preferences[key]
		if not farm_name.is_empty(): current_game.game.state.farm_name=farm_name
	profiles.select(id)
	if is_instance_valid(scene): scene.hide()
	sound.suspend(true)
	add_child(current_game)
	current_game.exit_to_title.connect(return_title)
	if import_file: current_game.beyond.import_backup.call_deferred()
	else: current_game.game.persist()

func return_title() -> void:
	for key: String in ["english","dark","sound","music","master","ambience","interface","motion","particles","ui_style"]:
		if current_game.game.state.settings.has(key):
			profiles.preferences[key]=current_game.game.state.settings[key]
	profiles.persist()
	current_game.audio.shutdown()
	current_game.queue_free()
	current_game=null
	sound.suspend(false)
	show_title()

func settings() -> void:
	layout("settings")
	space(32)
	var box:=card(stack,palette.paper)
	label(box,lang("Настройки меню","Menu settings"),30)
	for key: String in ["english","dark","music_enabled","motion"]:
		var value: bool=profiles.preferences.get(key,key in ["music_enabled","motion"])
		var title: Dictionary={"english":lang("Язык: русский","Language: English"),"dark":lang("Тёмное оформление","Dark palette"),"music_enabled":lang("Музыка","Music"),"motion":lang("Движение","Motion")}
		action(box,title[key]+(" · ✓" if value else ""),func() -> void:
			profiles.preferences[key]=not value
			if key=="music_enabled": profiles.preferences.music=0.45 if not value else 0.0
			profiles.persist()
			settings())
	action(box,lang("Назад","Back"),show_title)

func about() -> void:
	layout("about")
	space(60)
	var box:=card(stack,palette.paper)
	label(box,"Pickle Inc.",38)
	label(box,lang("Art & Interface Update · 2.1.0","Art & Interface Update · 2.1.0"),18)
	label(box,lang("Уютная офлайн-ферма о выращивании, засолке и маленьких тайнах соседей.","A cozy offline farm about growing, preserving and the small mysteries of neighbors."),19)
	action(box,lang("Назад","Back"),show_title)

func adjust() -> void:
	if not is_instance_valid(scene): return
	var safe := scene.get_node_or_null("Safe") as MarginContainer
	if safe==null: return
	var offsets:=Vector4(24,14,24,14)
	if OS.get_name()=="Android":
		var system:=DisplayServer.get_display_safe_area()
		var window:=Rect2i(DisplayServer.window_get_position(),DisplayServer.window_get_size())
		var visible:=system.intersection(window)
		if visible.has_area():
			var scale_factor:=size/Vector2(window.size)
			var low:=Vector2(visible.position-window.position)*scale_factor
			var high:=Vector2(window.end-visible.end)*scale_factor
			offsets+=Vector4(low.x,low.y,high.x,high.y)
	safe.offset_left=offsets.x
	safe.offset_top=offsets.y
	safe.offset_right=-offsets.z
	safe.offset_bottom=-offsets.w

func _notification(what: int) -> void:
	if is_instance_valid(sound):
		if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]: sound.suspend(true)
		if what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN]:
			sound.suspend(is_instance_valid(current_game))
			adjust.call_deferred()
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and not is_instance_valid(current_game) and play!=null and page!="title":
		show_title()
