extends RefCounted
## Off-map travel. No teleportation at the house: departure/return confirmed by adapter.
const Location = preload("res://scripts/world/location_state.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Stock = preload("res://scripts/inventory/stockpile.gd")
const Condition = preload("res://scripts/characters/health/health_condition.gd")
const CAPACITY_PER_LIVING_MEMBER := 8
const MAX_GROUP := 4
const MISSING_THRESHOLD := 0.70
var current_minute: int = 0
var _rng := RandomNumberGenerator.new()
var _serial: int = 0
var _locations: Dictionary = {}
var _states: Dictionary = {}
var _trips: Dictionary = {}
var _membership: Dictionary = {}
var _location_locks: Dictionary = {}
var _events: Array[Dictionary] = []

func _init(seed_value: int = 0) -> void:
	_rng.seed = seed_value

func add_location(location: Location) -> bool:
	if location == null or not location.valid() or _locations.has(location.id): return false
	_locations[location.id] = location
	return true

func discover(id: String) -> bool:
	if not _locations.has(id): return false
	_locations[id].discovered = true
	return true

func known_locations() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var keys: Array = _locations.keys()
	keys.sort()
	for id in keys:
		var location: Location = _locations[id]
		if location.discovered: result.append(location.public_info())
	return result

func register_survivor(state: State) -> bool:
	if state == null or state.survivor_id.is_empty() or _states.has(state.survivor_id): return false
	_states[state.survivor_id] = state
	return true

func unregister_survivor(id: String) -> void:
	# Removed actors cannot contribute capacity or deliver cargo.
	_states.erase(id)

func trip_of(id: String) -> String:
	return str(_membership.get(id,""))

func phase_of(id: String) -> String:
	var trip: String = trip_of(id)
	return "" if trip.is_empty() else str(_trips[trip]["phase"])

func start(location_id: String, members: Array[String], requested_loot: Array[String] = []) -> String:
	if not _locations.has(location_id) or _location_locks.has(location_id) or members.is_empty() or members.size() > MAX_GROUP: return ""
	var location: Location = _locations[location_id]
	if not location.discovered or not location.reachable: return ""
	var seen: Dictionary = {}
	for id in members:
		var s: State = _states.get(id) as State
		if s == null or not s.is_alive() or not trip_of(id).is_empty() or seen.has(id): return ""
		seen[id] = true
	# All group members have been confirmed at the departure point by caller.
	_serial += 1
	var trip_id: String = "trip_%d" % _serial
	var sorted: Array[String] = members.duplicate()
	sorted.sort()
	_trips[trip_id] = {"id":trip_id,"location":location_id,"members":sorted,"phase":"outbound",
		"remaining":location.travel_minutes,"cargo":{},"requested":requested_loot.duplicate(),"started":current_minute,"missing_since":-1}
	_location_locks[location_id] = trip_id
	for id in sorted: _membership[id] = trip_id
	_record(trip_id,"departed")
	return trip_id

func recall(id: String) -> bool:
	if not _trips.has(id): return false
	var t: Dictionary = _trips[id]
	var location: Location = _locations[t["location"]]
	match t["phase"]:
		"outbound":
			t["remaining"] = maxi(1,location.travel_minutes-int(t["remaining"]))
		"search":
			t["remaining"] = location.travel_minutes
		_: return false
	t["phase"] = "returning"
	_record(id,"recalled")
	return true

func _living(t: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for id in t["members"]:
		var s: State = _states.get(id) as State
		if s != null and s.is_alive(): result.append(id)
	return result

func step(minute: int) -> bool:
	if minute != current_minute+1: return false
	current_minute = minute
	var ids: Array = _trips.keys()
	ids.sort()
	for id in ids:
		var t: Dictionary = _trips[id]
		if t["phase"] in ["returned","lost"]: continue
		if _living(t).is_empty():
			_close(t,"lost")
			continue
		if t["phase"] in ["missing","awaiting_return"]: continue
		t["remaining"] = maxi(0,int(t["remaining"])-1)
		if int(t["remaining"]) > 0: continue
		var location: Location = _locations[t["location"]]
		match t["phase"]:
			"outbound":
				if not location.reachable:
					t["phase"] = "returning"
					t["remaining"] = location.travel_minutes
					_record(id,"route_blocked")
				else:
					t["phase"] = "search"
					t["remaining"] = location.search_minutes
					_record(id,"arrived")
			"search":
				location.explored = true
				_encounter(t,location)
				if t["phase"] != "missing" and t["phase"] != "lost":
					_collect(t,location)
					t["phase"] = "returning"
					t["remaining"] = location.travel_minutes
			"returning":
				t["phase"] = "awaiting_return"
				_record(id,"at_home_boundary")
	return true

func _encounter(t: Dictionary,location: Location) -> void:
	var living := _living(t)
	if living.is_empty(): return
	var fatigue: float = 0.0
	for id in living:
		var s: State = _states[id]
		fatigue += 1.0-s.energy/100.0
	fatigue /= float(living.size())
	var chance: float = clampf(location.risk*(0.65+0.5*fatigue)/sqrt(float(living.size())),0.0,0.9)
	if _rng.randf() >= chance: return
	var victim: State = _states[living[_rng.randi_range(0,living.size()-1)]]
	victim.add_condition(Condition.new("expedition_%s" % t["id"],"injury",10.0,0.5,12.0),_rng.randf_range(5.0,15.0))
	_record(t["id"],"encounter")
	if _living(t).is_empty():
		_close(t,"lost")
	elif location.risk >= MISSING_THRESHOLD and _rng.randf() < 0.20:
		t["phase"] = "missing"
		t["missing_since"] = current_minute
		_record(t["id"],"overdue")

func _collect(t: Dictionary,location: Location) -> void:
	var capacity: int = _living(t).size()*CAPACITY_PER_LIVING_MEMBER
	var available: Dictionary = location.supplies.snapshot()
	var order: Array = available.keys()
	order.sort()
	var priority: Array = []
	for key in t["requested"]:
		if available.has(key) and key not in priority: priority.append(key)
	for key in order:
		if key not in priority: priority.append(key)
	var cargo: Dictionary = {}
	for key in priority:
		var quantity: int = mini(capacity,int(available[key]))
		if quantity <= 0: break
		cargo[key] = quantity
		capacity -= quantity
	if location.supplies.transact(cargo):
		t["cargo"] = cargo
	_record(t["id"],"searched")

func recover_missing(id: String) -> bool:
	# Caller confirms an actual rescue/contact outcome. Not a free recall button.
	if not _trips.has(id) or _trips[id]["phase"] != "missing": return false
	var t: Dictionary = _trips[id]
	if _living(t).is_empty(): return false
	var location: Location = _locations[t["location"]]
	t["phase"] = "returning"
	t["remaining"] = location.travel_minutes
	_record(id,"contact_restored")
	return true

func confirm_return(id: String,stock: Stock) -> bool:
	if stock == null or not _trips.has(id) or _trips[id]["phase"] != "awaiting_return": return false
	var t: Dictionary = _trips[id]
	if _living(t).is_empty():
		_close(t,"lost")
		return false
	if not stock.transact({},t["cargo"]): return false
	t["cargo"] = {}
	_close(t,"returned")
	return true

func _close(t: Dictionary,phase: String) -> void:
	t["phase"] = phase
	t["remaining"] = 0
	_location_locks.erase(t["location"])
	for id in t["members"]: _membership.erase(id)
	_record(t["id"],phase)

func _record(trip_id: String,kind: String) -> void:
	_events.append({"trip_id":trip_id,"kind":kind,"minute":current_minute})

func drain_events() -> Array[Dictionary]:
	var result: Array[Dictionary] = _events.duplicate(true)
	_events.clear()
	return result

func trip(id: String) -> Dictionary:
	var result: Dictionary = _trips.get(id,{})
	return result.duplicate(true)

func snapshot() -> Dictionary:
	var locations: Dictionary = {}
	for id in _locations: locations[id] = _locations[id].snapshot()
	return {"minute":current_minute,"serial":_serial,"rng_state":_rng.state,"locations":locations,
		"trips":_trips.duplicate(true),"membership":_membership.duplicate(),"location_locks":_location_locks.duplicate(),"events":_events.duplicate(true)}
