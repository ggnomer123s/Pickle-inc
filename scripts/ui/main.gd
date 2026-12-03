extends Control

const Game = preload("res://scripts/core/game.gd")
const Art = preload("res://scripts/ui/art.gd")
const TAB_RU := ["Ферма","Засолка","Склад","Рынок","Магазин"]
const TAB_EN := ["Farm","Kitchen","Storage","Market","Shop"]
const GLOSSARY := ["crops","mutations","recipes","ingredients","buyers","events"]

var game := Game.new()
var tab := 0
var root: VBoxContainer
var content: VBoxContainer
var scroller: ScrollContainer
var modal: Control
var modal_frame: MarginContainer
var discovery_count := 0
var displayed_coins := -1
var last_action_time := 0
var feedback_until := 0
var feedback_label: Control
var feedback_bed := -1
var feedback_kind := ""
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
var cream: Color
var paper: Color
var ink: Color
var muted: Color
var green := Color("#426b45")
var accent: Color
var title_font := FontVariation.new()

func _ready() -> void:
	game.changed.connect(render)
	discovery_count = game.state.discoveries.size()
	title_font.base_font = ThemeDB.fallback_font
	title_font.variation_embolden = 0.45
	resized.connect(apply_safe_area)
	render()
	if not game.report.is_empty() and int(game.report.crops)+int(game.report.pickles)+int(game.report.sold) > 0:
		var box := open_panel(trx("Пока вас не было","While you were away"))
		note(box,trx("Созрело огурцов: %d\nГотово банок: %d\nПродано: %d · +%d монет","Cucumbers matured: %d\nJars ready: %d\nSold: %d · +%d coins") % [game.report.crops,game.report.pickles,game.report.sold,game.report.coins])

func _process(delta: float) -> void:
	elapsed += delta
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

func _notification(what: int) -> void:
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
	var dark: bool = game.state.settings.dark
	cream = Color("#202a24") if dark else Color("#f4f1e7")
	paper = Color("#2d3b31") if dark else Color("#fffdf7")
	ink = Color("#edf0dd") if dark else Color("#343d34")
	muted = Color("#b6c6ae") if dark else Color("#586951")
	accent = Color("#3c513e") if dark else Color("#d3dfc5")

func form_theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = 19
	for type: String in ["OptionButton","LineEdit","CheckBox","CheckButton","PopupMenu","SpinBox"]:
		for color_key: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_selected_color"]:
			result.set_color(color_key,type,ink)
		result.set_color("font_disabled_color",type,muted)
		result.set_color("font_placeholder_color",type,muted)
		result.set_color("font_outline_color",type,Color.TRANSPARENT)
	for kind: String in ["OptionButton","LineEdit"]:
		result.set_stylebox("normal",kind,surface(accent,12,9))
		result.set_stylebox("hover",kind,surface(accent.lightened(0.035),12,9))
		result.set_stylebox("pressed",kind,surface(accent.darkened(0.035),12,9))
		result.set_stylebox("disabled",kind,surface(cream,12,9))
		result.set_stylebox("read_only",kind,surface(cream,12,9))
	result.set_color("caret_color","LineEdit",ink)
	result.set_stylebox("panel","PopupMenu",surface(paper,13,8))
	result.set_stylebox("hover","PopupMenu",surface(accent,8,6))
	result.set_stylebox("background","ProgressBar",surface(accent,6,2))
	result.set_stylebox("fill","ProgressBar",surface(green,6,2))
	return result

