extends Control

const Gallery = preload("res://scripts/ui/gallery.gd")

var subject := "farm"
var growth := 0.0
var filled := 0
var wet := false
var motion := true
var particles := true
var fertile := false
var interactive := false
var ingredients: Array = []
var produce := "garden"
var liquid_effect := 0.0
var soil_index := 0
var empty_book := false
var variant := ""
var effect := ""
var effect_amount := 0.0
var farm_colors: Dictionary = {}
var tomato := false
var crop_pattern := 0
var pot_trait := ""
var decorations: Array[String] = []
var tint := Color("#719646")

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	if draw_art_asset(): return
	var ratio := minf(size.x / 480.0, size.y / 148.0) if subject in ["farm","town"] else minf(size.x / 120.0, size.y / 90.0)
	draw_set_transform(size * 0.5, 0.0, Vector2(ratio,ratio))
	match subject:
		"farm": landscape()
		"town": town_art()
		"building": location()
		"bed":
			bed()
			bed_effect()
		"jar": jar()
		"barrel": barrel()
		"ingredient": ingredient()
		"seed": packet()
		"greenhouse": greenhouse(Vector2.ZERO)
		"tool": tool()
		"soil": soil_patch()
		"jar_stage": jar()
		"buyer": buyer()
		_: pickle(Vector2.ZERO,0.25,1.4)

func landscape() -> void:
	draw_circle(Vector2(129,-32),27,Color("#f5e1a6"))
	draw_circle(Vector2(129,-32),19,Color("#f8ce72"))
	for x: float in [-161.0,39.0]:
		draw_line(Vector2(x-13,-30),Vector2(x+15,-30),Color("#f6efda"),4,true)
		draw_circle(Vector2(x,-33),7,Color("#f6efda"))
	draw_colored_polygon(PackedVector2Array([Vector2(-240,66),Vector2(-240,28),Vector2(-183,-13),Vector2(-125,-20),Vector2(-78,-8),Vector2(1,31),Vector2(64,17),Vector2(138,-3),Vector2(212,7),Vector2(240,25),Vector2(240,66)]),Color.html(farm_colors.get("hills","a8b982")))
	draw_colored_polygon(PackedVector2Array([Vector2(-240,66),Vector2(-240,48),Vector2(-124,45),Vector2(-36,29),Vector2(34,21),Vector2(137,34),Vector2(240,66)]),Color.html(farm_colors.get("land","839963")))
	draw_rect(Rect2(-58,-16,71,59),Color("#e9bf83"))
	draw_colored_polygon(PackedVector2Array([Vector2(-69,-12),Vector2(-23,-48),Vector2(24,-12)]),Color("#a45743"))
	draw_rect(Rect2(-32,8,18,35),Color("#865943"))
	draw_rect(Rect2(-4,0,10,14),Color("#f6ead3"))
	if variant == "greenhouse": greenhouse(Vector2(83,22))
	for center: Vector2 in [Vector2(-119,22),Vector2(56,20),Vector2(165,21),Vector2(190,34)]:
		draw_rect(Rect2(center + Vector2(-2,0),Vector2(4,23)),Color("#8e694a"))
		draw_circle(center,14,Color("#53794d"))
		draw_circle(center + Vector2(-5,-4),9,Color("#6d905c"))
	for index: int in range(4):
		var x := -195.0 + index * 42.0
		draw_line(Vector2(x,67),Vector2(x+25,43),Color.html(farm_colors.get("path","cab077")),3.0,true)
	for index: int in range(decorations.size()):
		decor(decorations[index],Vector2(-160+154*index,37))

