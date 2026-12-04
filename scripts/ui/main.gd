extends Control

signal exit_to_title

const ArtStyle = preload("res://scripts/ui/skin.gd")
const Beyond = preload("res://scripts/ui/beyond_ui.gd")
const Game = preload("res://scripts/core/game.gd")
const Gesture = preload("res://scripts/ui/bed_gesture.gd")
const Audio = preload("res://scripts/ui/garden_audio.gd")
const Painting = preload("res://scripts/ui/painted_scene.gd")
const Art = preload("res://scripts/ui/art.gd")
const TAB_RU := ["Ферма","Засолка","Склад","Рынок","Магазин","Город","Огород","Ещё"]
const TAB_EN := ["Farm","Kitchen","Storage","Market","Shop","Town","Dig","More"]
const GLOSSARY := ["crops","tomatoes","mutations","seeds","recipes","techniques","tools","vessels","ingredients","supplies","buyers","city","treasure","minigames","events","buffs","themes","story","secrets"]

var game := Game.new()
var tab := 0
var root: VBoxContainer
var content: VBoxContainer
var scroller: ScrollContainer
var modal: Control
var modal_frame: MarginContainer
var discovery_count := 0
var displayed_coins := -1
var shown_level := 0
var last_action_time := 0
var feedback_until := 0
var feedback_label: Control
var feedback_bed := -1
var feedback_kind := ""
var audio: Node
var select_mode := false
var selected_beds: Array[int] = []
var last_harvest := -1
var beyond: RefCounted
var area := 1
var bed_page := 0
var jar_slot := 0
var shop_cart: Array = []
var last_diamonds := 0
var violet_celebrated := false
var block_bed_until := 0
var ambient_clock := 0.0
var live: Array[Callable] = []
var banner := ""
var elapsed := 0.0
var since_save := 0.0
var selected_lot := -1
var mix: Array = ["water","salt"]
var vessel := "jar"
var slow := true
var stock_filter := ""
var query := ""
var sort_stock := false
var shop_page := 0
var book_section := "crops"
var book_page := 0
var stock_page := 0
var cream: Color
var paper: Color
var ink: Color
var muted: Color
var green := Color("#426b45")
var accent: Color
var title_font := ArtStyle.DISPLAY
var style: Dictionary
var notifications: Array[String] = []
var compact_kitchen := false
var kitchen_page_index := 0
var kitchen_order := 0
var stock_compact := false
var stock_selection := false
var selected_stock: Array[int]=[]
var stock_order := 0

func _ready() -> void:
	Engine.max_fps = int(game.state.settings.get("max_fps",60))
	beyond = Beyond.new(self)
	audio = Audio.new()
	add_child(audio)
	last_diamonds = int(game.state.diamonds)
	violet_celebrated = game.state.discoveries.has("secrets/purple")
	game.changed.connect(render)
	discovery_count = game.state.discoveries.size()
	resized.connect(apply_safe_area)
	render()
	if not game.report.is_empty() and int(game.report.crops)+int(game.report.pickles)+int(game.report.sold)+int(game.report.automation.harvests)+int(game.report.automation.batches)>0:
		var box := open_panel(trx("Пока вас не было","While you were away"))
		note(box,trx("Созрело огурцов: %d\nГотово банок: %d\nПродано: %d · +%d монет","Cucumbers matured: %d\nJars ready: %d\nSold: %d · +%d coins") % [game.report.crops,game.report.pickles,game.report.sold,game.report.coins])
		note(box,trx("Автосбор: %s · автопартии: %s","Auto harvest: %s · auto batches: %s") % [game.report.automation.harvests,game.report.automation.batches])
		if int(game.state.chapter)>=2:
			note(box,trx("Созрело: огурцы — %d, томаты — %d","Ripened: cucumber — %d, tomato — %d") % [game.report.cucumber_ready,game.report.tomato_ready])

func _process(delta: float) -> void:
	elapsed += delta
	ambient_clock += delta
	if ambient_clock > 8.0:
		ambient_clock = 0.0
		if tab == 0: audio.effect("leaf","ambience")
		if tab == 1 and not game.state.batches.is_empty(): audio.effect("bubble","ambience")
	since_save += delta
	if elapsed < 0.25:
		return
	elapsed = 0
	var event_before: String = game.state.event.id
	var had_buyer: bool = not game.state.buyer.is_empty()
	var report := game.advance(game.read_time())
	if int(report.sold) > 0 or game.offline_buffs_changed or event_before != game.state.event.id or (had_buyer and game.state.buyer.is_empty()):
		if int(report.sold) > 0:
			banner = trx("Продано на рынке · +%d","Market sale · +%d") % report.coins
		game.commit()
	if is_instance_valid(feedback_label) and feedback_until > 0 and Time.get_ticks_msec() >= feedback_until:
		feedback_label.queue_free()
		feedback_label = null
		banner = ""
		feedback_until = 0
	for refresh: Callable in live:
		refresh.call()
	if since_save >= 12.0:
		since_save = 0
		game.persist()
		beyond.maybe_backup()

func _notification(what: int) -> void:
	if is_instance_valid(audio):
		if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]: audio.suspend(true)
		if what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN]: audio.suspend(false)
	if what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_WM_WINDOW_FOCUS_IN]:
		apply_safe_area.call_deferred()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(root):
		if is_instance_valid(modal): close_panel()
		elif tab != 0: switch_tab(0)
		else:
			var box := open_panel(trx("Выйти из игры?","Leave the game?"))
			button(box,trx("Сохранить и выйти","Save and quit"),func() -> void:
				game.persist()
				get_tree().quit(),true)
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_CLOSE_REQUEST] and is_instance_valid(game):
		game.advance(game.read_time())
		game.persist()

func trx(ru: String, en: String) -> String:
	return en if game.state.settings.english else ru

func item(section: String,id: String) -> String:
	if section == "seeds": section = "crops"
	if section == "supplies": return trx("Удобрение","Fertilizer")
	return game.catalog.label(section,id,game.state.settings.english)

func palette() -> void:
	style=ArtStyle.palette(game.state.settings,area,Game.Secrets.story(game.state)>=4)
	cream=style.bg
	paper=style.paper
	ink=style.ink
	muted=style.muted
	accent=style.soft
	green=style.main

func form_theme() -> Theme:
	return ArtStyle.theme(style)

func surface(color: Color, radius := 16, pad := 12) -> StyleBoxFlat:
	return ArtStyle.flat(color,radius,pad)

func column(parent: Node, spacing := 9) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.mouse_filter = Control.MOUSE_FILTER_PASS
	node.add_theme_constant_override("separation",spacing)
	parent.add_child(node)
	return node

func row(parent: Node, spacing := 8) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.mouse_filter = Control.MOUSE_FILTER_PASS
	node.add_theme_constant_override("separation",spacing)
	parent.add_child(node)
	return node

