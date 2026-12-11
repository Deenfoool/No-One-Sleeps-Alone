extends RefCounted
const Catalog = preload("res://scripts/events/faction_catalog.gd")
const Stock = preload("res://scripts/inventory/stockpile.gd")
const Pack = preload("res://scripts/inventory/personal_inventory.gd")
const Items = preload("res://scripts/inventory/item_catalog.gd")
var records: Dictionary = {}
signal news(message: String)

func _init() -> void:
	for id in Catalog.ENTRIES:
		var def := Catalog.entry(id)
		records[id] = {"known":false,"trust":0,"stock":def["stock"],"gifted":false,"pact":false,"contract":"offered","due":0,"escrow":{}}

func discover(location: String) -> void:
	for id in records:
		var def := Catalog.entry(id)
		if def["location"] != location or records[id]["known"]: continue
		records[id]["known"] = true
		news.emit("Обнаружен контакт: "+str(def["name"]))

func trust_change(r: Dictionary,delta: int) -> void:
	r["trust"] = clampi(int(r["trust"])+delta,-100,100)
	if r["trust"] < 0: r["pact"] = false

func _stock(data: Dictionary) -> Stock:
	var stock := Stock.new()
	if not stock.transact({},data): return null
	return stock

func _exchange_possible(r: Dictionary,pack: Pack,cost: Dictionary,output: Dictionary,reserved_weight: int) -> bool:
	if pack == null or reserved_weight < 0: return false
	var npc := _stock(r["stock"])
	if npc == null or not npc.can_apply(output,cost) or not pack.stock.can_apply(cost,output): return false
	return pack.weight()-Items.weight(cost)+Items.weight(output)+reserved_weight <= pack.capacity()

func _exchange(r: Dictionary,pack: Pack,cost: Dictionary,output: Dictionary,reserved_weight: int) -> bool:
	if not _exchange_possible(r,pack,cost,output,reserved_weight): return false
	var npc := _stock(r["stock"])
	if not npc.transact(output,cost) or not pack.stock.transact(cost,output): return false
	r["stock"] = npc.snapshot()
	pack.revision += 1
	return true

func available(id: String,verb: String,pack: Pack,minute: int,reserved_weight: int = 0) -> bool:
	if not records.has(id): return false
	var r: Dictionary = records[id]
	var def := Catalog.entry(id)
	if not r["known"] or int(r["trust"]) <= Catalog.HOSTILE_TRUST: return false
	match verb:
		"gift": return not r["gifted"] and _exchange_possible(r,pack,def["gift"],{},reserved_weight)
		"trade": return int(r["trust"]) >= Catalog.TRADE_TRUST and _exchange_possible(r,pack,def["trade_cost"],def["trade_reward"],reserved_weight)
		"accept":
			var npc := _stock(r["stock"])
			return r["contract"] == "offered" and npc != null and npc.can_apply(def["reward"])
		"deliver":
			return r["contract"] == "active" and minute <= int(r["due"]) and pack != null and pack.stock.can_apply(def["request"],r["escrow"]) and pack.weight()-Items.weight(def["request"])+Items.weight(r["escrow"])+reserved_weight <= pack.capacity() and _stock(r["stock"]).can_apply({},def["request"])
		"cancel": return r["contract"] == "active"
		"pact": return int(r["trust"]) >= Catalog.ALLY_TRUST and not r["pact"]
	return false

func execute(id: String,verb: String,pack: Pack,minute: int,reserved_weight: int = 0) -> bool:
	if not available(id,verb,pack,minute,reserved_weight): return false
	var r: Dictionary = records[id]
	var def := Catalog.entry(id)
	match verb:
		"gift":
			if not _exchange(r,pack,def["gift"],{},reserved_weight): return false
			r["gifted"] = true
			trust_change(r,15)
		"trade":
			if not _exchange(r,pack,def["trade_cost"],def["trade_reward"],reserved_weight): return false
			trust_change(r,2)
		"accept":
			var npc := _stock(r["stock"])
			if not npc.transact(def["reward"]): return false
			r["stock"] = npc.snapshot()
			r["escrow"] = def["reward"].duplicate()
			r["due"] = minute+int(def["hours"])*60
			r["contract"] = "active"
		"deliver":
			var npc := _stock(r["stock"])
			if not npc.transact({},def["request"]) or not pack.stock.transact(def["request"],r["escrow"]): return false
			pack.revision += 1
			r["stock"] = npc.snapshot()
			r["escrow"] = {}
			r["contract"] = "completed"
			trust_change(r,25)
		"cancel":
			if not _fail(id): return false
		"pact": r["pact"] = true
	news.emit(str(def["name"])+": "+str({"gift":"подарок принят","trade":"обмен завершён","accept":"обязательство принято","deliver":"обязательство выполнено","cancel":"отказ от обязательства","pact":"договор о ненападении заключён"}[verb]))
	return true

func _fail(id: String) -> bool:
	var r: Dictionary = records[id]
	if r["contract"] != "active": return false
	var npc := _stock(r["stock"])
	if not npc.transact({},r["escrow"]): return false
	r["stock"] = npc.snapshot()
	r["escrow"] = {}
	r["contract"] = "failed"
	trust_change(r,-15)
	return true

func step(minute: int) -> void:
	for id in records:
		var r: Dictionary = records[id]
		if r["contract"] == "active" and minute > int(r["due"]) and _fail(id):
			news.emit(str(Catalog.entry(id)["name"])+": срок обязательства истёк.")

func public_info(minute: int) -> Array:
	var result := []
	for id in records:
		var r: Dictionary = records[id]
		if not r["known"]: continue
		var def := Catalog.entry(id)
		var opinion := "Враждебность" if r["trust"] <= Catalog.HOSTILE_TRUST else ("Договор о ненападении" if r["pact"] else ("Доверие" if r["trust"] >= Catalog.TRADE_TRUST else "Нейтрально"))
		result.append({"name":def["name"],"location":def["location"],"trust":r["trust"],"opinion":opinion,"contract":r["contract"],"request":def["request_text"],"remaining":maxi(0,int(r["due"])-minute),"pact":r["pact"]})
	return result

func snapshot() -> Dictionary:
	return records.duplicate(true)

func restore(data: Variant,minute: int) -> bool:
	if not data is Dictionary or data.size() != Catalog.ENTRIES.size(): return false
	for id in Catalog.ENTRIES:
		if not data.get(id) is Dictionary: return false
		var r: Dictionary = data[id]
		var def := Catalog.entry(id)
		for key in ["known","gifted","pact"]:
			if not r.get(key) is bool: return false
		if typeof(r.get("trust")) != TYPE_INT or r["trust"] < -100 or r["trust"] > 100: return false
		if r.get("contract") not in ["offered","active","completed","failed"] or typeof(r.get("due")) != TYPE_INT or r["due"] < 0 or r["due"] > minute+int(def["hours"])*60: return false
		if not r.get("stock") is Dictionary or not r.get("escrow") is Dictionary or _stock(r["stock"]) == null: return false
		if r["contract"] == "active":
			if r["escrow"] != def["reward"] or r["due"] < minute: return false
			if not _stock(r["stock"]).can_apply({},r["escrow"]): return false
		elif not r["escrow"].is_empty(): return false
		if r["pact"] and r["trust"] < 0: return false
		if r["contract"] == "offered" and r["due"] != 0: return false
		if r["contract"] != "offered" and r["due"] < int(def["hours"])*60: return false
		if not r["known"] and (r["gifted"] or r["pact"] or r["contract"] != "offered" or r["trust"] != 0): return false
	records = data.duplicate(true)
	return true