func bed() -> void:
	var pot:=Gallery.texture("pot")
	if pot!=null and not tomato:
		draw_texture_rect(pot,Rect2(-49,-15,98,51),false,Color("#f4dfbd"))
	elif pot!=null:
		draw_texture_rect(pot,Rect2(-49,-20,98,56),false)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(-54,11),Vector2(-39,-11),Vector2(41,-11),Vector2(55,11),Vector2(52,25),Vector2(-51,25)]),Color.html(farm_colors.get("bed","9f704f")))
	var dirt := Color("#674b39") if wet else Color("#79553c")
	if growth>0 and pot_trait in ["purple","fire","crystal","space","gold","sun","dry","wet"]:
		dirt=dirt.lerp(tint,0.34)
		for x: float in [-40.0,41.0]:
			draw_circle(Vector2(x,-7),4, tint.lightened(0.28))
	draw_colored_polygon(PackedVector2Array([Vector2(-43,4),Vector2(-29,-9),Vector2(29,-9),Vector2(43,4),Vector2(23,13),Vector2(-23,13)]),Color(dirt,0.65 if wet or fertile else 0.22))
	for index: int in range(12):
		var p:=Vector2(-31+float(index*23%63),-4+float(index*17%15))
		draw_circle(p,0.75+(index%3)*0.32,Color("#c3a173") if fertile else Color(0.69,0.52,0.36,0.35))
	for index: int in range(4+crop_pattern%4):
		var x := -30.0 + index*15
		draw_line(Vector2(x-4,7),Vector2(x+2,-4),Color("#a17c57"),1.6,true)
	if growth <= 0.0:
		return
	if growth < 0.16:
		for x: float in [-26.0,0.0,26.0]:
			draw_circle(Vector2(x,2),2.8,Color("#efd59c"))
		return
	if growth >= 0.99 and particles:
		var pulse := 0.5
		if motion: pulse += sin(Time.get_ticks_msec()/350.0)*0.32
		for point: Vector2 in [Vector2(-41,-20),Vector2(44,-14),Vector2(20,-38)]:
			var glow := Color(1.0,0.83,0.40,pulse)
			draw_line(point-Vector2(4,0),point+Vector2(4,0),glow,1.6,true)
			draw_line(point-Vector2(0,4),point+Vector2(0,4),glow,1.6,true)
	for index: int in range(3):
		var x := -27.0 + index*27
		var reach := 8.0 + 21.0*growth
		draw_line(Vector2(x,5),Vector2(x+3,-reach),Color("#547547"),3.0,true)
		leaf(Vector2(x+1,-reach+10),Vector2(-10-growth*5.0,-7),growth)
		leaf(Vector2(x+2,-reach+6),Vector2(9+growth*7.0,-5),growth)
		if growth>0.43: leaf(Vector2(x,-7),Vector2(-11,-3),growth)
		if growth>0.52: leaf(Vector2(x+2,-11),Vector2(10,-6),growth)
		if growth >= 0.66:
			var center:=Vector2(x+3,-reach-4)
			for petal: int in range(5):
				draw_circle(center+Vector2.from_angle(TAU*petal/5.0)*3.2,2.5,Color("#f2d780"))
			draw_circle(center,2.0,Color("#cea454"))
		if growth >= 0.78:
			if not crop_sprite(variant,Rect2(x-14,-18,28,25),Color(0.86,0.93,0.80) if growth<0.99 else Color.WHITE):
				pickle(Vector2(x,-9),-0.6,0.28+growth*0.27)
		if wet and index < 2:
			draw_circle(Vector2(x+7,9),2.4,Color("#86a9a4"))

func pickle(position: Vector2, angle: float, factor: float) -> void:
	if tomato or variant.begins_with("tomato_") or variant=="glass_tomato":
		tomato_art(position,factor)
		return
	var span := float({"garden":15,"gherkin":10,"long":22,"white":16,"lemon_crop":10,"fire":17,"crystal":16,"gold":17,"space":19,"mythic":12,"mint":13,"amber":15,"dusk":18,"purple":18}.get(variant,15))*factor
	var radius := (7.5 if variant in ["lemon_crop","purple"] else 5.8)*factor
	if variant == "purple":
		for index: int in range(4,0,-1):
			draw_circle(position,float(15+index*4)*factor,Color(0.72,0.36,0.85,0.025*index))
	var axis := Vector2.from_angle(angle)
	var perpendicular := axis.orthogonal()
	var left := position-axis*span
	var right := position+axis*span
	var shadow := tint.darkened(0.27)
	draw_line(left,right,shadow,2.0*radius,true)
	draw_circle(left,radius,shadow)
	draw_circle(right,radius,shadow)
	draw_line(left-perpendicular*factor,right-perpendicular*factor,tint,1.6*radius,true)
	draw_circle(left-perpendicular*factor,0.80*radius,tint)
	draw_circle(right-perpendicular*factor,0.80*radius,tint)
	draw_line(left-perpendicular*radius*0.52,right-perpendicular*radius*0.52,tint.lightened(0.35),1.5*factor,true)
	for index: int in range(5):
		var point := left.lerp(right,float(index+1)/6.0)+perpendicular*factor*(1.0 if index%2 == 0 else 3.0)
		if variant in ["crystal","purple","space"]:
			var spark := Color("#edc9ff") if variant == "purple" else Color("#d4efeb")
			draw_line(point-axis*2.8*factor,point+axis*2.8*factor,spark,0.8*factor,true)
			draw_line(point-perpendicular*2.3*factor,point+perpendicular*2.3*factor,spark,0.8*factor,true)
		elif variant in ["long","white","mint","amber"]:
			draw_line(point-axis*2*factor,point+axis*2*factor,tint.lightened(0.4),1.1*factor,true)
		else:
			draw_circle(point,1.15*factor,tint.lightened(0.42))

