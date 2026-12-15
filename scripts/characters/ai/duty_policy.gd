extends RefCounted
## Priorities: 0 off, 1 highest, 4 lowest. Only real available offers are promoted.
const Recipes = preload("res://scripts/construction/recipe_catalog.gd")
const JOBS := ["cooking","heating","repair","craft","water","guard"]
const DEFAULTS := {"cooking":0,"heating":0,"repair":0,"craft":0,"water":0,"guard":0}
var priorities: Dictionary = {}
var meal_target: int = 8
var wood_reserve: int = 3
var fuel_reserve: int = 2
var water_target: int = 6

func set_priority(actor: String,job: String,value: int) -> bool:
	if actor.is_empty() or job not in JOBS or value < 0 or value > 4: return false
	if not priorities.has(actor): priorities[actor] = DEFAULTS.duplicate()
	priorities[actor][job] = value
	return true

func priority(actor: String,job: String) -> int:
	return int(priorities.get(actor,{}).get(job,0))

func set_targets(meals: int,wood: int,fuel: int = 2) -> bool:
	if meals < 0 or meals > 100 or wood < 0 or wood > 100 or fuel < 0 or fuel > 100: return false
	meal_target = meals
	wood_reserve = wood
	fuel_reserve = fuel
	return true

func set_water_target(value: int) -> bool:
	if value < 0 or value > 100: return false
	water_target = value
	return true

# Shared job classification for scheduler and duty diagnostics.
func job_for(action_id: String) -> String:
	if action_id=="home:watch":return "guard"
	match action_id.get_slice("|",1):
		"recipe:cook_meals":return "cooking"
		"recipe:melt_snow","recipe:boil_water":return "water"
		"recipe:split_firewood","refuel","switch_on","switch_off":return "heating"
		"repair":return "repair"
		"recipe:make_bandage","recipe:salvage_components":return "craft"
	return ""

func demand(offer,world) -> bool:
	var verb: String=offer.id.get_slice("|",1)
	var obj=world.get_object(offer.target_id)
	if obj==null:return false
	match verb:
		"recipe:cook_meals":return world.stock.amount("meal")<meal_target
		"recipe:melt_snow":return world.stock.amount("water")<water_target and world.stock.amount("dirty_water")<3 and world.stock.amount("wood")>=wood_reserve+2
		"recipe:boil_water":return world.stock.amount("water")<water_target and world.stock.amount("wood")>wood_reserve
		"recipe:split_firewood":return world.stock.amount("wood")<wood_reserve and world.stock.can_apply(Recipes.entry("split_firewood")["cost"])
		"refuel":return obj.kind=="heater" and not obj.electric and obj.switched_on and float(world.room(obj.room_id).get("temperature",0.0))<20.0 and int(world._burn.get(obj.id,0))<=15 and world.stock.amount("wood")>wood_reserve
		"switch_on":return obj.kind=="heater" and not obj.switched_on and float(world.room(obj.room_id).get("temperature",0.0))<18.0 and (world.powered if obj.electric else world.stock.amount("wood")>wood_reserve or int(world._burn.get(obj.id,0))>0)
		"switch_off":return obj.kind=="heater" and obj.switched_on and float(world.room(obj.room_id).get("temperature",0.0))>=23.0
		"repair":return obj.integrity<65.0
		"recipe:make_bandage":return world.stock.amount("bandage")<2
		"recipe:salvage_components":return world.stock.amount("components")<2
	return false

func applies_to(offer,world) -> String:
	var job:=job_for(offer.id)
	var obj=world.get_object(offer.target_id)
	if job=="guard":return job
	if obj==null:return ""
	if offer.id.get_slice("|",1) in ["refuel","switch_on","switch_off"] and obj.kind!="heater":return ""
	return job

func apply(actor: String,offer,world) -> void:
	var job:=applies_to(offer,world)
	var p:=priority(actor,job)
	if p>0 and demand(offer,world) and offer.enabled:
		offer.autonomous=true
		offer.assigned=true
		offer.duty_bonus=float(5-p)*12.0

func snapshot() -> Dictionary:
	return {"priorities":priorities.duplicate(true),"meal_target":meal_target,"wood_reserve":wood_reserve,"fuel_reserve":fuel_reserve,"water_target":water_target}

func restore(data: Dictionary) -> bool:
	if typeof(data.get("meal_target")) != TYPE_INT or typeof(data.get("wood_reserve")) != TYPE_INT or not data.get("priorities") is Dictionary: return false
	if not set_targets(data["meal_target"],data["wood_reserve"],int(data.get("fuel_reserve",2))): return false
	if typeof(data.get("water_target",6)) != TYPE_INT or not set_water_target(data.get("water_target",6)): return false
	priorities.clear()
	for actor in data["priorities"]:
		if not actor is String or not data["priorities"][actor] is Dictionary: return false
		for job in data["priorities"][actor]:
			var p = data["priorities"][actor][job]
			if typeof(p) != TYPE_INT or not set_priority(actor,job,p): return false
	return true
