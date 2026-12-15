extends RefCounted
## Data-only checkpoint for the integration session. Never store executable objects.
const Offer = preload("res://scripts/characters/ai/action_offer.gd")
const Condition = preload("res://scripts/characters/health/health_condition.gd")
const Obj = preload("res://scripts/interaction/world_object.gd")
const Book = preload("res://scripts/characters/memory/memory_book.gd")
const Stock = preload("res://scripts/inventory/stockpile.gd")
const Location = preload("res://scripts/world/location_state.gd")
const Infected = preload("res://scripts/zombies/infected_state.gd")
const WeatherModel = preload("res://scripts/world/weather/weather_simulation.gd")
const CONTEXT_FIELDS := ["ambient_temperature","clothing_insulation","light_level","inside_shelter","other_survivors_in_shelter","perceived_threat","activity"]
const STATE_FIELDS := ["survivor_id","n17_minutes","health","satiety","hydration","energy","body_temperature","fear","morale","pain","traits","chronic_conditions","recovery_credit","intro_applied","grief_penalty"]
const OFFER_FIELDS := ["id","kind","target_id","slot_id","subject_id","reachable","enabled","autonomous","assigned","travel_minutes","duration_minutes","risk","skill_id","skill_level","interest","activity"]
const OBJECT_FIELDS := ["id","kind","room_id","integrity","switched_on","opened","barricaded","electric","slots"]
const Rules = preload("res://scripts/core/campaign_rules.gd")
const WEATHER_FIELDS := ["current_minute","front","front_until","temperature","cloud","snowfall","wind","wind_heading","snow_depth_cm","daylight","sun_elevation","visibility_factor","_offset","_target_heading","_temperature_bias"]
const DIRECTOR_FIELDS := ["current_minute","_serial","_pending","_last","_flags","_history"]
const TRIP_FIELDS := ["current_minute","_serial","_trips","_membership","_location_locks","_events"]
const LOCATION_FIELDS := ["id","title","category","discovered","explored","reachable","travel_minutes","search_minutes","risk","scene_path"]
const COMBAT_FIELDS := ["current_minute","_serial","_observations","_contacts","_away","_equipment","_last_defense"]
const ZOMBIE_FIELDS := ["id","health","temperature","mode","target_id","last_known_point","memory_until","next_attack_minute"]
const SHELTER_FIELDS := ["outside_temperature","daylight","wind","visibility_factor","grid_power","powered","_rooms","_burn"]
const SESSION_FIELDS := ["positions","destinations","pending_departure","_waiting_at_exit","pending_exits","journal"]
const AGENT_FIELDS := ["enabled","autonomous","replace","last_reason","last_tick","retry"]

static func _copy(value: Variant) -> Variant:
	if value is Dictionary or value is Array: return value.duplicate(true)
	return value

static func _get_fields(object: Object,keys: Array) -> Dictionary:
	var result: Dictionary = {}
	for key in keys: result[key] = _copy(object.get(key))
	return result

static func _same_type(value: Variant,example: Variant) -> bool:
	if typeof(value) != typeof(example): return false
	if value is float: return is_finite(value)
	if value is Vector2: return value.is_finite()
	if value is Vector3: return value.is_finite()
	return true

static func _put_fields(object: Object,data: Variant,keys: Array) -> bool:
	if not data is Dictionary: return false
	for key in keys:
		if not data.has(key) or not _same_type(data[key],object.get(key)): return false
		var previous = object.get(key)
		if previous is Array and previous.is_typed():
			for item in data[key]:
				if typeof(item) != previous.get_typed_builtin(): return false
	for key in keys:
		var previous = object.get(key)
		if previous is Array and previous.is_typed(): previous.assign(data[key])
		else: object.set(key,_copy(data[key]))
	return true

static func _dicts(data: Variant,keys: Array) -> bool:
	if not data is Dictionary: return false
	for key in keys:
		if not data.get(key) is Dictionary: return false
	return true

static func _strings(value: Variant) -> bool:
	if not value is Array: return false
	for item in value:
		if not item is String: return false
	return true