func jar() -> void:
	# Live jar: final contents are drawn from the selected crop and ingredient list.
	var glass := PackedVector2Array([Vector2(-21,-29),Vector2(21,-29),Vector2(21,-22),Vector2(29,-13),Vector2(28,28),Vector2(23,34),Vector2(-23,34),Vector2(-28,28),Vector2(-29,-13),Vector2(-21,-22)])
	paint_ellipse(Vector2(0,35),Vector2(36,5),Color(0.28,0.20,0.12,0.21))
	draw_colored_polygon(glass,Color(0.86,0.94,0.85,0.65))
	var brine_color:=Color("#c9aa65")
	if ingredients.has("moon_salt"): brine_color=Color("#a582c8")
	elif ingredients.has("chili"): brine_color=Color("#cd8462")
	elif ingredients.has("rose"): brine_color=Color("#ce9da6")
	elif ingredients.has("dill"): brine_color=Color("#a9ab61")
	if ingredients.has("water"):
		var top := -5.0-float(mini(ingredients.size(),7))*1.2+liquid_effect*9.0
		draw_colored_polygon(PackedVector2Array([Vector2(-26,top),Vector2(0,top-2),Vector2(26,top),Vector2(23,30),Vector2(-23,30)]),Color(brine_color,0.85))
		paint_ellipse(Vector2(0,top),Vector2(25,2.6),brine_color.lightened(0.24))
		for i: int in range(3):
			crop_sprite(produce,Rect2(-23+i*12,-2+i*4,23,28),Color(brine_color.lightened(0.50),0.85))
		for i: int in range(ingredients.size()):
			var id: String=ingredients[i]
			var point:=Vector2(-16+float(i*13%34),22-float(i*7%22))
			if id in ["dill","bay","juniper","rose"]: leaf(point,Vector2(7,-4),0.45)
			elif id in ["garlic","salt","moon_salt","sugar"]: paint_ellipse(point,Vector2(2.9,2.2),Color("#f9e8c8") if id!="moon_salt" else Color("#ece0fa"))
			elif id!="water": draw_circle(point,1.6,Color("#7e5039"))
		if particles:
			for i: int in range(4):
				var rise:=fposmod(Time.get_ticks_msec()/430.0+i*8,22.0) if motion else i*5.0
				draw_arc(Vector2(-15+i*9,25-rise),1.15+i*0.17,0,TAU,9,Color(1,1,0.88,0.58),0.7,true)
	var outline:=glass.duplicate()
	outline.append(glass[0])
	draw_polyline(outline,Color("#eff5db"),1.8,true)
	draw_polyline(PackedVector2Array([Vector2(-23,-11),Vector2(-22,-5),Vector2(-21,20)]),Color(1,1,0.94,0.72),2.5,true)
	draw_line(Vector2(23,-6),Vector2(23,20),Color(0.95,0.98,0.88,0.28),1.6,true)
	draw_rect(Rect2(-25,-33,50,8),Color("#8d6547"))
	for i: int in range(12): draw_line(Vector2(-23+i*4,-32),Vector2(-23+i*4,-27),Color("#bc9464"),1,true)
	draw_line(Vector2(-24,-33),Vector2(24,-33),Color("#e0be8c"),2.0,true)