func surface(color: Color, radius := 16, pad := 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = pad
	style.content_margin_right = pad
	style.content_margin_top = pad
	style.content_margin_bottom = pad
	return style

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
	var skin := surface(color,20,14)
	skin.shadow_color = Color(0.12,0.17,0.11,0.10)
	skin.shadow_size = 3
	skin.shadow_offset = Vector2(0,2)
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
	node.custom_minimum_size.y = 52
	node.mouse_filter = Control.MOUSE_FILTER_PASS
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.add_theme_font_size_override("font_size",18)
	node.add_theme_stylebox_override("normal",surface(green if main else accent,12,6))
	node.add_theme_stylebox_override("hover",surface(green.lightened(0.12) if main else accent.lightened(0.07),12,6))
	node.add_theme_stylebox_override("pressed",surface(green.darkened(0.12) if main else accent.darkened(0.10),12,6))
	node.add_theme_stylebox_override("disabled",surface(paper,12,6))
	for key: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		node.add_theme_color_override(key,Color("#fffdf5") if main else ink)
	node.add_theme_color_override("font_disabled_color",muted)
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
	var brand := caption(top,"PICKLE INC.",22)
	brand.autowrap_mode = TextServer.AUTOWRAP_OFF
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icon_action(top,"growth",trx("Усиления","Boosts"),show_buffs)
	icon_action(top,"book",trx("Коллекция","Collection"),show_book)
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
	var level := caption(balance,trx("Ур. %d","Lv. %d") % game.level(),18,muted)
	level.autowrap_mode = TextServer.AUTOWRAP_OFF
	if displayed_coins >= 0 and int(game.state.coins) > displayed_coins and game.state.settings.motion:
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
	buff_strip()
	tutorial_hint()
	match tab:
		0: farm_page()
		1: kitchen_page()
		2: storage_page()
		3: market_page()
		4: shop_view()
	if not banner.is_empty():
		var toast := card(root,accent)
		feedback_label = toast.get_parent()
		caption(toast,banner,17)
		feedback_until = Time.get_ticks_msec()+4400
	var nav := row(root,5)
	var symbols := ["farm","jar","store","market","shop"]
	for index: int in range(5):
		var cell := button(nav,TAB_EN[index] if game.state.settings.english else TAB_RU[index],switch_tab.bind(index),index == tab)
		cell.icon = icon(symbols[index])
		cell.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		cell.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.expand_icon = true
		cell.add_theme_constant_override("icon_max_width",22)
		cell.add_theme_font_size_override("font_size",16)
		cell.add_theme_color_override("icon_normal_color",Color.WHITE if index == tab else ink)
		cell.add_theme_color_override("icon_hover_color",Color.WHITE if index == tab else ink)
		cell.custom_minimum_size = Vector2(48,65)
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
	tab = index
	banner = ""
	render()
	scroller.set_deferred("scroll_vertical",0)
	if game.state.settings.motion:
		content.modulate.a = 0.6
		create_tween().tween_property(content,"modulate:a",1.0,0.18)

func artwork(parent: Node, subject: String, height: int) -> Control:
	var art := Art.new()
	art.subject = subject
	art.custom_minimum_size.y = height
	parent.add_child(art)
	return art

func finish(ok: bool, message: String, close := true, step := -1) -> void:
	if ok and step >= 0:
		game.tutorial_action(step)
	banner = message if ok else trx("Проверьте запасы, место и условия действия.","Check the stock, space, and action requirements.")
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
	panel.add_theme_stylebox_override("panel",surface(paper,24,16))
	modal_frame.add_child(panel)
	var layout := column(panel,12)
	caption(layout,title,27)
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
	control.custom_minimum_size.x = 48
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

func farm_page() -> void:
	var hero := card(content,accent)
	caption(hero,trx("Огуречная ферма","The cucumber patch"),32)
	note(hero,trx("Ваш огород · %d грядок","Your garden · %d beds") % game.state.beds.size())
	artwork(hero,"farm",146)
	var quick := row(content)
	button(quick,trx("Полить все","Water all"),farm_mass.bind("water"))
	button(quick,trx("Собрать всё","Harvest all"),farm_mass.bind("harvest"))
	button(quick,trx("Засеять","Plant all"),mass_seeds)
	var grid := GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	content.add_child(grid)
	for index: int in range(game.state.beds.size()):
		var panel := card(grid,paper)
		panel.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var art := artwork(panel,"bed",87)
		if index == feedback_bed and game.state.settings.motion:
			art.effect = feedback_kind
			art.effect_amount = 1.0
			var fade := create_tween()
			fade.tween_method(func(alpha: float) -> void:
				if is_instance_valid(art):
					art.effect_amount = alpha
					art.queue_redraw(),1.0,0.0,0.6)
		var control := button(panel,"",bed_panel.bind(index),true)
		var hint := note(panel,"")
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var refresh := func() -> void:
			var bed: Dictionary = game.state.beds[index]
			var remaining := 0 if bed.is_empty() else maxi(0,int(bed.end)-game.now)
			control.text = trx("Посадить","Plant") if bed.is_empty() else (trx("Собрать","Harvest") if remaining == 0 else item("crops",bed.crop))
			hint.text = trx("Грядка %d","Bed %d") % (index+1) if bed.is_empty() else (trx("Урожай готов","Ready to harvest") if remaining == 0 else trx("%d с · %s","%d s · %s") % [remaining,trx("полито","watered") if bed.watered else trx("сухо","dry")])
			art.growth = 0.0 if bed.is_empty() else clampf(1.0 - float(remaining)/maxi(1,int(bed.end)-int(bed.start)),0.08,1.0)
			if not bed.is_empty():
				art.tint = Color.html(game.catalog.row("crops",bed.crop).color)
			art.wet = not bed.is_empty() and bed.watered
			art.motion = game.state.settings.motion
			art.queue_redraw()
		if (int(game.state.tutorial) == 0 and game.state.beds[index].is_empty()) or (int(game.state.tutorial) in [1,2] and not game.state.beds[index].is_empty()):
			highlight(control)
		live.append(refresh)
		refresh.call()
	feedback_bed = -1

func bed_panel(index: int) -> void:
	var bed: Dictionary = game.state.beds[index]
	if not bed.is_empty() and int(bed.end) <= game.now:
		bed_action("harvest",index)
		return
	var box := open_panel(trx("Грядка %d","Bed %d") % (index+1))
	if bed.is_empty():
		for lot: Dictionary in game.state.stock:
			if lot.kind == "seeds":
				var crop: String = lot.id
				button(box,"%s · %d" % [item("crops",crop),lot.qty],bed_action.bind("plant",index,crop),true)
		if box.get_child_count() == 0:
			note(box,trx("Семена можно купить в магазине.","Buy seeds at the shop."))
	else:
		artwork(box,"bed",90).growth = 0.6
		caption(box,item("crops",bed.crop))
		note(box,trx("Полив ускорит рост и улучшит урожай.","Watering boosts growth and quality."))
		button(box,trx("Полить","Water"),bed_action.bind("water",index),true).disabled = bed.watered
		button(box,trx("Удобрить","Fertilize"),func() -> void: finish(Game.Farm.fertilize(game.state,index,game.now,game.catalog),trx("Удобрение внесено","Fertilizer applied"))).disabled = bed.fertile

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
	var head := card(content,accent)
	var art := artwork(head,"barrel" if vessel == "barrel" else "jar",132)
	art.filled = mix.size()
	note(head,trx("Выберите огурцы и добавки для рассола.","Choose your cucumbers and brine ingredients."))
	for index: int in range(game.state.batches.size()):
		var batch: Dictionary = game.state.batches[index]
		var panel := card(content,paper)
		caption(panel,"%s ×%d" % [item("vessels",batch.vessel),batch.qty])
		var bar := ProgressBar.new()
		bar.show_percentage = false
		panel.add_child(bar)
		var claim := button(panel,"",func() -> void: finish(Game.Kitchen.collect(game.state,index,game.now,game.catalog),trx("Соления на складе","Pickles in storage"),true,3),true)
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
	for id: String in game.state.vessels:
		vessels.add_item(item("vessels",id))
	vessels.select(game.state.vessels.find(vessel))
	form.add_child(vessels)
	note(form,trx("Огурцов в партии","Cucumbers per batch"))
	var qty := quantity(form,1)
	var set_max := func() -> void:
		var lot := Game.I.get_lot(game.state,picker.get_selected_id())
		qty.max_value = mini(int(lot.qty),int(game.catalog.row("vessels",vessel).capacity))
		qty.value = qty.max_value
	picker.item_selected.connect(func(index: int) -> void:
		selected_lot = picker.get_item_id(index)
		set_max.call())
	vessels.item_selected.connect(func(index: int) -> void:
		vessel = game.state.vessels[index]
		art.subject = "barrel" if vessel == "barrel" else "jar"
		art.queue_redraw()
		set_max.call())
	set_max.call()
	var time_choice := CheckButton.new()
	time_choice.text = trx("Длительная выдержка (+ качество)","Long cure (+ quality)")
	time_choice.button_pressed = slow
	time_choice.toggled.connect(func(value: bool) -> void: slow = value)
	form.add_child(time_choice)
	var known := OptionButton.new()
	known.fit_to_longest_item = false
	known.custom_minimum_size.y = 48
	known.add_item(trx("Известные рецепты","Known recipes"))
	var ids: Array[String] = [""]
	for id: String in game.catalog.group("recipes"):
		if id != "wild" and game.state.discoveries.has("recipes/"+id):
			known.add_item(item("recipes",id))
			ids.append(id)
	form.add_child(known)
	known.item_selected.connect(func(index: int) -> void:
		if index > 0:
			mix = game.catalog.row("recipes",ids[index]).mix.duplicate()
			render())
	var ingredients := GridContainer.new()
	ingredients.columns = 2
	ingredients.mouse_filter = Control.MOUSE_FILTER_PASS
	form.add_child(ingredients)
	for id: String in game.catalog.group("ingredients"):
		var ingredient := Game.I.find(game.state,"ingredients",id)
		var check := CheckBox.new()
		check.text = "%s · %d" % [item("ingredients",id),int(ingredient.get("qty",0))]
		check.button_pressed = mix.has(id)
		check.mouse_filter = Control.MOUSE_FILTER_PASS
		check.custom_minimum_size.y = 42
		check.toggled.connect(func(enabled: bool) -> void:
			if enabled: mix.append(id)
			else: mix.erase(id)
			art.filled = mix.size()
			art.queue_redraw())
		ingredients.add_child(check)
	var kitchen_action := button(form,trx("Начать засолку","Start brining"),func() -> void:
		finish(Game.Kitchen.start(game.state,game.catalog,picker.get_selected_id(),int(qty.value),mix,vessel,slow,game.now),trx("Партия готовится","Batch started")),true)
	if int(game.state.tutorial) == 3: highlight(kitchen_action)

func category(kind: String) -> String:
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
	var list := column(content)
	var refresh := func() -> void:
		for child: Node in list.get_children():
			list.remove_child(child)
			child.queue_free()
		var lots := stock_lots(["seeds","crops","ingredients","recipes","supplies"])
		if sort_stock:
			lots.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return lot_title(a).nocasecmp_to(lot_title(b)) < 0)
		for lot: Dictionary in lots:
			if not stock_filter.is_empty() and lot.kind != stock_filter: continue
			if not query.is_empty() and not lot_title(lot).to_lower().contains(query.to_lower()): continue
			var panel := card(list,paper)
			var actions := row(panel)
			if lot.kind in ["crops","recipes"]:
				var drawing := artwork(actions,"jar" if lot.kind == "recipes" else "crop",50)
				drawing.custom_minimum_size.x = 56
				drawing.filled = 3
			caption(actions,lot_title(lot),20).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button(panel,trx("О предмете","Item details"),item_details.bind(lot))
			if lot.kind in ["crops","recipes"]:
				button(panel,trx("Под защитой · снять","Protected · unlock") if lot.locked else trx("Защитить","Protect"),func() -> void:
					if not game.state.buyer.is_empty() and int(game.state.buyer.uid) == int(lot.uid):
						game.state.buyer = {}
					lot.locked = not lot.locked
					game.commit())
		if list.get_child_count() == 0:
			note(list,trx("Здесь появятся покупки, урожай и готовые соления.","Purchases, harvests, and finished jars appear here.") if query.is_empty() and stock_filter.is_empty() else trx("Нет подходящих запасов.","No matching stock."))
	filters.item_selected.connect(func(index: int) -> void:
		stock_filter = kinds[index]
		refresh.call())
	search.text_changed.connect(func(value: String) -> void:
		query = value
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
	note(content,trx("Репутация · %d","Reputation · %d") % game.state.reputation)
	var buyer: Dictionary = game.state.buyer
	if not buyer.is_empty():
		var panel := card(content,accent)
		var portrait := artwork(panel,"buyer",112)
		portrait.variant = buyer.type
		caption(panel,item("buyers",buyer.type),25)
		var lot := Game.I.get_lot(game.state,int(buyer.uid))
		note(panel,trx("Хочу %s · партия %d шт.","I’m looking for %s · %d units") % [item(lot.kind,lot.id),buyer.qty])
		caption(panel,trx("Могу дать %d монет.","I can offer %d coins.") % buyer.offer if not buyer.counter else trx("Дороговато. Как насчёт %d монет?","A little steep. How about %d coins?") % buyer.offer)
		var patience := note(panel,"")
		var refresh := func() -> void: patience.text = trx("Терпение %d · до ухода %d с","Patience %d · leaves in %d s") % [buyer.patience,maxi(0,int(buyer.end)-game.now)]
		live.append(refresh)
		refresh.call()
		var actions := row(panel)
		var accept := button(actions,trx("Принять","Accept"),func() -> void: finish(Game.Market.sell(game.state,game.now),trx("Сделка завершена","Deal complete"),true,4 if lot.kind == "recipes" else -1),true)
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
			finish(Game.Market.find_buyer(game.state,game.catalog,Game.I.get_lot(game.state,picker.get_selected_id()),int(qty.value),game.level(),game.rng,game.now),trx("Покупатель на рынке","Buyer found")),true).disabled = not buyer.is_empty()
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
			for id: String in game.catalog.group("crops"):
				var spec: Dictionary = game.catalog.row("crops",id)
				shop_entry("seeds",id,item("crops",id),trx("%d с · урожай %d · уровень %d","%d s · yield %d · level %d") % [spec.seconds,spec.yield,spec.level],int(spec.level) > game.level())
		1:
			for id: String in game.catalog.group("ingredients"):
				shop_entry("ingredients",id,item("ingredients",id),"",false)
		2:
			shop_entry("supplies","fertilizer",trx("Удобрение","Fertilizer"),trx("+1 к урожаю, выше качество и шанс мутации.","+1 harvest, better quality and mutation chance."),false)
		3:
			shop_entry("bed","",trx("Новая грядка","New bed"),trx("+1 место для посадки","+1 planting spot"),game.state.beds.size() >= 12)
			shop_entry("storage","",trx("Расширение склада","Storage expansion"),trx("+25 мест на складе","+25 storage capacity"),false)
			shop_entry("soil","",trx("Плодородная почва","Fertile soil"),trx("Больше качества и мутаций","Higher quality and mutation chance"),int(game.state.soil) >= 5)
			shop_entry("irrigation","",trx("Автополив","Auto irrigation"),trx("Полив при посадке · уровень 3","Waters at planting · level 3"),game.state.irrigation or game.level() < 3)
			for id: String in game.catalog.group("vessels"):
				if not game.state.vessels.has(id):
					var spec: Dictionary = game.catalog.row("vessels",id)
					shop_entry("vessels",id,item("vessels",id),trx("До %d шт. · уровень %d","Up to %d units · level %d") % [spec.capacity,spec.level],int(spec.level) > game.level())

