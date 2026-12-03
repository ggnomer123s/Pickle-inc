extends RefCounted

static func count(state: Dictionary) -> int:
	var total := 0
	for row: Dictionary in state.stock:
		total += int(row.qty)
	return total

static func add(state: Dictionary, kind: String, id: String, qty: int, quality := 0, mutation := "", crop := "") -> bool:
	if qty < 1 or count(state) + qty > int(state.capacity):
		return false
	for row: Dictionary in state.stock:
		if row.kind == kind and row.id == id and int(row.quality) == quality and row.mutation == mutation and row.crop == crop:
			row.qty = int(row.qty) + qty
			return true
	state.stock.append({"uid":state.serial,"kind":kind,"id":id,"qty":qty,"quality":quality,"mutation":mutation,"crop":crop,"locked":false})
	state.serial = int(state.serial) + 1
	return true

static func get_lot(state: Dictionary, uid: int) -> Dictionary:
	for row: Dictionary in state.stock:
		if int(row.uid) == uid:
			return row
	return {}

static func find(state: Dictionary, kind: String, id: String) -> Dictionary:
	for row: Dictionary in state.stock:
		if row.kind == kind and row.id == id:
			return row
	return {}

static func take(state: Dictionary, row: Dictionary, qty: int) -> bool:
	if row.is_empty() or qty < 1 or int(row.qty) < qty or not state.stock.has(row):
		return false
	row.qty = int(row.qty) - qty
	if int(row.qty) == 0:
		state.stock.erase(row)
	return true