func buyer() -> void:
	var tone := Color("#dfc78b")
	if variant == "chef": tone = Color("#a3baa8")
	if variant == "collector": tone = Color("#dcb782")
	if variant == "archivist": tone = Color("#c4b5a5")
	if variant == "violet": tone = Color("#c2a1d2")
	draw_circle(Vector2.ZERO,40,tone)
	draw_circle(Vector2(0,39),29,Color("#694183") if variant == "violet" else tint)
	draw_circle(Vector2(0,-6),21,Color("#eebd91"))
	draw_colored_polygon(PackedVector2Array([Vector2(-23,-10),Vector2(-17,-28),Vector2(9,-31),Vector2(23,-12),Vector2(13,-7),Vector2(6,-16)]),Color("#725540"))
	if variant == "chef":
		draw_rect(Rect2(-16,-32,32,11),Color("#f6eed5"))
		for x: float in [-12.0,0.0,12.0]:
			draw_circle(Vector2(x,-34),8,Color("#f6eed5"))
	elif variant in ["collector","archivist","violet"]:
		draw_line(Vector2(-17,-8),Vector2(16,-8),Color("#503e32"),2,true)
		draw_arc(Vector2(-8,-5),6,0,TAU,18,Color("#503e32"),1.5,true)
		draw_arc(Vector2(8,-5),6,0,TAU,18,Color("#503e32"),1.5,true)
	draw_circle(Vector2(-7,-4),1.8,Color("#44372d"))
	draw_circle(Vector2(7,-4),1.8,Color("#44372d"))
	draw_arc(Vector2(0,2),7,0.25,2.85,16,Color("#8f593f"),1.8,true)

func barrel() -> void:
	draw_circle(Vector2.ZERO,40,Color("#e6e8d3"))
	draw_colored_polygon(PackedVector2Array([Vector2(-26,-29),Vector2(26,-29),Vector2(35,-13),Vector2(33,19),Vector2(23,34),Vector2(-23,34),Vector2(-33,19),Vector2(-35,-13)]),Color("#b38357"))
	for x: float in [-20.0,-7.0,7.0,20.0]:
		draw_line(Vector2(x,-27),Vector2(x*1.16,28),Color("#88583c"),2,true)
	draw_line(Vector2(-34,-13),Vector2(34,-13),Color("#4f5e52"),7,true)
	draw_line(Vector2(-31,21),Vector2(31,21),Color("#4f5e52"),7,true)
	draw_rect(Rect2(-28,-33,56,6),Color("#e0b584"))

func ingredient() -> void:
	draw_circle(Vector2.ZERO,37,Color("#dfdfbe"))
	if variant in ["salt","sugar","moon_salt"]:
		draw_colored_polygon(PackedVector2Array([Vector2(-28,16),Vector2(-13,-5),Vector2(2,-15),Vector2(15,-2),Vector2(28,16)]),Color("#d9a5e4") if variant == "moon_salt" else Color("#fcf5dd"))
	elif variant in ["dill","bay","pepper"]:
		for x: float in [-12.0,0.0,12.0]:
			draw_line(Vector2(0,23),Vector2(x,-16),Color("#507b4c"),2.5,true)
			draw_circle(Vector2(x,-16),6,Color("#88a65a"))
	else:
		draw_rect(Rect2(-15,-19,30,43),Color("#bd8d59"))
		draw_rect(Rect2(-13,-24,26,7),Color("#5f7361"))
		draw_rect(Rect2(-12,-6,24,18),Color("#ecdfb6"))

func bed_effect() -> void:
	if effect_amount <= 0.0:
		return
	var color := Color("#86b9c6") if effect == "water" else Color("#e7bc61")
	color.a = effect_amount
	var spread := 1.0-effect_amount
	for index: int in range(6):
		var p := Vector2((index-2.5)*(8.0+spread*10.0),-6-spread*(14.0+index*4.0))
		if effect == "water":
			draw_line(p-Vector2(-2,3),p+Vector2(-3,6),color,2.5,true)
		else:
			draw_circle(p,2.0,color)