func shop_entry(kind: String,id: String,title: String,summary: String,locked: bool) -> void:
	var panel := card(content,paper)
	var line := row(panel)
	caption(line,title,21).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(line,trx("Купить · %d","Buy · %d") % game.price(kind,id),func() -> void:
		finish(game.buy(kind,id),trx("Покупка совершена","Purchase complete"),true,5 if kind in ["bed","storage","soil","irrigation","vessels"] else -1),true).disabled = locked
	if not summary.is_empty():
		note(panel,summary)
	if locked:
		note(panel,trx("Требования указаны выше или улучшение уже куплено.","See the requirements above or the upgrade is already owned."))
	elif game.price(kind,id) > int(game.state.coins):
		note(panel,trx("Не хватает монет","Not enough coins"))

func show_book() -> void:
	var box := open_panel(trx("Коллекция","Collection"))
	var discovered := 0
	var total := 0
	for section: String in GLOSSARY:
		for id: String in game.catalog.group(section):
			total += 1
			if game.state.discoveries.has(section+"/"+id): discovered += 1
	note(box,trx("Открыто %d из %d · %d%%","Discovered %d of %d · %d%%") % [discovered,total,roundi(float(discovered)*100/total)])
	var picker := OptionButton.new()
	picker.custom_minimum_size.y = 52
	picker.fit_to_longest_item = false
	for section: String in GLOSSARY:
		picker.add_item(category(section))
	picker.select(GLOSSARY.find(book_section))
	box.add_child(picker)
	picker.item_selected.connect(func(index: int) -> void:
		book_section = GLOSSARY[index]
		show_book())
	var section_found := 0
	var section_total: int = game.catalog.group(book_section).size()
	for id: String in game.catalog.group(book_section):
		if game.state.discoveries.has(book_section+"/"+id): section_found += 1
	note(box,trx("Раздел · %d%%","Section · %d%%") % roundi(float(section_found)*100/section_total))
	for id: String in game.catalog.group(book_section):
		var key := book_section+"/"+id
		var panel := card(box,paper)
		if game.state.discoveries.has(key):
			caption(panel,item(book_section,id))
			var date := Time.get_date_string_from_unix_time(int(game.state.discoveries[key]))
			note(panel,trx("Открыто %s","Discovered %s") % date)
			var spec: Dictionary = game.catalog.row(book_section,id)
			match book_section:
				"crops":
					artwork(panel,"crop",54).tint = Color.html(spec.color)
					note(panel,trx("Рост %d с · урожай %d","Growth %d s · yield %d") % [spec.seconds,spec.yield])
				"recipes":
					artwork(panel,"jar",58).filled = 3
					var ingredients: PackedStringArray = []
					for ingredient: String in spec.mix: ingredients.append(item("ingredients",ingredient))
					note(panel,", ".join(ingredients) if id != "wild" else trx("Непредсказуемый рассол","Unpredictable brine"))
				"buyers": artwork(panel,"buyer",62)
				"mutations": artwork(panel,"crop",54).tint = Color.html(spec.color)
		else:
			caption(panel,trx("? · Не открыто","? · Undiscovered"),19,muted)

