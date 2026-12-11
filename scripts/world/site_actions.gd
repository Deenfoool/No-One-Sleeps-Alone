extends RefCounted
## Shared AI controller, separate site offers, real scene arrival required.
const Trips = preload("res://scripts/world/expedition_simulation.gd")
const City = preload("res://scripts/world/city_locations.gd")
const AI = preload("res://scripts/characters/ai/action_controller.gd")
const Offer = preload("res://scripts/characters/ai/action_offer.gd")
var trips: Trips
var ai: AI
var _positions: Dictionary = {}
var _known: Dictionary = {}
var _routes: Dictionary = {}

func _init(sim: Trips,controller: AI) -> void:
	trips = sim
	ai = controller

func set_position(actor: String,room: String,point: String) -> bool:
	if trips.phase_of(actor) != "on_site" or point.is_empty(): return false
	var loc = trips.location(trips.trip(trips.trip_of(actor))["location"])
	if not room.is_empty() and loc.site.environment.room(room).is_empty(): return false
	_positions[actor] = {"room":room,"point":point}
	return true

func position(actor: String) -> Dictionary:
	var p: Dictionary = _positions.get(actor,{})
	return p.duplicate()

func clear_actor(actor: String) -> void:
	_positions.erase(actor)
	_known.erase(actor)
	_routes.erase(actor)

func set_access(actor: String,known: Dictionary) -> bool:
	if trips.phase_of(actor) != "on_site": return false
	var clean: Dictionary = {}
	for key in known:
		if not key is String or not known[key] is Dictionary: return false
		var info: Dictionary = known[key]
		var travel: int = int(info.get("travel",0))
		var risk: float = float(info.get("risk",0.0))
		if travel < 0 or not is_finite(risk): return false
		clean[key] = {"travel":travel,"risk":clampf(risk,0.0,1.0),"reachable":bool(info.get("reachable",true))}
	_known[actor] = clean
	return true

func set_routes(actor: String,routes: Array) -> bool:
	# Scene-owned movement/escape actions; no resource effects from these.
	if trips.phase_of(actor) != "on_site": return false
	var clean: Array = []
	var seen: Dictionary = {}
	for raw in routes:
		if not raw is Offer: return false
		var o: Offer = raw
		if not o.valid() or not o.id.begins_with("site:route:") or o.kind not in ["move","escape"] or seen.has(o.id): return false
		seen[o.id] = true
		clean.append(o.clone())
	_routes[actor] = clean
	return true

func refresh(actor: String) -> bool:
	if trips.phase_of(actor) != "on_site": return false
	var trip: Dictionary = trips.trip(trips.trip_of(actor))
	var loc = trips.location(trip["location"])
	var result: Array = _routes.get(actor,[]).duplicate()
	var known: Dictionary = _known.get(actor,{})
	var keys: Array = known.keys()
	keys.sort()
	for id in keys:
		var info: Dictionary = loc.site.container_info(id)
		if info.is_empty(): continue
		var verbs: Array = ["search"] if not info["searched"] else []
		if info["searched"]:
			var contents: Dictionary = info["contents"]
			var items: Array = contents.keys()
			items.sort()
			for item in items: verbs.append("take:"+item)
			var cargo: Array = trips.owned_cargo(trip["id"],actor).keys()
			cargo.sort()
			for item in cargo: verbs.append("leave:"+item)
		for verb in verbs:
			var o := Offer.new()
			o.id = "site:loot|%s|%s" % [id,verb]
			o.target_id = info["point"]
			o.slot_id = "site:%s:container:%s" % [loc.id,id]
			o.kind = "interact"
			o.autonomous = false
			o.reachable = known[id]["reachable"]
			o.travel_minutes = known[id]["travel"]
			o.risk = known[id]["risk"]
			o.activity = "light_work"
			o.duration_minutes = loc.search_minutes if verb == "search" and City.CONTENT.has(loc.id) else (5 if verb == "search" else 1)
			o.enabled = verb == "search" or verb.begins_with("leave:") or (verb.begins_with("take:") and trips.can_collect(trip["id"],actor,verb.trim_prefix("take:"),1))
			result.append(o)
	for target in loc.site.combat.defense_targets(actor,loc.site.environment):
		var o := Offer.new()
		o.id = "site:defend:"+target
		o.target_id = target
		o.kind = "defend"
		o.autonomous = ai.combat_mode(actor) == "defend"
		o.assigned = o.autonomous
		o.activity = "heavy_work"
		o.duration_minutes = 1
		result.append(o)
	return ai.set_offers(actor,result)

func execute_result(actor: String,token: String,action: String) -> bool:
	if not action.begins_with("site:") or not ai.can_report_result(actor,token) or trips.phase_of(actor) != "on_site": return false
	var active: Dictionary = ai.snapshot(actor)["active"]
	if active.get("action_id","") != action: return false
	var id: String = trips.trip_of(actor)
	var loc = trips.location(trips.trip(id)["location"])
	var ok: bool = false
	if action.begins_with("site:defend:"):
		ok = loc.site.combat.defend(actor,action.trim_prefix("site:defend:"),loc.site.environment)
	elif action.begins_with("site:route:"):
		ok = position(actor).get("point","") == active.get("target_id","")
	elif action.begins_with("site:loot|"):
		var parts: PackedStringArray = action.split("|")
		if parts.size() == 3:
			var info: Dictionary = loc.site.container_info(parts[1])
			var p := position(actor)
			if not info.is_empty() and p.get("point","") == info["point"] and p.get("room","") == info["room"]:
				if parts[2] == "search": ok = trips.search_container(id,actor,parts[1])
				elif parts[2].begins_with("take:"): ok = trips.collect(id,actor,parts[1],parts[2].trim_prefix("take:"),1)
				elif parts[2].begins_with("leave:"): ok = trips.deposit(id,actor,parts[1],parts[2].trim_prefix("leave:"),1)
	ai.report_result(actor,token,ok,"site_requirements_changed")
	return ok