func packet() -> void:
	draw_rect(Rect2(-21,-27,44,59),Color(0.25,0.22,0.16,0.13))
	draw_rect(Rect2(-24,-30,44,58),Color("#d8b789"))
	draw_rect(Rect2(-21,-22,38,38),Color("#efe3c3"))
	draw_line(Vector2(-24,-25),Vector2(20,-25),Color("#8e724e"),2.0,true)
	pickle(Vector2(-2,-1),-0.70,0.7)
	draw_line(Vector2(-14,20),Vector2(10,20),Color("#8e724e"),2.0,true)

func greenhouse(center: Vector2) -> void:
	var points := PackedVector2Array([center+Vector2(-32,20),center+Vector2(-32,-8),center+Vector2(0,-29),center+Vector2(32,-8),center+Vector2(32,20)])
	draw_colored_polygon(points,Color("#cae5cf"))
	points.append(points[0])
	draw_polyline(points,Color("#547e68"),2.0,true)
	draw_line(center+Vector2(0,-29),center+Vector2(0,20),Color("#709b80"),1.6,true)
	draw_line(center+Vector2(-32,-8),center+Vector2(32,-8),Color("#709b80"),1.6,true)
	for x: float in [-22.0,-11.0,12.0,22.0]:
		draw_circle(center+Vector2(x,13),4,Color("#78a76a"))

func tool() -> void:
	draw_circle(Vector2.ZERO,34,Color("#dce7ca"))
	draw_line(Vector2(-18,14),Vector2(13,-18),Color("#9b724d"),5.0,true)
	draw_colored_polygon(PackedVector2Array([Vector2(-25,6),Vector2(-8,20),Vector2(-22,29),Vector2(-29,23)]),Color("#748e83"))
	draw_arc(Vector2(16,-19),8,0,TAU,18,Color("#667b58"),2.6,true)

func tomato_art(p: Vector2,factor: float) -> void:
	var radius := (10.0+crop_pattern%4)*factor
	draw_circle(p+Vector2(2,3)*factor,radius,tint.darkened(0.38))
	for side: float in [-1.0,1.0]:
		draw_circle(p+Vector2(side*radius*0.36,0),radius*0.83,tint)
	draw_circle(p+Vector2(-radius*0.40,-radius*0.40),radius*0.23,tint.lightened(0.40))
	draw_line(p-Vector2(0,radius*0.54),p-Vector2(0,radius*1.05),Color("#517c50"),2.0*factor,true)
	draw_colored_polygon(PackedVector2Array([p-Vector2(0,radius*0.79),p+Vector2(-radius*0.57,-radius*0.60),p-Vector2(0,radius*0.34),p+Vector2(radius*0.56,-radius*0.64)]),Color("#628c52"))
	if variant=="glass_tomato": draw_arc(p,radius*1.1,0,TAU,22,Color("#d5e4f4"),factor,true)

func town_art() -> void:
	var night := variant=="night"
	draw_rect(Rect2(-234,-64,468,132),Color("#9eafbe") if night else Color("#dce5c5"))
	draw_circle(Vector2(157,-40),19,Color("#eee3ba") if night else Color("#f2c976"))
	draw_colored_polygon(PackedVector2Array([Vector2(-234,10),Vector2(-132,-21),Vector2(-14,8),Vector2(90,-14),Vector2(234,12),Vector2(234,68),Vector2(-234,68)]),Color("#687c76") if night else Color("#a1ad81"))
	for index: int in range(5):
		building(Vector2(-174+87*index,7+15*(index%2)),index)
	draw_line(Vector2(-230,53),Vector2(230,53),Color("#d2b894"),8,true)
	for index: int in range(4):
		var p:=Vector2(-205+132*index,48)
		draw_line(p,p-Vector2(0,21),Color("#5c675d"),2,true)
		draw_circle(p-Vector2(0,22),4,Color("#efcc7a"))

