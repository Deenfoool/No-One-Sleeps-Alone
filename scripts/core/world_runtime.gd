extends Node
## Playable location expedition and event layer. Bind after home/combat.
const Group = preload("res://scripts/core/survivor_simulation.gd")
const Home = preload("res://scripts/core/shelter_runtime.gd")
const Combat = preload("res://scripts/core/combat_runtime.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const Expeditions = preload("res://scripts/world/expedition_simulation.gd")
const Director = preload("res://scripts/events/event_director.gd")
const SiteActions = preload("res://scripts/world/site_actions.gd")
const City = preload("res://scripts/world/city_locations.gd")
var expeditions: Expeditions
var director: Director
var site_actions: SiteActions
var _group: Group
var _home: Home
var _combat: Combat
var _contexts: Dictionary = {}
var _away: Dictionary = {}
var _eligible: Array[String] = []
var _noise: float = 0.0
signal expedition_event(event: Dictionary)
signal director_event(event: Dictionary)
signal site_perception_requested(location_id: String)
signal site_motion_requested(location_id: String,minute: int)
signal site_combat_event(location_id: String,event: Dictionary)

func bind_group(group: Group,home: Home,combat: Combat = null,seed_value: int = 0) -> bool:
	if group == null or home == null or home.actions == null or is_instance_valid(_group): return false
	_group = group
	_home = home
	_combat = combat
	expeditions = Expeditions.new(seed_value)
	director = Director.new(seed_value+1)
	site_actions = SiteActions.new(expeditions,group.ai)
	group.ai.result_requested.connect(_on_site_result)
	expeditions.current_minute = group.social.current_minute
	director.current_minute = group.social.current_minute
	group.after_world_tick.connect(_on_tick)
	if is_instance_valid(_combat):
		_combat.combat.noise_emitted.connect(_on_combat_noise)
	return true

func _exit_tree() -> void:
	if is_instance_valid(_group) and _group.ai.result_requested.is_connected(_on_site_result):
		_group.ai.result_requested.disconnect(_on_site_result)
	if is_instance_valid(_group) and _group.after_world_tick.is_connected(_on_tick):
		_group.after_world_tick.disconnect(_on_tick)
	if is_instance_valid(_combat) and _combat.combat.noise_emitted.is_connected(_on_combat_noise):
		_combat.combat.noise_emitted.disconnect(_on_combat_noise)

func register_actor(state: State,context: Context) -> bool:
	if not is_instance_valid(_group) or state == null or context == null or _group.get_state(state.survivor_id) != state: return false
	if not expeditions.register_survivor(state): return false
	_contexts[state.survivor_id] = context
	_group.set_context(state.survivor_id,context)
	return true

func _on_combat_noise(_actor: String,intensity: float) -> void:
	set_local_noise(intensity)

func set_local_noise(value: float) -> void:
	if is_finite(value): _noise = maxf(_noise,clampf(value,0.0,1.0))

func set_eligible_infected(ids: Array[String]) -> void:
	_eligible = ids.duplicate()

func route_minutes(location_id: String) -> int:
	var loc := expeditions.location(location_id)
	if loc == null: return 0
	return City.travel_estimate(loc.travel_minutes,_home.shelter.wind,_home.shelter.visibility_factor)

func depart(location_id: String,members: Array[String],requested: Array[String] = []) -> String:
	# Scene must confirm that every member is at the house exit before calling.
	for id in members:
		if not _contexts.has(id) or _group.get_state(id) == null or _home.actions.location(id).is_empty(): return ""
	var trip_id: String = expeditions.start(location_id,members,requested,route_minutes(location_id))
	if trip_id.is_empty(): return ""
	for id in members:
		var status: Dictionary = _group.ai.snapshot(id)
		_away[id] = {"enabled":status.get("enabled",false),"autonomous":status.get("autonomous",true),"trip":trip_id}
		_group.ai.cancel_orders(id)
		_group.ai.configure(id,false)
		_home.away_actors[id] = true
		_home.actions.set_location(id,"")
		if is_instance_valid(_combat): _combat.set_away(id,true)
		_update_away_context(id)
	return trip_id

func _relay_site_event(event: Dictionary,location_id: String) -> void:
	site_combat_event.emit(location_id,event)

func confirm_site_entry(trip_id: String,entry_room: String,entry_point: String) -> bool:
	var t: Dictionary = expeditions.trip(trip_id)
	if t.is_empty() or t["phase"] != "awaiting_entry" or entry_point.is_empty(): return false
	var loc = expeditions.location(t["location"])
	if not entry_room.is_empty() and loc.site.environment.room(entry_room).is_empty(): return false
	if not expeditions.confirm_entry(trip_id): return false
	var relay := _relay_site_event.bind(loc.id)
	if not loc.site.combat.combat_event.is_connected(relay): loc.site.combat.combat_event.connect(relay)
	for id in expeditions.living_members(trip_id):
		var s: State = _group.get_state(id)
		var pack = expeditions.personal.get(id)
		loc.site.combat.register_survivor(s,pack.weapon() if pack != null else "unarmed")
		if pack != null: loc.site.combat.bind_inventory(id,pack)
		site_actions.set_position(id,entry_room,entry_point)
		_group.ai.set_offers(id,[])
		_group.ai.configure(id,true,bool(_away[id]["autonomous"]))
		_update_away_context(id)
	return true

func confirm_site_exit(trip_id: String,exit_point: String) -> bool:
	var t: Dictionary = expeditions.trip(trip_id)
	if t.is_empty() or t["phase"] != "on_site" or exit_point.is_empty(): return false
	for id in expeditions.living_members(trip_id):
		if site_actions.position(id).get("point","") != exit_point: return false
	if not expeditions.leave_site(trip_id,route_minutes(str(t["location"]))): return false
	for id in t["members"]:
		_detach_site_actor(id,t["location"])
		_group.ai.cancel_orders(id)
		_group.ai.configure(id,false)
		_group.ai.set_offers(id,[])
		if _away.has(id): _update_away_context(id)
	return true

func _detach_site_actor(id: String,location_id: String) -> void:
	var loc = expeditions.location(location_id)
	if loc != null: loc.site.combat.remove_survivor(id)
	site_actions.clear_actor(id)

func _on_site_result(actor: String,token: String,action: String) -> void:
	if _away.has(actor) and action.begins_with("site:"):
		site_actions.execute_result(actor,token,action)

func confirm_return(trip_id: String,entry_room: String) -> bool:
	# Scene confirms group has crossed the boundary; only living members return.
	if _home.shelter.room(entry_room).is_empty(): return false
	var t: Dictionary = expeditions.trip(trip_id)
	if t.is_empty(): return false
	if not expeditions.confirm_return(trip_id,_home.shelter.stock): return false
	for id in t["members"]:
		_restore_actor(id,entry_room)
	return true

func _restore_actor(id: String,room: String) -> void:
	if not _away.has(id): return
	var status: Dictionary = _away[id]
	var trip: Dictionary = expeditions.trip(status["trip"])
	if not trip.is_empty(): _detach_site_actor(id,trip["location"])
	var s: State = _group.get_state(id)
	_away.erase(id)
	_home.away_actors.erase(id)
	if is_instance_valid(_combat): _combat.set_away(id,false)
	if s == null or not s.is_alive(): return
	_home.actions.set_location(id,room)
	var c: Context = _contexts[id]
	var info: Dictionary = _home.shelter.room(room)
	c.inside_shelter = not info.is_empty()
	c.ambient_temperature = float(info.get("temperature",_home.shelter.exposed_temperature()))
	c.light_level = float(info.get("light",_home.shelter.daylight))
	c.other_survivors_in_shelter = _home.actions.other_living_in_shelter(id)
	c.activity = "idle"
	c.perceived_threat = 0.0
	_group.ai.configure(id,bool(status["enabled"]),bool(status["autonomous"]))

func _update_away_context(id: String) -> void:
	var c: Context = _contexts[id]
	var phase: String = expeditions.phase_of(id)
	if phase == "on_site":
		var t: Dictionary = expeditions.trip(expeditions.trip_of(id))
		var loc = expeditions.location(t["location"])
		var p := site_actions.position(id)
		var room: Dictionary = loc.site.environment.room(str(p.get("room","")))
		c.inside_shelter = not room.is_empty()
		c.ambient_temperature = float(room.get("temperature",_home.shelter.exposed_temperature()))
		c.light_level = float(room.get("light",_home.shelter.daylight))
		c.other_survivors_in_shelter = 0
		if c.inside_shelter:
			for other in expeditions.living_members(t["id"]):
				if other != id and not str(site_actions.position(other).get("room","")).is_empty(): c.other_survivors_in_shelter += 1
		c.perceived_threat = loc.site.combat.threat_for(id)
		site_actions.refresh(id)
		return
	c.inside_shelter = false
	c.ambient_temperature = _home.shelter.exposed_temperature()
	c.light_level = _home.shelter.daylight
	c.other_survivors_in_shelter = 0
	c.perceived_threat = 0.35 if phase == "missing" else 0.0
	c.activity = "light_work" if phase in ["outbound","returning"] else "rest"

func _on_tick(minute: int) -> void:
	for id in _contexts.keys():
		if _group.get_state(id) == null:
			expeditions.unregister_survivor(id)
			_restore_actor(id,"")
			_contexts.erase(id)
	expeditions.step(minute)
	# Each persistent site advances on the same clock, not on camera visibility.
	for location_id in expeditions.location_ids():
		var loc = expeditions.location(location_id)
		loc.site.environment.outside_temperature = _home.shelter.outside_temperature
		loc.site.environment.daylight = _home.shelter.daylight
		loc.site.environment.wind = _home.shelter.wind
		loc.site.environment.visibility_factor = _home.shelter.visibility_factor
		loc.site.environment.step_minute()
		var relay := _relay_site_event.bind(location_id)
		if not loc.site.combat.combat_event.is_connected(relay): loc.site.combat.combat_event.connect(relay)
		site_perception_requested.emit(location_id)
		loc.site.combat.step(minute,loc.site.environment)
		site_motion_requested.emit(location_id,minute)
	for id in _away.keys():
		var s: State = _group.get_state(id)
		if s == null or not s.is_alive() or expeditions.phase_of(id) == "":
			_restore_actor(id,"")
		else:
			_update_away_context(id)
	for event in expeditions.drain_events(): expedition_event.emit(event)
	var residents: int = 0
	var coldest: float = 100.0
	for id in _contexts:
		var s: State = _group.get_state(id)
		var room: Dictionary = _home.shelter.room(_home.actions.location(id))
		if s != null and s.is_alive() and not _away.has(id) and not room.is_empty():
			residents += 1
			coldest = minf(coldest,float(room["temperature"]))
	var existing: Dictionary = {}
	for event in director.pending(): existing[event["id"]] = true
	var eligible: Array[String] = []
	if is_instance_valid(_combat):
		for id in _eligible:
			var infected = _combat.combat.infected(id)
			if infected != null and infected.is_alive(): eligible.append(id)
	director.step(minute,{"residents":residents,"meals":_home.shelter.stock.amount("meal"),"powered":_home.shelter.powered,
		"coldest_occupied_room":coldest,"noise":_noise,"eligible_infected_ids":eligible})
	_noise = maxf(0.0,_noise-0.01)
	for event in director.pending():
		if not existing.has(event["id"]): director_event.emit(event)
