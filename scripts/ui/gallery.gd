extends RefCounted

static var images: Dictionary = {}
static var cells: Dictionary = {}

static func texture(key: String) -> Texture2D:
	if not images.has(key):
		var base := "res://assets/art/"+key
		var path := base+".png" if ResourceLoader.exists(base+".png") else base+".webp"
		images[key]=load(path) if ResourceLoader.exists(path) else null
	return images[key]

static func region(key: String) -> Rect2:
	if cells.is_empty():
		var source := FileAccess.get_file_as_string("res://assets/art/cultivars.json")
		var data: Variant = JSON.parse_string(source)
		if data is Dictionary: cells=data
	var point: Array=cells.get(key,[])
	if point.is_empty(): return Rect2()
	return Rect2(point[0],point[1],point[2],point[3])

static func fit(target: Rect2,dimensions: Vector2) -> Rect2:
	if minf(dimensions.x,dimensions.y)<=0: return target
	var scale:=minf(target.size.x/dimensions.x,target.size.y/dimensions.y)
	var fitted:=dimensions*scale
	return Rect2(target.get_center()-fitted/2.0,fitted)
