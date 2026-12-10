extends RefCounted
## Canonical persistent logical state of one playable location, independent of loaded mesh.
const Shelter = preload("res://scripts/core/shelter_state.gd")
const Combat = preload("res://scripts/combat/combat_simulation.gd")
const Stock = preload("res://scripts/inventory/stockpile.gd")
var environment := Shelter.new()
var combat := Combat.new()
var _containers: Dictionary = {}

func add_container(id: String,room: String,point: String,contents: Dictionary,pool: Stock) -> bool:
	if id.is_empty() or "|" in id or point.is_empty() or _containers.has(id) or pool == null: return false
	if not room.is_empty() and environment.room(room).is_empty(): return false
	var stock := Stock.new()
	if not stock.can_apply({},contents) or not pool.can_apply(contents): return false
	if not pool.transact(contents): return false
	stock.transact({},contents)
	_containers[id] = {"room":room,"point":point,"searched":false,"stock":stock}
	return true

func container_ids() -> Array:
	var ids: Array = _containers.keys()
	ids.sort()
	return ids

func container_info(id: String) -> Dictionary:
	if not _containers.has(id): return {}
	var c: Dictionary = _containers[id]
	var stock: Stock = c["stock"]
	return {"room":c["room"],"point":c["point"],"searched":c["searched"],
		"contents":stock.snapshot() if c["searched"] else {}}

func search(id: String) -> bool:
	if not _containers.has(id): return false
	_containers[id]["searched"] = true
	return true

func take(id: String,item: String,quantity: int) -> bool:
	if not _containers.has(id) or not _containers[id]["searched"]: return false
	var stock: Stock = _containers[id]["stock"]
	return stock.take(item,quantity)

func deposit(id: String,item: String,quantity: int) -> bool:
	if quantity <= 0 or not _containers.has(id) or not _containers[id]["searched"]: return false
	var stock: Stock = _containers[id]["stock"]
	return stock.add(item,quantity)

func snapshot() -> Dictionary:
	var containers: Dictionary = {}
	for id in _containers:
		var c: Dictionary = _containers[id]
		var stock: Stock = c["stock"]
		containers[id] = {"room":c["room"],"point":c["point"],"searched":c["searched"],"contents":stock.snapshot()}
	return {"environment":environment.snapshot(),"combat":combat.snapshot(),"containers":containers}