func card(parent: Node, color: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var skin := ArtStyle.flat(color,18,12,style.line,3)
	panel.add_theme_stylebox_override("panel",skin)
	parent.add_child(panel)
	return column(panel)

func caption(parent: Node, value: String, font_size := 22, color := Color.TRANSPARENT) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",font_size)
	if font_size >= 22: label.add_theme_font_override("font",title_font)
	label.add_theme_color_override("font_color",ink if color == Color.TRANSPARENT else color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func note(parent: Node,value: String) -> Label:
	return caption(parent,value,18,muted)

func button(parent: Node, title: String, action: Callable, main := false) -> Button:
	var node := Button.new()
	node.text = title
	ArtStyle.button(node,style,main)
	node.pressed.connect(func() -> void:
		var stamp := Time.get_ticks_msec()
		if DisplayServer.get_name() != "headless" and stamp-last_action_time < 180:
			return
		last_action_time = stamp
		action.call())
	if game.state.settings.sound:
		node.pressed.connect(click_sound)
	parent.add_child(node)
	return node

func render() -> void:
	if is_instance_valid(audio):
		audio.configure(game.state.settings,tab == 0,game.state.event.id,area,tab == 5,tab)
	var scroll := scroller.scroll_vertical if is_instance_valid(scroller) else 0
	live.clear()
	for child: Node in get_children():
		if child != modal and child is Control:
			remove_child(child)
			child.queue_free()
	palette()
	theme = form_theme()
	var background := ColorRect.new()
	background.color = cream
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	root = column(self,12)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	apply_safe_area()
	var top := row(root,7)
	var brand := caption(top,"Pickle Inc.",25)
	brand.autowrap_mode = TextServer.AUTOWRAP_OFF
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icon_action(top,"growth",trx("Усиления","Boosts"),show_buffs)
	icon_action(top,"book",trx("Коллекция","Collection"),show_book)
	icon_action(top,"bell",trx("Уведомления","Notifications"),notification_panel)
	icon_action(top,"gear",trx("Настройки","Settings"),settings)
	var wallet := card(root,accent)
	var balance := row(wallet,9)
	var coin := TextureRect.new()
	coin.texture = icon("coin")
	coin.modulate = ink
	coin.custom_minimum_size = Vector2(26,26)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	balance.add_child(coin)
	var money := caption(balance,compact_coins(int(game.state.coins)),26)
	money.name = "CoinBalance"
	money.autowrap_mode = TextServer.AUTOWRAP_OFF
	money.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	money.tooltip_text = trx("%d монет","%d coins") % int(game.state.coins)
	money.mouse_filter=Control.MOUSE_FILTER_PASS
	money.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed: wallet_details())
	if int(game.state.diamonds) > 0:
		var gem := TextureRect.new()
		gem.texture = icon("gem")
		gem.modulate = Color("#b27bc8")
		gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		balance.add_child(gem)
		var gems := caption(balance,compact_coins(int(game.state.diamonds)),18,muted)
		gems.autowrap_mode = TextServer.AUTOWRAP_OFF
	var level := caption(balance,trx("Ур. %d","Lv. %d") % game.level(),18,muted)
	if shown_level>0 and game.level()>shown_level:
		audio.effect("level","effects")
		soft_enter(level,0.22)
	shown_level=game.level()
	level.autowrap_mode = TextServer.AUTOWRAP_OFF
	var xp := ProgressBar.new()
	xp.show_percentage=false
	xp.custom_minimum_size.y=6
	xp.max_value=maxi(1,Game.World.threshold(game.level()+1)-Game.World.threshold(game.level()))
	xp.value=int(game.state.xp)-Game.World.threshold(game.level())
	xp.tooltip_text="%d XP" % int(game.state.xp)
	wallet.add_child(xp)
	if displayed_coins >= 0 and int(game.state.coins) > displayed_coins:
		if is_instance_valid(audio): audio.effect("coin","effects")
		if game.state.settings.motion:
			money.modulate = Color("#b18435")
			create_tween().tween_property(money,"modulate",Color.WHITE,0.6)
	displayed_coins = int(game.state.coins)
	scroller = scrolling(root)
	content = column(scroller,12)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if game.save_failed:
		note(content,trx("Не удалось сохранить игру","Could not save the game"))

	if not game.state.event.id.is_empty():
		note(content,item("events",game.state.event.id))
	buff_strip(wallet)
	tutorial_hint()
	match tab:
		0: farm_page()
		1: kitchen_page()
		2: storage_page()
		3: market_page()
		4: shop_view()
		5: beyond.town()
		6: beyond.dig_page()
		7: beyond.more()
	if not banner.is_empty():
		var toast := card(root,accent)
		feedback_label = toast.get_parent()
		caption(toast,banner,17)
		feedback_until = Time.get_ticks_msec()+4400
	var nav := row(root,5)
	var symbols := ["farm","jar","store","market","shop","market","growth","gear"]
	var tabs: Array = game.state.settings.get("nav",[0,1,2,3,4]).duplicate()
	tabs.append(7)
	for value: Variant in tabs:
		var index := int(value)
		if index<0 or index>=TAB_EN.size(): continue
		var cell := button(nav,TAB_EN[index] if game.state.settings.english else TAB_RU[index],switch_tab.bind(index),index == tab)
		cell.icon = icon(game.state.settings.get("nav_icons",{}).get(str(index),symbols[index]))
		if game.state.settings.get("icon_nav",false): cell.text=""
		cell.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		cell.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.expand_icon = true
		cell.add_theme_constant_override("icon_max_width",22)
		cell.add_theme_font_size_override("font_size",16)
		cell.add_theme_color_override("icon_normal_color",Color.WHITE if index == tab else ink)
		cell.add_theme_color_override("icon_hover_color",Color.WHITE if index == tab else ink)
		cell.custom_minimum_size = Vector2(48,52 if game.state.settings.get("icon_nav",false) else 65)
		cell.size_flags_stretch_ratio = 1.0
		if index == 3 and not game.state.buyer.is_empty():
			cell.text += " •"
		if int(game.state.tutorial) < 6 and index == tutorial_tab():
			highlight(cell)
	if is_instance_valid(modal):
		move_child(modal,-1)
		scroller.set_process_input(false)
	scroller.set_deferred("scroll_vertical",scroll)

func apply_safe_area() -> void:
	if not is_instance_valid(root): return
	var margins := Vector4(16,12,16,12)
	if OS.get_name() == "Android":
		var window := Rect2i(DisplayServer.window_get_position(),DisplayServer.window_get_size())
		margins += safe_insets(DisplayServer.get_display_safe_area(),window,size)
	root.offset_left = margins.x
	root.offset_top = margins.y
	root.offset_right = -margins.z
	root.offset_bottom = -margins.w
	if is_instance_valid(modal_frame):
		modal_frame.offset_left = margins.x
		modal_frame.offset_top = margins.y
		modal_frame.offset_right = -margins.z
		modal_frame.offset_bottom = -margins.w

static func safe_insets(safe: Rect2i, window: Rect2i, logical_size: Vector2) -> Vector4:
	var visible := window.intersection(safe)
	if not visible.has_area() or not window.has_area():
		return Vector4.ZERO
	var scale_factor := logical_size / Vector2(window.size)
	var leading := Vector2(visible.position-window.position)*scale_factor
	var trailing := Vector2(window.end-visible.end)*scale_factor
	return Vector4(leading.x,leading.y,trailing.x,trailing.y)

func switch_tab(index: int) -> void:
	if is_instance_valid(audio): audio.effect("tab","interface")
	if index == 3:
		game.state.setting_traces.market = true
	tab = index
	select_mode = false
	selected_beds.clear()
	banner = ""
	render()
	scroller.set_deferred("scroll_vertical",0)
	if game.state.settings.motion:
		content.modulate.a = 0.6
		create_tween().tween_property(content,"modulate:a",1.0,0.18)

func artwork(parent: Node, subject: String, height: int) -> Control:
	var art := Art.new()
	art.subject = subject
	art.motion = game.state.settings.motion
	art.particles = game.state.settings.get("particles",true) and int(game.state.settings.get("graphics",2))>0
	art.custom_minimum_size.y = height
	parent.add_child(art)
	return art

func finish(ok: bool, message: String, close := true, step := -1) -> void:
	if ok and int(game.state.diamonds) > last_diamonds:
		audio.effect("purple" if game.state.discoveries.get("secrets/purple",-1) == game.now else "secret","effects")
		audio.effect("gem","effects")
		last_diamonds = int(game.state.diamonds)
		message += trx(" · Найден секрет"," · Secret discovered")
		if not violet_celebrated and game.state.discoveries.has("secrets/purple"):
			violet_celebrated = true
			reveal_violet.call_deferred()
	if ok and step >= 0:
		game.tutorial_action(step)
	banner = message if ok else trx("Проверьте запасы, место и условия действия.","Check the stock, space, and action requirements.")
	if not banner.is_empty():
		notifications.push_front(banner)
		if notifications.size()>24: notifications.pop_back()
	if close:
		close_panel()
	if ok:
		var count: int = game.state.discoveries.size()
		if count > discovery_count:
			banner += trx(" · Новое в коллекции"," · New collection entry")
			discovery_count = count
		if game.state.settings.haptics and OS.get_name() == "Android":
			Input.vibrate_handheld(22)
		game.commit()
	else:
		render()

func open_panel(title: String) -> VBoxContainer:
	close_panel()
	var shade := ColorRect.new()
	shade.color = Color(0.07,0.12,0.08,0.58)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			close_panel())
	add_child(shade)
	if game.state.settings.motion:
		shade.modulate.a=0.0
		create_tween().tween_property(shade,"modulate:a",1.0,0.19).set_trans(Tween.TRANS_CUBIC)
	modal = shade
	if is_instance_valid(scroller): scroller.set_process_input(false)
	modal_frame = MarginContainer.new()
	modal_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(modal_frame)
	modal_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_frame.add_theme_constant_override("margin_top",32)
	modal_frame.add_theme_constant_override("margin_bottom",20)
	apply_safe_area()
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel",ArtStyle.flat(paper,24,16,style.line,8))
	modal_frame.add_child(panel)
	var layout := column(panel,12)
	var heading := row(layout)
	var headline := caption(heading,title,27)
	headline.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var close := button(heading,"×",close_panel)
	close.autowrap_mode=TextServer.AUTOWRAP_OFF
	close.size_flags_horizontal=Control.SIZE_SHRINK_END
	close.custom_minimum_size.x=48
	close.accessibility_name=trx("Закрыть","Close")
	var scroll := scrolling(layout)
	var entries := column(scroll,12)
	entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(layout,trx("Закрыть","Close"),close_panel)
	return entries

func close_panel() -> void:
	if is_instance_valid(modal):
		modal.hide()
		modal.queue_free()
	modal = null
	modal_frame = null
	if is_instance_valid(scroller): scroller.set_process_input(true)

func scrolling(parent: Node) -> ScrollContainer:
	var scroll := preload("res://scripts/ui/touch_scroll.gd").new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.scroll_deadzone = 12
	parent.add_child(scroll)
	return scroll

func icon(id: String) -> Texture2D:
	return load("res://assets/ui/"+id+".svg") as Texture2D

func icon_action(parent: Node, id: String, label: String, action: Callable) -> void:
	var control := button(parent,"",action)
	control.icon = icon(id)
	control.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	control.custom_minimum_size.x = 53
	control.size_flags_horizontal = Control.SIZE_FILL
	control.tooltip_text = label
	control.accessibility_name = label
	control.add_theme_color_override("icon_normal_color",ink)

func compact_coins(value: int) -> String:
	if value < 10000000:
		return str(value)
	if value < 1000000000:
		return "%.1f %s" % [float(value)/1000000,trx("млн","M")]
	return "%.1f %s" % [float(value)/1000000000,trx("млрд","B")]

func beds() -> Array:
	return Game.Farm.beds(game.state,area)

func seed_key() -> String:
	return "tomato_seed" if area==2 else "plant_seed"