static func _stock(stock: Stock) -> Dictionary:
	return {"items":stock.snapshot(),"revision":stock.revision}

static func _load_stock(stock: Stock,data: Variant) -> bool:
	if not _dicts(data,["items"]) or typeof(data.get("revision")) != TYPE_INT or data["revision"] < 0: return false
	if not stock._valid_quantities(data["items"]): return false
	stock._items = data["items"].duplicate()
	stock.revision = data["revision"]
	return true

static func _shelter(h) -> Dictionary:
	var data := _get_fields(h,SHELTER_FIELDS)
	data["stock"] = _stock(h.stock)
	data["power_state"] = h.power_state.duplicate()
	var objects: Dictionary = {}
	for id in h.object_ids(): objects[id] = h.get_object(id).snapshot()
	data["objects"] = objects
	return data

static func _load_shelter(h,data: Variant) -> bool:
	if not _dicts(data,["stock","objects","_rooms","_burn"]): return false
	if not _put_fields(h,data,SHELTER_FIELDS) or not _load_stock(h.stock,data["stock"]): return false
	for id in h._rooms:
		if not id is String or not h._rooms[id] is Dictionary: return false
		for field in ["temperature","insulation","daylight_access","light"]:
			if not h._rooms[id].get(field) is float or not is_finite(h._rooms[id][field]): return false
	h._objects.clear()
	for id in data["objects"]:
		var o := Obj.new()
		if not _put_fields(o,data["objects"][id],OBJECT_FIELDS) or o.id != id or not h.add_object(o): return false
	for id in h._burn:
		if not h._objects.has(id) or typeof(h._burn[id]) != TYPE_INT or h._burn[id] < 0: return false
	return h.restore_power(data.get("power_state",{}))

static func _combat(c) -> Dictionary:
	var data := _get_fields(c,COMBAT_FIELDS)
	data["rng_state"] = c._rng.state
	data["survivors"] = c._survivors.keys()
	var enemies: Dictionary = {}
	for id in c._infected: enemies[id] = c._infected[id].snapshot()
	data["infected"] = enemies
	return data

static func _load_combat(c,data: Variant,states: Dictionary,minute: int) -> bool:
	if not _dicts(data,["infected"]) or not _strings(data.get("survivors")) or typeof(data.get("rng_state")) != TYPE_INT: return false
	if not _put_fields(c,data,COMBAT_FIELDS) or c.current_minute != minute: return false
	c._survivors.clear()
	c._infected.clear()
	for id in data["survivors"]:
		if not states.has(id) or not c._equipment.has(id): return false
		c._survivors[id] = states[id]
	for id in data["infected"]:
		var z := Infected.new()
		if not _put_fields(z,data["infected"][id],ZOMBIE_FIELDS) or z.id != id or z.health < 0 or z.health > 100: return false
		var entry: Dictionary = data["infected"][id]
		var position = entry.get("position",Vector2.ZERO)
		var facing = entry.get("facing",Vector2.RIGHT)
		if not position is Vector2 or not position.is_finite() or not facing is Vector2 or not facing.is_finite() or not is_equal_approx(facing.length(),1.0): return false
		z.position = position
		z.facing = facing
		if not c.register_infected(z): return false
	c._rng.state = data["rng_state"]
	return true

static func _location(loc) -> Dictionary:
	var data := _get_fields(loc,LOCATION_FIELDS)
	data["supplies"] = _stock(loc.supplies)
	data["environment"] = _shelter(loc.site.environment)
	data["combat"] = _combat(loc.site.combat)
	var containers: Dictionary = {}
	for id in loc.site._containers:
		var c: Dictionary = loc.site._containers[id]
		containers[id] = {"room":c["room"],"point":c["point"],"searched":c["searched"],"stock":_stock(c["stock"])}
	data["containers"] = containers
	return data

