extends RefCounted
## Shared shelter stock; transactions are synchronous, all or nothing.
const Catalog = preload("res://scripts/inventory/item_catalog.gd")
const MAX_AMOUNT := 1000000000
var _items: Dictionary = {}
var revision: int = 0

func amount(id: String) -> int:
	return int(_items.get(id,0))

func snapshot() -> Dictionary:
	return _items.duplicate()

func _valid_quantities(items: Dictionary) -> bool:
	for id in items:
		if not id is String or not Catalog.valid(id) or typeof(items[id]) != TYPE_INT:
			return false
		if int(items[id]) <= 0 or int(items[id]) > MAX_AMOUNT:
			return false
	return true

func can_apply(cost: Dictionary, output: Dictionary = {}) -> bool:
	if not _valid_quantities(cost) or not _valid_quantities(output):
		return false
	for id in cost:
		if amount(id) < int(cost[id]): return false
	for id in output:
		if amount(id) - int(cost.get(id,0)) + int(output[id]) > MAX_AMOUNT: return false
	return true

func transact(cost: Dictionary, output: Dictionary = {}) -> bool:
	if not can_apply(cost,output): return false
	for id in cost:
		var remaining: int = amount(id) - int(cost[id])
		if remaining == 0: _items.erase(id)
		else: _items[id] = remaining
	for id in output:
		_items[id] = amount(id) + int(output[id])
	if not cost.is_empty() or not output.is_empty(): revision += 1
	return true

func add(id: String, quantity: int) -> bool:
	return transact({}, {id:quantity})

func take(id: String, quantity: int) -> bool:
	return transact({id:quantity})