func farm_page() -> void:
	if int(game.state.chapter)>=2:
		var chapters := row(content)
		button(chapters,trx("Огуречное королевство","Cucumber Kingdom"),select_area.bind(1),area==1)
		button(chapters,trx("Томатная империя","Tomato Empire"),select_area.bind(2),area==2)
	var hero := card(content,accent)
	caption(hero,trx("Томатный двор","The tomato courtyard") if area==2 else trx("Огуречная ферма","The cucumber patch"),32)
	note(hero,trx("Ваш огород · %d грядок","Your garden · %d beds") % beds().size())
	var backdrop:=painted_hero(hero,"tomato-garden" if area==2 else "cucumber-garden",184)
	if game.state.farm_theme not in ["garden","tomato"]:
		var scene_color: Dictionary=game.catalog.row("themes",game.state.farm_theme)
		backdrop.wash=Color(Color.html(scene_color.get("land","839963")),0.27)
	var landscape := artwork(hero,"farm",70 if not game.state.farm_decor.is_empty() or game.state.greenhouse else 0)
	landscape.visible=landscape.custom_minimum_size.y>0
	landscape.variant = "greenhouse" if game.state.greenhouse else ""
	landscape.farm_colors = game.catalog.row("themes",game.state.farm_theme)
	for slot: int in range(3):
		landscape.decorations.append(game.state.farm_decor.get("%d/%d" % [area,slot],""))
	var lantern := button(hero,trx("Старый фонарь","Old lantern"),inspect_lantern)
	lantern.icon = icon("lantern")
	lantern.add_theme_color_override("icon_normal_color",ink)
	seed_controls()
	if not FileAccess.file_exists(game.save.path) and not game.state.settings.get("welcome_seen",false):
		var restore := button(content,trx("Восстановить старое сохранение","Restore an existing backup"),beyond.import_backup)
		restore.icon=icon("book")
		restore.add_theme_color_override("icon_normal_color",ink)
	var quick := row(content)
	button(quick,trx("Полить все","Water all"),farm_mass.bind("water"))
	button(quick,trx("Собрать всё","Harvest all"),farm_mass.bind("harvest"))
	button(quick,trx("Засеять","Plant all"),plant_all)
	if beds().size()>12:
		pager(content,bed_page+1,ceili(beds().size()/12.0),show_beds.bind(maxi(0,bed_page-1)),show_beds.bind(mini((beds().size()-1)/12,bed_page+1)))
	var grid := GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	content.add_child(grid)
	var targets := {}
	for index: int in range(bed_page*12,mini(bed_page*12+12,beds().size())):
		var panel := card(grid,paper)
		panel.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var art := artwork(panel,"bed",87)
		art.farm_colors = game.catalog.row("themes",game.state.farm_theme)
		art.tomato = area==2
		if index == feedback_bed and game.state.settings.motion:
			art.effect = feedback_kind
			art.effect_amount = 1.0
			var fade := create_tween()
			fade.tween_method(func(alpha: float) -> void:
				if is_instance_valid(art):
					art.effect_amount = alpha
					art.queue_redraw(),1.0,0.0,0.6)
		var control := button(panel,"",bed_panel.bind(index),true)
		targets[index] = panel.get_parent()
		var bag := Game.I.find(game.state,"seeds",game.state[seed_key()])
		var hint := note(panel,"")
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var refresh := func() -> void:
			var bed: Dictionary = beds()[index]
			var remaining := 0 if bed.is_empty() else maxi(0,int(bed.end)-game.now)
			if bed.is_empty():
				if select_mode: control.text = trx("Выбрано","Selected") if index in selected_beds else trx("Выбрать","Select")
				else: control.text = trx("Посадить","Plant") if not bag.is_empty() else trx("Семена","Seeds")
			else: control.text = trx("Собрать","Harvest") if remaining == 0 else item("crops",bed.crop)
			hint.text = trx("Грядка %d","Bed %d") % (index+1) if bed.is_empty() else (trx("Урожай готов","Ready to harvest") if remaining == 0 else trx("%d с · %s","%d s · %s") % [remaining,trx("полито","watered") if bed.watered else trx("сухо","dry")])
			art.growth = 0.0 if bed.is_empty() else clampf(1.0 - float(remaining)/maxi(1,int(bed.end)-int(bed.start)),0.08,1.0)
			if not bed.is_empty():
				art.tint = Color.html(game.catalog.row("crops",bed.crop).color)
				art.variant = bed.crop
				var cultivar: Dictionary=game.catalog.row("crops",bed.crop)
				art.crop_pattern = int(cultivar.get("pattern",0))
				art.pot_trait = cultivar.get("trait",bed.crop)
			art.wet = not bed.is_empty() and bed.watered
			art.fertile = not bed.is_empty() and bed.fertile
			art.motion = game.state.settings.motion
			art.queue_redraw()
		if (int(game.state.tutorial) == 0 and beds()[index].is_empty()) or (int(game.state.tutorial) in [1,2] and not beds()[index].is_empty()):
			highlight(control)
		live.append(refresh)
		refresh.call()
	var gesture := Gesture.new()
	gesture.targets = targets
	gesture.scroll = scroller
	grid.add_child(gesture)
	gesture.preview.connect(func(ids: Array) -> void:
		for key: int in ids:
			if beds()[key].is_empty():
				targets[key].modulate = Color("#d6ebcd"))
	gesture.swept.connect(func(ids: Array) -> void:
		block_bed_until = Time.get_ticks_msec()+250
		plant_indexes.call_deferred(ids))
	if last_harvest >= 0 and beds()[last_harvest].is_empty() and not active_seed().is_empty():
		button(content,trx("Засеять освободившуюся грядку","Replant harvested bed"),bed_action.bind("plant",last_harvest,game.state[seed_key()]),true)
	feedback_bed = -1

func bed_panel(index: int) -> void:
	if Time.get_ticks_msec() < block_bed_until: return
	var bed: Dictionary = beds()[index]
	if bed.is_empty() and select_mode:
		if index in selected_beds: selected_beds.erase(index)
		else: selected_beds.append(index)
		render()
		return
	if bed.is_empty() and not active_seed().is_empty():
		bed_action("plant",index,game.state[seed_key()])
		return
	if not bed.is_empty() and int(bed.end) <= game.now:
		bed_action("harvest",index)
		return
	var box := open_panel(trx("Грядка %d","Bed %d") % (index+1))
	if bed.is_empty():
		for lot: Dictionary in game.state.stock:
			if lot.kind == "seeds" and lot in farm_seeds():
				var crop: String = lot.id
				button(box,"%s · %d" % [item("crops",crop),lot.qty],bed_action.bind("plant",index,crop),true)
		if box.get_child_count() == 0:
			note(box,trx("Семена можно купить в магазине.","Buy seeds at the shop."))
	else:
		artwork(box,"bed",90).growth = 0.6
		caption(box,item("crops",bed.crop))
		note(box,trx("Полив ускорит рост и улучшит урожай.","Watering boosts growth and quality."))
		button(box,trx("Полить","Water"),bed_action.bind("water",index),true).disabled = bed.watered
		button(box,trx("Удобрить","Fertilize"),func() -> void: finish(Game.Farm.fertilize(game.state,index,game.now,game.catalog,area),trx("Удобрение внесено","Fertilizer applied"))).disabled = bed.fertile
		if not str(game.state.tool).is_empty():
			button(box,trx("Выкопать растение","Uproot plant"),beyond.uproot_confirm.bind(index,area))

func select_area(value: int) -> void:
	area=value
	bed_page=0
	last_harvest=-1
	selected_beds.clear()
	render()
	scroller.set_deferred("scroll_vertical",0)
	soft_enter(content,0.24)

func show_beds(page: int) -> void:
	bed_page=page
	render()

