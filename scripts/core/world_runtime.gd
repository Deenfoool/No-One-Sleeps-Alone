extends Node
## Opt-in abstract expedition and event layer. Bind after home/combat.
const Group = preload("res://scripts/core/survivor_simulation.gd")
const Home = preload("res://scripts/core/shelter_runtime.gd")
const Combat = preload("res://scripts/core/combat_runtime.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const Expeditions = preload("res://scripts/world/expedition_simulation.gd")
const Director = preload("res://scripts/events/event_director.gd")
var expeditions: Expeditions
var director: Director
var _group: Group
var _home: Home
var _combat: Combat
var _contexts: Dictionary = {}
var _away: Dictionary = {}
var _eligible: Array[String] = []
var _noise: float = 0.0
signal expedition_event(event: Dictionary)
signal director_event(event: Dictionary)

func bind_group(group: Group,home: Home,combat: Combat = null,seed_value: int = 0) -> bool:
	if group == null or home == null or home.actions == null or is_instance_valid(_group): return false
	_group = group
	_home = home
	_combat = combat
	expeditions = Expeditions.new(seed_value)
	director = Director.new(seed_value+1)
	expeditions.current_minute = group.social.current_minute
	director.current_minute = group.social.current_minute
	group.after_world_tick.connect(_on_tick)
	if is_instance_valid(_combat):
		_combat.combat.noise_emitted.connect(_on_combat_noise)
	return true

func _exit_tree() -> void:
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

func depart(location_id: String,members: Array[String],requested: Array[String] = []) -> String:
	# Scene must confirm that every member is at the house exit before calling.
	for id in members:
		if not _contexts.has(id) or _group.get_state(id) == null or _home.actions.location(id).is_empty(): return ""
	var trip_id: String = expeditions.start(location_id,members,requested)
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
	var s: State = _group.get_state(id)
	_away.erase(id)
	_home.away_actors.erase(id)
	if is_instance_valid(_combat): _combat.set_away(id,false)
	if s == null or not s.is_alive(): return
	_home.actions.set_location(id,room)
	var c: Context = _contexts[id]
	var info: Dictionary = _home.shelter.room(room)
	c.inside_shelter = not info.is_empty()
	c.ambient_temperature = float(info.get("temperature",_home.shelter.outside_temperature))
	c.light_level = float(info.get("light",_home.shelter.daylight))
	c.other_survivors_in_shelter = _home.actions.other_living_in_shelter(id)
	c.activity = "idle"
	c.perceived_threat = 0.0
	_group.ai.configure(id,bool(status["enabled"]),bool(status["autonomous"]))

func _update_away_context(id: String) -> void:
	var c: Context = _contexts[id]
	var phase: String = expeditions.phase_of(id)
	c.inside_shelter = false
	c.ambient_temperature = _home.shelter.outside_temperature
	c.light_level = _home.shelter.daylight
	c.other_survivors_in_shelter = 0
	c.perceived_threat = 0.35 if phase == "missing" else (0.15 if phase == "search" else 0.0)
	c.activity = "light_work" if phase in ["outbound","search","returning"] else "rest"

func _on_tick(minute: int) -> void:
	for id in _contexts.keys():
		if _group.get_state(id) == null:
			expeditions.unregister_survivor(id)
			_restore_actor(id,"")
			_contexts.erase(id)
	expeditions.step(minute)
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
