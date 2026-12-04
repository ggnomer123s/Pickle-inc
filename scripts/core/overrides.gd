extends RefCounted

const PATH := "user://owner-catalog.json"
const LIMITS := {
	"crops":{"seconds":[10,604800],"seed":[1,100000],"value":[1,100000],"yield":[1,96],"level":[1,250]},
	"ingredients":{"price":[1,100000]},
	"mutations":{"factor":[0.5,10],"yield_bonus":[0,20],"quality_bonus":[0,40]},
	"recipes":{"bonus":[-30,40],"factor":[0.5,12]},
	"vessels":{"capacity":[1,100],"seconds":[10,86400],"cost":[1,1000000],"bonus":[0,40],"level":[1,250]},
	"buyers":{"factor":[1,10],"patience":[1,20],"level":[1,250]},
	"techniques":{"speed":[0.1,10],"bonus":[-20,50],"level":[1,250]},
	"events":{"seconds":[10,86400]},
	"themes":{"cost":[0,10000],"level":[1,250]}
}

static func enabled() -> bool:
	return OS.has_feature("pickle_owner")

static func read(path := PATH) -> Dictionary:
	if not enabled(): return {}
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>300000: return {}
	var parser:=JSON.new()
	if parser.parse(file.get_as_text())!=OK or not parser.data is Dictionary: return {}
	return parser.data

static func valid(catalog: Dictionary,overrides: Dictionary) -> bool:
	for section: Variant in overrides:
		if not LIMITS.has(section) or not overrides[section] is Dictionary: return false
		for id: Variant in overrides[section]:
			if not catalog.get(section,{}).has(id) or not overrides[section][id] is Dictionary: return false
			for field: Variant in overrides[section][id]:
				if not LIMITS[section].has(field): return false
				var value: Variant=overrides[section][id][field]
				var interval: Array=LIMITS[section][field]
				if (not value is int and not value is float) or not is_finite(float(value)) or float(value)<float(interval[0]) or float(value)>float(interval[1]): return false
				if field not in ["speed","factor"] and floorf(float(value))!=float(value): return false
	return true

static func apply(catalog: Dictionary,overrides: Dictionary) -> void:
	if not enabled() or not valid(catalog,overrides): return
	for section: String in overrides:
		for id: String in overrides[section]:
			catalog[section][id].merge(overrides[section][id],true)

static func write(values: Dictionary,path := PATH) -> bool:
	if not enabled(): return false
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null: return false
	file.store_string(JSON.stringify(values,"  "))
	file.flush()
	return file.get_error()==OK