func settings() -> void:
	var box := open_panel(trx("Настройки","Settings"))
	button(box,trx("English","Русский"),set_option.bind("english"))
	button(box,trx("Переключить тему","Switch theme"),set_option.bind("dark"))
	button(box,trx("Анимация · %s","Animation · %s") % yes_no(game.state.settings.motion),set_option.bind("motion"))
	button(box,trx("Обучение заново","Replay tutorial"),func() -> void:
		game.state.tutorial = 0
		close_panel()
		switch_tab(0)
		game.persist())
	button(box,trx("Вибрация · %s","Haptics · %s") % yes_no(game.state.settings.haptics),set_option.bind("haptics"))
	button(box,trx("Звук · %s","Sound · %s") % yes_no(game.state.settings.sound),set_option.bind("sound"))
	if OS.is_debug_build():
		button(box,"Developer menu",debug_menu)

func yes_no(value: bool) -> String:
	return trx("вкл.","on") if value else trx("выкл.","off")

func set_option(key: String) -> void:
	game.state.settings[key] = not game.state.settings[key]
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
		for bed: Dictionary in game.state.beds:
			if not bed.is_empty(): bed.end = game.now
		for batch: Dictionary in game.state.batches: batch.end = game.now
		finish(true,"Ready to collect"))
	button(box,"Start mutation day",func() -> void:
		game.start_event("mutation")
		finish(true,"Mutation day"))
	button(box,"Inspect save",func() -> void:
		caption(open_panel("Save"),JSON.stringify(game.state,"  "),14))