func stock_lots(kinds: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for lot: Dictionary in game.state.stock:
		if lot.kind in kinds:
			result.append(lot)
	return result

func quantity(parent: Node, maximum: int) -> SpinBox:
	var field := SpinBox.new()
	field.min_value = 1
	field.max_value = maxi(1,maximum)
	field.value = field.max_value
	field.custom_minimum_size.y = 46
	parent.add_child(field)
	return field

func lot_picker(parent: Node, lots: Array[Dictionary]) -> OptionButton:
	var picker := OptionButton.new()
	picker.custom_minimum_size.y = 52
	picker.fit_to_longest_item = false
	for lot: Dictionary in lots:
		picker.add_item(lot_title(lot),int(lot.uid))
	parent.add_child(picker)
	return picker

func lot_title(lot: Dictionary) -> String:
	var name := item(lot.kind,lot.id)
	if not lot.mutation.is_empty():
		name += " · " + item("mutations",lot.mutation)
	var quality := " · %d%%" % lot.quality if lot.kind in ["crops","recipes"] else ""
	return "%s%s ×%d" % [name,quality,lot.qty]

func kitchen_page() -> void:
	caption(content,trx("Мастерская солений","Pickle kitchen"),32)
	var options := row(content)
	button(options,trx("Ёмкости","Equipment"),beyond.equipment)
	button(options,trx("Собрать всё","Collect all"),beyond.collect_all)
	button(options,trx("Мини-игры","Mini-games"),beyond.games.bind(true))
	var head := card(content,accent)
	painted_hero(head,"workshop",138)
	var art := artwork(head,"barrel" if vessel in ["barrel","stone"] else "jar",132)
	art.variant = "purple" if mix.has("moon_salt") else ""
	art.filled = mix.size()
	art.interactive = true
	art.ingredients = mix
	live.append(func() -> void: art.queue_redraw())
	note(head,trx("Выберите огурцы и добавки для рассола.","Choose your cucumbers and brine ingredients."))
	var batch_order: Array=range(game.state.batches.size())
	var batch_tools := row(content)
	button(batch_tools,trx("Карточки","Cards") if compact_kitchen else trx("Компактно","Compact"),func() -> void:
		compact_kitchen=not compact_kitchen
		render())
	button(batch_tools,trx("По очереди","By queue") if kitchen_order==1 else trx("По готовности","By ready time"),func() -> void:
		kitchen_order=1-kitchen_order
		render())
	if kitchen_order==1:
		batch_order.sort_custom(func(first: int,second: int) -> bool: return int(game.state.batches[first].end)<int(game.state.batches[second].end))
	var limit:=10 if not compact_kitchen else 16
	kitchen_page_index=clampi(kitchen_page_index,0,maxi(0,(batch_order.size()-1)/limit))
	if batch_order.size()>limit:
		pager(content,kitchen_page_index+1,ceili(batch_order.size()/float(limit)),func() -> void:
			kitchen_page_index-=1
			render(),func() -> void:
			kitchen_page_index+=1
			render())
	for index: int in batch_order.slice(kitchen_page_index*limit,kitchen_page_index*limit+limit):
		var batch: Dictionary = game.state.batches[index]
		var panel := card(content,paper)
		var header:=row(panel)
		if not compact_kitchen:
			var portrait := artwork(header,"barrel" if batch.vessel in ["barrel","stone"] else "jar",62)
			portrait.custom_minimum_size.x=68
		var details:=column(header)
		details.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		caption(details,"%s ×%d" % [item("vessels",batch.vessel),batch.qty],22)
		note(details,item("techniques",batch.get("technique","brine_base")))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		panel.add_child(bar)
		var claim := button(panel,"",func() -> void:
			var known_before: bool = game.state.discoveries.has("recipes/"+batch.id)
			var ok := Game.Kitchen.collect(game.state,index,game.now,game.catalog)
			if ok: audio.effect("ready" if known_before else "recipe","effects")
			finish(ok,trx("Соления на складе","Pickles in storage"),true,3),true)
		var update := func() -> void:
			var remaining := maxi(0,int(batch.end)-game.now)
			bar.max_value = maxi(1,int(batch.end)-int(batch.start))
			bar.value = bar.max_value-remaining
			claim.disabled = remaining > 0
			claim.text = trx("Готовится · %d с","Brining · %d s") % remaining if remaining else trx("Забрать партию","Collect batch")
		live.append(update)
		update.call()
	var available: Array[Dictionary] = []
	for lot: Dictionary in stock_lots(["crops"]):
		if not lot.locked and (game.state.buyer.is_empty() or int(game.state.buyer.uid) != int(lot.uid)):
			available.append(lot)
	if available.is_empty():
		note(content,trx("Соберите огурцы на ферме. Редкие огурцы можно разблокировать на складе.","Harvest cucumbers on the farm. Unlock rare cucumbers in storage."))
		return
	var form := card(content,paper)
	var picker := lot_picker(form,available)
	for index: int in range(picker.item_count):
		if picker.get_item_id(index) == selected_lot:
			picker.select(index)
	var vessels := OptionButton.new()
	vessels.fit_to_longest_item = false
	vessels.custom_minimum_size.y = 48
	for slot: Dictionary in game.state.equipment:
		vessels.add_item("%s · #%d · %d" % [item("vessels",slot.kind),slot.id,slot.level],int(slot.id))
	if jar_slot>0:
		var slot_index := vessels.get_item_index(jar_slot)
		if slot_index>=0: vessels.select(slot_index)
	if vessels.selected>=0:
		jar_slot=vessels.get_selected_id()
		vessel=game.state.equipment[vessels.selected].kind
	form.add_child(vessels)
	beyond.technique_picker(form)
	note(form,trx("Огурцов в партии","Cucumbers per batch"))
	var qty := quantity(form,1)
	var set_max := func() -> void:
		var lot := Game.I.get_lot(game.state,picker.get_selected_id())
		qty.max_value = mini(int(lot.qty),int(game.catalog.row("vessels",vessel).capacity)+int(game.state.equipment[vessels.selected].level)-1)
		art.produce=lot.id
		art.queue_redraw()
		qty.value = qty.max_value
	picker.item_selected.connect(func(index: int) -> void:
		selected_lot = picker.get_item_id(index)
		set_max.call())
	vessels.item_selected.connect(func(index: int) -> void:
		vessel = game.state.equipment[index].kind
		jar_slot = int(game.state.equipment[index].id)
		audio.effect("glass","effects")
		art.subject = "barrel" if vessel in ["barrel","stone"] else "jar"
		art.queue_redraw()
		set_max.call())
	set_max.call()
	var time_choice := CheckButton.new()
	time_choice.text = trx("Длительная выдержка (+ качество)","Long cure (+ quality)")
	time_choice.button_pressed = slow
	time_choice.toggled.connect(func(value: bool) -> void: slow = value)
	form.add_child(time_choice)
	button(form,trx("В избранное","Favorite recipe"),func() -> void: beyond.favorite_mix(picker.get_selected_id(),mix))
	var known := OptionButton.new()
	known.fit_to_longest_item = false
	known.custom_minimum_size.y = 48
	known.add_item(trx("Известные рецепты","Known recipes"))
	var ids: Array[String] = [""]
	for id: String in game.catalog.group("recipes"):
		if id != "wild" and game.state.discoveries.has("recipes/"+id):
			known.add_item(("★ " if game.state.favorite_recipes.has(id) else "")+item("recipes",id))
			ids.append(id)
	form.add_child(known)
	known.item_selected.connect(func(index: int) -> void:
		if index > 0:
			mix = game.catalog.row("recipes",ids[index]).mix.duplicate()
			var method: String = game.catalog.row("recipes",ids[index]).get("method","brine")
			var candidate := method+"_base"
			var spec: Dictionary = game.catalog.row("techniques",candidate)
			if game.level()>=int(spec.level) and int(game.state.chapter)>=int(spec.chapter): game.state.technique=candidate
			render())
	var ingredients := GridContainer.new()
	ingredients.columns = 2
	ingredients.mouse_filter = Control.MOUSE_FILTER_PASS
	form.add_child(ingredients)
	for id: String in game.catalog.group("ingredients"):
		if not game.available("ingredients",id): continue
		var ingredient := Game.I.find(game.state,"ingredients",id)
		var check := CheckBox.new()
		check.text = "%s · %d" % [item("ingredients",id),int(ingredient.get("qty",0))]
		check.button_pressed = mix.has(id)
		check.mouse_filter = Control.MOUSE_FILTER_PASS
		check.custom_minimum_size.y = 42
		check.toggled.connect(func(enabled: bool) -> void:
			if enabled:
				mix.append(id)
				audio.effect("pour" if id == "water" else ("salt" if id in ["salt","moon_salt"] else "spice"),"effects")
			else: mix.erase(id)
			art.variant = "purple" if mix.has("moon_salt") else ""
			art.filled = mix.size()
			if game.state.settings.motion:
				art.liquid_effect=1.0
				var tween:=create_tween()
				tween.tween_property(art,"liquid_effect",0.0,0.25).set_trans(Tween.TRANS_CUBIC)
				tween.tween_callback(art.queue_redraw)
			art.queue_redraw())
		ingredients.add_child(check)
	var kitchen_action := button(form,trx("Начать засолку","Start brining"),func() -> void:
		var ok := Game.Kitchen.start(game.state,game.catalog,picker.get_selected_id(),int(qty.value),mix,vessel,slow,game.now,jar_slot,game.state.technique)
		if ok:
			audio.effect("brine","effects")
			audio.effect("lid","effects")
		finish(ok,trx("Партия готовится","Batch started")),true)
	if int(game.state.tutorial) == 3: highlight(kitchen_action)

func category(kind: String) -> String:
	var labels := {"secrets":["Тайны","Secrets"],"tomatoes":["Помидоры","Tomatoes"],"techniques":["Техники","Techniques"],"tools":["Инструменты","Tools"],"vessels":["Ёмкости","Vessels"],"city":["Город","Town"],"treasure":["Находки","Finds"],"minigames":["Мини-игры","Mini-games"],"buffs":["Усиления","Boosts"],"themes":["Темы","Themes"],"story":["Кампания","Campaign"]}
	if labels.has(kind): return trx(labels[kind][0],labels[kind][1])
	match kind:
		"seeds": return trx("Семена","Seeds")
		"crops": return trx("Огурцы","Cucumbers")
		"ingredients": return trx("Ингредиенты","Ingredients")
		"recipes": return trx("Соления","Pickles")
		"supplies": return trx("Удобрения","Fertilizer")
		"mutations": return trx("Мутации","Mutations")
		"buyers": return trx("Покупатели","Buyers")
		"events": return trx("События","Events")
	return trx("Все","All")

func storage_page() -> void:
	caption(content,trx("Кладовая","Storage"),34)
	note(content,trx("Занято %d из %d","%d of %d slots used") % [Game.I.count(game.state),game.state.capacity])
	var kinds := ["","seeds","crops","ingredients","recipes","supplies"]
	var filters := OptionButton.new()
	filters.fit_to_longest_item = false
	filters.custom_minimum_size.y = 48
	for kind: String in kinds:
		filters.add_item(category(kind))
	filters.select(kinds.find(stock_filter))
	content.add_child(filters)
	var search := LineEdit.new()
	search.text = query
	search.placeholder_text = trx("Поиск по названию","Search by name")
	search.custom_minimum_size.y = 46
	content.add_child(search)
	var sort := CheckButton.new()
	sort.text = trx("По названию","Sort by name")
	sort.button_pressed = sort_stock
	content.add_child(sort)
	var controls:=row(content)
	button(controls,trx("Крупно","Large cards") if stock_compact else trx("Компактно","Compact cards"),func() -> void:
		stock_compact=not stock_compact
		render())
	button(controls,trx("Готово","Done") if stock_selection else trx("Выбрать","Select"),func() -> void:
		stock_selection=not stock_selection
		selected_stock.clear()
		render())
	if stock_selection:
		button(content,trx("Защитить выбранное · %d","Protect selected · %d") % selected_stock.size(),protect_selected,true)
	var order:=OptionButton.new()
	for title: String in [trx("По умолчанию","Default order"),trx("Сначала качественные","Highest quality"),trx("Сначала дорогие","Highest value"),trx("Избранное","Favorites")]:
		order.add_item(title)
	order.custom_minimum_size.y=48
	order.select(stock_order)
	order.item_selected.connect(func(index: int) -> void:
		stock_order=index
		stock_page=0
		render())
	content.add_child(order)
	var list := column(content)
	var refresh := func() -> void:
		for child: Node in list.get_children():
			list.remove_child(child)
			child.queue_free()
		var lots := stock_lots(["seeds","crops","ingredients","recipes","supplies"])
		if sort_stock:
			lots.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return lot_title(a).nocasecmp_to(lot_title(b)) < 0)
		if stock_order==1:
			lots.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a.quality)>int(b.quality))
		elif stock_order==2:
			lots.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return stock_value(a)>stock_value(b))
		elif stock_order==3:
			lots=lots.filter(func(lot: Dictionary) -> bool: return stock_favorite(lot))
		lots=lots.filter(func(lot: Dictionary) -> bool:
			return (stock_filter.is_empty() or lot.kind==stock_filter) and (query.is_empty() or lot_title(lot).to_lower().contains(query.to_lower())))
		stock_page=clampi(stock_page,0,maxi(0,(lots.size()-1)/15))
		if lots.size()>15:
			pager(list,stock_page+1,ceili(lots.size()/15.0),func() -> void:
				stock_page-=1
				render(),func() -> void:
				stock_page+=1
				render())
		var items:=GridContainer.new()
		items.columns=3 if stock_compact else 2
		items.mouse_filter=Control.MOUSE_FILTER_PASS
		items.add_theme_constant_override("h_separation",8)
		items.add_theme_constant_override("v_separation",8)
		list.add_child(items)
		for lot: Dictionary in lots.slice(stock_page*15,stock_page*15+15):
			var panel := card(items,accent if int(lot.uid) in selected_stock else paper)
			panel.get_parent().size_flags_horizontal=Control.SIZE_EXPAND_FILL
			var actions: VBoxContainer=panel
			if lot.kind in ["crops","recipes"]:
				var drawing := artwork(actions,"jar" if lot.kind == "recipes" else "crop",48 if stock_compact else 94)
				drawing.custom_minimum_size.x = 56
				drawing.filled = 3
				var crop: String = lot.crop if lot.kind == "recipes" else lot.id
				drawing.variant = crop
				drawing.tint = Color.html(game.catalog.row("crops",crop).get("color","719646"))
			elif lot.kind in ["seeds","ingredients","supplies"]:
				var drawing := artwork(actions,"seed" if lot.kind == "seeds" else "ingredient",48 if stock_compact else 94)
				drawing.custom_minimum_size.x = 56
				drawing.variant = lot.id
				if lot.kind == "seeds": drawing.tint = Color.html(game.catalog.row("crops",lot.id).color)
			caption(actions,("★ " if stock_favorite(lot) else "")+lot_title(lot),17 if stock_compact else 20)
			var cultivar: String=lot.crop if lot.kind=="recipes" else lot.id
			if lot.kind in ["crops","recipes","seeds"] and not stock_compact:
				rarity_stamp(panel,game.catalog.row("crops",cultivar).get("rarity","Common"))
			if lot.locked: note(panel,trx("Под защитой","Protected"))
			if stock_selection:
				button(panel,trx("Выбрано","Selected") if int(lot.uid) in selected_stock else trx("Выбрать","Select"),toggle_stock.bind(int(lot.uid)))
			else:
				button(panel,trx("О предмете","Item details"),item_details.bind(lot))
		if items.get_child_count() == 0:
			note(list,trx("Здесь появятся покупки, урожай и готовые соления.","Purchases, harvests, and finished jars appear here.") if query.is_empty() and stock_filter.is_empty() else trx("Нет подходящих запасов.","No matching stock."))
	filters.item_selected.connect(func(index: int) -> void:
		stock_filter = kinds[index]
		stock_page=0
		refresh.call())
	search.text_changed.connect(func(value: String) -> void:
		query = value
		stock_page=0
		refresh.call())
	sort.toggled.connect(func(value: bool) -> void:
		sort_stock = value
		refresh.call())
	refresh.call()