static func _load_location(data: Variant,states: Dictionary,minute: int):
	if not _dicts(data,["supplies","environment","combat","containers"]): return null
	var loc := Location.new()
	if not _put_fields(loc,data,LOCATION_FIELDS) or not loc.valid(): return null
	if not _load_stock(loc.supplies,data["supplies"]) or not _load_shelter(loc.site.environment,data["environment"]) or not _load_combat(loc.site.combat,data["combat"],states,minute): return null
	for id in data["containers"]:
		var c = data["containers"][id]
		if not id is String or id.is_empty() or not _dicts(c,["stock"]) or not c.get("room") is String or not c.get("point") is String or not c.get("searched") is bool: return null
		if not c["room"].is_empty() and loc.site.environment.room(c["room"]).is_empty(): return null
		var stock := Stock.new()
		if not _load_stock(stock,c["stock"]): return null
		loc.site._containers[id] = {"room":c["room"],"point":c["point"],"searched":c["searched"],"stock":stock}
	return loc

static func _ai(ai) -> Dictionary:
	var agents: Dictionary = {}
	for id in ai._agents:
		var a: Dictionary = ai._agents[id]
		var data: Dictionary = {}
		for key in AGENT_FIELDS: data[key] = _copy(a[key])
		data["queue"] = a["queue"].snapshot()
		var offers: Dictionary = {}
		for key in a["offers"]:
			offers[key] = _get_fields(a["offers"][key],OFFER_FIELDS)
			offers[key]["duty_bonus"] = a["offers"][key].duty_bonus
		data["offers"] = offers
		var active: Dictionary = a["active"].duplicate()
		if not active.is_empty():
			var bonus: float = active["offer"].duty_bonus
			active["offer"] = _get_fields(active["offer"],OFFER_FIELDS)
			active["offer"]["duty_bonus"] = bonus
		data["active"] = active
		agents[id] = data
	return {"minute":ai.current_minute,"serial":ai._serial,"agents":agents,"reservations":ai.reservations.snapshot()}

static func _offer(data: Variant):
	var o := Offer.new()
	if not _put_fields(o,data,OFFER_FIELDS) or not o.valid(): return null
	o.duty_bonus = clampf(float(data.get("duty_bonus",0.0)),0.0,48.0)
	return o

static func _load_ai(ai,data: Variant,minute: int) -> bool:
	if not _dicts(data,["agents","reservations"]) or data.get("minute") != minute or typeof(data.get("serial")) != TYPE_INT or data["serial"] < 0: return false
	if data["agents"].size() != ai._agents.size(): return false
	ai.current_minute = minute
	ai._serial = data["serial"]
	var reservations: Dictionary = {}
	var tokens: Dictionary = {}
	for id in ai._agents:
		var d = data["agents"].get(id)
		if not _dicts(d,["active","offers","retry"]) or not _strings(d.get("queue")): return false
		var a: Dictionary = ai._agents[id]
		for key in AGENT_FIELDS:
			if not d.has(key) or not _same_type(d[key],a[key]): return false
			a[key] = _copy(d[key])
		if a["last_tick"]>minute or a["last_tick"]< -1:return false
		for key in a["retry"]:
			if not key is String or typeof(a["retry"][key])!=TYPE_INT or a["retry"][key]<0:return false
		for order in d["queue"]:
			if order.is_empty():return false
		a["queue"]._orders.assign(d["queue"])
		a["offers"] = {}
		for key in d["offers"]:
			var o = _offer(d["offers"][key])
			if o == null or o.id != key: return false
			a["offers"][key] = o
		var active: Dictionary = d["active"].duplicate(true)
		if not active.is_empty():
			var o = _offer(active.get("offer"))
			if o == null or not active.get("token") is String or active["token"].is_empty() or tokens.has(active["token"]): return false
			if active.get("phase") not in ["travel","work","result"] or typeof(active.get("remaining")) != TYPE_INT or active["remaining"] < 0 or typeof(active.get("phase_minute")) != TYPE_INT or active["phase_minute"] > minute or not active.get("player") is bool: return false
			var token: String=active["token"]
			if not token.begins_with(str(id)+":"):return false
			var serial_text:=token.trim_prefix(str(id)+":")
			if not serial_text.is_valid_int() or int(serial_text)<=0 or int(serial_text)>ai._serial:return false
			if not a["enabled"] or active["remaining"]>o.duration_minutes:return false
			if active["phase"]=="result" and active["remaining"]!=0:return false
			if active["phase"]!="result" and active["remaining"]<=0:return false
			tokens[token] = true
			if not o.slot_id.is_empty():
				if reservations.has(o.slot_id): return false
				reservations[o.slot_id] = active["token"]
			active["offer"] = o
		a["active"] = active
	if reservations != data["reservations"]: return false
	ai.reservations._owners = reservations
	return true

