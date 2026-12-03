extends Control

var subject := "farm"
var growth := 0.0
var filled := 0
var wet := false
var motion := true
var variant := ""
var effect := ""
var effect_amount := 0.0
var tint := Color("#719646")

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	var ratio := minf(size.x / 480.0, size.y / 148.0) if subject == "farm" else minf(size.x / 120.0, size.y / 90.0)
	draw_set_transform(size * 0.5, 0.0, Vector2(ratio,ratio))
	match subject:
		"farm": landscape()
		"bed":
			bed()
			bed_effect()
		"jar": jar()
		"barrel": barrel()
		"ingredient": ingredient()
		"seed": packet()
		"greenhouse": greenhouse(Vector2.ZERO)
		"tool": tool()
		"buyer": buyer()
		_: pickle(Vector2.ZERO,0.25,1.4)

func landscape() -> void:
	draw_circle(Vector2(129,-32),27,Color("#f5e1a6"))
	draw_circle(Vector2(129,-32),19,Color("#f8ce72"))
	for x: float in [-161.0,39.0]:
		draw_line(Vector2(x-13,-30),Vector2(x+15,-30),Color("#f6efda"),4,true)
		draw_circle(Vector2(x,-33),7,Color("#f6efda"))
	draw_colored_polygon(PackedVector2Array([Vector2(-240,66),Vector2(-240,28),Vector2(-183,-13),Vector2(-125,-20),Vector2(-78,-8),Vector2(1,31),Vector2(64,17),Vector2(138,-3),Vector2(212,7),Vector2(240,25),Vector2(240,66)]),Color("#a8b982"))
	draw_colored_polygon(PackedVector2Array([Vector2(-240,66),Vector2(-240,48),Vector2(-124,45),Vector2(-36,29),Vector2(34,21),Vector2(137,34),Vector2(240,66)]),Color("#839963"))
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
		draw_line(Vector2(x,67),Vector2(x+25,43),Color("#cab077"),3.0,true)

func bed() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(-54,11),Vector2(-39,-11),Vector2(41,-11),Vector2(55,11),Vector2(52,25),Vector2(-51,25)]),Color("#9f704f"))
	draw_colored_polygon(PackedVector2Array([Vector2(-48,10),Vector2(-36,-7),Vector2(38,-7),Vector2(49,10)]),Color("#674b39") if wet else Color("#79553c"))
	for index: int in range(5):
		var x := -30.0 + index*15
		draw_line(Vector2(x-4,7),Vector2(x+2,-4),Color("#a17c57"),1.6,true)
	if growth <= 0.0:
		return
	if growth < 0.16:
		for x: float in [-26.0,0.0,26.0]:
			draw_circle(Vector2(x,2),2.8,Color("#efd59c"))
		return
	if growth >= 0.99:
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
		draw_circle(Vector2(x-5,-reach+7),4.0+3.0*growth,Color("#7e9e50"))
		draw_circle(Vector2(x+7,-reach+2),4.0+3.0*growth,Color("#a0b960"))
		if growth >= 0.66:
			draw_circle(Vector2(x+3,-reach-4),4,Color("#f1cc6c"))
		if growth >= 0.78:
			pickle(Vector2(x,-9),-0.6,0.28+growth*0.27)
		if wet and index < 2:
			draw_circle(Vector2(x+7,9),2.4,Color("#86a9a4"))

func pickle(position: Vector2, angle: float, factor: float) -> void:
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
	var body := Rect2(-27,-26,54,62)
	draw_circle(Vector2(0,8),38,Color("#e6e8d3"))
	draw_rect(body, Color("#b2cbb0"))
	draw_rect(body.grow(-4),Color("#ecedcf") if filled == 0 else (Color("#bb91d4") if variant == "purple" else Color("#dec985")))
	draw_rect(Rect2(-29,-34,58,12),Color("#9c744f"))
	draw_line(Vector2(-25,-31),Vector2(25,-31),Color("#d6af73"),2.0,true)
	for index: int in range(mini(filled,5)):
		pickle(Vector2(-14+index*7,9+sin(index)*6),-1.35,0.65)
	draw_line(Vector2(-20,-16),Vector2(-20,23),Color("#f8f7e1"),3.0,true)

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
