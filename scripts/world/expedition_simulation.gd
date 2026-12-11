extends RefCounted
## Travel is timed; on-site actions are driven by a playable scene, never by random loot rolls.
const Location = preload("res://scripts/world/location_state.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Stock = preload("res://scripts/inventory/stockpile.gd")
const Catalog = preload("res://scripts/inventory/item_catalog.gd")
const CAPACITY_PER_LIVING_MEMBER := 8
const MAX_GROUP := 4
var current_minute: int = 0
var _serial: int = 0
var _locations: Dictionary = {}
var _states: Dictionary = {}
# References to the session-owned packs; never serialize twice.
var personal: Dictionary = {}
var _trips: Dictionary = {}
var _membership: Dictionary = {}
var _location_locks: Dictionary = {}
var _events: Array[Dictionary] = []

func _init(_seed_value: int = 0) -> void:
	pass # Retained API; no random injuries or automatic loot.

func add_location(location: Location) -> bool:
	if location == null or not location.valid() or _locations.has(location.id): return false
	location.site.combat.current_minute = current_minute
	_locations[location.id] = location
	return true

func location(id: String) -> Location:
	return _locations.get(id) as Location

func location_ids() -> Array:
	var ids: Array = _locations.keys()
	ids.sort()
	return ids

func discover(id: String) -> bool:
	if not _locations.has(id): return false
	_locations[id].discovered = true
	return true

func known_locations() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in location_ids():
		if _locations[id].discovered: result.append(_locations[id].public_info())
	return result

func register_survivor(state: State) -> bool:
	if state == null or state.survivor_id.is_empty() or _states.has(state.survivor_id): return false
	_states[state.survivor_id] = state
	return true

func unregister_survivor(id: String) -> void:
	_states.erase(id)

func trip_of(id: String) -> String:
	return str(_membership.get(id,""))

func phase_of(id: String) -> String:
	var id_trip: String = trip_of(id)
	return "" if id_trip.is_empty() else str(_trips[id_trip]["phase"])

func start(location_id: String,members: Array[String],requested_loot: Array[String] = [],duration: int = -1) -> String:
	if not _locations.has(location_id) or _location_locks.has(location_id) or members.is_empty() or members.size() > MAX_GROUP: return ""
	var loc: Location = _locations[location_id]
	if not loc.discovered or not loc.reachable: return ""
	var seen: Dictionary = {}
	for id in members:
		var s: State = _states.get(id) as State
		if s == null or not s.is_alive() or not trip_of(id).is_empty() or seen.has(id): return ""
		seen[id] = true
	_serial += 1
	var id_trip: String = "trip_%d" % _serial
	var sorted: Array[String] = members.duplicate()
	sorted.sort()
	var travel := duration if duration > 0 else loc.travel_minutes
	_trips[id_trip] = {"id":id_trip,"location":location_id,"members":sorted,"phase":"outbound",
		"remaining":travel,"leg_minutes":travel,"cargo":{},"requested":requested_loot.duplicate(),"started":current_minute,"missing_since":-1}
	var tracked := true
	for actor in sorted:
		if not personal.has(actor): tracked = false
	if tracked:
		_trips[id_trip]["owners"] = {}
		for actor in sorted: _trips[id_trip]["owners"][actor] = {}
	_location_locks[location_id] = id_trip
	for id in sorted: _membership[id] = id_trip
	_record(id_trip,"departed")
	return id_trip

func living_members(id: String) -> Array[String]:
	var result: Array[String] = []
	if not _trips.has(id): return result
	for actor in _trips[id]["members"]:
		var s: State = _states.get(actor) as State
		if s != null and s.is_alive(): result.append(actor)
	return result

func step(minute: int) -> bool:
	if minute != current_minute+1: return false
	current_minute = minute
	var ids: Array = _trips.keys()
	ids.sort()
	for id in ids:
		var t: Dictionary = _trips[id]
		if t["phase"] in ["returned","lost"]: continue
		_prune_dead_cargo(t)
		if living_members(id).is_empty():
			_close(t,"lost")
			continue
		if t["phase"] not in ["outbound","returning"]: continue
		t["remaining"] = maxi(0,int(t["remaining"])-1)
		if int(t["remaining"]) > 0: continue
		var loc: Location = _locations[t["location"]]
		if t["phase"] == "outbound":
			if not loc.reachable:
				t["phase"] = "returning"
				t["remaining"] = int(t.get("leg_minutes",loc.travel_minutes))
				_record(id,"route_blocked")
			else:
				t["phase"] = "awaiting_entry"
				_record(id,"site_ready")
		else:
			t["phase"] = "awaiting_return"
			_record(id,"at_home_boundary")
	return true

func confirm_entry(id: String) -> bool:
	# Adapter confirms the scene exists and living members reached entry marker.
	if not _trips.has(id) or _trips[id]["phase"] != "awaiting_entry" or living_members(id).is_empty(): return false
	var t: Dictionary = _trips[id]
	t["phase"] = "on_site"
	_locations[t["location"]].explored = true
	_record(id,"entered_site")
	return true

func search_container(id: String,actor: String,container: String) -> bool:
	if not _can_interact(id,actor): return false
	var loc: Location = _locations[_trips[id]["location"]]
	return loc.site.search(container)

func cargo_size(id: String) -> int:
	if not _trips.has(id): return 0
	var total: int = 0
	for quantity in _trips[id]["cargo"].values(): total += int(quantity)
	return total

func cargo_capacity_grams(id: String) -> int:
	var total := 0
	for actor in living_members(id):
		var pack = personal.get(actor)
		total += pack.free_weight() if pack != null else 10000
	return total

func cargo_weight(id: String) -> int:
	return Catalog.weight(_trips.get(id,{}).get("cargo",{}))

func owned_cargo(id: String,actor: String) -> Dictionary:
	var t: Dictionary = _trips.get(id,{})
	if t.has("owners"): return t["owners"].get(actor,{}).duplicate()
	return t.get("cargo",{}).duplicate()

func _cargo_for(t: Dictionary,actor: String) -> Dictionary:
	if t.has("owners"): return t["owners"].get(actor,{})
	return t["cargo"]

func _sync_cargo(t: Dictionary) -> void:
	if not t.has("owners"): return
	var total := {}
	for actor in t["owners"]:
		for item in t["owners"][actor]:
			total[item] = int(total.get(item,0))+int(t["owners"][actor][item])
	t["cargo"] = total

func _prune_dead_cargo(t: Dictionary) -> void:
	if not t.has("owners"): return
	var living := living_members(t["id"])
	for actor in t["owners"]:
		if actor not in living and not t["owners"][actor].is_empty():
			t["owners"][actor] = {}
			_record(t["id"],"carrier_lost")
	_sync_cargo(t)

func _units(items: Dictionary) -> int:
	var total := 0
	for count in items.values(): total += int(count)
	return total

func _owner_fits(actor: String,items: Dictionary) -> bool:
	var pack = personal.get(actor)
	return pack != null and _units(items) <= CAPACITY_PER_LIVING_MEMBER and Catalog.weight(items) <= pack.free_weight()

func can_collect(id: String,actor: String,item: String,quantity: int) -> bool:
	if not _can_interact(id,actor) or not Catalog.valid(item) or quantity <= 0 or quantity > Stock.MAX_AMOUNT: return false
	var t: Dictionary = _trips[id]
	if t.has("owners"):
		var next := owned_cargo(id,actor)
		next[item] = int(next.get(item,0))+quantity
		return _owner_fits(actor,next)
	return cargo_size(id)+quantity <= living_members(id).size()*CAPACITY_PER_LIVING_MEMBER and cargo_weight(id)+int(Catalog.WEIGHTS[item])*quantity <= cargo_capacity_grams(id)

func collect(id: String,actor: String,container: String,item: String,quantity: int) -> bool:
	# Called only by the validated scene executor at the actual container.
	if not can_collect(id,actor,item,quantity): return false
	var t: Dictionary = _trips[id]
	var loc: Location = _locations[t["location"]]
	if not loc.site.take(container,item,quantity): return false
	var owned := _cargo_for(t,actor)
	owned[item] = int(owned.get(item,0))+quantity
	_sync_cargo(t)
	_record(id,"loot_collected")
	return true

func deposit(id: String,actor: String,container: String,item: String,quantity: int) -> bool:
	if not _can_interact(id,actor) or quantity <= 0: return false
	var t: Dictionary = _trips[id]
	var owned := _cargo_for(t,actor)
	var available: int = int(owned.get(item,0))
	if available < quantity: return false
	var loc: Location = _locations[t["location"]]
	if not loc.site.deposit(container,item,quantity): return false
	if available == quantity: owned.erase(item)
	else: owned[item] = available-quantity
	_sync_cargo(t)
	_record(id,"loot_left")
	return true

func trade_cargo(id: String,actor: String,cost: Dictionary,output: Dictionary) -> bool:
	if not _can_interact(id,actor): return false
	var t: Dictionary = _trips[id]
	var owned := _cargo_for(t,actor)
	var validator := Stock.new()
	if not validator.transact({},owned) or not validator.transact(cost,output): return false
	var next := validator.snapshot()
	if t.has("owners"):
		if not _owner_fits(actor,next): return false
		t["owners"][actor] = next
	else:
		if _units(next) > living_members(id).size()*CAPACITY_PER_LIVING_MEMBER or Catalog.weight(next) > cargo_capacity_grams(id): return false
		t["cargo"] = next
	_sync_cargo(t)
	return true

func reserved_weight(actor: String) -> int:
	var id := trip_of(actor)
	if id.is_empty() or not _trips[id].has("owners"): return 0
	return Catalog.weight(owned_cargo(id,actor))

func _can_interact(id: String,actor: String) -> bool:
	return _trips.has(id) and _trips[id]["phase"] == "on_site" and actor in living_members(id)

func recall(id: String) -> bool:
	if not _trips.has(id): return false
	var t: Dictionary = _trips[id]
	var loc: Location = _locations[t["location"]]
	var duration := int(t.get("leg_minutes",loc.travel_minutes))
	match t["phase"]:
		"outbound": t["remaining"] = maxi(1,duration-int(t["remaining"]))
		"awaiting_entry": t["remaining"] = duration
		_: return false
	t["phase"] = "returning"
	_record(id,"recalled")
	return true

func leave_site(id: String,duration: int = -1) -> bool:
	# Scene confirms all living members at the exit; no teleportation out of danger.
	if not _trips.has(id) or _trips[id]["phase"] != "on_site" or living_members(id).is_empty(): return false
	var t: Dictionary = _trips[id]
	var loc: Location = _locations[t["location"]]
	t["phase"] = "returning"
	t["remaining"] = duration if duration > 0 else loc.travel_minutes
	t["leg_minutes"] = t["remaining"]
	_record(id,"left_site")
	return true

func mark_missing(id: String) -> bool:
	# Explicit world event only; no automatic disappearance roll.
	if not _trips.has(id) or _trips[id]["phase"] not in ["outbound","returning"] or living_members(id).is_empty(): return false
	_trips[id]["phase"] = "missing"
	_trips[id]["missing_since"] = current_minute
	_record(id,"overdue")
	return true

func recover_missing(id: String) -> bool:
	if not _trips.has(id) or _trips[id]["phase"] != "missing" or living_members(id).is_empty(): return false
	var t: Dictionary = _trips[id]
	t["phase"] = "returning"
	t["remaining"] = _locations[t["location"]].travel_minutes
	t["leg_minutes"] = t["remaining"]
	_record(id,"contact_restored")
	return true

func confirm_return(id: String,stock: Stock) -> bool:
	if stock == null or not _trips.has(id) or _trips[id]["phase"] != "awaiting_return": return false
	var t: Dictionary = _trips[id]
	if living_members(id).is_empty():
		_close(t,"lost")
		return false
	_prune_dead_cargo(t)
	if not stock.transact({},t["cargo"]): return false
	t["cargo"] = {}
	if t.has("owners"):
		for actor in t["owners"]: t["owners"][actor] = {}
	_close(t,"returned")
	return true

func _close(t: Dictionary,phase: String) -> void:
	t["phase"] = phase
	t["remaining"] = 0
	_location_locks.erase(t["location"])
	for id in t["members"]: _membership.erase(id)
	_record(t["id"],phase)

func _record(id: String,kind: String) -> void:
	_events.append({"trip_id":id,"kind":kind,"minute":current_minute})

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
	return {"minute":current_minute,"serial":_serial,"locations":locations,"trips":_trips.duplicate(true),
		"membership":_membership.duplicate(),"location_locks":_location_locks.duplicate(),"events":_events.duplicate(true)}