static func _personal(s) -> Dictionary:
	var result := {}
	for id in s.inventories: result[id] = s.inventories[id].snapshot()
	return result

static func capture(s) -> Dictionary:
	var states: Dictionary = {}
	var contexts: Dictionary = {}
	for id in s.group._states:
		states[id] = s.group.get_state(id).snapshot()
		contexts[id] = _get_fields(s.group._contexts[id],CONTEXT_FIELDS)
	var weather := _get_fields(s.weather.weather,WEATHER_FIELDS)
	weather["rng_state"] = s.weather.weather._rng.state
	var director := _get_fields(s.world.director,DIRECTOR_FIELDS)
	director["rng_state"] = s.world.director._rng.state
	var trips := _get_fields(s.world.expeditions,TRIP_FIELDS)
	var locations: Dictionary = {}
	for id in s.world.expeditions.location_ids(): locations[id] = _location(s.world.expeditions.location(id))
	return {"city_version":1,"clock":{"minute":s.clock.elapsed_minutes,"speed":s.clock.speed,"paused":s.clock.tactical_paused,"fraction":s.clock._fraction,"rate":s.clock.minutes_per_real_second},
		"survivors":states,"contexts":contexts,"home":_shelter(s.home.shelter),"home_locations":s.home.actions._locations.duplicate(),
		"home_access":s.home.actions._access.duplicate(true),"home_away":s.home.away_actors.duplicate(),"social":s.group.social.snapshot(),
		"ai":_ai(s.group.ai),"weather":weather,"director":director,"trips":trips,"locations":locations,
		"world_away":s.world._away.duplicate(true),"world_noise":s.world._noise,"eligible":s.world._eligible.duplicate(),
		"site_positions":s.world.site_actions._positions.duplicate(true),"site_known":s.world.site_actions._known.duplicate(true),
		"session":_get_fields(s,SESSION_FIELDS),"onboarding":s.onboarding.snapshot(),"personal_inventory":_personal(s),"construction":s.construction.snapshot(),"external":s.external.snapshot(),"factions":s.factions.snapshot(),"agency":s.agency.snapshot(),"council":s.council.snapshot(),"interactions":s.interactions.snapshot(),"defense":s.defense.snapshot(),"home_combat":_combat(s.defense.site.site.combat),"policy":{"duties":s.home.actions.duties.snapshot(),"combat_modes":s.group.ai.combat_modes.duplicate(),"critical_enabled":s.critical.enabled,"critical_previous":s.critical.previous.duplicate(true),"life_log":s.life_log.duplicate(true),"encounters":s.encounters.contacts.duplicate(true),"reserve_alerts":s.reserve_alerts.duplicate(true)}}