func click_sound() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var player := get_node_or_null("Feedback") as AudioStreamPlayer
	if player == null:
		player = AudioStreamPlayer.new()
		player.name = "Feedback"
		var wave := AudioStreamWAV.new()
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate = 22050
		var samples := PackedByteArray()
		var length := 1000
		samples.resize(length*2)
		for index: int in range(length):
			var signal_value := sin(TAU*480*index/wave.mix_rate)*pow(1.0-float(index)/length,3)*2600
			samples.encode_s16(index*2,roundi(signal_value))
		wave.data = samples
		player.stream = wave
		add_child(player)
	player.play()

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
			ok = Game.Farm.plant(game.state,game.catalog,index,crop,game.now)
			message = trx("Семена посажены","Seeds planted")
		"water":
			ok = Game.Farm.water(game.state,index,game.now)
			step = 1
			message = trx("Грядка полита","Bed watered")
		"harvest":
			ok = Game.Farm.harvest(game.state,game.catalog,game.rng,index,game.now)
			step = 2
			message = trx("Урожай на складе","Harvest in storage")
	if ok:
		feedback_bed = index
		feedback_kind = action
	finish(ok,message,true,step)

func farm_mass(action: String, crop := "") -> void:
	var count := 0
	var step := -1
	var message := ""
	for index: int in range(game.state.beds.size()):
		match action:
			"water":
				step = 1
				message = trx("Полито грядок: %d","Beds watered: %d")
				count += int(Game.Farm.water(game.state,index,game.now))
			"harvest":
				step = 2
				message = trx("Собрано грядок: %d","Beds harvested: %d")
				count += int(Game.Farm.harvest(game.state,game.catalog,game.rng,index,game.now))
			"plant":
				step = 0
				message = trx("Засеяно грядок: %d","Beds planted: %d")
				count += int(Game.Farm.plant(game.state,game.catalog,index,crop,game.now))
	if count > 0:
		finish(true,message % count,true,step)
	else:
		banner = trx("Нет подходящих грядок или не хватает места на складе.","No eligible beds or insufficient storage space.")
		close_panel()
		render()

