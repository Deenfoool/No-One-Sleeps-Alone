extends Node
## Deterministic integration sandbox. Separate from final campaign and Blender geometry.
const Snapshot = preload("res://scripts/saving/session_snapshot.gd")
const Rules = preload("res://scripts/core/campaign_rules.gd")
const Onboarding = preload("res://scripts/core/onboarding.gd")
const Personal = preload("res://scripts/inventory/personal_inventory.gd")
const Building = preload("res://scripts/construction/construction_state.gd")
const BuildCatalog = preload("res://scripts/construction/build_catalog.gd")
const InventoryCatalog = preload("res://scripts/inventory/item_catalog.gd")
const InventoryStock = preload("res://scripts/inventory/stockpile.gd")
const Clock = preload("res://scripts/core/game_clock.gd")
const Group = preload("res://scripts/core/survivor_simulation.gd")
const Home = preload("res://scripts/core/shelter_runtime.gd")
const Weather = preload("res://scripts/core/weather_runtime.gd")
const World = preload("res://scripts/core/world_runtime.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Profile = preload("res://scripts/characters/survivor_profile.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const Obj = preload("res://scripts/interaction/world_object.gd")
const Offer = preload("res://scripts/characters/ai/action_offer.gd")
const Location = preload("res://scripts/world/location_state.gd")
const City = preload("res://scripts/world/city_locations.gd")
const SiteEncounter = preload("res://scripts/zombies/site_encounter.gd")
const Defense = preload("res://scripts/zombies/shelter_defense.gd")
const Interactions = preload("res://scripts/characters/relationships/group_interactions.gd")
const Dialogue = preload("res://scripts/events/dialogue_content.gd")
const GroupDialogue = preload("res://scripts/events/group_dialogue.gd")
const Council = preload("res://scripts/events/group_council.gd")
var council := Council.new()
const Agency = preload("res://scripts/events/group_agency.gd")
var agency := Agency.new()
signal council_resolved(entry: Dictionary)
signal conversation_ready(actor: String,kind: String,contact: String)
signal conversation_outcome(actor: String,speaker: String,message: String,success: bool)
const HOME_OBJECTS := {
	"shelf":["storage","Стеллаж",Vector2(-4,-2)],"stove":["stove","Плита",Vector2(-2,-2)],
	"bench":["workbench","Верстак",Vector2(0,-2)],"heater":["heater","Печь",Vector2(2,-2)],
	"lamp":["lamp","Лампа",Vector2(4,-2)],"bed1":["bed","Кровать 1",Vector2(-4,2)],
	"bed2":["bed","Кровать 2",Vector2(-2,2)],"bed3":["bed","Кровать 3",Vector2(0,2)],
	"bed4":["bed","Кровать 4",Vector2(2,2)],"chair":["chair","Кресло",Vector2(4,2)],
	"med":["medical_cabinet","Медшкаф",Vector2(-4,0)],"radio":["radio","Радио",Vector2(4,0)],
	"defense_window":["window","Окно / пост охраны",Vector2(-5,0.8)]
}
const SITE_OBJECTS := {"shop_shelf":["storage","Прилавок",Vector2(-3,-2)],"shop_box":["storage","Ящик",Vector2(3,-2)]}
const EXIT := Vector2(0,3.8)
var clock := Clock.new()
var group := Group.new()
var home := Home.new()
var weather := Weather.new()
var world := World.new()
var profiles: Array[Dictionary] = []
var seed_value: int = 0
var commands: Array[Dictionary] = []
var _legacy_recording: bool = false
var positions: Dictionary = {}
var destinations: Dictionary = {}
var pending_departure: Dictionary = {}
var _waiting_at_exit: Dictionary = {}
var pending_exits: Dictionary = {}
var journal: Array = []
var initialized: bool = false
var ironman: bool = false
var difficulty: String = Rules.DEFAULT
var campaign_id: String = ""
signal critical_alert(message: String)
var onboarding := Onboarding.new()
var inventories: Dictionary = {}
var construction := Building.new()
var defense := Defense.new()
var interactions := Interactions.new()
const Critical = preload("res://scripts/core/critical_pause.gd")
const Explain = preload("res://scripts/characters/ai/decision_text.gd")
var critical := Critical.new()
var life_log: Dictionary = {}
var reserve_alerts: Dictionary = {}
const Encounters = preload("res://scripts/events/npc_encounters.gd")
const Factions = preload("res://scripts/events/faction_runtime.gd")
const FactionCatalog = preload("res://scripts/events/faction_catalog.gd")
const External = preload("res://scripts/events/external_world.gd")
var encounters := Encounters.new()
var factions := Factions.new()
var external := External.new()

func setup(data: Dictionary) -> bool:
	if initialized or not Rules.valid_id(data.get("difficulty",Rules.DEFAULT)): return false
	difficulty = str(data.get("difficulty",Rules.DEFAULT))
	campaign_id = Rules.campaign_identity(data)
	critical.enabled = bool(data.get("critical_pause_enabled",false))
	onboarding = Onboarding.new(bool(data.get("tutorial_enabled",false)))
	seed_value = data["seed"]
	ironman = bool(data.get("ironman",false))
	profiles.assign(data["profiles"])
	if profiles.size() < 4 or profiles.size() > External.MAX_ROSTER: return false
	if profiles.size() > 4 and not data.has("state"): return false
	for node in [clock,group,home,weather,world]: add_child(node)
	clock.set_process(false)
	group.bind_clock(clock)
	home.bind_group(group)
	weather.bind_group(group,home,seed_value,true,float(Rules.preset(difficulty)["cold"]))
	world.bind_group(group,home,null,seed_value)
	world.site_perception_requested.connect(_site_perception)
	world.site_motion_requested.connect(_site_motion)
	world.site_combat_event.connect(_site_combat_event)
	home.shelter.add_room("room",12.0,0.8,0.5)
	for id in HOME_OBJECTS:
		var obj := Obj.new()
		obj.id = id
		obj.kind = HOME_OBJECTS[id][0]
		obj.room_id = "room"
		obj.switched_on = id in ["heater","lamp"]
		home.shelter.add_object(obj)
	defense.setup(home.shelter,difficulty,seed_value+201)
	defense.warning.connect(_defense_warning)
	factions.news.connect(_log)
	external.setup(seed_value)
	external.news.connect(_log)
	external.promise_resolved.connect(_on_promise_resolved)
	defense.site.site.combat.combat_event.connect(_home_combat_event)
	var stock := Rules.starting_stock(difficulty)
	for id in stock: home.shelter.stock.add(id,int(stock[id]))
	var loc := Location.new()
	loc.id = "preview_shop"
	loc.site.combat._rng.seed = seed_value+2
	loc.site.combat.infection_enabled = true
	loc.title = "Универсам «Тройка»"
	loc.category = "shop"
	loc.travel_minutes = 15
	loc.discovered = true
	loc.site.environment.add_room("room",5.0,0.5,0.5)
	var shelf_stock := Rules.site_stock(difficulty,{"meal":8,"water":6})
	var box_stock := Rules.site_stock(difficulty,{"wood":6,"medicine":3,"dirty_water":3})
	# One finite set of equipment in the existing location, not generated on each visit.
	box_stock["knife"] = 1
	box_stock["insulated_coat"] = 1
	for contents in [shelf_stock,box_stock]:
		for item in contents: loc.supplies.add(item,int(contents[item]))
	loc.add_container("shop_shelf","room","shop_shelf",shelf_stock)
	loc.add_container("shop_box","room","shop_box",box_stock)
	SiteEncounter.populate(loc,difficulty,seed_value+2,true)
	world.expeditions.add_location(loc)
	_add_city_locations()
	group.ai.travel_requested.connect(_travel)
	group.ai.action_finished.connect(_finished)
	group.ai.result_requested.connect(_result)
	group.ai.order_failed.connect(_order_failed)
	group.ai.agency_guard = _agency_guard
	agency.changed.connect(_agency_changed)
	home.actions.radio_checked.connect(func(_actor,_radio): _radio_world_news())
	world.director_event.connect(func(event): _log(str(event["kind"])); world.director.resolve(event["id"],true))
	world.expedition_event.connect(func(event): _log(str(event["trip_id"])+": "+str(event["kind"])))
	group.after_world_tick.connect(_tick)
	group.survivor_updated.connect(_on_survivor_updated)
	for i in range(profiles.size()): _register_profile(profiles[i],i)
	# Queries for group/council offers require the complete roster, not a half-registered group.
	for p in profiles: _refresh(p["id"])
	var ids: Array[String] = []
	for i in range(mini(4,profiles.size())): ids.append(profiles[i]["id"])
	group.social.apply_intro_memories(ids,0)
	initialized = true
	_log("Группа добралась до убежища. Необходимо проверить припасы и подготовиться к холодам.")
	return true

func _register_profile(p: Dictionary,i: int,health: int = 65) -> void:
	var profile := Profile.new()
	profile.id = p["id"]
	profile.positive_traits.assign(p["positive_traits"])
	profile.negative_traits.assign(p["negative_traits"])
	profile.mixed_traits.assign(p["mixed_traits"])
	profile.health_conditions.assign(p["health_conditions"])
	var s := State.new(profile)
	if i < 4: s.apply_intro_state(seed_value+i)
	else:
		s.health = float(health)
		s.satiety = 35.0
		s.hydration = 35.0
		s.energy = 30.0
		s.body_temperature = 35.8
		s.fear = 65.0
		s.morale = 40.0
	var c := Context.new()
	var pack := Personal.new()
	inventories[s.survivor_id] = pack
	c.clothing_insulation = pack.insulation()
	group.register_survivor(s,c)
	home.register_actor(s,c,p["skills"],p["interests"])
	world.register_actor(s,c)
	world.expeditions.personal[s.survivor_id] = pack
	defense.site.site.combat.register_survivor(s)
	defense.site.site.combat.bind_inventory(s.survivor_id,pack)
	home.actions.set_location(s.survivor_id,"room")
	home.external_offer_actors[s.survivor_id] = true
	positions[s.survivor_id] = Vector2(-1.5+i,0) if i < 4 else EXIT
	group.ai.configure(s.survivor_id,true)
	if group._states.size() == profiles.size(): _refresh(s.survivor_id)
	
func _complete_recruitment(trip_id: String) -> void:
	if world.expeditions.trip(trip_id).get("phase","") != "returned": return
	for id in external.returning(trip_id):
		var p: Dictionary = external.people[id]
		if profiles.size() >= External.MAX_ROSTER: continue
		profiles.append(p["profile"].duplicate(true))
		_register_profile(profiles.back(),profiles.size()-1,int(p["health"]))
		_arrive_home(str(profiles.back()["id"]))
		external.joined(id)
		var witnesses: Array[String] = [id]
		group.social.notify("recruit:"+id,"rescue",p["helper"],id,witnesses,clock.elapsed_minutes)

func _refugee_at(id: String,person: String) -> bool:
	if not external.people.has(person) or not inventory_access(id) or actor_zone(id) != "site": return false
	var trip: Dictionary = world.expeditions.trip(world.expeditions.trip_of(id))
	return trip.get("location","") == external.people[person]["location"] and group._contexts[id].perceived_threat < 0.25

func _on_promise_resolved(person: String,actor: String,performer: String,kept: bool,minute: int) -> void:
	var witnesses: Array[String] = [performer]
	for p in profiles:
		var other := str(p["id"])
		if other != performer and _social_near(performer,other): witnesses.append(other)
	group.social.notify("pledge:"+person,"external_promise_kept" if kept else "external_promise_broken",actor,person,witnesses,minute)

func _refugee_offers(id: String) -> Array:
	var result := []
	for person in external.people:
		if not _refugee_at(id,person) or not external.people[person]["known"] or external.people[person]["phase"] not in ["waiting","helped","settled"]: continue
		var verbs := ["aid","promise","invite","refuse","reunion","settle_north","settle_mechanics"]
		for verb in verbs:
			if verb.begins_with("settle_") and not external.can_relocate(person,verb.trim_prefix("settle_"),factions,world.expeditions): continue
			if verb == "reunion" and not external.can_reunite(person): continue
			var o := Offer.new()
			o.id = "refugee:"+person+":"+verb
			o.target_id = "shop_box"
			o.slot_id = "refugee:"+person
			o.kind = "interact"
			o.autonomous = false
			o.duration_minutes = 15 if verb == "aid" else 5
			o.travel_minutes = 12
			o.enabled = true if verb.begins_with("settle_") or verb == "reunion" else external.available(person,verb,inventories[id],profiles.size())
			if verb == "invite" and not council.admissions_open: o.enabled = false
			if verb == "promise" and not o.enabled: continue
			result.append(o)
	return result

func _radio_world_news() -> void:
	var heard := false
	for id in factions.records:
		var record: Dictionary = factions.records[id]
		var need := external.support_item(factions,id,"aid")
		if not record["known"] or need.is_empty(): continue
		heard = true
		_log("Радио: "+str(FactionCatalog.ENTRIES[id]["name"])+" просит "+str(InventoryCatalog.ITEMS[need])+".")
	if not heard: _log("Радио: новых сообщений от известных групп нет.")

func _moral_choice(actor: String,person: String,verb: String) -> void:
	var witnesses: Array[String] = [actor]
	for p in profiles:
		var other := str(p["id"])
		if other != actor and _social_near(actor,other): witnesses.append(other)
	var resources: Array = ["medicine","bandage"] if external.people.has(person) else [external.visitor.get("item","water")]
	var scarce := false
	for item in resources:
		var reserve: int = 2 if item in ["medicine","bandage"] else maxi(2,_home_actors().size())
		var known_amount: int = home.shelter.stock.amount(item)+inventories[actor].stock.amount(item)
		if known_amount < reserve: scarce = true
	var kind := "aid_stranger" if verb == "aid" else "refuse_stranger"
	if scarce: kind += "_scarce"
	group.social.notify("refugee:"+person+":"+verb,kind,actor,person,witnesses,clock.elapsed_minutes)

func _add_city_locations() -> void:
	var ids: Array = City.CONTENT.keys()
	ids.sort()
	for i in range(ids.size()):
		var id := str(ids[i])
		if world.expeditions.location(id) != null: continue
		var loc := City.create(id,difficulty,seed_value+100+i)
		if loc != null:
			loc.site.combat.current_minute = clock.elapsed_minutes
			world.expeditions.add_location(loc)

func _site_actors(location_id: String) -> Dictionary:
	var result := {}
	for id in profiles:
		var actor := str(id["id"])
		if actor_zone(actor) == "site" and group.get_state(actor).is_alive() and world.expeditions.trip(world.expeditions.trip_of(actor)).get("location","") == location_id and positions.has(actor):
			result[actor] = positions[actor]
	return result

func _site_perception(location_id: String) -> void:
	var loc := world.expeditions.location(location_id)
	var actors := _site_actors(location_id)
	var activities := {}
	for actor in actors: activities[actor] = group.ai.activity(actor)
	SiteEncounter.observe(loc,actors,activities)

func _site_motion(location_id: String,minute: int) -> void:
	var loc := world.expeditions.location(location_id)
	var actors := _site_actors(location_id)
	SiteEncounter.move(loc,minute,not actors.is_empty())
	# Refresh contacts after movement; the next combat action uses current positions.
	_site_perception(location_id)

func _site_combat_event(location_id: String,event: Dictionary) -> void:
	if event.get("kind") == "survivor_hit":
		if event.get("fatal",false): _observe_death(str(event["target"]))
		_log("%s: заражённый ранил выжившего (%d урона)." % [world.expeditions.location(location_id).title,roundi(event["damage"])])
	elif event.get("kind") == "defense":
		_log("Заражённый убит." if event.get("fatal",false) else ("Удар по заражённому." if event.get("hit",false) else "Промах."))

func visible_infected(at_home: bool = false) -> Dictionary:
	if at_home: return defense.visible(_home_actors())
	var result := {}
	var location := current_site()
	if location.is_empty(): return result
	var combat = world.expeditions.location(location).site.combat
	for actor in _site_actors(location):
		for id in combat._contacts.get(actor,{}):
			var enemy = combat.infected(id)
			if enemy != null and enemy.is_alive() and combat._contacts[actor][id].get("visible",false):
				result[id] = {"position":enemy.position,"mode":enemy.mode,"health":enemy.health}
	return result

func _home_actors() -> Dictionary:
	var result := {}
	for p in profiles:
		var id := str(p["id"])
		if group.get_state(id) != null and actor_zone(id) == "home" and group.get_state(id).is_alive() and positions.has(id): result[id] = positions[id]
	return result

func _defense_warning(message: String) -> void:
	_log(message)
	if critical.enabled: clock.set_tactical_pause(true)
	critical_alert.emit(message)

func _home_combat_event(event: Dictionary) -> void:
	if event.get("kind") == "survivor_hit": _log("Заражённый ранил выжившего в убежище.")
	elif event.get("kind") == "barrier_hit":
		var window = home.shelter.get_object(Defense.WINDOW)
		if window != null and not window.usable(): _defense_warning("Окно разрушено!")
	elif event.get("kind") == "defense": _log("Оборона убежища: "+("попадание" if event.get("hit",false) else "промах"))

func _defense_tick(minute: int) -> void:
	var actors := _home_actors()
	var activities := {}
	var watching := false
	var combat := defense.site.site.combat
	for p in profiles:
		var id := str(p["id"])
		var away := not actors.has(id)
		if combat._away.has(id) != away: combat.set_away(id,away)
		if away: continue
		activities[id] = group.ai.activity(id)
		var active: Dictionary = group.ai.snapshot(id)["active"]
		if active.get("action_id","") == "home:watch" and active.get("phase","") == "work": watching = true
	defense.step(minute,actors,activities,watching)
	for id in actors: group._contexts[id].perceived_threat = combat.threat_for(id)

func _defense_offers(id: String) -> Array:
	var result := []
	var o := Offer.new()
	o.id = "home:watch"
	o.target_id = Defense.WINDOW
	o.slot_id = "home:watch"
	o.kind = "work"
	o.activity = "idle"
	o.duration_minutes = 30
	o.travel_minutes = 12
	var priority: int = home.actions.duties.priority(id,"guard")
	o.autonomous = priority > 0 and clock.period() in ["Ночь","Сумерки"]
	o.assigned = o.autonomous
	o.duty_bonus = float(5-priority)*12.0 if o.assigned else 0.0
	result.append(o)
	# A fallback point inside the temporary room, not guaranteed safety.
	var fallback = point("home","grid_3_1")
	var current: Dictionary = group.ai.snapshot(id).get("active",{})
	if positions.has(id) and (positions[id].distance_to(fallback) > 0.1 or current.get("action_id","") == "home:retreat"):
		var retreat := Offer.new()
		retreat.id = "home:retreat"
		retreat.target_id = "grid_3_1"
		retreat.kind = "escape"
		retreat.activity = "run"
		retreat.travel_minutes = 12
		retreat.duration_minutes = 1
		result.append(retreat)
	for target in defense.site.site.combat.defense_targets(id,home.shelter):
		var attack := Offer.new()
		attack.id = "home:defend:"+target
		attack.target_id = target
		attack.kind = "defend"
		attack.autonomous = group.ai.combat_mode(id) == "defend"
		attack.assigned = attack.autonomous
		attack.duration_minutes = 1
		attack.activity = "heavy_work"
		result.append(attack)
	return result

func active_trip() -> Dictionary:
	for id in world.expeditions._trips:
		var t: Dictionary = world.expeditions._trips[id]
		if t["phase"] not in ["returned","lost"]: return t.duplicate(true)
	return {}

func current_site() -> String:
	for id in world.expeditions._trips:
		var t: Dictionary = world.expeditions._trips[id]
		if t["phase"] == "on_site" and not world.expeditions.living_members(id).is_empty(): return str(t["location"])
	return ""

func site_objects(location_id: String = "") -> Dictionary:
	var objects := SITE_OBJECTS.duplicate(true)
	var labels := City.names(current_site() if location_id.is_empty() else location_id)
	objects["shop_shelf"][1] = labels[0]
	objects["shop_box"][1] = labels[1]
	return objects

func expedition_blocker() -> String:
	return ""

func construction_blocker() -> String:
	return ""

func map_locations() -> Array[Dictionary]:
	var result := world.expeditions.known_locations()
	var busy := not active_trip().is_empty() or not pending_departure.is_empty()
	for info in result:
		info["estimate_minutes"] = world.route_minutes(str(info["id"]))
		info["busy"] = busy
	return result

func inventory_access(id: String) -> bool:
	var state = group.get_state(id)
	return state != null and state.is_alive() and inventories.has(id) and actor_zone(id) != "road"

func storage_access(id: String) -> bool:
	if not inventory_access(id) or actor_zone(id) != "home" or not positions.has(id): return false
	if id in pending_departure.get("members",[]): return false
	var shelf = point("home","shelf")
	return shelf is Vector2 and positions[id].distance_to(shelf) <= 1.5

func inventory_peers(id: String) -> Array:
	var result := []
	if not inventory_access(id) or not positions.has(id): return result
	for p in profiles:
		var other := str(p["id"])
		if other == id or not inventory_access(other) or actor_zone(other) != actor_zone(id) or not positions.has(other): continue
		if actor_zone(id) == "site" and world.expeditions.trip_of(id) != world.expeditions.trip_of(other): continue
		if positions[id].distance_to(positions[other]) <= 1.5:
			result.append({"id":other,"name":str(p["first_name"])})
	return result

func inventory_command(id: String,verb: String,item: String,quantity: int = 1,target: String = "") -> bool:
	if not inventory_access(id): return false
	var pack: Personal = inventories[id]
	var ok := false
	match verb:
		"take":
			if storage_access(id): ok = pack.receive(home.shelter.stock,item,quantity)
		"store":
			if storage_access(id): ok = pack.give(home.shelter.stock,item,quantity)
		"transfer":
			for peer in inventory_peers(id):
				if peer["id"] == target:
					var other: Personal = inventories[target]
					if quantity > 0 and quantity <= InventoryStock.MAX_AMOUNT and int(InventoryCatalog.WEIGHTS.get(item,0))*quantity <= other.free_weight()-world.expeditions.reserved_weight(target):
						ok = pack.transfer(other,item,quantity)
		"use":
			if quantity == 1: ok = _queue_personal_use(id,item,target)
		"equip":
			if actor_zone(id) == "home": ok = pack.equip(item)
		"unequip":
			if actor_zone(id) == "home": ok = pack.unequip(item)
	if ok:
		group._contexts[id].clothing_insulation = pack.insulation()
		_refresh(id)
		if verb == "transfer":
			if item in ["meal","water"] and group.get_state(target).is_alive():
				if interactions.record(group.social,"shared_food",id,target): _log("Выжившие поделились припасами.")
			_refresh(target)
	return ok

func _personal_action(item: String,target: String) -> String:
	if item == "meal": return "personal:eat"
	if item in ["water","dirty_water"]: return "personal:drink:"+item
	if item == "medicine" and not target.is_empty(): return "personal:treat:"+target
	return ""

func _can_use_personal(id: String,item: String,target: String) -> bool:
	if not inventory_access(id): return false
	var pack: Personal = inventories[id]
	var state = group.get_state(id)
	if item == "meal": return state.satiety < 100.0 and pack.stock.amount("meal") > 0
	if item in ["water","dirty_water"]: return state.hydration < 100.0 and pack.stock.amount(item) > 0
	if item == "medicine": return state.conditions.has(target) and not state.conditions[target].treated and pack.stock.can_apply({"medicine":1,"bandage":1})
	return false

func _personal_offers(id: String) -> Array:
	var result := []
	if not inventory_access(id): return result
	var state = group.get_state(id)
	var candidates: Array = [{"item":"meal","target":""},{"item":"water","target":""},{"item":"dirty_water","target":""}]
	var keys: Array = state.conditions.keys()
	keys.sort()
	for key in keys: candidates.append({"item":"medicine","target":str(key)})
	for entry in candidates:
		var item := str(entry["item"])
		var target := str(entry["target"])
		if not _can_use_personal(id,item,target): continue
		var o := Offer.new()
		o.id = _personal_action(item,target)
		o.kind = "eat" if item == "meal" else ("drink" if item in ["water","dirty_water"] else "treat")
		o.target_id = "personal:self"
		o.slot_id = "personal:"+id
		o.duration_minutes = 5 if item == "meal" else (3 if item in ["water","dirty_water"] else 15)
		o.activity = "rest"
		o.autonomous = item in ["water","meal"] or (item == "medicine" and state.conditions[target].damage_per_hour > 0.0)
		result.append(o)
	return result

func _queue_personal_use(id: String,item: String,target: String) -> bool:
	if not _can_use_personal(id,item,target): return false
	_refresh(id)
	return apply_command({"kind":"order","actor":id,"action":_personal_action(item,target),"append":false})

func _use_personal(id: String,item: String,target: String) -> bool:
	if not _can_use_personal(id,item,target): return false
	var pack: Personal = inventories[id]
	var state = group.get_state(id)
	if item == "meal":
		if state.satiety >= 100.0 or not pack.stock.take("meal",1): return false
		if not state.eat():
			pack.stock.add("meal",1)
			return false
	elif item in ["water","dirty_water"]:
		if not pack.stock.take(item,1): return false
		if not state.drink(item == "dirty_water"):
			pack.stock.add(item,1)
			return false
	elif item == "medicine":
		if not state.conditions.has(target) or state.conditions[target].treated: return false
		if not pack.stock.transact({"medicine":1,"bandage":1}): return false
		if not state.treat_condition(target,10.0):
			pack.stock.transact({},{"medicine":1,"bandage":1})
			return false
	else: return false
	pack.revision += 1
	_log("Личные припасы: "+str(InventoryCatalog.ITEMS[item])+" / использовано")
	return true

func actor_zone(id: String) -> String:
	var phase: String = world.expeditions.phase_of(id)
	if phase == "on_site": return "site"
	if not phase.is_empty(): return "road"
	return "home"

func home_objects() -> Dictionary:
	var result := HOME_OBJECTS.duplicate(true)
	for slot in construction.sites:
		var site: Dictionary = construction.sites[slot]
		var def := BuildCatalog.entry(site["blueprint"])
		result[slot] = [def["kind"] if site["complete"] else "construction",str(def["title"])+( "" if site["complete"] else " · стройка"),Building.ANCHORS[slot]]
	return result

func construction_view(_actor: String) -> Array:
	return construction.view()

func _at_build_site(id: String,slot: String) -> bool:
	var target = point("home",slot)
	return actor_zone(id)=="home" and target!=null and positions[id].distance_to(target)<.01

func build_command(actor: String,verb: String,slot: String,blueprint: String = "") -> bool:
	if verb!="cancel" and not construction_blocker().is_empty(): return false
	if not inventory_access(actor) or actor_zone(actor) != "home": return false
	var ok := false
	match verb:
		"place": ok = construction.place(slot,blueprint,home.shelter)
		"cancel": ok = construction.cancel(slot,home.shelter)
		"work":
			_refresh(actor)
			if construction.remaining(slot) <= 0: return false
			return apply_command({"kind":"order","actor":actor,"action":construction.action_id(slot),"append":false})
	if ok:
		for p in profiles: _refresh(p["id"])
	return ok

func _build_offers(id: String) -> Array:
	var result := []
	var skill := 0.0
	for p in profiles:
		if p["id"] == id: skill = float(p["skills"].get("construction",0))
	for slot in construction.sites:
		var left := construction.remaining(slot)
		if left <= 0: continue
		var o := Offer.new()
		o.id = construction.action_id(slot)
		o.kind = "work"
		o.target_id = slot
		o.slot_id = "construction:"+slot
		o.autonomous = false
		o.skill_id = "construction"
		o.skill_level = skill
		o.activity = "heavy_work"
		o.travel_minutes = 12
		o.duration_minutes = maxi(1,ceili(float(mini(left,Building.CHUNK))*(1.0-0.25*clampf(skill,0.0,20.0)/20.0)))
		result.append(o)
	return result

func point(zone: String,target: String) -> Variant:
	if target == "exit": return EXIT
	var objects: Dictionary = SITE_OBJECTS if zone == "site" else home_objects()
	if objects.has(target):
		# Interaction point on the accessible side, not inside furniture.
		var v: Vector2 = objects[target][2]
		return v+Vector2(0,-0.65 if v.y > 0 else 0.65)
	if target.begins_with("grid_"):
		var parts := target.split("_")
		if parts.size() == 3 and parts[1].is_valid_int() and parts[2].is_valid_int():
			var x: int = parts[1].to_int()
			var y: int = parts[2].to_int()
			if absi(x) <= 3 and absi(y) <= 1: return Vector2(x,y)
	return null

func _routes(zone: String) -> Array:
	var result: Array = []
	var prefix: String = "site:route:" if zone == "site" else "preview:move:"
	var targets: Array = ["exit"]
	for x in range(-3,4):
		for y in range(-1,2): targets.append("grid_%d_%d" % [x,y])
	for target in targets:
		var o := Offer.new()
		o.id = prefix+target
		o.target_id = target
		o.kind = "escape" if zone == "site" and target == "exit" else "move"
		o.autonomous = o.kind == "escape"
		o.duration_minutes = 1
		o.travel_minutes = 12
		result.append(o)
	return result

func _social_near(a: String,b: String) -> bool:
	if a == b or not inventory_access(a) or not inventory_access(b) or actor_zone(a) != actor_zone(b): return false
	if actor_zone(a) == "site" and world.expeditions.trip_of(a) != world.expeditions.trip_of(b): return false
	return positions.has(a) and positions.has(b) and positions[a].distance_to(positions[b]) <= 1.5

func _comfort_available(a: String,b: String) -> bool:
	if not _group_dialogue_safe(a,b) or not interactions.ready("comfort",a,b,clock.elapsed_minutes): return false
	var target = group.get_state(b)
	return (target.morale < 65.0 or target.fear > 45.0) and group._contexts[a].perceived_threat < 0.25 and group._contexts[b].perceived_threat < 0.25

func _profile(id: String) -> Dictionary:
	for p in profiles:
		if p["id"] == id: return p
	return {}

func _group_dialogue_safe(a: String,b: String) -> bool:
	if not _social_near(a,b): return false
	if a in pending_departure.get("members",[]) or b in pending_departure.get("members",[]): return false
	if actor_zone(a) == "site" and pending_exits.has(world.expeditions.trip_of(a)): return false
	if group._contexts[a].perceived_threat >= 0.25 or group._contexts[b].perceived_threat >= 0.25: return false
	var active: Dictionary = group.ai.snapshot(b).get("active",{})
	return active.get("kind","") not in ["sleep","escape","defend"] and active.get("phase","") != "travel"

func _group_dialogue_options(a: String,b: String) -> Dictionary:
	if not _group_dialogue_safe(a,b): return {}
	var result := {}
	for verb in ["talk","comfort","apology"]:
		var enabled := false
		match verb:
			"talk": enabled = interactions.ready("talk",a,b,clock.elapsed_minutes)
			"comfort": enabled = _comfort_available(a,b)
			"apology": enabled = interactions.apology_due(group.social,a,b) and interactions.ready("apology",a,b,clock.elapsed_minutes)
		result[verb] = {"id":"social:"+verb+":"+b,"enabled":enabled,"minutes":10}
	return result

func _known_council_override(observer: String,actor: String) -> bool:
	for event in group.social.memories(observer):
		if event["kind"] == "council_override" and event["actor_id"] == actor and clock.elapsed_minutes-int(event["learned_minute"]) <= 3*1440: return true
	return false

func _known_moral_choice(observer: String,actor: String) -> Dictionary:
	var latest := {}
	for event in group.social.memories(observer):
		if event["actor_id"] != actor: continue
		var kind := str(event["kind"])
		if not kind.begins_with("aid_stranger") and not kind.begins_with("refuse_stranger"): continue
		if clock.elapsed_minutes-int(event["learned_minute"]) > 3*1440: continue
		if latest.is_empty() or int(event["learned_minute"]) >= int(latest["learned_minute"]): latest = event
	return latest

func _group_dialogue_data(a: String,b: String) -> Dictionary:
	var options := _group_dialogue_options(a,b)
	if options.is_empty(): return {}
	var p := _profile(b)
	var grief_name := ""
	var learned := -1
	for event in group.social.memories(b):
		if event["kind"] != "death" or int(event["learned_minute"]) <= learned: continue
		var deceased := _profile(str(event["subject_id"]))
		if deceased.is_empty(): continue
		if clock.elapsed_minutes-int(event["learned_minute"]) > 7*1440: continue
		grief_name = str(deceased["first_name"])
		learned = int(event["learned_minute"])
	return GroupDialogue.build({"profile":p,"state":group.get_state(b).snapshot(),"opinion":group.social.relationship(b,a),"offense":interactions.apology_due(group.social,a,b),"demand":agency.records.get(b,{}).duplicate(true),"moral":_known_moral_choice(b,a),"override":_known_council_override(b,a),"grief_name":grief_name,"night":clock.period() == "Ночь","newcomer":b.begins_with("refugee_"),"scarce":actor_zone(a) == "home" and (home.shelter.stock.amount("meal") < _home_actors().size() or home.shelter.stock.amount("water") < _home_actors().size())},options)

func _social_offers(id: String) -> Array:
	var result := []
	for p in profiles:
		var target := str(p["id"])
		var options := _group_dialogue_options(id,target)
		if not options.is_empty():
			var chat := Offer.new()
			chat.id = "dialogue:group:"+target
			chat.target_id = "personal:self"
			chat.subject_id = target
			chat.slot_id = "social:recipient:"+target
			chat.kind = "interact"
			chat.autonomous = false
			chat.duration_minutes = 2
			result.append(chat)
			for verb in ["talk","apology"]:
				var talk := Offer.new()
				talk.id = "social:"+verb+":"+target
				talk.target_id = "personal:self"
				talk.subject_id = target
				talk.slot_id = "social:recipient:"+target
				talk.kind = "interact"
				talk.autonomous = false
				talk.duration_minutes = 10
				talk.enabled = options[verb]["enabled"]
				result.append(talk)
		if not _comfort_available(id,target): continue
		var o := Offer.new()
		o.id = "social:comfort:"+target
		o.target_id = "personal:self"
		o.subject_id = target
		o.slot_id = "social:recipient:"+target
		o.kind = "comfort"
		o.activity = "rest"
		o.duration_minutes = 10
		o.autonomous = group.get_state(id).has_trait("empathetic") or group.get_state(id).has_trait("caring")
		result.append(o)
	return result

func comfort_command(id: String,target: String) -> bool:
	if not _comfort_available(id,target): return false
	_refresh(id)
	return apply_command({"kind":"order","actor":id,"action":"social:comfort:"+target,"append":false})

func _share_promise_news(a: String,b: String) -> void:
	for person in external.people:
		var record: Dictionary = external.people[person]["story"]
		if record["promise"] not in ["kept","broken"]: continue
		var event := "pledge:"+str(person)
		if not group.social._books[a].has_event(event) and not group.social._books[b].has_event(event): continue
		var witnesses: Array[String] = [a,b]
		group.social.notify(event,"external_promise_kept" if record["promise"] == "kept" else "external_promise_broken",record["actor"],person,witnesses,int(record["resolved"]))

func _social_tick(minute: int) -> void:
	if minute % 30 != 0: return
	var ids: Array = []
	for p in profiles:
		if group.get_state(p["id"]).is_alive(): ids.append(p["id"])
	ids.sort()
	for i in range(ids.size()):
		var a: String = ids[i]
		for j in range(i+1,ids.size()):
			var b: String = ids[j]
			if not _social_near(a,b): continue
			var x = group.get_state(a)
			var y = group.get_state(b)
			if group._contexts[a].perceived_threat >= 0.25 or group._contexts[b].perceived_threat >= 0.25: continue
			var aa: Dictionary = group.ai.snapshot(a)["active"]
			var bb: Dictionary = group.ai.snapshot(b)["active"]
			if aa.get("kind") == "work" and bb.get("kind") == "work" and aa.get("phase") == "work" and bb.get("phase") == "work":
				interactions.record(group.social,"shared_work",a,b)
			# Conflict requires stress and an already poor relationship; never roll daily fights.
			for pair in [[a,b],[b,a]]:
				var actor = group.get_state(pair[0])
				var target = group.get_state(pair[1])
				var affinity := float(group.social.relationship(pair[0],pair[1])["affinity"])
				var friction := affinity < -10.0 or ((actor.has_trait("hot_tempered") or actor.has_trait("aggressive")) and not actor.has_trait("patient") and affinity <= 0.0)
				if actor.morale < 30.0 and actor.energy < 40.0 and target.is_alive() and friction and _group_dialogue_safe(str(pair[0]),str(pair[1])):
					if interactions.record(group.social,"insult",pair[0],pair[1]):
						var speaker := _profile(str(pair[0]))
						var recipient := _profile(str(pair[1]))
						_log(str(speaker["first_name"])+" → "+str(recipient["first_name"])+": «"+GroupDialogue.conflict_line(speaker,actor.snapshot())+"»")
			if _group_dialogue_safe(a,b) and _group_dialogue_safe(b,a):
				var pair_ids: Array[String] = [a,b]
				interactions.share_news(group.social,pair_ids)
				_share_promise_news(a,b)

func _observe_death(id: String) -> void:
	if interactions.deaths.has(id): return
	var witnesses: Array[String] = []
	var zone := actor_zone(id)
	for p in profiles:
		var other := str(p["id"])
		if other == id or not group.get_state(other).is_alive(): continue
		if actor_zone(other) != zone: continue
		if zone != "home" and world.expeditions.trip_of(other) != world.expeditions.trip_of(id): continue
		if zone == "road" or (positions.has(id) and positions.has(other) and positions[id].distance_to(positions[other]) <= 4.0):
			witnesses.append(other)
	interactions.death(group.social,id,witnesses)

func _faction_at(id: String,faction: String) -> bool:
	if not inventory_access(id) or actor_zone(id) != "site": return false
	var trip: Dictionary = world.expeditions.trip(world.expeditions.trip_of(id))
	return trip.get("location","") == FactionCatalog.entry(faction).get("location","") and group._contexts[id].perceived_threat < 0.25

func _faction_offers(id: String) -> Array:
	var result := []
	for faction in factions.records:
		if not _faction_at(id,faction) or not factions.records[faction]["known"]: continue
		for verb in ["gift","trade","accept","deliver","cancel","pact","aid_meal","aid_water","support_meal","support_water"]:
			var o := Offer.new()
			o.id = "faction:"+faction+":"+verb
			o.target_id = "shop_box"
			o.slot_id = "faction:"+faction
			o.kind = "interact"
			o.autonomous = false
			o.duration_minutes = 5
			o.travel_minutes = 12
			if verb in ["aid_meal","aid_water","support_meal","support_water"]:
				o.enabled = external.can_support(factions,faction,verb,inventories[id],world.expeditions.reserved_weight(id))
				if external.support_item(factions,faction,verb).is_empty(): continue
			else: o.enabled = factions.available(faction,verb,inventories[id],clock.elapsed_minutes,world.expeditions.reserved_weight(id))
			result.append(o)
	return result

func _visit_offers(id: String) -> Array:
	var result := []
	var visit := external.public_visit()
	if visit.is_empty() or group._contexts[id].perceived_threat >= 0.25: return result
	for verb in ["aid","refuse"]:
		var o := Offer.new()
		o.id = "home:visitor:"+str(visit["id"])+":"+verb
		o.target_id = "exit"
		o.slot_id = "home:visitor"
		o.kind = "interact"
		o.autonomous = false
		o.duration_minutes = 5
		o.travel_minutes = 12
		o.enabled = external.visit_available(factions,verb,inventories[id])
		result.append(o)
	return result

func _conversation_keys(offers: Array) -> Dictionary:
	var result := {}
	for o in offers:
		var action: String = o.id
		var kind := action.get_slice(":",0)
		var contact := action.get_slice(":",1)
		var verb := action.get_slice(":",2)
		if action.begins_with("home:visitor:"):
			kind = "visitor"
			contact = action.get_slice(":",2)
			verb = action.get_slice(":",3)
		elif kind == "npc":
			kind = "shop"
			contact = "shop_contact"
			verb = action.get_slice(":",1)
		elif kind not in ["refugee","faction"]: continue
		var key := kind+":"+contact
		if not result.has(key): result[key] = {}
		result[key][verb] = {"id":action,"enabled":o.enabled and o.reachable,"minutes":o.duration_minutes}
	return result

func _conversation_offers(id: String,offers: Array) -> Array:
	var result := []
	if not inventory_access(id) or group._contexts[id].perceived_threat >= 0.25: return result
	for key in _conversation_keys(offers):
		var o := Offer.new()
		o.id = "dialogue:"+key
		o.target_id = "exit" if key.begins_with("visitor:") else "shop_box"
		o.slot_id = "dialogue:"+key
		o.kind = "interact"
		o.autonomous = false
		o.duration_minutes = 2
		o.travel_minutes = 12
		result.append(o)
	return result

func conversation_data(actor: String,kind: String,contact: String) -> Dictionary:
	if not inventory_access(actor) or group._contexts[actor].perceived_threat >= 0.25: return {}
	if kind == "group": return _group_dialogue_data(actor,contact)
	if kind == "visitor":
		if not _actor_at_exit(actor,"home") or external.public_visit().get("id","") != contact: return {}
	else:
		if actor_zone(actor) != "site" or world.site_actions.position(actor).get("point","") != "shop_box": return {}
		if kind == "refugee" and not _refugee_at(actor,contact): return {}
		if kind == "faction" and not _faction_at(actor,contact): return {}
	var all := _conversation_keys(group.ai.available_offers(actor))
	var key := kind+":"+contact
	if not all.has(key): return {}
	var data := {}
	match kind:
		"refugee": data = external.people[contact].duplicate(true)
		"faction": data = {"id":contact,"record":factions.records[contact].duplicate(true),"settlement":external.settlements[contact].duplicate(true)}
		"visitor": data = external.public_visit()
		"shop": data = {}
		_: return {}
	return Dialogue.build(kind,data,all[key])

func _agency_guard(id: String,offer: Offer) -> String:
	return agency.discretionary_refusal(id,offer.id)

func _order_failed(actor: String,action: String,reason: String) -> void:
	if action=="preview:move:exit" and actor in pending_departure.get("members",[]) and not _actor_at_exit(actor,"home"):
		var members: Array = pending_departure["members"].duplicate()
		_clear_departure()
		for member in members: group.ai.cancel_orders(str(member))
		_log("Вылазка отменена: участник не смог добраться до выхода.")
	var p := _profile(actor)
	if reason.begins_with("refuse_"):
		_log(str(p.get("first_name",actor))+": «"+Agency.line(reason,"hot_tempered" in p.get("negative_traits",[]) or "aggressive" in p.get("negative_traits",[]))+"»")
		critical_alert.emit(str(p.get("first_name",actor))+": "+Explain.reason(reason))
	else: _log(str(p.get("first_name",actor))+": "+action+" / "+Explain.reason(reason))

func _agency_changed(id: String,reason: String,phase: String) -> void:
	var p := _profile(id)
	var name := str(p.get("first_name",id))
	if phase == "resolved":
		_log(name+": причина недовольства больше не действует.")
	else:
		_log(name+(" требует внимания: «" if phase == "crisis" else ": «")+Agency.line(reason,"hot_tempered" in p.get("negative_traits",[]) or "aggressive" in p.get("negative_traits",[]))+"»")
		if phase == "crisis": critical_alert.emit(name+": длительная неудовлетворённая потребность или конфликт.")

func _agency_tick(minute: int) -> void:
	if minute % Agency.INTERVAL != 0: return
	for p in profiles:
		var id := str(p["id"])
		var state = group.get_state(id)
		var has_leader := not council.leader.is_empty() and council.leader != id
		var trust := float(group.social.relationship(id,council.leader)["trust"]) if has_leader else 0.0
		agency.step(id,Agency.pressure(state,trust,has_leader),minute)

func _council_gatherable() -> bool:
	if not pending_departure.is_empty() or not active_trip().is_empty(): return false
	if int(defense.info()["inside"]) > 0 or int(defense.info()["nearby"]) > 0: return false
	var count := 0
	for p in profiles:
		var id := str(p["id"])
		if group.get_state(id) == null or not group.get_state(id).is_alive(): continue
		if actor_zone(id) != "home" or not group.ai.enabled(id) or group._contexts[id].perceived_threat >= 0.25: return false
		count += 1
	return count >= 2

func gather_council() -> bool:
	if not _council_gatherable() or not council.ready(clock.elapsed_minutes): return false
	var members: Array[String] = []
	for p in profiles:
		var id := str(p["id"])
		if group.get_state(id) == null or not group.get_state(id).is_alive(): continue
		_refresh(id)
		var found := false
		for o in group.ai.available_offers(id):
			if o.id == "home:council:gather" and o.enabled and o.reachable: found = true
		if not found: return false
		members.append(id)
	for id in members:
		if not group.ai.submit_order(id,"home:council:gather",false): return false
	_log("Группа собирается в центре убежища. Подождите, пока все подойдут.")
	return true

func _council_near(a: String,b: String) -> bool:
	return positions.has(a) and positions.has(b) and positions[a].distance_to(positions[b])<=3.5

func _council_target(_actor: String) -> String:
	return "grid_0_0"

func guard_supported() -> bool:
	return true

func _council_members(actor: String) -> Dictionary:
	if not inventory_access(actor) or actor_zone(actor) != "home" or not _council_gatherable(): return {}
	if int(defense.info()["inside"]) > 0 or int(defense.info()["nearby"]) > 0: return {}
	var result := {}
	var residents := _home_actors()
	for p in profiles:
		var id := str(p["id"])
		var st = group.get_state(id)
		if not st.is_alive(): continue
		if not residents.has(id) or not _council_near(actor,id) or group._contexts[id].perceived_threat >= 0.25: return {}
		var active: Dictionary = group.ai.snapshot(id)["active"]
		if active.get("kind","") in ["sleep","escape","defend"] or active.get("phase","") == "travel": return {}
		var traits: Array = []
		for key in ["positive_traits","negative_traits","mixed_traits"]: traits.append_array(p.get(key,[]))
		var trust := {}
		for other in profiles: trust[other["id"]] = group.social.relationship(id,other["id"])["trust"]
		result[id] = {"name":p["first_name"],"satiety":st.satiety,"meal":inventories[id].stock.amount("meal"),"can_receive":inventories[id].can_receive("meal",1),"traits":traits,"trust":trust}
	return result if result.size() >= 2 else {}

func council_info(actor: String) -> Dictionary:
	var members := _council_members(actor)
	var stock: int = home.shelter.stock.amount("meal")
	var water: int = home.shelter.stock.amount("water")
	var options := []
	var proposals: Array = [] if members.is_empty() else council.proposals(members)
	for proposal in proposals:
		var result := council.evaluate(proposal,members,stock,water)
		if result.is_empty(): continue
		result["force_allowed"] = council.can_force(actor,proposal) and not result["passed"]
		options.append(result)
	var names := {}
	for p in profiles: names[p["id"]] = p["first_name"]
	return {"actor":actor,"gatherable":_council_gatherable() and council.ready(clock.elapsed_minutes),"leader":council.leader,"open":council.admissions_open,"ready":council.ready(clock.elapsed_minutes) and not members.is_empty(),"cooldown":maxi(0,Council.INTERVAL-clock.elapsed_minutes+council.last_minute),"members":members,"names":names,"food":stock,"water":water,"options":options,"history":council.history.duplicate(true)}

func _council_offers(actor: String) -> Array:
	var result := []
	if not council.ready(clock.elapsed_minutes) or not _council_gatherable(): return result
	var gather := Offer.new()
	gather.id = "home:council:gather"
	gather.target_id = _council_target(actor)
	gather.slot_id = "home:council:waiting:"+actor
	gather.kind = "interact"
	gather.activity = "rest"
	gather.duration_minutes = 30
	gather.travel_minutes = 12
	gather.autonomous = false
	result.append(gather)
	var members := _council_members(actor)
	if members.is_empty(): return result
	var food: int = home.shelter.stock.amount("meal")
	var water: int = home.shelter.stock.amount("water")
	for proposal in council.proposals(members):
		var vote := council.evaluate(proposal,members,food,water)
		if vote.is_empty(): continue
		for mode in ["vote","force"]:
			if mode == "force" and not council.can_force(actor,proposal): continue
			var o := Offer.new()
			o.id = "home:council:"+mode+":"+proposal
			o.target_id = "personal:self"
			o.slot_id = "home:council"
			o.kind = "interact"
			o.duration_minutes = Council.DURATION
			o.autonomous = false
			result.append(o)
	return result

func _resolve_council(actor: String,action: String) -> Dictionary:
	if not council.ready(clock.elapsed_minutes): return {}
	var members := _council_members(actor)
	if members.is_empty(): return {}
	var proposal := action.trim_prefix("home:council:vote:") if action.begins_with("home:council:vote:") else action.trim_prefix("home:council:force:")
	var force := action.begins_with("home:council:force:")
	if force and not council.can_force(actor,proposal): return {}
	var stock = home.shelter.stock
	var result := council.evaluate(proposal,members,stock.amount("meal"),stock.amount("water"))
	if result.is_empty(): return {}
	if result["passed"] or force:
		var allocation: Dictionary = result["allocation"]
		if not allocation.is_empty():
			if not stock.can_apply({"meal":allocation.size()}): return {}
			for id in allocation:
				if not inventories[id].can_receive("meal",1): return {}
			# No asynchronous work between preflight and commit: all recipients were checked.
			if not stock.take("meal",allocation.size()): return {}
			for id in allocation:
				inventories[id].stock.add("meal",1)
				inventories[id].revision += 1
	var entry := council.record(result,actor,force,clock.elapsed_minutes)
	if entry.is_empty(): return {}
	if entry["forced"]:
		for vote in entry["votes"]:
			if vote["yes"] or vote["id"] == actor: continue
			var witnesses: Array[String] = [vote["id"]]
			group.social.notify("council:%d:%s" % [entry["serial"],vote["id"]],"council_override",actor,vote["id"],witnesses,clock.elapsed_minutes)
	_log("Совет группы: "+proposal+" / "+("решение принято вопреки голосам" if entry["forced"] else ("принято" if entry["passed"] else "отклонено"))+" (%d/%d)." % [entry["yes"],entry["total"]])
	for vote in entry["votes"]:
		_log(str(_profile(vote["id"]).get("first_name","Товарищ"))+" ("+("за" if vote["yes"] else "против")+"): «"+str(vote["reason"])+"»")
	return entry

func _refresh(id: String) -> void:
	var s = group.get_state(id)
	if s == null or not s.is_alive(): return
	var zone: String = actor_zone(id)
	if zone == "home":
		var known: Dictionary = {}
		for key in home_objects(): known[key] = {"travel":12}
		home.actions.set_access(id,known)
		var offers: Array = home.actions.offers_for(id)
		offers.append_array(_routes(zone))
		offers.append_array(_personal_offers(id))
		offers.append_array(_social_offers(id))
		offers.append_array(_build_offers(id))
		offers.append_array(_defense_offers(id))
		offers.append_array(_visit_offers(id))
		offers.append_array(_council_offers(id))
		offers.append_array(_conversation_offers(id,offers))
		group.ai.set_offers(id,offers)
	elif zone == "site":
		world.site_actions.set_access(id,{"shop_shelf":{"travel":12},"shop_box":{"travel":12}})
		world.site_actions.set_routes(id,_routes(zone))
		world.site_actions.refresh(id)
		var offers: Array = group.ai.available_offers(id)
		offers.append_array(_personal_offers(id))
		offers.append_array(_social_offers(id))
		offers.append_array(_faction_offers(id))
		offers.append_array(_refugee_offers(id))
		var contact: Dictionary = encounters.contacts.get("shop_contact",{})
		if contact.get("status","") == "contact" and group._contexts[id].perceived_threat < 0.25 and world.expeditions.trip(world.expeditions.trip_of(id)).get("location","") == City.SHOP_RUNTIME:
			var trip: Dictionary = world.expeditions.trip(world.expeditions.trip_of(id))
			for verb in ["trade","decline"]:
				var o := Offer.new()
				o.id = "npc:"+verb
				o.target_id = "shop_box"
				o.slot_id = "npc:shop_contact"
				o.kind = "interact"
				o.autonomous = false
				o.duration_minutes = 2
				o.travel_minutes = 12
				o.enabled = verb == "decline" or int(world.expeditions.owned_cargo(trip["id"],id).get("meal",0)) >= 2
				offers.append(o)
		offers.append_array(_conversation_offers(id,offers))
		group.ai.set_offers(id,offers)

func _travel(id: String,token: String,target: String) -> void:
	if actor_zone(id) == "home" and target.begins_with("home_infected_"):
		group.ai.report_arrival(id,token,defense.site.site.combat.can_defend(id,target,home.shelter))
		return
	if actor_zone(id) == "site" and target.begins_with("infected_"):
		var loc = world.expeditions.location(world.expeditions.trip(world.expeditions.trip_of(id))["location"])
		group.ai.report_arrival(id,token,loc.site.combat.can_defend(id,target,loc.site.environment))
		return
	if target == "personal:self":
		group.ai.report_arrival(id,token,inventory_access(id))
		return
	var p = point(actor_zone(id),target)
	if p == null:
		group.ai.report_arrival(id,token,false)
		return
	destinations[id] = {"token":token,"point":p,"target":target}

func _on_survivor_updated(id: String) -> void:
	var s = group.get_state(id)
	if not s.is_alive():
		_observe_death(id)
		if council.leader == id:
			council.leader = ""
			_log("Ответственный группы погиб. Нужно выбрать нового.")
	for flag in critical.observe(id,critical_flags(id)):
		var name := id
		for p in profiles:
			if p["id"] == id:
				name = str(p["first_name"])
				break
		var message := name+": "+Critical.label(flag)
		_record_life(id,Critical.label(flag))
		_log(message)
		if critical.enabled: clock.set_tactical_pause(true)
		critical_alert.emit(message)

func critical_flags(id: String) -> Array:
	var state = group.get_state(id)
	if state == null: return []
	var flags: Array = group._needs.critical_flags(state)
	if state.is_alive() and group._contexts.has(id) and group._contexts[id].perceived_threat >= 0.65: flags.append("danger")
	return flags

func critical_summary(id: String) -> String:
	var lines: Array[String] = []
	for flag in critical_flags(id): lines.append(Critical.label(flag))
	return ", ".join(lines)

func _record_life(id: String,message: String) -> void:
	if not life_log.has(id): life_log[id] = []
	life_log[id].append({"minute":clock.elapsed_minutes,"text":message})
	if life_log[id].size() > 200: life_log[id].pop_front()

func _finished(id: String,token: String,action: String,reason: String) -> void:
	onboarding.observe_action(action,reason,actor_zone(id) == "home")
	if reason == "completed" and action == "site:route:exit" and actor_zone(id) == "site":
		pending_exits[world.expeditions.trip_of(id)] = true
	if reason == "completed" and not action.contains("move:") and not action.contains("route:"): _record_life(id,action+" / "+Explain.reason(reason))
	if destinations.get(id,{}).get("token","") == token: destinations.erase(id)
	if reason == "completed" and not action.contains("move:") and not action.contains("route:"): _log(action+" / выполнено")
	if action.begins_with("dialogue:group:") or action.begins_with("social:talk:") or action.begins_with("social:apology:"):
		if reason in ["interrupted_by_danger","target_unavailable","interrupted_by_higher_priority"]:
			_log(str(_profile(id).get("first_name","Выживший"))+": разговор прерван ("+Explain.reason(reason)+").")

func _group_dialogue_outcome(actor: String,target: String,verb: String,ok: bool) -> void:
	var speaker := str(_profile(target).get("first_name","Товарищ"))
	var line := GroupDialogue.outcome(verb,ok)
	if line.is_empty(): return
	_log(speaker+": «"+line+"»" if ok else line)
	conversation_outcome.emit(actor,speaker,line,ok)

func _conversation_outcome(actor: String,kind: String,contact: String,verb: String,success: bool) -> void:
	var speaker := "Незнакомец"
	var data := {}
	match kind:
		"refugee":
			data = external.people.get(contact,{})
			speaker = str(data.get("profile",{}).get("first_name","Незнакомец"))
		"faction":
			data = factions.records.get(contact,{})
			speaker = str(FactionCatalog.ENTRIES.get(contact,{}).get("name","Фракция"))
		"visitor": speaker = "Посланник"
	var line := Dialogue.outcome(kind,verb,success,data)
	if line.is_empty(): return
	_log(speaker+": «"+line+"»" if success else "Разговор не завершён: "+line)
	conversation_outcome.emit(actor,speaker,line,success)

func _result(id: String,token: String,action: String) -> void:
	if action.begins_with("home:council:"):
		if not group.ai.can_report_result(id,token) or group.ai.snapshot(id)["active"].get("action_id","") != action: return
		if action == "home:council:gather":
			group.ai.report_result(id,token,actor_zone(id) == "home","world_requirements_changed")
			return
		var entry := _resolve_council(id,action)
		group.ai.report_result(id,token,not entry.is_empty(),"world_requirements_changed")
		if not entry.is_empty(): council_resolved.emit(entry)
		return
	if action.begins_with("dialogue:"):
		if not group.ai.can_report_result(id,token) or group.ai.snapshot(id)["active"].get("action_id","") != action: return
		var kind := action.get_slice(":",1)
		var contact := action.get_slice(":",2)
		var ok := not conversation_data(id,kind,contact).is_empty()
		group.ai.report_result(id,token,ok,"world_requirements_changed")
		if ok: conversation_ready.emit(id,kind,contact)
		return
	if action.begins_with("refugee:"):
		if not group.ai.can_report_result(id,token) or group.ai.snapshot(id)["active"].get("action_id","") != action: return
		var person := action.get_slice(":",1)
		var verb := action.get_slice(":",2)
		var already_helped: bool = external.people.get(person,{}).get("phase","") == "helped"
		var ok := false
		if _refugee_at(id,person) and world.site_actions.position(id).get("point","") == "shop_box":
			if verb.begins_with("settle_"): ok = external.relocate(person,verb.trim_prefix("settle_"),factions,world.expeditions)
			elif verb == "reunion": ok = external.reunite(person,factions)
			elif verb != "invite" or council.admissions_open: ok = external.decide(person,verb,id,world.expeditions.trip_of(id),inventories[id],profiles.size())
		group.ai.report_result(id,token,ok,"world_requirements_changed")
		if ok and (verb == "aid" or (verb == "refuse" and not already_helped)): _moral_choice(id,person,verb)
		_conversation_outcome(id,"refugee",person,verb,ok)
		return
	if action.begins_with("faction:"):
		if not group.ai.can_report_result(id,token) or group.ai.snapshot(id)["active"].get("action_id","") != action: return
		var faction := action.get_slice(":",1)
		var verb := action.get_slice(":",2)
		var ok := false
		if _faction_at(id,faction) and world.site_actions.position(id).get("point","") == "shop_box":
			if verb in ["aid_meal","aid_water","support_meal","support_water"]: ok = external.support(factions,faction,verb,inventories[id],world.expeditions.reserved_weight(id))
			else: ok = factions.execute(faction,verb,inventories[id],clock.elapsed_minutes,world.expeditions.reserved_weight(id))
		group.ai.report_result(id,token,ok,"world_requirements_changed")
		_conversation_outcome(id,"faction",faction,verb,ok)
		return
	if action.begins_with("social:talk:") or action.begins_with("social:apology:"):
		if not group.ai.can_report_result(id,token) or group.ai.snapshot(id)["active"].get("action_id","") != action: return
		var verb := action.get_slice(":",1)
		var target := action.get_slice(":",2)
		var ok := _group_dialogue_safe(id,target) and interactions.record(group.social,verb,id,target)
		group.ai.report_result(id,token,ok,"world_requirements_changed")
		_group_dialogue_outcome(id,target,verb,ok)
		return
	if action.begins_with("social:comfort:"):
		if not group.ai.can_report_result(id,token) or group.ai.snapshot(id)["active"].get("action_id","") != action: return
		var target := action.trim_prefix("social:comfort:")
		var was_player: bool = bool(group.ai.snapshot(id)["active"].get("player",false))
		var ok := _comfort_available(id,target) and interactions.record(group.social,"comfort",id,target)
		group.ai.report_result(id,token,ok,"world_requirements_changed")
		if ok:
			group.get_state(target).fear = maxf(0.0,group.get_state(target).fear-8.0)
			_log("Один из выживших поддержал товарища.")
		# Autonomous support writes to the journal but must not interrupt the player.
		if was_player: _group_dialogue_outcome(id,target,"comfort",ok)
		return
	if action.begins_with("home:"):
		if not group.ai.can_report_result(id,token) or group.ai.snapshot(id)["active"].get("action_id","") != action: return
		var ok := false
		if actor_zone(id) == "home":
			if action.begins_with("home:visitor:"):
				var visit_id := action.get_slice(":",2)
				var verb := action.get_slice(":",3)
				ok = _actor_at_exit(id,"home") and group._contexts[id].perceived_threat < 0.25 and external.visit_decide(factions,visit_id,verb,inventories[id])
				if ok: _moral_choice(id,visit_id,verb)
				_conversation_outcome(id,"visitor",visit_id,verb,ok)
			elif action == "home:watch": ok = positions[id].distance_to(point("home",Defense.WINDOW)) < 0.01
			elif action == "home:retreat": ok = positions[id].distance_to(point("home","grid_3_1")) < 0.01
			elif action.begins_with("home:defend:"): ok = defense.site.site.combat.defend(id,action.trim_prefix("home:defend:"),home.shelter)
		group.ai.report_result(id,token,ok,"world_requirements_changed")
		return
	if action.begins_with("build:work:"):
		if not group.ai.can_report_result(id,token) or group.ai.snapshot(id)["active"].get("action_id","") != action: return
		var slot := str(group.ai.snapshot(id)["active"].get("target_id",""))
		if construction.action_id(slot) != action:
			group.ai.report_result(id,token,false,"world_requirements_changed")
			return
		var ok: bool = _at_build_site(id,slot) and construction.work(slot,home.shelter)
		group.ai.report_result(id,token,ok,"world_requirements_changed")
		if ok:
			for p in profiles: _refresh(p["id"])
			if construction.remaining(slot) > 0 and group.ai.snapshot(id)["queue"].is_empty():
				group.ai.submit_order(id,action,true)
			elif construction.remaining(slot) == 0: _log("Строительство завершено: "+str(BuildCatalog.entry(construction.sites[slot]["blueprint"]).get("title",slot)))
		return
	if action.begins_with("personal:"):
		if not group.ai.can_report_result(id,token) or group.ai.snapshot(id)["active"].get("action_id","") != action: return
		var ok := false
		if action == "personal:eat": ok = _use_personal(id,"meal","")
		elif action.begins_with("personal:drink:"): ok = _use_personal(id,action.trim_prefix("personal:drink:"),"")
		elif action.begins_with("personal:treat:"): ok = _use_personal(id,"medicine",action.trim_prefix("personal:treat:"))
		group.ai.report_result(id,token,ok,"world_requirements_changed")
		return
	if action.begins_with("npc:"):
		if not group.ai.can_report_result(id,token): return
		var ok: bool = false
		if actor_zone(id) == "site" and group._contexts[id].perceived_threat < 0.25 and world.expeditions.trip(world.expeditions.trip_of(id)).get("location","") == City.SHOP_RUNTIME and world.site_actions.position(id).get("point","") == "shop_box":
			if action == "npc:trade": ok = encounters.trade("shop_contact",world.expeditions.trip_of(id),id,world.expeditions)
			elif action == "npc:decline": ok = encounters.decline("shop_contact")
		group.ai.report_result(id,token,ok,"site_requirements_changed")
		if ok: _log("Встреча в магазине: "+("обмен завершён" if action == "npc:trade" else "отказ от обмена"))
		_conversation_outcome(id,"shop","shop_contact",action.get_slice(":",1),ok)
		return
	if not action.begins_with("preview:move:"): return
	var target: String = action.trim_prefix("preview:move:")
	var p = point("home",target)
	group.ai.report_result(id,token,p != null and positions[id].distance_to(p) < 0.01,"position_changed")

func _tick(_minute: int) -> void:
	for id in destinations.keys():
		var d: Dictionary = destinations[id]
		var s = group.get_state(id)
		if s == null or not s.is_alive():
			destinations.erase(id)
			continue
		var p: Vector2 = positions[id]
		p = p.move_toward(d["point"],1.05 if group.ai.activity(id) == "run" else 0.85)
		positions[id] = p
		if actor_zone(id) == "site":
			world.site_actions.set_position(id,"room",d["target"] if p.distance_to(d["point"]) < 0.01 else "walking")
		if p.distance_to(d["point"]) < 0.01:
			destinations.erase(id)
			group.ai.report_arrival(id,d["token"],true)
	if not pending_departure.is_empty():
		var members: Array[String] = []
		members.assign(pending_departure["members"])
		if _any_dead(members):
			_clear_departure()
			for member in members: group.ai.cancel_orders(member)
			_log("Вылазка отменена: группа потеряла участника.")
		elif _all_at_exit(members,"home"):
			var refused := false
			for actor in members:
				var refusal := Agency.expedition_refusal(group.get_state(actor),float(group._contexts[actor].perceived_threat))
				if not refusal.is_empty():
					_order_failed(actor,"depart",refusal)
					refused = true
			if refused:
				_clear_departure()
			else:
				var location: String = pending_departure["location"]
				_clear_departure()
				var trip: String = world.depart(location,members)
				if trip.is_empty(): _log("Отправление отменено: локация недоступна.")
		else:
			for id in members:
				if _actor_at_exit(id,"home") and not _waiting_at_exit.has(id):
					_waiting_at_exit[id] = bool(group.ai.snapshot(id)["autonomous"])
					group.ai.configure(id,false)
	for trip in pending_exits.keys():
		var members: Array[String] = world.expeditions.living_members(trip)
		if members.is_empty(): pending_exits.erase(trip)
		elif _all_at_exit(members,"site") and world.confirm_site_exit(trip,"exit"): pending_exits.erase(trip)
	var trips: Dictionary = world.expeditions._trips
	var keys: Array = trips.keys()
	keys.sort()
	for id in keys:
		var phase: String = trips[id]["phase"]
		if phase == "awaiting_entry":
			if world.confirm_site_entry(id,"room","exit"):
				factions.discover(str(trips[id]["location"]))
				external.discover(str(trips[id]["location"]))
				# Preview fixture: some seeded shops have a resident with finite supplies.
				if trips[id]["location"] == City.SHOP_RUNTIME and posmod(seed_value,3) != 0 and encounters.discover("shop_contact","preview_shop",clock.elapsed_minutes,{"medicine":1}):
					_log("В магазине замечен незнакомец. У ящика предлагает лекарство за две порции еды.")
				for actor in world.expeditions.living_members(id): positions[actor] = EXIT
				_site_perception(str(trips[id]["location"]))
				for actor in world.expeditions.living_members(id):
					world._update_away_context(actor)
		elif phase == "awaiting_return":
			var members: Array[String] = world.expeditions.living_members(id)
			if world.confirm_return(id,_home_entry_room()):
				for actor in members: _arrive_home(actor)
				_complete_recruitment(id)
	# The world tick ran before survivor locomotion; defense must use the final contact.
	var site := current_site()
	if not site.is_empty():
		_site_perception(site)
		for actor in _site_actors(site): world._update_away_context(actor)
	_defense_tick(_minute)
	factions.step(_minute)
	external.step(_minute,factions,world.expeditions)
	var residents := _home_actors()
	var unsafe: bool = int(defense.info()["inside"]) > 0 or int(defense.info()["nearby"]) > 0
	external.step_visitors(factions,world.expeditions,not residents.is_empty(),home.shelter.wind,home.shelter.daylight,unsafe)
	_social_tick(_minute)
	_agency_tick(_minute)
	for p in profiles: _refresh(p["id"])
	_check_reserves()

func _check_reserves() -> void:
	var targets := {"meal":home.actions.duties.meal_target,"wood":home.actions.duties.wood_reserve,"fuel":home.actions.duties.fuel_reserve,"water":home.actions.duties.water_target}
	var labels := {"meal":"Готовая еда","wood":"Дрова","fuel":"Горючее","water":"Чистая вода"}
	for item in targets:
		var low: bool = home.shelter.stock.amount(item) < int(targets[item])
		if low and not bool(reserve_alerts.get(item,false)):
			_log(labels[item]+": запас ниже цели. Нужны материалы или вылазка.")
		reserve_alerts[item] = low

func _clear_departure() -> void:
	for id in _waiting_at_exit:
		var s = group.get_state(id)
		if s != null and s.is_alive(): group.ai.configure(id,true,bool(_waiting_at_exit[id]))
	_waiting_at_exit.clear()
	pending_departure.clear()

func _actor_at_exit(id: String,where: String) -> bool:
	return actor_zone(id)==where and positions.has(id) and positions[id].distance_to(EXIT)<0.01

func _home_entry_room() -> String:
	return "room"

func _arrive_home(id: String) -> void:
	positions[id] = EXIT

func _all_at_exit(ids: Array[String],zone: String) -> bool:
	if ids.is_empty(): return false
	for id in ids:
		var s = group.get_state(id)
		if s == null or not s.is_alive() or not _actor_at_exit(id,zone): return false
	return true

func _any_dead(ids: Array[String]) -> bool:
	for id in ids:
		var s = group.get_state(id)
		if s == null or not s.is_alive(): return true
	return false

func apply_command(cmd: Dictionary,record: bool = true) -> bool:
	var kind: String = cmd["kind"]
	match kind:
		"order":
			var id: String = cmd["actor"]
			var found: bool = false
			for offer in group.ai.available_offers(id):
				if offer.id == cmd["action"] and offer.enabled and offer.reachable: 
					found = true
					break
			if not found: return false
			if id in pending_departure.get("members",[]): _clear_departure()
			if not group.ai.submit_order(id,cmd["action"],cmd["append"]): return false
			if actor_zone(id) == "home" and str(cmd["action"]).contains("|"): onboarding.mark("order")
			var trip: String = world.expeditions.trip_of(id)
			pending_exits.erase(trip)
		"cancel":
			var id: String = cmd["actor"]
			if not group.ai.cancel_orders(id): return false
			if id in pending_departure.get("members",[]): _clear_departure()
			pending_exits.erase(world.expeditions.trip_of(id))
		"depart":
			if not expedition_blocker().is_empty(): return false
			if not pending_departure.is_empty() or not active_trip().is_empty() or world.expeditions._location_locks.has(cmd["location"]): return false
			var loc := world.expeditions.location(str(cmd["location"]))
			if loc == null or not loc.discovered or not loc.reachable: return false
			var members: Array[String] = []
			members.assign(cmd["members"])
			if members.is_empty() or members.size() > 4 or _any_dead(members): return false
			var seen: Dictionary = {}
			for id in members:
				if seen.has(id): return false
				seen[id] = true
			for id in members:
				if actor_zone(id) != "home" or not group.ai.enabled(id): return false
				var refusal := Agency.expedition_refusal(group.get_state(id),float(group._contexts[id].perceived_threat))
				if not refusal.is_empty():
					_order_failed(id,"depart",refusal)
					return false
			var queued: Array[String] = []
			for id in members:
				if not group.ai.submit_order(id,"preview:move:exit"):
					for prior in queued: group.ai.cancel_orders(prior)
					return false
				queued.append(id)
			pending_departure = {"location":cmd["location"],"members":members}
		"recall":
			if not pending_departure.is_empty():
				for actor in pending_departure["members"]: group.ai.cancel_orders(actor)
				_clear_departure()
			elif not world.expeditions.recall(str(cmd.get("trip",""))): return false
		"exit":
			var trip: String = cmd["trip"]
			var members: Array[String] = world.expeditions.living_members(trip)
			if members.is_empty(): return false
			for id in members:
				if actor_zone(id) != "site": return false
			for id in members: group.ai.submit_order(id,"site:route:exit")
			pending_exits[trip] = true
		_: return false
	if record and _legacy_recording:
		var stored := cmd.duplicate(true)
		stored["minute"] = clock.elapsed_minutes
		commands.append(stored)
	return true

func restore(data: Dictionary) -> bool:
	if not setup(data): return false
	if data.get("version") == 2:
		if data.has("state"):
			if not Snapshot.restore(self,data["state"]): return false
			if not data["state"].has("city_version"): _add_city_locations()
			for id in City.CONTENT:
				if world.expeditions.location(id) == null: return false
			return world.expeditions.location(City.SHOP_RUNTIME) != null
		return data.get("minute") == 0
	if data.get("version") != 1: return false
	_legacy_recording = true
	var index: int = 0
	var history: Array = data["commands"]
	for minute in range(int(data["minute"])+1):
		while index < history.size() and history[index]["minute"] == minute:
			if not apply_command(history[index]): return false
			index += 1
		if minute < data["minute"]: clock.advance(1.0)
	clock.set_speed(data["speed"])
	_legacy_recording = false
	commands.clear()
	return index == history.size()

func save_data() -> Dictionary:
	return {"version":2,"seed":seed_value,"profiles":profiles.duplicate(true),"house":"preview_house","ironman":ironman,"difficulty":difficulty,"campaign_id":campaign_id,"minute":clock.elapsed_minutes,"speed":clock.speed,"state":Snapshot.capture(self)}

func _log(message: String) -> void:
	journal.append({"time":"День %d %02d:%02d" % [clock.day(),clock.hour(),clock.minute()],"text":message})
	if journal.size() > 200: journal.pop_front()
