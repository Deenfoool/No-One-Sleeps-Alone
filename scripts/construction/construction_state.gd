extends RefCounted
## Construction state machine: available anchor -> reserved materials -> work -> functional fixture.
const Catalog = preload("res://scripts/construction/build_catalog.gd")
const Obj = preload("res://scripts/interaction/world_object.gd")
const Shelter = preload("res://scripts/core/shelter_state.gd")
# Temporary scene adapter anchors. Final house supplies its own authored sockets.
const ANCHORS := {"build_a":Vector2(-4,-3.6),"build_b":Vector2(-2,-3.6),"build_c":Vector2(2,-3.6),"build_d":Vector2(4,-3.6)}
const CHUNK := 10
var sites: Dictionary = {}
var revision: int = 0
var serial: int = 0
var anchor_defs: Dictionary = {}

func _init() -> void:
	for slot in ANCHORS:
		anchor_defs[slot]={"room":"room","label":slot.trim_prefix("build_").to_upper(),"allowed":Catalog.ENTRIES.keys()}

func configure_anchors(definitions: Dictionary) -> void:
	anchor_defs=definitions.duplicate(true)

func accepts(slot: String,blueprint: String) -> bool:
	return anchor_defs.has(slot) and blueprint in anchor_defs[slot].get("allowed",[])

func place(slot: String,blueprint: String,world: Shelter) -> bool:
	var def := Catalog.entry(blueprint)
	if world == null or not accepts(slot,blueprint) or sites.has(slot) or world.get_object(slot) != null or def.is_empty() or world.room(str(anchor_defs[slot]["room"])).is_empty(): return false
	if not world.stock.transact(def["cost"]): return false
	serial += 1
	sites[slot] = {"generation":serial,"blueprint":blueprint,"progress":0,"reserved":def["cost"].duplicate(),"complete":false}
	revision += 1
	return true

func cancel(slot: String,world: Shelter) -> bool:
	if not sites.has(slot) or sites[slot]["complete"] or world == null: return false
	if not world.stock.transact({},sites[slot]["reserved"]): return false
	sites.erase(slot)
	revision += 1
	return true

func action_id(slot: String) -> String:
	if not sites.has(slot): return ""
	return "build:work:%s:%d" % [slot,sites[slot]["generation"]]

static func chunk_minutes(units:int,skill:float)->int:
	return maxi(1,ceili(float(clampi(units,1,CHUNK))*(1.0-0.25*clampf(skill,0.0,20.0)/20.0)))

static func estimated_work_minutes(units:int,skill:float)->int:
	if units<=0:return 0
	var chunks:=floori(float(units)/float(CHUNK))
	var remainder:=units%CHUNK
	return chunks*chunk_minutes(CHUNK,skill)+(chunk_minutes(remainder,skill) if remainder>0 else 0)

func remaining(slot: String) -> int:
	if not sites.has(slot) or sites[slot]["complete"]: return 0
	return int(Catalog.entry(sites[slot]["blueprint"])["work"])-int(sites[slot]["progress"])

func work(slot: String,world: Shelter) -> bool:
	var left := remaining(slot)
	if left <= 0 or world == null or world.get_object(slot) != null: return false
	var site: Dictionary = sites[slot]
	var def := Catalog.entry(site["blueprint"])
	var next := int(site["progress"])+mini(left,CHUNK)
	if next == int(def["work"]):
		var obj := Obj.new()
		obj.id = slot
		obj.kind = def["kind"]
		obj.room_id = str(anchor_defs[slot]["room"])
		obj.electric = def["electric"]
		if not world.add_object(obj): return false
		site["complete"] = true
		site["reserved"] = {}
	site["progress"] = next
	revision += 1
	return true

func view() -> Array:
	var result := []
	for slot in anchor_defs:
		var site: Dictionary = sites.get(slot,{})
		var def := Catalog.entry(str(site.get("blueprint","")))
		result.append({"slot":slot,"site":site.duplicate(true),"title":def.get("title","Свободное место"),"total":def.get("work",0),"label":anchor_defs[slot]["label"],"room":anchor_defs[slot]["room"],"allowed":anchor_defs[slot]["allowed"].duplicate()})
	return result

func snapshot() -> Dictionary:
	return {"serial":serial,"sites":sites.duplicate(true)}

func restore(data: Variant,world: Shelter) -> bool:
	if not data is Dictionary: return false
	# Older saves without construction use an empty state. Migrate the first blueprint format.
	var raw: Dictionary = data.duplicate(true)
	if not raw.has("sites"):
		var counter := 0
		for slot in raw:
			if not raw[slot] is Dictionary: return false
			counter += 1
			raw[slot]["generation"] = counter
		raw = {"serial":counter,"sites":raw}
	if typeof(raw.get("serial")) != TYPE_INT or raw["serial"] < 0 or not raw.get("sites") is Dictionary: return false
	var records: Dictionary = raw["sites"]
	var generations := {}
	for slot in records:
		if not anchor_defs.has(slot) or not records[slot] is Dictionary: return false
		var site: Dictionary = records[slot]
		var generation = site.get("generation")
		if typeof(generation) != TYPE_INT or generation <= 0 or generation > raw["serial"] or generations.has(generation): return false
		generations[generation] = true
		var def := Catalog.entry(str(site.get("blueprint","")))
		if not accepts(slot,str(site.get("blueprint",""))) or world.room(str(anchor_defs[slot]["room"])).is_empty() or def.is_empty() or typeof(site.get("progress")) != TYPE_INT or not site.get("complete") is bool or not site.get("reserved") is Dictionary: return false
		if site["progress"] < 0 or site["progress"] > def["work"] or site["progress"] % CHUNK != 0: return false
		var obj := world.get_object(slot)
		if site["complete"]:
			if site["progress"] != def["work"] or not site["reserved"].is_empty() or obj == null or obj.kind != def["kind"] or obj.room_id != anchor_defs[slot]["room"] or obj.electric != def["electric"]: return false
		elif site["progress"] >= def["work"] or site["reserved"] != def["cost"] or obj != null: return false
	for slot in anchor_defs:
		if world.get_object(slot) != null and not records.has(slot): return false
	sites = records.duplicate(true)
	serial = raw["serial"]
	revision += 1
	return true