static func restore(s,data: Variant) -> bool:
	if data is Dictionary and data.has("city_version") and (typeof(data["city_version"]) != TYPE_INT or data["city_version"] != 1): return false
	if not _dicts(data,["clock","survivors","contexts","home","home_locations","home_access","home_away","social","ai","weather","director","trips","locations","world_away","site_positions","site_known","session"]): return false
	var time: Dictionary = data["clock"]
	if typeof(time.get("minute")) != TYPE_INT or time["minute"] < 0 or time["minute"] > Rules.DURATION_MINUTES or time.get("speed") not in [1,2,4] or not time.get("paused") is bool: return false
	if not time.get("fraction") is float or not is_finite(time["fraction"]) or time["fraction"] < 0.0 or time["fraction"] >= 1.0 or not time.get("rate") is float or not is_finite(time["rate"]) or time["rate"] <= 0.0: return false
	var minute: int = time["minute"]
	var states: Dictionary = s.group._states
	if data["survivors"].size() != states.size() or data["contexts"].size() != states.size(): return false
	for id in states:
		var state = states[id]
		var d = data["survivors"].get(id)
		if d is Dictionary:
			d = d.duplicate(true)
			if not d.has("hydration"): d["hydration"] = 85.0
			if not d.has("n17_minutes"): d["n17_minutes"] = -1
		if not _dicts(d,["conditions"]) or not _put_fields(state,d,STATE_FIELDS) or state.survivor_id != id or state.n17_minutes < -1 or state.n17_minutes > minute: return false
		for key in ["health","satiety","hydration","energy","fear","morale","pain"]:
			if state.get(key) < 0.0 or state.get(key) > 100.0: return false
		state.conditions.clear()
		for key in d["conditions"]:
			var condition := Condition.new()
			if not _put_fields(condition,d["conditions"][key],["id","kind","pain","damage_per_hour","recovery_hours_remaining","treated"]) or condition.id != key: return false
			state.conditions[key] = condition
		if not _put_fields(s.group._contexts[id],data["contexts"].get(id),CONTEXT_FIELDS): return false
	if not _load_shelter(s.home.shelter,data["home"]): return false
	for id in states:
		var room = data["home_locations"].get(id)
		if not room is String or not s.home.actions.set_location(id,room): return false
		if not data["home_access"].get(id,{}) is Dictionary or not s.home.actions.set_access(id,data["home_access"].get(id,{})): return false
	s.home.away_actors = data["home_away"].duplicate()
	var social: Dictionary = data["social"]
	if social.get("current_minute") != minute or not _dicts(social,["memories","event_signatures"]): return false
	s.group.social.current_minute = minute
	s.group.social._books.clear()
	for id in social["memories"]:
		if not social["memories"][id] is Array: return false
		var book := Book.new()
		for memory in social["memories"][id]:
			if not memory is Dictionary: return false
			for key in ["event_id","subject_id","kind","actor_id","target_id"]:
				if not memory.get(key) is String: return false
			for key in ["trust","affinity","attachment","days","floor","grief","morale_delta"]:
				if not memory.has(key) or not (memory[key] is int or memory[key] is float) or not is_finite(float(memory[key])): return false
			if typeof(memory.get("learned_minute")) != TYPE_INT or typeof(memory.get("occurred_minute")) != TYPE_INT or not book.record(memory): return false
		s.group.social._books[id] = book
	for id in states:
		if not s.group.social._books.has(id): return false
	s.group.social._signatures = social["event_signatures"].duplicate(true)
	if not _load_ai(s.group.ai,data["ai"],minute): return false
	if not _put_fields(s.weather.weather,data["weather"],WEATHER_FIELDS) or s.weather.weather.current_minute != minute or typeof(data["weather"].get("rng_state")) != TYPE_INT or not WeatherModel.FRONTS.has(s.weather.weather.front): return false
	s.weather.weather._rng.state = data["weather"]["rng_state"]
	if not _put_fields(s.world.director,data["director"],DIRECTOR_FIELDS) or s.world.director.current_minute != minute or typeof(data["director"].get("rng_state")) != TYPE_INT: return false
	s.world.director._rng.state = data["director"]["rng_state"]
	var trips = s.world.expeditions
	if not _put_fields(trips,data["trips"],TRIP_FIELDS) or trips.current_minute != minute: return false
	trips._locations.clear()
	for id in data["locations"]:
		var loc = _load_location(data["locations"][id],states,minute)
		if loc == null or loc.id != id or not trips.add_location(loc): return false
	for id in trips._trips:
		var t = trips._trips[id]
		if not _dicts(t,["cargo"]) or t.get("id") != id or not trips._locations.has(t.get("location")) or not _strings(t.get("members")): return false
		if t.get("phase") not in ["outbound","awaiting_entry","on_site","returning","awaiting_return","returned","missing","lost"] or typeof(t.get("remaining")) != TYPE_INT or t["remaining"] < 0: return false
		if t.has("leg_minutes") and (typeof(t["leg_minutes"]) != TYPE_INT or t["leg_minutes"] <= 0 or t["remaining"] > t["leg_minutes"]): return false
		var cargo_validator := Stock.new()
		if not cargo_validator._valid_quantities(t["cargo"]): return false
		if t.has("owners"):
			if not t["owners"] is Dictionary or t["owners"].size() != t["members"].size(): return false
			var total := {}
			for actor in t["owners"]:
				if actor not in t["members"] or not t["owners"][actor] is Dictionary or not cargo_validator._valid_quantities(t["owners"][actor]): return false
				var units := 0
				for item in t["owners"][actor]:
					units += int(t["owners"][actor][item])
					total[item] = int(total.get(item,0))+int(t["owners"][actor][item])
				if units > trips.CAPACITY_PER_LIVING_MEMBER: return false
			if total != t["cargo"]: return false
		for actor in t["members"]:
			if not states.has(actor): return false
	for id in trips._membership:
		var trip_id = trips._membership[id]
		if not states.has(id) or not trips._trips.has(trip_id) or id not in trips._trips[trip_id]["members"] or trips._trips[trip_id]["phase"] in ["returned","lost"]: return false
	for loc in trips._location_locks:
		var trip_id = trips._location_locks[loc]
		if not trips._trips.has(trip_id) or trips._trips[trip_id]["location"] != loc or trips._trips[trip_id]["phase"] in ["returned","lost"]: return false
	for id in data["world_away"]:
		var status = data["world_away"][id]
		if not states.has(id) or not status is Dictionary or status.get("trip") != trips.trip_of(id) or not status.get("enabled") is bool or not status.get("autonomous") is bool: return false
	for id in data["home_away"]:
		if not data["world_away"].has(id): return false
	for id in data["world_away"]:
		if not data["home_away"].has(id): return false
	for id in data["site_positions"]:
		var position = data["site_positions"][id]
		if not states.has(id) or trips.phase_of(id) != "on_site" or not position is Dictionary or not position.get("room") is String or not position.get("point") is String: return false
	for id in data["site_known"]:
		if not states.has(id) or not data["site_known"][id] is Dictionary: return false
	s.world._away = data["world_away"].duplicate(true)
	if not data.get("world_noise") is float or not is_finite(data["world_noise"]) or not _strings(data.get("eligible")): return false
	s.world._noise = data["world_noise"]
	s.world._eligible.assign(data["eligible"])
	s.world.site_actions._positions = data["site_positions"].duplicate(true)
	s.world.site_actions._known = data["site_known"].duplicate(true)
	s.world.site_actions._routes.clear()
	for id in states:
		if trips.phase_of(id) == "on_site":
			s.world.site_actions.set_routes(id,s._routes("site"))
	if not _put_fields(s,data["session"],SESSION_FIELDS): return false
	for id in states:
		if not s.positions.get(id) is Vector2 or not s.positions[id].is_finite(): return false
	for id in s.destinations:
		var d = s.destinations[id]
		var active: Dictionary = s.group.ai.snapshot(id).get("active",{})
		if not states.has(id) or not d is Dictionary or not d.get("point") is Vector2 or not d["point"].is_finite() or d.get("token") != active.get("token") or active.get("phase") != "travel" or not d.get("target") is String or d["target"]!=active.get("target_id"): return false
	if not data.get("policy",{}) is Dictionary: return false
	var policy: Dictionary = data.get("policy",{})
	if not policy.is_empty():
		if not _dicts(policy,["duties","combat_modes","critical_previous","life_log"]) or not policy.get("critical_enabled") is bool or not policy.get("encounters",{}) is Dictionary or not policy.get("reserve_alerts",{}) is Dictionary: return false
		if not s.home.actions.duties.restore(policy["duties"]): return false
		for id in policy["combat_modes"]:
			if not s.group.ai.set_combat_mode(id,policy["combat_modes"][id]): return false
		s.critical.enabled = policy["critical_enabled"]
		s.critical.previous = policy["critical_previous"].duplicate(true)
		s.life_log = policy["life_log"].duplicate(true)
		s.encounters.contacts = policy.get("encounters",{}).duplicate(true)
		s.reserve_alerts = policy.get("reserve_alerts",{}).duplicate(true)
	if data.has("personal_inventory"):
		var packs = data["personal_inventory"]
		if not packs is Dictionary or packs.size() != states.size(): return false
		for id in states:
			if not packs.has(id) or not s.inventories[id].restore(packs[id]): return false
			if not is_equal_approx(s.group._contexts[id].clothing_insulation,s.inventories[id].insulation()): return false
	# Rebind the single inventory authority after restoring all packs and sites.
	for location_id in trips.location_ids():
		var combat = trips.location(location_id).site.combat
		combat.infection_enabled = true
		for actor in combat._survivors:
			if not combat.bind_inventory(actor,s.inventories[actor]): return false
	for trip_id in trips._trips:
		var trip: Dictionary = trips._trips[trip_id]
		if not trip.has("owners"): continue
		for actor in trip["owners"]:
			if not trips._owner_fits(actor,trip["owners"][actor]): return false
	if not s.construction.restore(data.get("construction",{}),s.home.shelter): return false
	if not s.pending_departure.is_empty():
		var gathering=s.pending_departure.get("members")
		if not _strings(gathering) or gathering.is_empty() or gathering.size()>4 or not trips._locations.has(s.pending_departure.get("location")):return false
		var seen: Dictionary={}
		for actor in gathering:
			if not states.has(actor) or seen.has(actor) or not trips.trip_of(actor).is_empty():return false
			seen[actor]=true
	for actor in s._waiting_at_exit:
		if actor not in s.pending_departure.get("members",[]) or not s._waiting_at_exit[actor] is bool or s.group.ai.enabled(actor):return false
	for trip in s.pending_exits:
		if not trips._trips.has(trip) or trips._trips[trip]["phase"]!="on_site" or s.pending_exits[trip]!=true:return false
	if s.home.shelter.get_object("defense_window") == null:
		var opening := Obj.new()
		opening.id = "defense_window"
		opening.kind = "window"
		opening.room_id = "room"
		if not s.home.shelter.add_object(opening): return false
	var home_combat = s.defense.site.site.combat
	if data.has("defense") or data.has("home_combat"):
		if not data.has("defense") or not data.has("home_combat") or not _load_combat(home_combat,data["home_combat"],states,minute) or not s.defense.restore(data["defense"]): return false
	else:
		home_combat.current_minute = minute
	for actor in states:
		if not home_combat.bind_inventory(actor,s.inventories[actor]): return false
	if data.has("factions") and not s.factions.restore(data["factions"],minute): return false
	if data.has("external"):
		if not s.external.restore(data["external"],minute,s.profiles,trips): return false
	else:
		if s.profiles.size() != 4: return false
		s.external.current_minute = minute
	if not s.agency.restore(data.get("agency",{}),states.keys()): return false
	if data.has("council") and not s.council.restore(data["council"],minute,states.keys()): return false
	if not s.council.leader.is_empty() and not states[s.council.leader].is_alive(): return false
	if not s.interactions.restore(data.get("interactions",{"last":{},"deaths":{},"serial":0}),minute,states.keys()): return false
	if not s.onboarding.restore(data.get("onboarding",{"enabled":false,"done":{}})): return false
	s.clock.elapsed_minutes = minute
	s.clock.speed = time["speed"]
	s.clock.tactical_paused = time["paused"]
	s.clock._fraction = time["fraction"]
	s.clock.minutes_per_real_second = time["rate"]
	return true