func coin_field(parent: Node, initial: int) -> SpinBox:
	var field := quantity(parent,Game.Market.MAX_PRICE)
	field.value = initial
	return field

func market_page() -> void:
	caption(content,trx("Рынок","Market"),32)
	painted_hero(content,"market-square",155)
	note(content,trx("Репутация · %d","Reputation · %d") % game.state.reputation)
	var buyer: Dictionary = game.state.buyer
	if not buyer.is_empty():
		var panel := card(content,Color("#eee2ee") if buyer.type=="violet" and not game.state.settings.dark else accent)
		var portrait := artwork(panel,"buyer",152)
		soft_enter(portrait,0.22)
		portrait.variant = buyer.type
		if buyer.type == "neighbor" and int(buyer.end) % 7 == 0:
			note(panel,trx("«Не рассказывайте банкам, но я предпочитаю хрустящие».","“Don't tell the jars, but I prefer crunchy ones.”"))
		if buyer.type == "archivist": note(panel,trx("«Некоторые письма читают только при свете фонаря».","“Some letters can only be read by lantern light.”"))
		if buyer.type == "violet": note(panel,trx("«Фиолетовый рассол… я надеялся снова увидеть этот цвет».","“Violet brine… I hoped I would see that color again.”"))
		caption(panel,item("buyers",buyer.type),25)
		var lot := Game.I.get_lot(game.state,int(buyer.uid))
		note(panel,trx("Хочу %s · партия %d шт.","I’m looking for %s · %d units") % [item(lot.kind,lot.id),buyer.qty])
		caption(panel,trx("Могу дать %d монет.","I can offer %d coins.") % buyer.offer if not buyer.counter else trx("Дороговато. Как насчёт %d монет?","A little steep. How about %d coins?") % buyer.offer)
		var conversation:=card(panel,paper)
		var patience := note(conversation,"")
		var patience_bar:=ProgressBar.new()
		patience_bar.custom_minimum_size.y=8
		patience_bar.show_percentage=false
		patience_bar.max_value=maxi(3,int(buyer.patience))
		patience_bar.value=int(buyer.patience)
		conversation.add_child(patience_bar)
		var refresh := func() -> void: patience.text = trx("Терпение %d · до ухода %d с","Patience %d · leaves in %d s") % [buyer.patience,maxi(0,int(buyer.end)-game.now)]
		live.append(refresh)
		refresh.call()
		var actions := row(panel)
		var accept := button(actions,trx("Принять","Accept"),func() -> void:
			var sold := Game.Market.sell(game.state,game.now)
			if sold: audio.effect("sale","effects")
			finish(sold,trx("Сделка завершена","Deal complete"),true,4 if lot.kind == "recipes" else -1),true)
		if int(game.state.tutorial) == 4: highlight(accept)
		button(actions,trx("Отказаться","Decline"),func() -> void:
			game.state.buyer = {}
			game.commit())
		var ask := coin_field(panel,int(buyer.offer)+5)
		button(panel,trx("Предложить свою цену","Make an offer"),func() -> void:
			var before: int = game.state.coins
			var ok := Game.Market.haggle(game.state,int(ask.value),game.now)
			var message := trx("Сделка завершена","Deal complete") if int(game.state.coins) > before else (trx("Покупатель ушёл","Buyer walked away") if game.state.buyer.is_empty() else trx("Встречное предложение","Counteroffer"))
			finish(ok,message,true,4 if int(game.state.coins) > before and lot.kind == "recipes" else -1))
	var sale_lots: Array[Dictionary] = []
	for lot: Dictionary in stock_lots(["crops","recipes"]):
		if not lot.locked:
			sale_lots.append(lot)
	if not sale_lots.is_empty():
		var form := card(content,paper)
		var picker := lot_picker(form,sale_lots)
		note(form,trx("Количество и цена всей партии","Quantity and price for the lot"))
		var qty := quantity(form,int(sale_lots[0].qty))
		var price := coin_field(form,Game.Market.value(game.state,game.catalog,sale_lots[0],game.now)*int(qty.value))
		var refresh := func() -> void:
			var lot := Game.I.get_lot(game.state,picker.get_selected_id())
			price.value = Game.Market.value(game.state,game.catalog,lot,game.now)*int(qty.value)
		picker.item_selected.connect(func(_index: int) -> void:
			qty.max_value = int(Game.I.get_lot(game.state,picker.get_selected_id()).qty)
			qty.value = qty.max_value
			refresh.call())
		qty.value_changed.connect(func(_value: float) -> void: refresh.call())
		var actions := row(form)
		button(actions,trx("Найти покупателя","Find a buyer"),func() -> void:
			var found := Game.Market.find_buyer(game.state,game.catalog,Game.I.get_lot(game.state,picker.get_selected_id()),int(qty.value),game.level(),game.rng,game.now)
			if found: audio.effect("visitor","effects")
			finish(found,trx("Покупатель на рынке","Buyer found")),true).disabled = not buyer.is_empty()
		button(actions,trx("Выставить","List for sale"),func() -> void:
			finish(Game.Market.list_goods(game.state,game.catalog,Game.I.get_lot(game.state,picker.get_selected_id()),int(qty.value),int(price.value),game.now),trx("Товар выставлен","Goods listed")))
	elif buyer.is_empty():
		note(content,trx("Принесите свободную партию огурцов или солений.","Bring an available lot of cucumbers or pickles."))
	for index: int in range(game.state.listings.size()):
		var offer: Dictionary = game.state.listings[index]
		var panel := card(content,paper)
		caption(panel,lot_title(offer.lot))
		var status := note(panel,"")
		var refresh := func() -> void: status.text = trx("Слишком высокая цена","Price too high") if int(offer.end) == 0 else trx("Ожидаем продажу · %d с","Expected sale · %d s") % maxi(0,int(offer.end)-game.now)
		refresh.call()
		live.append(refresh)
		var edit := coin_field(panel,int(offer.price))
		var actions := row(panel)
		button(actions,trx("Изменить цену","Change price"),func() -> void:
			offer.price = int(edit.value)
			offer.end = Game.Market.listing_end(int(offer.price),int(offer.fair),game.now)
			finish(true,trx("Цена изменена","Price updated")))
		button(actions,trx("Снять","Unlist"),func() -> void:
			finish(Game.Market.cancel_listing(game.state,index),trx("Товар возвращён","Goods returned")))

func shop_view() -> void:
	caption(content,trx("Лавка","Supply shop"),32)
	var display:=card(content,accent)
	painted_hero(display,"market-square" if shop_page in [0,1] else "workshop",110)
	var show_piece:=artwork(display,["seed","ingredient","ingredient","tool"][shop_page],46)
	show_piece.variant=["garden","dill","fertilizer","steel"][shop_page]
	button(content,trx("Корзина","Cart"),beyond.cart)
	var selector := OptionButton.new()
	selector.fit_to_longest_item = false
	selector.custom_minimum_size.y = 48
	for title: String in [category("seeds"),category("ingredients"),category("supplies"),trx("Ёмкости и улучшения","Vessels and upgrades")]:
		selector.add_item(title)
	selector.select(shop_page)
	selector.item_selected.connect(func(index: int) -> void:
		shop_page = index
		render()
		scroller.set_deferred("scroll_vertical",0))
	content.add_child(selector)
	match shop_page:
		0:
			for id: String in beyond.seed_page(content):
				if not game.available("seeds",id): continue
				var spec: Dictionary = game.catalog.row("crops",id)
				shop_entry("seeds",id,item("crops",id),trx("%d с · урожай %d · уровень %d","%d s · yield %d · level %d") % [spec.seconds,spec.yield,spec.level],int(spec.level) > game.level())
		1:
			for id: String in game.catalog.group("ingredients"):
				if not game.available("ingredients",id): continue
				shop_entry("ingredients",id,item("ingredients",id),"",false)
		2:
			shop_entry("supplies","fertilizer",trx("Удобрение","Fertilizer"),trx("+1 к урожаю, выше качество и шанс мутации.","+1 harvest, better quality and mutation chance."),false)
		3:
			shop_entry("bed","",trx("Новая грядка","New bed"),trx("+1 место для посадки","+1 planting spot"),game.state.beds.size() >= 120)
			if int(game.state.chapter)>=2:
				shop_entry("tomato_bed","",trx("Томатная грядка","Tomato bed"),trx("Ещё один горшок во второй главе","One more pot in Chapter II"),game.state.tomato_beds.size()>=120)
			shop_entry("storage","",trx("Расширение склада","Storage expansion"),trx("+25 мест на складе","+25 storage capacity"),false)
			shop_entry("soil","",trx("Плодородная почва","Fertile soil"),trx("Больше качества и мутаций","Higher quality and mutation chance"),int(game.state.soil) >= 5)
			shop_entry("irrigation","",trx("Автополив","Auto irrigation"),trx("Полив при посадке · уровень 3","Waters at planting · level 3"),game.state.irrigation or game.level() < 3)
			if not game.state.greenhouse:
				shop_entry("greenhouse","",trx("Теплица","Greenhouse"),trx("Рост на 15% быстрее по времени · уровень 4","15% shorter growing time · level 4"),game.level()<4)
			if not game.state.planter:
				shop_entry("planter","",trx("Автосеялка","Auto planter"),trx("Повторная посадка после сбора · уровень 6","Replants after harvest · level 6"),game.level()<6)
			for id: String in game.catalog.group("vessels"):
				var spec: Dictionary = game.catalog.row("vessels",id)
				shop_entry("vessels",id,item("vessels",id),trx("До %d шт. · уровень %d","Up to %d units · level %d") % [spec.capacity,spec.level],int(spec.level) > game.level())

