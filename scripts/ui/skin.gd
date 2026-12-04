extends RefCounted

const SANS = preload("res://assets/fonts/NotoSans-Regular.ttf")
const DISPLAY = preload("res://assets/fonts/NotoSerif-Bold.ttf")
const GOLD := Color("#DDB65E")
const RARITIES := {"Common":"607454","Uncommon":"3F7859","Rare":"416D92","Epic":"77559B","Legendary":"996622","Mythic":"9C4943","Divine":"226C73","Secret":"8052BD"}
static var themes: Dictionary = {}

static func palette(settings: Dictionary,area := 1,purple_allowed := false) -> Dictionary:
	var p := colors("F5F3EA","FFFDF6","28382D","586B5B","DCE6D2","426B45","D6DDCD")
	if settings.get("dark",false):
		p = colors("1D2923","27362D","EDEFE0","B8C6B7","354C3C","467453","48604F")
	if area == 2:
		p = colors("F3E9DA","FFFAF0","432D25","755B4D","EED9C7","965343","DAC6B5") if not settings.get("dark",false) else colors("2C211F","362925","F8ECDF","D5B8A5","4F3831","985649","664A40")
	match settings.get("ui_style",""):
		"black": p = colors("000000","101313","F1F5ED","ADBDB4","1C2723","396C54","303E38")
		"night": p = colors("161F30","253149","F1EBFA","BAC4DA","344461","4E6497","4A5E80")
		"neon": p = colors("201828","302439","F5EDF8","D4B9D9","492C50","825176","624469")
		"terminal": p = colors("0D1D18","162B22","E1F5E4","A7CEB3","203B2F","3A7459","315144")
		"snow": p = colors("EDF3F1","F8FCF9","2A3E42","4E6971","D7E7E9","427887","CEDDE0")
		"zen": p = colors("F1EBE1","FFFBF1","432D29","67584A","E8DED1","77695A","DDD2C1")
	if settings.get("purple",false) and purple_allowed:
		p = colors("F1E9F3","FFF8FA","402648","654D70","E6D8EB","704983","DECEE6") if not settings.get("dark",false) else colors("251E30","322740","F5EAF5","CBB7D3","483553","7B5390","55415F")
	return p

static func colors(bg: String,paper: String,ink: String,muted: String,soft: String,main: String,line: String) -> Dictionary:
	return {"bg":Color.html(bg),"paper":Color.html(paper),"ink":Color.html(ink),"muted":Color.html(muted),"soft":Color.html(soft),"main":Color.html(main),"line":Color.html(line)}

static func flat(color: Color,radius := 16,pad := 12,border := Color.TRANSPARENT,shadow := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color=color
	box.set_corner_radius_all(radius)
	for side: Side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: box.set_content_margin(side,pad)
	if border.a>0:
		box.border_color=border
		box.set_border_width_all(1)
	if shadow>0:
		box.shadow_color=Color(0.14,0.18,0.11,0.14)
		box.shadow_size=shadow
		box.shadow_offset=Vector2(0,2)
	return box

static func theme(p: Dictionary) -> Theme:
	var key := str(p)
	if themes.has(key): return themes[key]
	var t := Theme.new()
	t.default_font=SANS
	t.default_font_size=18
	for kind: String in ["Label","Button","OptionButton","LineEdit","CheckBox","CheckButton","PopupMenu","SpinBox"]:
		for setting: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_selected_color"]:
			t.set_color(setting,kind,p.ink)
		t.set_color("font_disabled_color",kind,p.muted)
		t.set_color("font_placeholder_color",kind,p.muted)
		t.set_color("font_outline_color",kind,Color.TRANSPARENT)
	for kind: String in ["Button","OptionButton","LineEdit"]:
		t.set_stylebox("normal",kind,flat(p.soft,12,9,p.line))
		t.set_stylebox("hover",kind,flat(p.soft.lightened(0.055),12,9,p.line))
		t.set_stylebox("pressed",kind,flat(p.soft.darkened(0.11),12,9,p.line))
		t.set_stylebox("disabled",kind,flat(p.bg,12,9,p.line))
		t.set_stylebox("read_only",kind,flat(p.bg,12,9,p.line))
		var focus:=flat(Color.TRANSPARENT,12,9,p.main)
		focus.set_border_width_all(2)
		t.set_stylebox("focus",kind,focus)
	t.set_color("caret_color","LineEdit",p.ink)
	t.set_stylebox("panel","PopupMenu",flat(p.paper,12,8,p.line,4))
	t.set_stylebox("hover","PopupMenu",flat(p.soft,8,7))
	t.set_constant("v_separation","PopupMenu",12)
	t.set_stylebox("background","ProgressBar",flat(p.soft,5,0))
	t.set_stylebox("fill","ProgressBar",flat(p.main,5,0))
	t.set_stylebox("slider","HSlider",flat(p.soft,3,3))
	t.set_stylebox("grabber_area","HSlider",flat(p.main,3,3))
	t.set_stylebox("grabber_area_highlight","HSlider",flat(p.main.lightened(0.1),3,3))
	t.set_stylebox("scroll","VScrollBar",flat(p.soft,5,3))
	t.set_stylebox("grabber","VScrollBar",flat(p.main,5,3))
	if themes.size() >= 20: themes.clear()
	themes[key]=t
	return t

static func button(node: Button,p: Dictionary,primary: bool) -> void:
	var color: Color=p.main if primary else p.soft
	var foreground: Color=Color("#fffdf5") if primary else p.ink
	node.custom_minimum_size.y=54
	node.mouse_filter=Control.MOUSE_FILTER_PASS
	node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	node.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	node.add_theme_stylebox_override("normal",flat(color,13,6,color.lightened(0.05) if primary else p.line,2 if primary else 0))
	node.add_theme_stylebox_override("hover",flat(color.lightened(0.08),13,6,p.line))
	node.add_theme_stylebox_override("pressed",flat(color.darkened(0.09),13,6))
	node.add_theme_stylebox_override("disabled",flat(p.bg,13,6,p.line))
	for setting: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]: node.add_theme_color_override(setting,foreground)
	node.add_theme_color_override("font_disabled_color",p.muted)
