extends RefCounted
## Owned items and worn equipment are mutually exclusive. No UI or scene dependencies.
const Stock = preload("res://scripts/inventory/stockpile.gd")
const Catalog = preload("res://scripts/inventory/item_catalog.gd")
const POCKET_CAPACITY := 2000
const SLOTS := ["back","body","hand"]
var stock := Stock.new()
var equipment: Dictionary = {}
var revision: int = 0

func _init(starter: bool = true) -> void:
	if starter: equipment = {"back":"backpack","body":"winter_coat"}

func capacity() -> int:
	return POCKET_CAPACITY+int(Catalog.EQUIPMENT.get(equipment.get("back",""),{}).get("capacity",0))

func weight() -> int:
	return Catalog.weight(stock.snapshot())

func free_weight() -> int:
	return maxi(0,capacity()-weight())

func insulation() -> float:
	return float(Catalog.EQUIPMENT.get(equipment.get("body",""),{}).get("insulation",0.15))

func weapon() -> String:
	return str(Catalog.EQUIPMENT.get(equipment.get("hand",""),{}).get("weapon","unarmed"))

func weapon_efficiency() -> float:
	var item := str(equipment.get("hand",""))
	return 0.75 if item.ends_with("_worn") else 1.0

func wear_weapon() -> bool:
	var item := str(equipment.get("hand",""))
	if not Catalog.WEAR_NEXT.has(item): return false
	equipment["hand"] = Catalog.WEAR_NEXT[item]
	revision += 1
	return true

func spend_ammo() -> bool:
	if not stock.take("ammo",1): return false
	revision += 1
	return true

func can_receive(item: String,quantity: int) -> bool:
	return quantity > 0 and stock.can_apply({}, {item:quantity}) and int(Catalog.WEIGHTS.get(item,0))*quantity <= free_weight()

func receive(source: Stock,item: String,quantity: int) -> bool:
	if source == null or source == stock or not can_receive(item,quantity) or not source.can_apply({item:quantity}): return false
	if not source.take(item,quantity): return false
	if not stock.add(item,quantity):
		source.add(item,quantity)
		return false
	revision += 1
	return true

func give(target: Stock,item: String,quantity: int) -> bool:
	if target == null or target == stock or not stock.can_apply({item:quantity}) or not target.can_apply({}, {item:quantity}): return false
	if not stock.take(item,quantity): return false
	if not target.add(item,quantity):
		stock.add(item,quantity)
		return false
	revision += 1
	return true

func transfer(target,item: String,quantity: int) -> bool:
	if target == null or target == self: return false
	if not target.receive(stock,item,quantity): return false
	revision += 1
	return true

func can_equip(item: String) -> bool:
	if not Catalog.EQUIPMENT.has(item) or stock.amount(item) < 1: return false
	var slot := str(Catalog.EQUIPMENT[item]["slot"])
	var old := str(equipment.get(slot,""))
	if old == item: return false
	var output: Dictionary = {} if old.is_empty() else {old:1}
	var next_capacity := capacity()
	if slot == "back": next_capacity = POCKET_CAPACITY+int(Catalog.EQUIPMENT[item].get("capacity",0))
	if weight()-int(Catalog.WEIGHTS[item])+Catalog.weight(output) > next_capacity: return false
	return stock.can_apply({item:1},output)

func equip(item: String) -> bool:
	if not can_equip(item):return false
	var slot:=str(Catalog.EQUIPMENT[item]["slot"])
	var old:=str(equipment.get(slot,""))
	if not stock.transact({item:1},{} if old.is_empty() else {old:1}):return false
	equipment[slot] = item
	revision += 1
	return true

func can_unequip(slot: String) -> bool:
	if not equipment.has(slot): return false
	var item := str(equipment[slot])
	var next_capacity := POCKET_CAPACITY if slot == "back" else capacity()
	return weight()+int(Catalog.WEIGHTS[item])<=next_capacity and stock.can_apply({}, {item:1})

func unequip(slot: String) -> bool:
	if not can_unequip(slot):return false
	if not stock.add(str(equipment[slot]),1):return false
	equipment.erase(slot)
	revision += 1
	return true

func snapshot() -> Dictionary:
	return {"items":stock.snapshot(),"equipment":equipment.duplicate()}

func restore(data: Variant) -> bool:
	if not data is Dictionary or not data.get("items") is Dictionary or not data.get("equipment") is Dictionary: return false
	var next := Stock.new()
	if not next.transact({},data["items"]): return false
	var gear: Dictionary = data["equipment"]
	for slot in gear:
		if slot not in SLOTS or not gear[slot] is String or not Catalog.EQUIPMENT.has(gear[slot]) or Catalog.EQUIPMENT[gear[slot]]["slot"] != slot: return false
	var cap := POCKET_CAPACITY+int(Catalog.EQUIPMENT.get(gear.get("back",""),{}).get("capacity",0))
	if Catalog.weight(next.snapshot()) > cap: return false
	stock = next
	equipment = gear.duplicate()
	revision += 1
	return true
