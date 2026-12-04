extends Control

const Gallery = preload("res://scripts/ui/gallery.gd")
var art := "cucumber-garden"
var motion := true
var particles := true
var density := 2
var elapsed := 0.0
var elapsed_step := 0.0
var shade := 0.0
var wash := Color.TRANSPARENT

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	if not motion or density<1 or not is_visible_in_tree(): return
	elapsed_step+=delta
	if elapsed_step<0.065: return
	elapsed+=elapsed_step
	elapsed_step=0.0
	queue_redraw()

func _draw() -> void:
	var texture := Gallery.texture(art)
	if texture==null or minf(size.x,size.y)<=0.0: return
	var source := texture.get_size()
	var scale_factor:=maxf(size.x/source.x,size.y/source.y)
	var visible:=size/scale_factor
	var bias:=Vector2(0.5,0.62)
	draw_texture_rect_region(texture,Rect2(Vector2.ZERO,size),Rect2((source-visible)*bias,visible))
	if wash.a>0.0: draw_rect(Rect2(Vector2.ZERO,size),wash)
	if shade>0.0:
		for index: int in range(16):
			var strength:=float(index+1)/16.0
			var h:=size.y*0.56/16.0
			var y:=size.y*0.44+h*index
			draw_rect(Rect2(0,y,size.x,h+1.0),Color(0.10,0.16,0.10,shade*strength*strength))
	if motion and particles and density>0:
		for index: int in range(4+density*3):
			var x:=fposmod(index*67.5+elapsed*(5.0+float(index%3)),size.x)
			var y:=size.y*(0.20+fposmod(index*0.197,0.72))+sin(elapsed*0.53+index)*12.0
			draw_circle(Vector2(x,y),1.4+float(index%3)*0.36,Color(1.0,0.94,0.68,0.39))
		var x:=fposmod(elapsed*22.0,size.x+35.0)-12.0
		var y:=size.y*0.31+sin(elapsed*1.05)*23.0
		var flutter:=2.0+absf(sin(elapsed*13.0))*5.0
		paint_ellipse(Vector2(x-flutter*0.42,y),Vector2(flutter,2.1),Color("#e6b67b"))
		paint_ellipse(Vector2(x+flutter*0.42,y-1.0),Vector2(flutter,2.1),Color("#d69c6f"))

func paint_ellipse(center: Vector2,radii: Vector2,tint: Color) -> void:
	var points:=PackedVector2Array()
	for index: int in range(12): points.append(center+Vector2.from_angle(TAU*index/12.0)*radii)
	draw_colored_polygon(points,tint)
