extends RefCounted
## World-side offer generation and synchronous result application.
const Shelter = preload("res://scripts/core/shelter_state.gd")
const Obj = preload("res://scripts/interaction/world_object.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Offer = preload("res://scripts/characters/ai/action_offer.gd")
const Recipes = preload("res://scripts/construction/recipe_catalog.gd")
const Equipment = preload("res://scripts/core/equipment_catalog.gd")
const ItemNames = preload("res://scripts/inventory/item_catalog.gd")
const AI = preload("res://scripts/characters/ai/action_controller.gd")

const Duties = preload("res://scripts/characters/ai/duty_policy.gd")
var duties := Duties.new()
var shelter: Shelter
var ai: AI
var _states: Dictionary = {}
var _locations: Dictionary = {}
var _access: Dictionary = {}
var _skills: Dictionary = {}
var _interests: Dictionary = {}

func _init(world: Shelter, controller: AI) -> void:
	shelter = world
	ai = controller

func register_actor(state: State, skills: Dictionary = {}, interests: Dictionary = {}) -> bool:
	if state == null or state.survivor_id.is_empty() or _states.has(state.survivor_id): return false
	var id: String = state.survivor_id
	_states[id] = state
	_locations[id] = ""
	_access[id] = {}
	_skills[id] = skills.duplicate()
	_interests[id] = interests.duplicate()
	return true

func remove_actor(id: String) -> void:
	_states.erase(id)
	_locations.erase(id)
	_access.erase(id)
	_skills.erase(id)
	_interests.erase(id)

func set_location(id: String, room_id: String) -> bool:
	if not _states.has(id) or (not room_id.is_empty() and shelter.room(room_id).is_empty()): return false
	_locations[id] = room_id
	return true

func location(id: String) -> String:
	return str(_locations.get(id,""))

func other_living_in_shelter(id: String) -> int:
	var count: int = 0
	for other in _states:
		var s: State = _states[other]
		if other != id and s.is_alive() and not location(other).is_empty(): count += 1
	return count

func set_access(id: String, known: Dictionary) -> bool:
	# Adapter provides known target IDs, route estimate and perceived risk.
	if not _states.has(id): return false
	var clean: Dictionary = {}
	for target in known:
		if not target is String or not known[target] is Dictionary: return false
		var info: Dictionary = known[target]
		var risk: float = float(info.get("risk",0.0))
		var travel: int = int(info.get("travel",0))
		if travel < 0 or not is_finite(risk): return false
		clean[target] = {"reachable":bool(info.get("reachable",true)),"travel":travel,"risk":clampf(risk,0.0,1.0)}
	_access[id] = clean
	return true

func refresh(id: String) -> bool:
	if not _states.has(id): return false
	return ai.set_offers(id,offers_for(id))

func offers_for(id: String) -> Array:
	var result: Array = []
	if not _states.has(id): return result
	var s: State = _states[id]
	if not s.is_alive(): return result
	var known: Dictionary = _access[id]
	var ids: Array = known.keys()
	ids.sort()
	for target in ids:
		var o := shelter.get_object(target)
		if o == null: continue
		for action in _actions(o,s):
			for slot in range(o.slots if action["exclusive"] else 1):
				var offer := Offer.new()
				offer.id = _action_id(o.id,action["verb"],slot)
				offer.kind = action["kind"]
				offer.target_id = o.id
				offer.slot_id = "%s:%d" % [o.id,slot] if action["exclusive"] else ""
				offer.reachable = known[target]["reachable"]
				offer.enabled = _available(o,s,action["verb"])
				offer.autonomous = action["auto"]
				offer.duration_minutes = action["minutes"]
				offer.travel_minutes = known[target]["travel"]
				offer.risk = known[target]["risk"]
				offer.activity = action["activity"]
				offer.skill_id = action["skill"]
				offer.skill_level = float(_skills[id].get(offer.skill_id,0))
				offer.interest = int(_interests[id].get(offer.skill_id,0))
				# Provisional: skilled work takes up to 25% less time.
				if not offer.skill_id.is_empty():
					offer.duration_minutes = maxi(1,ceili(float(offer.duration_minutes)*(1.0-0.25*clampf(offer.skill_level,0.0,20.0)/20.0)))
				duties.apply(id,offer,shelter)
				result.append(offer)
	return result

func _action_id(target: String, verb: String, slot: int) -> String:
	return "%s|%s|%d" % [target,verb,slot]

func _def(verb: String, kind: String, minutes: int, activity: String, auto: bool = false, exclusive: bool = true, skill: String = "") -> Dictionary:
	return {"verb":verb,"kind":kind,"minutes":minutes,"activity":activity,"auto":auto,"exclusive":exclusive,"skill":skill}

func _actions(o: Obj, s: State) -> Array:
	var actions: Array = []
	match o.kind:
		"storage":
			actions.append(_def("access_storage","interact",1,"idle",false,false))
			actions.append(_def("eat","eat",8,"rest",true))
			actions.append(_def("drink","drink",3,"rest",true))
			actions.append(_def("drink_dirty","drink",3,"rest",false))
		"bed":
			actions.append(_def("sleep","sleep",480,"sleep",true))
		"chair":
			actions.append(_def("rest","rest",60,"rest",true))
		"stove","workbench":
			for recipe_id in Recipes.RECIPES:
				var r: Dictionary = Recipes.RECIPES[recipe_id]
				if r["station"] == o.kind:
					actions.append(_def("recipe:"+recipe_id,"work",r["minutes"],"light_work",false,true,r["skill"]))
			if o.kind == "workbench": actions.append(_def("insulate","work",60,"heavy_work",false,true,"construction"))
		"heater":
			if not o.electric: actions.append(_def("refuel","work",6,"light_work"))
			actions.append(_def("warm","warm",45,"rest",true))
			actions.append(_def("switch_on","interact",1,"idle"))
			actions.append(_def("switch_off","interact",1,"idle"))
		"generator","lamp":
			actions.append(_def("switch_on","interact",1,"idle"))
			actions.append(_def("switch_off","interact",1,"idle"))
		"door","window":
			actions.append(_def("open","interact",1,"idle"))
			actions.append(_def("close","interact",1,"idle"))
			actions.append(_def("barricade","work",30,"heavy_work",false,true,"construction"))
			actions.append(_def("unbarricade","work",15,"light_work",false,true,"construction"))
		"medical_cabinet":
			var ids: Array = s.conditions.keys()
			ids.sort()
			for condition_id in ids:
				actions.append(_def("treat:"+condition_id,"treat",15,"rest",true,true,"medicine"))
		"radio":
			actions.append(_def("radio_check","interact",5,"idle"))
		"safe_point":
			actions.append(_def("escape","escape",1,"idle",true,false))
	if o.kind not in ["safe_point","storage"]:
		actions.append(_def("repair","work",30,"light_work",false,true,"mechanics"))
	return actions

func _available(o: Obj, s: State, verb: String) -> bool:
	if verb == "repair":
		return o.integrity < 99.999 and shelter.stock.can_apply(Equipment.REPAIR_COST)
	if not o.usable(): return false
	if verb.begins_with("recipe:"):
		var r := Recipes.entry(verb.trim_prefix("recipe:"))
		return not r.is_empty() and r["station"] == o.kind and (not (o.electric or r["power"]) or (shelter.has_power(o.id) if o.electric else shelter.powered)) and shelter.stock.can_apply(r["cost"],r["output"])
	if verb.begins_with("treat:"):
		var id: String = verb.trim_prefix("treat:")
		return o.kind == "medical_cabinet" and s.conditions.has(id) and not s.conditions[id].treated and shelter.stock.can_apply({"bandage":1,"medicine":1})
	match verb:
		"eat": return s.satiety < 100.0 and shelter.stock.amount("meal") > 0
		"drink": return s.hydration < 100.0 and shelter.stock.amount("water") > 0
		"drink_dirty": return s.hydration < 100.0 and shelter.stock.amount("dirty_water") > 0
		"sleep","rest","escape","access_storage": return true
		"insulate": return o.kind == "workbench" and shelter.can_insulate(o.room_id)
		"warm": return o.switched_on and (not o.electric or shelter.power_fraction(o.id) > 0.0) and float(shelter.room(o.room_id).get("temperature",-100.0)) >= 12.0
		"refuel": return o.kind=="heater" and not o.electric and shelter.stock.amount("wood")>0 and int(shelter._burn.get(o.id,0))<=Shelter.MINUTES_PER_WOOD
		"switch_on": return shelter.can_switch_on(o.id)
		"switch_off": return o.switched_on
		"open": return not o.opened and not o.barricaded
		"close": return o.opened
		"barricade": return not o.opened and not o.barricaded and shelter.stock.can_apply({"boards":2})
		"unbarricade": return o.barricaded
		"radio_check": return not o.electric or shelter.has_power(o.id)
	return false

# Presentation diagnostics derive from the same world data as _available.
# They do not consume resources or change an offer.
func describe_action(id: String,target: String,verb: String) -> Dictionary:
	var o:=shelter.get_object(target)
	var s: State=_states.get(id)
	if o==null or s==null:return {}
	var cost:Dictionary={}
	var output:Dictionary={}
	var recipe:Dictionary={}
	if verb.begins_with("recipe:"):
		recipe=Recipes.entry(verb.trim_prefix("recipe:"))
		cost=recipe.get("cost",{})
		output=recipe.get("output",{})
	elif verb.begins_with("treat:"):cost={"bandage":1,"medicine":1}
	else:
		match verb:
			"eat":cost={"meal":1}
			"drink":cost={"water":1}
			"drink_dirty":cost={"dirty_water":1}
			"refuel":cost={"wood":1}
			"repair":cost=Equipment.REPAIR_COST
			"insulate":cost=Equipment.INSULATION_COST
			"barricade":cost={"boards":2}
	var quantities:Array[String]=[]
	var missing:Array[String]=[]
	for item in cost:
		var have:int=shelter.stock.amount(item)
		var need:int=int(cost[item])
		var name:=str(ItemNames.ITEMS.get(item,item))
		quantities.append("%s %d/%d" % [name,have,need])
		if have<need:missing.append(name)
	var result:Dictionary={"cost_text":", ".join(quantities),"reason":"","detail":""}
	if not output.is_empty():
		var products:Array[String]=[]
		for item in output:products.append("%s × %d" % [ItemNames.ITEMS.get(item,item),output[item]])
		result["detail"]="Результат: "+", ".join(products)
	if verb=="repair":result["detail"]="Состояние %.0f%% · ремонт +35 п.п." % o.integrity
	if verb=="insulate":result["detail"]="Утепление +10 п.п., максимум 95%."
	if _available(o,s,verb):return result
	var reason: String=""
	if not o.usable() and verb!="repair":reason="Оборудование повреждено. Требуется ремонт."
	elif not missing.is_empty():reason="Не хватает: "+", ".join(missing)
	elif not recipe.is_empty():
		if (o.electric or recipe.get("power",false)) and not (shelter.has_power(o.id) if o.electric else shelter.powered):reason="Нет достаточного электропитания."
		else:reason="Нет места для результата или станция не подходит."
	else:
		match verb:
			"eat":reason="Персонаж уже сыт."
			"drink","drink_dirty":reason="Персонаж не нуждается в воде."
			"repair":reason="Ремонт не требуется."
			"insulate":reason="Утепление достигло предела."
			"warm":reason="Источник тепла выключен, не запитан или помещение холоднее 12°C."
			"refuel":reason="Топливо ещё не израсходовано или печь электрическая."
			"switch_on":reason="Уже включено." if o.switched_on else "Нет топлива или устройство неработоспособно."
			"switch_off":reason="Уже выключено."
			"open":reason="Проём укреплён." if o.barricaded else "Уже открыто."
			"close":reason="Уже закрыто."
			"barricade":reason="Сначала закройте проём." if o.opened else "Уже укреплено."
			"unbarricade":reason="Нет баррикады."
			"radio_check":reason="Нет питания."
			_:reason="Условия действия не выполнены."
	result["reason"]=reason
	return result

signal radio_checked(actor_id: String, radio_id: String)
signal storage_accessed(actor_id: String, storage_id: String)

func execute_result(id: String, token: String, action_id: String) -> bool:
	# Called synchronously by the world after the actor actually arrived and worked.
	if not ai.can_report_result(id,token) or not _states.has(id): return false
	var active: Dictionary = ai.snapshot(id)["active"]
	if active.get("action_id","") != action_id: return false
	var s: State = _states[id]
	var o := shelter.get_object(str(active.get("target_id","")))
	var verb: String = ""
	if o != null:
		for action in _actions(o,s):
			for slot in range(o.slots if action["exclusive"] else 1):
				if _action_id(o.id,action["verb"],slot) == action_id:
					verb = action["verb"]
					break
			if not verb.is_empty(): break
	if o == null or verb.is_empty() or location(id) != o.room_id or not _available(o,s,verb):
		ai.report_result(id,token,false,"world_requirements_changed")
		return false
	var success: bool = _apply(o,s,verb)
	ai.report_result(id,token,success,"world_requirements_changed")
	if success and verb == "radio_check": radio_checked.emit(id,o.id)
	if success and verb == "access_storage": storage_accessed.emit(id,o.id)
	return success

func _apply(o: Obj, s: State, verb: String) -> bool:
	if verb.begins_with("recipe:"):
		var r := Recipes.entry(verb.trim_prefix("recipe:"))
		if not shelter.stock.transact(r["cost"],r["output"]): return false
		shelter.wear(o.id,0.5)
		return true
	if verb.begins_with("treat:"):
		var condition_id: String = verb.trim_prefix("treat:")
		if not shelter.stock.transact({"bandage":1,"medicine":1}): return false
		if s.treat_condition(condition_id,10.0): return true
		shelter.stock.transact({},{"bandage":1,"medicine":1})
		return false
	match verb:
		"eat":
			if not shelter.stock.take("meal",1): return false
			if s.eat(): return true
			shelter.stock.add("meal",1)
			return false
		"drink","drink_dirty":
			var item := "water" if verb == "drink" else "dirty_water"
			if not shelter.stock.take(item,1): return false
			if s.drink(verb == "drink_dirty"): return true
			shelter.stock.add(item,1)
			return false
		"sleep","rest","warm","escape","radio_check","access_storage": return true
		"refuel":
			if not shelter.stock.take("wood",1):return false
			shelter._burn[o.id]=int(shelter._burn.get(o.id,0))+Shelter.MINUTES_PER_WOOD
			return true
		"switch_on": o.switched_on = true
		"switch_off": o.switched_on = false
		"open": o.opened = true
		"close": o.opened = false
		"barricade":
			if not shelter.stock.take("boards",2): return false
			o.barricaded = true
		"unbarricade": o.barricaded = false
		"insulate": return shelter.insulate(o.room_id)
		"repair":
			if not shelter.stock.transact(Equipment.REPAIR_COST): return false
			o.integrity = minf(100.0,o.integrity+35.0)
		_: return false
	return true
