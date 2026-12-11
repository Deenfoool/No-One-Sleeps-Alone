extends RefCounted
## Abstract game combat, deterministic seeded rolls. Scene owns contact/line of sight.
const Infected = preload("res://scripts/zombies/infected_state.gd")
const Perception = preload("res://scripts/zombies/infected_perception.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Condition = preload("res://scripts/characters/health/health_condition.gd")
const Shelter = preload("res://scripts/core/shelter_state.gd")
const Needs = preload("res://scripts/characters/needs/needs_simulation.gd")
const Pack = preload("res://scripts/inventory/personal_inventory.gd")
const WEAPONS := {
	"unarmed":{"damage":8.0,"chance":0.65,"noise":0.12,"range":1.5,"ammo":false},
	"melee":{"damage":22.0,"chance":0.75,"noise":0.25,"range":1.8,"ammo":false},
	"ranged":{"damage":35.0,"chance":0.65,"noise":1.0,"range":18.0,"ammo":true}
}
const ATTACK_INTERVAL := 2
const BARRIER_DAMAGE := 8.0
const INFECTED_DAMAGE := 14.0
var _rng := RandomNumberGenerator.new()
var _perception := Perception.new()
var _needs := Needs.new()
var _infected: Dictionary = {}
var _survivors: Dictionary = {}
var _observations: Dictionary = {}
var _contacts: Dictionary = {}
var _away: Dictionary = {}
var _equipment: Dictionary = {}
# Runtime references only. The session owns and saves personal inventories.
var personal: Dictionary = {}
var infection_enabled: bool = false
var _last_defense: Dictionary = {}
var _serial: int = 0
var current_minute: int = 0
signal infected_intent(id: String, mode: String, point_id: String)
signal combat_event(event: Dictionary)
signal noise_emitted(actor_id: String, intensity: float)

func _init(seed_value: int = 0) -> void:
	_rng.seed = seed_value

func register_infected(z: Infected) -> bool:
	if z == null or z.id.is_empty() or _infected.has(z.id) or _survivors.has(z.id): return false
	_infected[z.id] = z
	return true

func register_survivor(s: State, weapon: String = "unarmed", skill: float = 0.0) -> bool:
	if s == null or s.survivor_id.is_empty() or _survivors.has(s.survivor_id) or _infected.has(s.survivor_id) or not WEAPONS.has(weapon) or not is_finite(skill): return false
	_survivors[s.survivor_id] = s
	_equipment[s.survivor_id] = {"weapon":weapon,"skill":clampf(skill,0.0,20.0)}
	return true

func remove_survivor(id: String) -> void:
	_survivors.erase(id)
	_equipment.erase(id)
	personal.erase(id)
	_contacts.erase(id)
	_away.erase(id)
	_last_defense.erase(id)

func set_away(id: String,away: bool) -> void:
	if not _survivors.has(id): return
	if away: _away[id] = true
	else: _away.erase(id)
	_contacts.erase(id)
	# Remove observations of that person; scene must submit fresh contact on return.
	for zid in _observations:
		var filtered: Array = []
		for item in _observations[zid]:
			if str(item.get("target_id","")) != id: filtered.append(item)
		_observations[zid] = filtered

func bind_inventory(id: String,pack: Pack) -> bool:
	if not _survivors.has(id) or pack == null: return false
	personal[id] = pack
	return true

func weapon_for(id: String) -> String:
	var pack: Pack = personal.get(id)
	return pack.weapon() if pack != null else str(_equipment.get(id,{}).get("weapon","unarmed"))

func infected(id: String) -> Infected:
	return _infected.get(id) as Infected

func set_observations(id: String, observations: Array) -> bool:
	if not _infected.has(id): return false
	for item in observations:
		if not item is Dictionary: return false
	_observations[id] = observations.duplicate(true)
	return true

func set_contacts(id: String, contacts: Dictionary) -> bool:
	# Survivor-specific perceived targets: infected id -> distance, visible, contact.
	if not _survivors.has(id) or _away.has(id): return false
	for target in contacts:
		if not contacts[target] is Dictionary: return false
		var distance: float = float(contacts[target].get("distance",-1.0))
		if not is_finite(distance) or distance < 0.0: return false
	_contacts[id] = contacts.duplicate(true)
	return true

func set_equipment(id: String, weapon: String, skill: float) -> bool:
	if not _survivors.has(id) or not WEAPONS.has(weapon) or not is_finite(skill): return false
	_equipment[id] = {"weapon":weapon,"skill":clampf(skill,0.0,20.0)}
	return true

func threat_for(id: String) -> float:
	var result: float = 0.0
	var contacts: Dictionary = _contacts.get(id,{})
	for target in contacts:
		var z := infected(target)
		if z == null or not z.is_alive(): continue
		var c: Dictionary = contacts[target]
		if bool(c.get("contact",false)):
			result = 1.0
		elif bool(c.get("visible",false)):
			result = maxf(result,clampf(1.0-float(c["distance"])/30.0,0.0,0.95))
		elif bool(c.get("heard",false)):
			result = maxf(result,0.20)
	return result

func step(minute: int, shelter: Shelter) -> bool:
	if minute != current_minute+1: return false
	current_minute = minute
	var ids: Array = _infected.keys()
	ids.sort()
	for id in ids:
		var z: Infected = _infected[id]
		if not z.is_alive(): continue
		var candidates: Array = []
		for observation in _observations.get(id,[]):
			var target: String = str(observation.get("target_id",""))
			if not target.is_empty():
				var s: State = _survivors.get(target) as State
				if s == null or not s.is_alive() or _away.has(target): continue
			candidates.append(observation)
		var seen := _perception.choose(candidates)
		if seen.is_empty():
			z.target_id = ""
			if current_minute <= z.memory_until and not z.last_known_point.is_empty():
				z.mode = "search"
			else:
				z.mode = "wander"
				z.last_known_point = ""
			infected_intent.emit(id,z.mode,z.last_known_point)
			continue
		z.last_known_point = str(seen["point_id"])
		z.memory_until = current_minute + Perception.MEMORY_MINUTES
		z.target_id = str(seen.get("target_id","")) if seen["visible"] else ""
		z.mode = "pursue" if not z.target_id.is_empty() else "investigate"
		var barrier_id: String = str(seen.get("barrier_id",""))
		if not barrier_id.is_empty() and shelter != null:
			var barrier = shelter.get_object(barrier_id)
			if barrier != null and barrier.kind in ["door","window"] and barrier.usable() and not barrier.opened:
				z.mode = "blocked"
				if bool(seen.get("barrier_contact",false)):
					z.mode = "attack_barrier"
					if current_minute >= z.next_attack_minute:
						z.next_attack_minute = current_minute + ATTACK_INTERVAL
						var damage: float = BARRIER_DAMAGE*z.mobility()*(0.5 if barrier.barricaded else 1.0)
						shelter.damage_object(barrier_id,damage)
						combat_event.emit({"kind":"barrier_hit","actor":id,"target":barrier_id,"damage":damage})
				infected_intent.emit(id,z.mode,z.last_known_point)
				continue
		# Require a fresh clear contact after a breach, not a stale blocked observation.
		if not barrier_id.is_empty():
			infected_intent.emit(id,z.mode,z.last_known_point)
			continue
		if not z.target_id.is_empty() and bool(seen.get("contact",false)) and float(seen.get("distance",999.0)) <= 1.5:
			z.mode = "attack"
			if current_minute >= z.next_attack_minute:
				z.next_attack_minute = current_minute + ATTACK_INTERVAL
				_hit_survivor(z,_survivors[z.target_id])
		infected_intent.emit(id,z.mode,z.last_known_point)
	return true

func _hit_survivor(z: Infected,s: State) -> void:
	if not s.is_alive(): return
	# Each site owns its own serial; never overwrite another site\'s wound.
	_serial += 1
	while s.conditions.has("combat_wound_%d" % _serial): _serial += 1
	var amount: float = INFECTED_DAMAGE*z.mobility()
	if not s.add_condition(Condition.new("combat_wound_%d" % _serial,"injury",12.0,1.0,18.0),amount): return
	if infection_enabled and s.is_alive() and s.n17_minutes < 0 and _rng.randf() < 0.18:
		s.expose_n17()
	combat_event.emit({"kind":"survivor_hit","actor":z.id,"target":s.survivor_id,"damage":amount,"fatal":not s.is_alive()})

func can_defend(id: String,target: String,shelter: Shelter) -> bool:
	var s: State = _survivors.get(id) as State
	var z := infected(target)
	if _away.has(id) or s == null or not s.is_alive() or z == null or not z.is_alive(): return false
	var c: Dictionary = _contacts.get(id,{}).get(target,{})
	if c.is_empty() or not bool(c.get("visible",false)) or bool(c.get("blocked",false)): return false
	var weapon: Dictionary = WEAPONS[weapon_for(id)]
	if float(c["distance"]) > float(weapon["range"]): return false
	if not weapon["ammo"] and not bool(c.get("contact",false)): return false
	if not weapon["ammo"]: return true
	var pack: Pack = personal.get(id)
	return pack.stock.amount("ammo") > 0 if pack != null else (shelter != null and shelter.stock.amount("ammo") > 0)

func defend(id: String,target: String,shelter: Shelter) -> bool:
	if current_minute <= int(_last_defense.get(id,-1)) or not can_defend(id,target,shelter): return false
	var s: State = _survivors[id]
	var z := infected(target)
	var eq: Dictionary = _equipment[id]
	var pack: Pack = personal.get(id)
	var kind := weapon_for(id)
	var weapon: Dictionary = WEAPONS[kind]
	if weapon["ammo"]:
		if pack != null:
			if not pack.spend_ammo(): return false
		elif not shelter.stock.take("ammo",1): return false
	eq["weapon"] = kind
	_last_defense[id] = current_minute
	var chance: float = clampf(float(weapon["chance"])+float(eq["skill"])*0.012-(1.0-_needs.reaction_efficiency(s))*0.35,0.10,0.95)
	var hit: bool = _rng.randf() < chance
	var amount: float = float(weapon["damage"])*lerpf(0.6,1.0,_needs.work_efficiency(s)) if hit else 0.0
	if pack != null:
		amount *= pack.weapon_efficiency()
		if kind != "unarmed" and _rng.randf() < 0.12: pack.wear_weapon()
	if hit: z.damage(amount)
	noise_emitted.emit(id,float(weapon["noise"]))
	combat_event.emit({"kind":"defense","actor":id,"target":target,"hit":hit,"damage":amount,"fatal":not z.is_alive()})
	return true # Attempt completed, even on a miss.

func defense_targets(id: String,shelter: Shelter) -> Array[String]:
	var result: Array[String] = []
	for target in _contacts.get(id,{}):
		if can_defend(id,target,shelter): result.append(target)
	result.sort()
	return result

func snapshot() -> Dictionary:
	var zombies: Dictionary = {}
	for id in _infected: zombies[id] = _infected[id].snapshot()
	return {"minute":current_minute,"infected":zombies,"equipment":_equipment.duplicate(true),"away":_away.duplicate(),"last_defense":_last_defense.duplicate(),"serial":_serial,"rng_state":_rng.state}