func shop_entry(kind: String,id: String,title: String,summary: String,locked: bool) -> void:
	var panel := card(content,paper)
	var line := row(panel)
	var subject := {"seeds":"seed","supplies":"ingredient","ingredients":"ingredient","vessels":"jar","greenhouse":"greenhouse","planter":"tool","soil":"bed","irrigation":"tool"}.get(kind,"") as String
	if not subject.is_empty():
		var drawing := artwork(line,subject,46)
		drawing.custom_minimum_size.x = 73
		drawing.custom_minimum_size.y=65
		drawing.variant = id
		if kind == "seeds": drawing.tint = Color.html(game.catalog.row("crops",id).color)
	var summary_box:=column(line)
	summary_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	caption(summary_box,title,21)
	if kind=="seeds":
		var seed: Dictionary=game.catalog.row("crops",id)
		rarity_stamp(summary_box,seed.get("rarity","Common"))
		var owned:=Game.I.find(game.state,"seeds",id)
		note(summary_box,trx("На складе: %d","In storage: %d") % int(owned.get("qty",0)))
	button(line,trx("Купить · %d","Buy · %d") % game.price(kind,id),func() -> void:
		var bought := game.buy(kind,id)
		if bought: audio.effect("purchase","effects")
		finish(bought,trx("Покупка совершена","Purchase complete"),true,5 if kind in ["bed","storage","soil","irrigation","vessels","planter","greenhouse"] else -1),true).disabled = locked
	if not summary.is_empty():
		note(panel,summary)
	if locked:
		note(panel,trx("Требования указаны выше или улучшение уже куплено.","See the requirements above or the upgrade is already owned."))
	elif kind in ["seeds","ingredients","supplies","vessels","bed","storage","tomato_bed","soil"]:
		button(panel,trx("Выбрать количество","Choose quantity"),beyond.buy_many.bind(kind,id,title))
	if game.price(kind,id) > int(game.state.coins):
		note(panel,trx("Не хватает монет","Not enough coins"))

func book_entries(section: String) -> Dictionary:
	match section:
		"crops","tomatoes","seeds":
			var crops := {}
			for id: String in game.catalog.group("crops"):
				var spec: Dictionary=game.catalog.row("crops",id)
				var tomato: bool=spec.get("family","cucumber")=="tomato"
				if section=="seeds" or tomato==(section=="tomatoes"): crops[id]=spec
			return crops
		"tools": return Game.World.TOOLS
		"story":
			var quests := {}
			for index: int in range(Game.World.QUESTS.size()): quests[str(index)]={"name":Game.World.QUESTS[index].title}
			return quests
		"minigames":
			var games := {}
			var titles := preload("res://scripts/world/minigames.gd").TITLES
			for id: String in titles: games[id]={"name":titles[id]}
			return games
		"treasure":
			return {"coin":{"name":["Монета","Coin"]},"diamond":{"name":["Алмаз","Diamond"]},"chest":{"name":["Сундук","Chest"]},"fossil":{"name":["Окаменелость","Fossil"]},"note":{"name":["Записка","Note"]},"seeds":{"name":["Семена","Seeds"]},"fertilizer":{"name":["Удобрение","Fertilizer"]}}
		"city":
			var visited := {}
			for id: String in game.state.city_visits: visited[id]={"name":[id.capitalize(),id.capitalize()]}
			return visited
		"supplies": return {"fertilizer":{"name":["Удобрение","Fertilizer"]}}
	return game.catalog.group(section)

func book_date(section: String,id: String) -> int:
	if section=="city": return int(game.state.city_visits.get(id,-1))
	if section in ["tomatoes","seeds"]: section="crops"
	return int(game.state.discoveries.get(section+"/"+id,-1))

func show_book() -> void:
	var box := open_panel(trx("Коллекция","Collection"))
	var cover:=card(box,accent)
	painted_hero(cover,"cucumber-garden",112)
	caption(cover,trx("Полевой альбом","Field album"),25)
	var discovered := 0
	var total := 0
	for section: String in GLOSSARY:
		for id: String in book_entries(section):
			total += 1
			if book_date(section,id)>=0: discovered += 1
	note(cover,trx("Открыто %d из %d · %d%%","Discovered %d of %d · %d%%") % [discovered,total,roundi(float(discovered)*100/total)])
	var progress:=ProgressBar.new()
	progress.custom_minimum_size.y=8
	progress.show_percentage=false
	progress.max_value=total
	progress.value=discovered
	cover.add_child(progress)
	var picker := OptionButton.new()
	picker.custom_minimum_size.y = 52
	picker.fit_to_longest_item = false
	for section: String in GLOSSARY:
		picker.add_item(category(section))
	picker.select(GLOSSARY.find(book_section))
	box.add_child(picker)
	picker.item_selected.connect(func(index: int) -> void:
		audio.effect("page","interface")
		book_section = GLOSSARY[index]
		book_page=0
		show_book())
	var entries := book_entries(book_section)
	var public_entries: Array[String]=[]
	var known_count:=0
	for id: String in entries:
		var known:=book_date(book_section,id)>=0
		if known: known_count+=1
		if entries[id].get("secret",false) and not known: continue
		if book_section=="secrets" and not known and id not in ["lantern","whisper","forest","nature"]: continue
		public_entries.append(id)
	note(box,trx("Раздел · %d%%","Section · %d%%") % roundi(float(known_count)*100/maxi(1,entries.size())))
	book_page=clampi(book_page,0,maxi(0,(public_entries.size()-1)/12))
	if public_entries.size()>12:
		pager(box,book_page+1,ceili(public_entries.size()/12.0),func() -> void:
			book_page-=1
			show_book(),func() -> void:
			book_page+=1
			show_book())
	for id: String in public_entries.slice(book_page*12,book_page*12+12):
		var spec: Dictionary=entries[id]
		var panel := card(box,paper)
		if book_date(book_section,id)>=0:
			caption(panel,spec.name[int(game.state.settings.english)])
			var date := Time.get_date_string_from_unix_time(book_date(book_section,id))
			note(panel,trx("Открыто %s","Discovered %s") % date)
			match book_section:
				"crops","tomatoes","seeds":
					var crop_art := artwork(panel,"crop",64)
					crop_art.tint = Color.html(spec.color)
					crop_art.variant = id
					crop_art.crop_pattern=int(spec.get("pattern",0))
					rarity_stamp(panel,spec.get("rarity","Common"))
					if spec.has("description"): note(panel,spec.description[int(game.state.settings.english)])
					if id == "purple": note(panel,trx("Secret · Будто внутри дремлет закат.","Secret · As if a sunset were sleeping inside."))
					note(panel,trx("Рост %d с · урожай %d","Growth %d s · yield %d") % [spec.seconds,spec.yield])
				"recipes":
					var jar := artwork(panel,"jar",58)
					jar.filled = 3
					jar.variant = spec.get("crop","")
					var ingredients: PackedStringArray = []
					for ingredient: String in spec.mix: ingredients.append(item("ingredients",ingredient))
					note(panel,", ".join(ingredients) if id != "wild" else trx("Непредсказуемый рассол","Unpredictable brine"))
				"buyers": artwork(panel,"buyer",62).variant = id
				"mutations": artwork(panel,"crop",54).tint = Color.html(spec.color)
		else:
			var silhouette:=artwork(panel,"crop" if book_section in ["crops","tomatoes","seeds","mutations"] else "jar",54)
			silhouette.tomato=book_section=="tomatoes"
			silhouette.empty_book=true
			caption(panel,trx("Не открыто","Undiscovered"),19,muted)
			if book_section == "secrets": note(panel,spec.hint[int(game.state.settings.english)])

func settings() -> void:
	var box := open_panel(trx("Настройки","Settings"))
	caption(box,trx("Оформление","Appearance"),20)
	button(box,trx("Графика и частота кадров","Graphics and frame rate"),graphics_panel)
	button(box,trx("Предпросмотр тем","Theme preview"),visual_themes)
	button(box,trx("English","Русский"),set_option.bind("english"))
	button(box,trx("Переключить тему","Switch theme"),set_option.bind("dark"))
	if Game.Secrets.story(game.state) >= 4:
		button(box,trx("Фиолетовая тема","Violet theme"),set_option.bind("purple"))
	button(box,trx("Анимация · %s","Animation · %s") % yes_no(game.state.settings.motion),set_option.bind("motion"))
	caption(box,trx("Доступность и управление","Accessibility and controls"),20)
	button(box,trx("Обучение заново","Replay tutorial"),func() -> void:
		game.state.tutorial = 0
		close_panel()
		switch_tab(0)
		game.persist())
	button(box,trx("Вибрация · %s","Haptics · %s") % yes_no(game.state.settings.haptics),set_option.bind("haptics"))
	caption(box,trx("Звук","Audio"),20)
	button(box,trx("Звук · %s","Sound · %s") % yes_no(game.state.settings.sound),set_option.bind("sound"))
	button(box,trx("Громкость","Volume"),sound_settings)
	caption(box,trx("Профиль","Profile"),20)
	button(box,trx("Сохранения и резервные копии","Saves and backups"),beyond.backups)
	if exit_to_title.has_connections():
		button(box,trx("Главное меню","Main menu"),leave_game)
	button(box,trx("Настроить вкладки","Customize tabs"),beyond.navigation)
	if beyond.owner():
		button(box,"Developer menu",beyond.developer)
		button(box,"Admin Panel",beyond.admin_gate)

func yes_no(value: bool) -> String:
	return trx("вкл.","on") if value else trx("выкл.","off")

func set_option(key: String) -> void:
	game.state.settings[key] = not game.state.settings[key]
	if key == "dark" and game.state.settings.dark:
		Game.Secrets.record(game.state,"night_mode",game.now)
	game.commit()
	settings()

func debug_menu() -> void:
	if not OS.is_debug_build(): return
	var box := open_panel("Developer menu")
	button(box,"+250 coins",func() -> void:
		game.state.coins = int(game.state.coins)+250
		finish(true,"+250"))
	button(box,"+5 garden seeds",func() -> void:
		finish(Game.I.add(game.state,"seeds","garden",5),"Added seeds"))
	button(box,"Advance 10 minutes",func() -> void:
		game.wall_anchor += 600
		game.advance(game.read_time())
		finish(true,"Advanced"))
	button(box,"Complete all growing and brining",func() -> void:
		for bed: Dictionary in beds():
			if not bed.is_empty(): bed.end = game.now
		for batch: Dictionary in game.state.batches: batch.end = game.now
		finish(true,"Ready to collect"))
	button(box,"Start mutation day",func() -> void:
		game.start_event("mutation")
		finish(true,"Mutation day"))
	button(box,"Inspect save",func() -> void:
		caption(open_panel("Save"),JSON.stringify(game.state,"  "),14))