func building(p: Vector2,index: int) -> void:
	var roof: Array[Color]=[Color("#ae694f"),Color("#657b78"),Color("#a98258"),Color("#946d7d"),Color("#5e8868")]
	draw_rect(Rect2(p+Vector2(-22,-10),Vector2(44,38)),Color("#e3c9a1"))
	draw_colored_polygon(PackedVector2Array([p+Vector2(-25,-8),p+Vector2(-1,-32),p+Vector2(25,-8)]),roof[index%roof.size()])
	draw_rect(Rect2(p+Vector2(-5,11),Vector2(11,17)),Color("#84654f"))
	for side: float in [-14.0,10.0]: draw_rect(Rect2(p+Vector2(side,0),Vector2(6,8)),Color("#f8e9b7"))

func decor(id: String,p: Vector2) -> void:
	match id:
		"flowers":
			for i: int in range(4):
				var stem:=p+Vector2((i-1.5)*7,7)
				draw_line(stem,stem-Vector2(0,12),Color("#648953"),2,true)
				draw_circle(stem-Vector2(0,12),3.7,Color("#e1a1a5") if i%2==0 else Color("#f3cf85"))
		"bench":
			draw_line(p-Vector2(14,4),p+Vector2(14,-4),Color("#896a52"),3,true)
			draw_line(p-Vector2(14,-4),p+Vector2(14,4),Color("#c59264"),3,true)
			for x: float in [-10.0,10.0]: draw_line(p+Vector2(x,4),p+Vector2(x,12),Color("#775c49"),2,true)
		"lamp":
			draw_line(p+Vector2(0,8),p-Vector2(0,16),Color("#60675b"),2,true)
			draw_circle(p-Vector2(0,16),6,Color("#edc976"))
		"stone":
			draw_colored_polygon(PackedVector2Array([p+Vector2(-9,9),p+Vector2(-8,-7),p+Vector2(4,-10),p+Vector2(11,9)]),Color("#b0b8ac"))
			draw_line(p-Vector2(4,1),p+Vector2(5,-1),Color("#6b8277"),1.7,true)


func draw_art_asset() -> bool:
	var key := ""
	match subject:
		"crop":
			if not variant.is_empty() and crop_sprite(variant,Rect2(Vector2.ZERO,size),Color(0.27,0.35,0.29,0.42) if empty_book else Color.WHITE): return true
			key="tomato" if tomato else "cucumber"
		"tool","spade": key="spade"
		"chest","letter": key=subject
		"seed": key="seed"
		"jar":
			if interactive: return false
			key="jar"
		"barrel": key="barrel"
		"buyer": key="portrait-"+(variant if not variant.is_empty() else "neighbor")
		"ingredient":
			key="fertilizer" if variant=="fertilizer" else "herbs" if variant in ["dill","bay","pepper","juniper","rose","ginger","mustard","chili","garlic"] else "bottle"
	if key.is_empty(): return false
	var image:=Gallery.texture(key)
	if image==null: return false
	var rectangle:=Gallery.fit(Rect2(Vector2(3,2),size-Vector2(6,4)),image.get_size())
	var color:=Color(0.27,0.35,0.29,0.42) if empty_book else Color.WHITE
	if key=="spade":
		match variant:
			"silk": color=Color("#dfd3ff")
			"gold": color=Color("#ffdc89")
			"diamond": color=Color("#b2e9fb")
			"echo": color=Color("#c29dd5")
	draw_texture_rect(image,rectangle,false,color)
	if subject=="seed" and not variant.is_empty():
		crop_sprite(variant,Rect2(rectangle.position+rectangle.size*Vector2(0.18,0.30),rectangle.size*Vector2(0.68,0.49)))
	return true

func crop_sprite(id: String,rect: Rect2,color:=Color.WHITE) -> bool:
	var cell:=Gallery.region(id)
	var texture:=Gallery.texture("cultivars")
	if not cell.has_area() or texture==null: return false
	var target:=Gallery.fit(rect,cell.size)
	draw_texture_rect_region(texture,target,cell,color)
	return true

func leaf(origin: Vector2,offset: Vector2,strength: float) -> void:
	var mid:=origin+offset*0.56
	var flank:=offset.orthogonal().normalized()*(2.4+strength*3.0)
	var tip:=origin+offset
	draw_colored_polygon(PackedVector2Array([origin,mid-flank,tip,mid+flank]),Color("#557d52") if tomato else Color("#6a985a"))
	draw_line(origin,tip,Color("#9ab376"),0.75,true)