func mass_seeds() -> void:
	var box := open_panel(trx("Засеять свободные грядки","Plant empty beds"))
	var seeds := stock_lots(["seeds"])
	if seeds.is_empty():
		note(box,trx("Купите семена в магазине.","Buy seeds at the shop."))
	for lot: Dictionary in seeds:
		button(box,lot_title(lot),farm_mass.bind("plant",lot.id),true)

func buff_strip() -> void:
	if game.state.buffs.is_empty():
		return
	var strip := GridContainer.new()
	strip.columns = 4
	strip.mouse_filter = Control.MOUSE_FILTER_PASS
	strip.add_theme_constant_override("h_separation",6)
	strip.add_theme_constant_override("v_separation",6)
	content.add_child(strip)
	for key: String in game.state.buffs:
		var effect := button(strip,"",show_buffs.bind(key))
		effect.icon = icon(key)
		effect.add_theme_color_override("icon_normal_color",ink)
		effect.add_theme_constant_override("icon_max_width",18)
		effect.add_theme_font_size_override("font_size",15)
		effect.tooltip_text = item("buffs",key)
		var refresh := func() -> void: effect.text = clock_text(Game.Buffs.deadline(game.state,key)-game.now)
		live.append(refresh)
		refresh.call()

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
		"seeds": subject = "bed"
		"ingredients","supplies": subject = "ingredient"
	var drawing := artwork(box,subject,132)
	drawing.filled = 4
	drawing.growth = 0.12
	drawing.variant = lot.id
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