func click_sound() -> void:
	if is_instance_valid(audio): audio.effect("click","interface")

func highlight(control: Button) -> void:
	var skin: StyleBoxFlat = control.get_theme_stylebox("normal").duplicate()
	skin.set_border_width_all(2)
	skin.border_color = Color("#cead6a")
	control.add_theme_stylebox_override("normal",skin)

func tutorial_tab() -> int:
	return [0,0,0,1,3,4][clampi(int(game.state.tutorial),0,5)]

func tutorial_hint() -> void:
	var step := int(game.state.tutorial)
	if step >= 6:
		return
	var russian := ["Посадите огурец на свободной грядке.","Откройте грядку и полейте росток.","Когда огурцы созреют, соберите их.","В мастерской приготовьте и заберите банку солений.","На рынке выберите банку и продайте её покупателю.","В магазине откройте улучшения и купите новую грядку или другое улучшение."]
	var english := ["Plant a cucumber in an empty bed.","Open the bed and water the sprout.","Harvest the cucumbers when they are ripe.","Start and collect a jar in the kitchen.","Select a jar at the market and sell it to a buyer.","Open shop upgrades and purchase a bed or another upgrade."]
	var panel := card(content,accent)
	var title := row(panel)
	caption(title,trx("Первые шаги · %d/6","First steps · %d/6") % (step+1),19).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var skip := button(title,trx("Пропустить","Skip"),func() -> void:
		game.state.tutorial = 6
		game.commit())
	skip.autowrap_mode = TextServer.AUTOWRAP_OFF
	skip.size_flags_horizontal = Control.SIZE_FILL
	skip.custom_minimum_size.y = 48
	note(panel,trx(russian[step],english[step]))
	if tab != tutorial_tab():
		button(panel,TAB_EN[tutorial_tab()] if game.state.settings.english else TAB_RU[tutorial_tab()],switch_tab.bind(tutorial_tab()),true)
	elif step == 5 and shop_page != 3:
		button(panel,trx("К улучшениям","See upgrades"),func() -> void:
			shop_page = 3
			render(),true)

func bed_action(action: String, index: int, crop := "") -> void:
	var ok := false
	var step := 0
	var message := ""
	match action:
		"plant":
			ok = Game.Farm.plant(game.state,game.catalog,index,crop,game.now,area)
			message = trx("Семена посажены","Seeds planted")
		"water":
			ok = Game.Farm.water(game.state,index,game.now,area)
			step = 1
			message = trx("Грядка полита","Bed watered")
		"harvest":
			ok = Game.Farm.harvest(game.state,game.catalog,game.rng,index,game.now,area)
			step = 2
			message = trx("Урожай на складе","Harvest in storage")
	if ok:
		if action == "harvest":
			last_harvest = index
			for key: Variant in game.state.discoveries:
				if str(key).begins_with("mutations/") and int(game.state.discoveries[key]) == game.now:
					audio.effect("mutation","effects")
					break
		audio.effect(action,"effects")
		feedback_bed = index
		feedback_kind = action
	finish(ok,message,true,step)

func farm_mass(action: String, crop := "") -> void:
	var count := 0
	var step := -1
	var message := ""
	for index: int in range(beds().size()):
		match action:
			"water":
				step = 1
				message = trx("Полито грядок: %d","Beds watered: %d")
				count += int(Game.Farm.water(game.state,index,game.now,area))
			"harvest":
				step = 2
				message = trx("Собрано грядок: %d","Beds harvested: %d")
				count += int(Game.Farm.harvest(game.state,game.catalog,game.rng,index,game.now,area))
			"plant":
				step = 0
				message = trx("Засеяно грядок: %d","Beds planted: %d")
				count += int(Game.Farm.plant(game.state,game.catalog,index,crop,game.now,area))
	if count > 0:
		audio.effect(action,"effects")
		finish(true,message % count,true,step)
	else:
		banner = trx("Нет подходящих грядок или не хватает места на складе.","No eligible beds or insufficient storage space.")
		close_panel()
		render()

func mass_seeds() -> void:
	var box := open_panel(trx("Засеять свободные грядки","Plant empty beds"))
	var seeds := farm_seeds()
	if seeds.is_empty():
		note(box,trx("Купите семена в магазине.","Buy seeds at the shop."))
	for lot: Dictionary in seeds:
		button(box,lot_title(lot),farm_mass.bind("plant",lot.id),true)

func buff_strip(parent: Node) -> void:
	if game.state.buffs.is_empty():
		return
	var strip := GridContainer.new()
	strip.columns = 4
	strip.mouse_filter = Control.MOUSE_FILTER_PASS
	strip.add_theme_constant_override("h_separation",6)
	strip.add_theme_constant_override("v_separation",6)
	parent.add_child(strip)
	for key: String in game.state.buffs.keys().slice(0,3):
		var effect := button(strip,"",show_buffs.bind(key))
		effect.icon = icon(key)
		effect.add_theme_color_override("icon_normal_color",ink)
		effect.add_theme_constant_override("icon_max_width",18)
		effect.add_theme_font_size_override("font_size",15)
		effect.tooltip_text = item("buffs",key)
		var refresh := func() -> void: effect.text = clock_text(Game.Buffs.deadline(game.state,key)-game.now)
		live.append(refresh)
		refresh.call()

	if game.state.buffs.size()>3:
		button(strip,"+%d" % (game.state.buffs.size()-3),show_buffs)

func clock_text(seconds: int) -> String:
	var t := maxi(0,seconds)
	return "%d:%02d" % [t/60,t%60]

func show_buffs(focus := "") -> void:
	var box := open_panel(trx("Усиления","Boosts"))
	var keys: Array = game.catalog.group("buffs").keys()
	if not focus.is_empty():
		keys.erase(focus)
		keys.push_front(focus)
	for key: String in keys:
		var panel := card(box,accent if key == focus else cream)
		var spec: Dictionary = game.catalog.row("buffs",key)
		var title := row(panel)
		var symbol := TextureRect.new()
		symbol.texture = icon(key)
		symbol.modulate = ink
		symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.add_child(symbol)
		caption(title,item("buffs",key),22).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		note(panel,spec.description[int(game.state.settings.english)])
		var expires := Game.Buffs.deadline(game.state,key)
		if expires > game.now:
			var source: String = game.state.buffs[key].source
			var origins := {"shop":trx("магазин","shop"),"level":trx("уровень","level"),"event":trx("событие","event"),"fertilizer":trx("удобрение","fertilizer"),"discovery":trx("открытие","discovery"),"achievement":trx("достижение","achievement"),"order":trx("заказ","order")}
			note(panel,trx("Активно %s · %s","Active %s · %s") % [clock_text(expires-game.now),origins.get(source,source)])
		var cost := game.price("buffs",key)
		var can_extend := expires < game.now+2*int(spec.seconds)
		var activate := button(panel,trx("%s · %d монет · %d мин","%s · %d coins · %d min") % [trx("Продлить","Extend") if expires > game.now else trx("Активировать","Activate"),cost,int(spec.seconds)/60],func() -> void:
			finish(game.buy_buff(key),trx("Усиление активно","Boost activated"))
			show_buffs(key),true)
		activate.disabled = not can_extend or cost > int(game.state.coins)
		if activate.disabled:
			note(panel,trx("Не хватает монет","Not enough coins") if cost > int(game.state.coins) else trx("Уже достигнут предел продления","Extension limit reached"))

func item_details(lot: Dictionary) -> void:
	var box := open_panel(lot_title(lot))
	var subject := "crop"
	match lot.kind:
		"recipes": subject = "jar"
		"seeds": subject = "seed"
		"ingredients","supplies": subject = "ingredient"
	var drawing := artwork(box,subject,132)
	drawing.filled = 4
	drawing.growth = 0.12
	drawing.variant = lot.crop if lot.kind == "recipes" else lot.id
	if lot.kind in ["crops","seeds"]:
		drawing.tint = Color.html(game.catalog.row("crops",lot.id).color)
	if drawing.variant == "purple":
		note(box,trx("Secret · На кожуре дрожат крошечные звёзды.","Secret · Tiny stars shimmer across the skin."))
	note(box,trx("В наличии: %d","In stock: %d") % int(lot.qty))
	match lot.kind:
		"crops","recipes":
			note(box,trx("Качество: %d%% · рыночная оценка: %d за шт.","Quality: %d%% · estimated value: %d each") % [lot.quality,Game.Market.value(game.state,game.catalog,lot,game.now)])
		"seeds":
			var crop: Dictionary = game.catalog.row("crops",lot.id)
			note(box,trx("Рост: %d с · базовый урожай: %d","Growth: %d s · base yield: %d") % [crop.seconds,crop.yield])
		"ingredients":
			note(box,trx("Добавка для рассола. Используется в мастерской.","A brine ingredient used in the kitchen."))
		"supplies":
			note(box,trx("Улучшает грядку и активирует усиление урожая.","Improves a bed and activates a harvest boost."))
	var favorite:=stock_favorite(lot)
	button(box,trx("Убрать из избранного","Remove favorite") if favorite else trx("В избранное","Favorite"),func() -> void:
		var values: Array=game.state.settings.get("stock_favorites",[])
		var key:=stock_key(lot)
		if values.has(key): values.erase(key)
		else: values.append(key)
		game.state.settings.stock_favorites=values
		game.commit()
		item_details(lot))
	if lot.kind in ["crops","recipes"]:
		button(box,trx("Снять защиту","Unlock") if lot.locked else trx("Защитить","Protect"),func() -> void:
			if not game.state.buyer.is_empty() and int(game.state.buyer.uid)==int(lot.uid): game.state.buyer={}
			lot.locked=not lot.locked
			game.commit()
			item_details(lot))

func farm_seeds() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for lot: Dictionary in stock_lots(["seeds"]):
		if (Game.World.crop_family(game.catalog,lot.id)=="tomato")== (area==2): result.append(lot)
	return result

func active_seed() -> Dictionary:
	return Game.I.find(game.state,"seeds",game.state[seed_key()])