func paint_ellipse(center: Vector2,radii: Vector2,tint_color: Color) -> void:
	var points:=PackedVector2Array()
	for index: int in range(20): points.append(center+Vector2.from_angle(TAU*index/20.0)*radii)
	draw_colored_polygon(points,tint_color)

func soil_patch() -> void:
	var colors: Array[Color]=[Color("#a27e5a"),Color("#dfbb7e"),Color("#b27e69"),Color("#8d9791"),Color("#7f855e"),Color("#a88e70"),Color("#8eb3bb"),Color("#9276ab")]
	var color:=colors[clampi(soil_index,0,7)]
	var pot:=Gallery.texture("pot")
	if pot!=null:
		draw_texture_rect(pot,Rect2(-38,-36,76,72),false,color.lightened(0.28))
	for index: int in range(5):
		var p:=Vector2(-24+float(index*17%48),-15+float(index*11%18))
		var stone:=color.lightened(0.35)
		if soil_index>=6:
			draw_colored_polygon(PackedVector2Array([p+Vector2(-3,6),p+Vector2(-2,-4),p+Vector2(2,-7),p+Vector2(4,6)]),stone)
		else: paint_ellipse(p,Vector2(1.9+index%3,1.2+index%2),stone)


func location() -> void:
	var pattern:=posmod(hash(variant),97)
	var width:=float(32+pattern%15)
	var roof:=Color.html(["a96451","748a74","b48355","a56f78","616f8d","789095","bc8a66"][pattern%7])
	var base:=Color.html(["e6caa0","e6cdb8","d9d9b7","eddfbc"][pattern%4])
	paint_ellipse(Vector2(0,30),Vector2(41,7),Color(0.25,0.25,0.22,0.12))
	var front:=PackedVector2Array([Vector2(-width,-1),Vector2(width-6,-1),Vector2(width-6,25),Vector2(-width,25)])
	var side:=PackedVector2Array([Vector2(width-6,-1),Vector2(width+5,-11),Vector2(width+5,13),Vector2(width-6,25)])
	draw_colored_polygon(front,base)
	draw_colored_polygon(side,base.darkened(0.19))
	for i: int in range(7):
		var y:=2.0+float(i%3)*7.0
		var x:=-width+4.0+float(i*11%46)
		draw_line(Vector2(x,y),Vector2(x+5,y),base.darkened(0.12),0.7,true)
	var high:=float(-22-pattern%11)
	draw_colored_polygon(PackedVector2Array([Vector2(-width-5,1),Vector2(-width+8,high+1.0),Vector2(width-10,high-4),Vector2(width+8,-8),Vector2(width-3,1)]),roof)
	for j: int in range(4):
		var y:=lerpf(high,0.0,float(j+1)/5.0)
		draw_line(Vector2(-width+7-j*2,y),Vector2(width-8+j*0.7,y-2),roof.darkened(0.17),1.0,true)
	draw_rect(Rect2(-7,8,13,17),Color("#906c57"))
	for x: float in [-24.0,14.0]:
		draw_rect(Rect2(x,8,11,8),Color("#7c9287"))
		draw_line(Vector2(x+5.5,8),Vector2(x+5.5,16),Color("#e2d4ae"),1.0,true)
	if variant in ["seeds","fertilizer","market","wholesale","gems","restaurant"]:
		var cloth:=roof.lightened(0.22)
		for i: int in range(12):
			var x:=-width+float(i)*(2.0*width-6.0)/12.0
			draw_rect(Rect2(x,3,(2.0*width-6.0)/12.0+0.2,7),cloth if i%2==0 else Color("#eee4c6"))
	elif variant=="park":
		for x: float in [-37.0,34.0]:
			draw_circle(Vector2(x,0),13,Color("#75905f"))
			draw_circle(Vector2(x-4,-3),9,Color("#a1ab73"))
	elif variant in ["research","orchard"]:
		greenhouse(Vector2(13,13))
	elif variant in ["mail","museum","bank"]:
		draw_rect(Rect2(-5,-8,14,7),Color("#d5b784"))
	else:
		draw_line(Vector2(23,-23),Vector2(23,-34),Color("#94725a"),5,true)