func seed_controls() -> void:
	var tray := card(content,paper)
	var title := row(tray)
	var seeds := farm_seeds()
	var picker := OptionButton.new()
	picker.fit_to_longest_item = false
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.custom_minimum_size.y = 50
	title.add_child(picker)
	if seeds.is_empty():
		picker.add_item(trx("Семена закончились","No seeds left"))
		picker.disabled = true
	else:
		var selected := 0
		for index: int in range(seeds.size()):
			var lot: Dictionary = seeds[index]
			picker.add_item("%s · ×%d" % [item("crops",lot.id),lot.qty])
			if lot.id == game.state[seed_key()]: selected = index
		picker.select(selected)
		game.state[seed_key()] = seeds[selected].id
		picker.item_selected.connect(func(index: int) -> void:
			game.state[seed_key()] = seeds[index].id
			game.persist()
			render())
		var crop: Dictionary = game.catalog.row("crops",game.state[seed_key()])
		note(tray,trx("Рост около %d с · урожай %d","About %d s · yield %d") % [crop.seconds,crop.yield])
	button(title,trx("Выбор","Select beds"),func() -> void:
		select_mode = not select_mode
		selected_beds.clear()
		render())
	if select_mode:
		note(tray,trx("Коснитесь грядок или задержите палец и проведите по ряду.","Tap beds or hold and sweep across them."))
		button(tray,trx("Посадить выбранные · %d","Plant selected · %d") % selected_beds.size(),func() -> void: plant_indexes(selected_beds.duplicate()),true).disabled = selected_beds.is_empty()
	else:
		note(tray,trx("Нажмите на грядку или удержите палец и проведите по ряду.","Tap a bed or hold and sweep across a row."))
	if game.state.planter and area==1:
		button(tray,trx("Автосеялка: %s","Auto planter: %s") % (item("crops",game.state.auto_seed) if not str(game.state.auto_seed).is_empty() else trx("выкл.","off")),func() -> void:
			game.state.auto_seed = "" if game.state.auto_seed == game.state[seed_key()] else game.state[seed_key()]
			game.commit())

func plant_all() -> void:
	if active_seed().is_empty(): mass_seeds()
	else: farm_mass("plant",game.state[seed_key()])

func plant_indexes(ids: Array) -> void:
	var count := 0
	for index: int in ids:
		count += int(Game.Farm.plant(game.state,game.catalog,index,game.state[seed_key()],game.now,area))
	selected_beds.clear()
	if count > 0: audio.effect("plant","effects")
	finish(count > 0,trx("Засеяно грядок: %d","Beds planted: %d") % count,true,0)

func inspect_lantern() -> void:
	var result := Game.Secrets.lantern(game.state,game.now)
	match result:
		"gift":
			game.start_event("moon")
			finish(true,trx("В фонаре осталось что-то прохладное на ощупь.","Something cool to the touch was left in the lantern."))
		"space":
			finish(false,"")
		_:
			finish(true,trx("В стекле отражаются луна и тени укропа.","The glass reflects the moon and dill-shaped shadows."))

func sound_settings() -> void:
	var box := open_panel(trx("Громкость","Volume"))
	var controls := {"master":trx("Общая","Master"),"music":trx("Музыка","Music"),"effects":trx("Действия","Effects"),"ambience":trx("Окружение","Ambience"),"interface":trx("Интерфейс","Interface")}
	for key: String in controls:
		var label := note(box,"%s · %d%%" % [controls[key],int(float(game.state.settings[key])*100)])
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = game.state.settings[key]
		slider.custom_minimum_size.y = 44
		box.add_child(slider)
		slider.value_changed.connect(func(value: float) -> void:
			game.state.settings[key] = value
			if key == "ambience" and value > 0.5: game.state.setting_traces.ambience = true
			label.text = "%s · %d%%" % [controls[key],roundi(value*100)]
			audio.configure(game.state.settings,tab == 0,game.state.event.id,area,tab == 5,tab))
		slider.drag_ended.connect(func(_changed: bool) -> void: game.persist())

func reveal_violet() -> void:
	var box := open_panel(trx("Фиолетовая легенда","Violet legend"))
	var light := card(box,Color("#e3c7ec") if not game.state.settings.dark else Color("#503760"))
	var specimen := artwork(light,"crop",200)
	specimen.variant = "purple"
	specimen.tint = Color("#9c56cd")
	rarity_stamp(box,"Secret")
	note(box,trx("Будто внутри дремлет закат.","As if a sunset were sleeping inside."))
	note(box,trx("В коллекции появилась новая запись.","A new entry has appeared in the collection."))
	if game.state.settings.motion:
		specimen.modulate = Color(1,1,1,0.0)
		create_tween().tween_property(specimen,"modulate",Color.WHITE,0.85).set_trans(Tween.TRANS_SINE)

func leave_game() -> void:
	game.advance(game.read_time())
	if game.persist():
		exit_to_title.emit()
	else:
		finish(false,"",false)

func wallet_details() -> void:
	var box:=open_panel(trx("Кошелёк","Wallet"))
	caption(box,trx("%d монет","%d coins") % int(game.state.coins))
	caption(box,trx("%d алмазов","%d diamonds") % int(game.state.diamonds))
	note(box,trx("Ур. %d · %d XP","Lv. %d · %d XP") % [game.level(),game.state.xp])
	button(box,trx("Прогресс и награды","Progress and rewards"),beyond.progression)

func notification_panel() -> void:
	var box := open_panel(trx("Уведомления","Notifications"))
	if notifications.is_empty(): note(box,trx("Новых уведомлений пока нет.","No new notifications."))
	for message: String in notifications:
		note(card(box,paper),message)

func graphics_panel() -> void:
	var box:=open_panel(trx("Графика","Graphics"))
	var quality:=OptionButton.new()
	for text: String in [trx("Низкие","Low"),trx("Средние","Medium"),trx("Высокие","High"),trx("Максимальные","Maximum")]:
		quality.add_item(text)
	quality.custom_minimum_size.y=50
	quality.select(clampi(int(game.state.settings.get("graphics",2)),0,3))
	quality.item_selected.connect(func(index: int) -> void:
		game.state.settings.graphics=index
		game.commit())
	box.add_child(quality)
	var fps:=OptionButton.new()
	fps.custom_minimum_size.y=50
	for value: int in [30,60,90,120]:
		fps.add_item("%d FPS" % value,value)
	var desired:=int(game.state.settings.get("max_fps",60))
	fps.select(maxi(0,fps.get_item_index(desired)))
	fps.item_selected.connect(func(index: int) -> void:
		var rate:=fps.get_item_id(index)
		game.state.settings.max_fps=rate
		Engine.max_fps=rate
		game.persist())
	box.add_child(fps)
	button(box,trx("Частицы · %s","Particles · %s") % yes_no(game.state.settings.get("particles",true)),func() -> void:
		game.state.settings.particles=not game.state.settings.get("particles",true)
		game.commit()
		graphics_panel())

func visual_themes() -> void:
	var box:=open_panel(trx("Темы интерфейса","Interface themes"))
	var names := {"":trx("Классическая","Classic"),"black":"AMOLED Black","night":trx("Космос","Orbit"),"neon":trx("Киберпанк","Cyberpunk"),"terminal":trx("Терминал","Terminal"),"snow":trx("Зима","Winter"),"zen":trx("Японский сад","Zen garden")}
	for key: String in names:
		var swatches := ArtStyle.palette({"ui_style":key},1)
		var preview := card(box,swatches.bg)
		var title := caption(preview,names[key],24,swatches.ink)
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var sample := row(preview)
		for color: Color in [swatches.paper,swatches.soft,swatches.main,swatches.ink]:
			var chip := Panel.new()
			chip.custom_minimum_size.y=50
			chip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			chip.add_theme_stylebox_override("panel",ArtStyle.flat(color,12,0,swatches.line))
			sample.add_child(chip)
		button(preview,trx("Применить","Apply"),func() -> void:
			game.state.settings.ui_style=key
			game.state.settings.purple=false
			game.commit()
			visual_themes())

func painted_hero(parent: Node,asset: String,height: int) -> Control:
	var painting:=Painting.new()
	painting.art=asset
	painting.custom_minimum_size.y=height
	painting.motion=game.state.settings.motion
	painting.particles=game.state.settings.get("particles",true)
	painting.density=clampi(int(game.state.settings.get("graphics",2)),0,3)
	painting.shade=0.22
	if game.state.settings.dark:
		painting.wash=Color(0.13,0.18,0.22,0.15)
	parent.add_child(painting)
	return painting

func soft_enter(control: Control,duration := 0.19) -> void:
	if not game.state.settings.motion: return
	control.modulate.a=0.58
	create_tween().tween_property(control,"modulate:a",1.0,duration).set_trans(Tween.TRANS_CUBIC)

func rarity_stamp(parent: Node,rarity: String) -> void:
	var color := Color.html(ArtStyle.RARITIES.get(rarity,"607454"))
	if game.state.settings.dark: color=color.lightened(0.42)
	var names := {"Common":"Обычный","Uncommon":"Необычный","Rare":"Редкий","Epic":"Эпический","Legendary":"Легендарный","Mythic":"Мифический","Divine":"Божественный","Secret":"Тайный"}
	caption(parent,trx(names.get(rarity,rarity),rarity),14,color)


func stock_key(lot: Dictionary) -> String:
	return "%s/%s/%s" % [lot.kind,lot.id,lot.mutation]

func stock_favorite(lot: Dictionary) -> bool:
	return game.state.settings.get("stock_favorites",[]).has(stock_key(lot))

func stock_value(lot: Dictionary) -> int:
	return Game.Market.value(game.state,game.catalog,lot,game.now) if lot.kind in ["crops","recipes"] else 0

func toggle_stock(id: int) -> void:
	if selected_stock.has(id): selected_stock.erase(id)
	else: selected_stock.append(id)
	render()

func protect_selected() -> void:
	var changed:=0
	for id: int in selected_stock:
		var lot:=Game.I.get_lot(game.state,id)
		if not lot.is_empty() and lot.kind in ["crops","recipes"] and not lot.locked:
			if not game.state.buyer.is_empty() and int(game.state.buyer.uid)==id: game.state.buyer={}
			lot.locked=true
			changed+=1
	selected_stock.clear()
	stock_selection=false
	finish(true,trx("Защищено партий: %d","Protected lots: %d") % changed)


func pager(parent: Node,current: int,total: int,previous: Callable,next: Callable) -> HBoxContainer:
	var pages:=row(parent,9)
	var left:=button(pages,"‹",previous)
	left.disabled=current<=1
	var label:=note(pages,"%d / %d" % [current,total])
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size.x=75
	var right:=button(pages,"›",next)
	right.disabled=current>=total
	return pages
