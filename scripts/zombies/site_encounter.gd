extends RefCounted
## Model-independent perception adapter for the current single-room site.
## Replace the visibility/steering queries with scene raycasts and navigation later.
const Infected = preload("res://scripts/zombies/infected_state.gd")
const Location = preload("res://scripts/world/location_state.gd")
const Combat = preload("res://scripts/combat/combat_simulation.gd")
const DIFFICULTY_BONUS := {"easy":-1,"normal":0,"hard":1,"extreme":2}
const NOISE := {"idle":0.04,"sleep":0.0,"rest":0.05,"light_work":0.25,"heavy_work":0.55,"run":0.85}
const SPAWNS := [Vector2(-4,-3.5),Vector2(4,-3.5),Vector2(0,-3.7),Vector2(-4,0),Vector2(4,0)]
const CONTACT := 1.5

static func count(risk: float,difficulty: String,starter_shop: bool = false) -> int:
	var base := 0 if starter_shop else (1 if risk < 0.25 else (2 if risk < 0.6 else 3))
	return clampi(base+int(DIFFICULTY_BONUS.get(difficulty,0)),0,SPAWNS.size())

static func populate(loc: Location,difficulty: String,seed_value: int,starter_shop: bool = false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(count(loc.risk,difficulty,starter_shop)):
		var enemy := Infected.new()
		enemy.id = "infected_%d" % (i+1)
		enemy.position = SPAWNS[i]
		enemy.facing = Vector2.RIGHT.rotated(rng.randf_range(-PI,PI))
		loc.site.combat.register_infected(enemy)

static func point_id(p: Vector2) -> String:
	return "position:%.6f:%.6f" % [p.x,p.y]

static func decode_point(value: String) -> Variant:
	var parts := value.split(":")
	if parts.size() != 3 or parts[0] != "position" or not parts[1].is_valid_float() or not parts[2].is_valid_float(): return null
	var p := Vector2(parts[1].to_float(),parts[2].to_float())
	return p if p.is_finite() else null

static func sees(enemy: Infected,target: Vector2,light: float) -> bool:
	var delta := target-enemy.position
	var distance := delta.length()
	if distance <= CONTACT: return true
	# Current adapter is an open room; no fake wall occlusion.
	return distance <= 2.0+7.0*clampf(light,0.0,1.0) and enemy.facing.dot(delta.normalized()) >= 0.25

static func audible(noise: float,distance: float,wind: float) -> float:
	return clampf(noise,0.0,1.0)*(1.0-0.25*clampf(wind,0.0,1.0))/(1.0+0.4*maxf(0.0,distance))

static func observe(loc: Location,positions: Dictionary,activities: Dictionary) -> void:
	var combat := loc.site.combat
	var room := loc.site.environment.room("room")
	var light := float(room.get("light",0.0))
	var wind := loc.site.environment.wind
	var actors: Array = positions.keys()
	actors.sort()
	var contacts := {}
	for actor in actors: contacts[actor] = {}
	var ids: Array = combat._infected.keys()
	ids.sort()
	for id in ids:
		var enemy := combat.infected(id)
		var observations: Array = []
		if enemy.is_alive():
			for actor in actors:
				var p: Vector2 = positions[actor]
				var distance := enemy.position.distance_to(p)
				var noise := float(NOISE.get(activities.get(actor,"idle"),0.04))
				if combat._last_defense.get(actor,-1) == combat.current_minute:
					var gear: Dictionary = combat._equipment.get(actor,{})
					noise = maxf(noise,float(Combat.WEAPONS.get(gear.get("weapon","unarmed"),{}).get("noise",0.0)))
				var heard := audible(noise,distance,wind)
				var visible := sees(enemy,p,light)
				if visible or heard >= 0.15:
					var observation := {"point_id":point_id(p),"distance":distance,"visible":visible,"audible":heard,"contact":visible and distance <= CONTACT}
					# Hearing exposes only an approximate position, never target identity.
					if visible: observation["target_id"] = actor
					else: observation["point_id"] = point_id(p.snapped(Vector2(1.0,1.0)))
					observations.append(observation)
				var actor_sees := distance <= CONTACT or distance <= 3.0+7.0*clampf(light,0.0,1.0)
				var actor_hears := distance <= 2.5
				if actor_sees or actor_hears:
					contacts[actor][id] = {"distance":distance,"visible":actor_sees,"contact":actor_sees and distance <= CONTACT,"heard":actor_hears,"blocked":false}
		combat.set_observations(id,observations)
	for actor in combat._survivors:
		combat.set_contacts(actor,contacts.get(actor,{}))

static func move(loc: Location,minute: int,occupied: bool) -> void:
	if not occupied: return
	var combat := loc.site.combat
	var ids: Array = combat._infected.keys()
	ids.sort()
	for i in range(ids.size()):
		var enemy := combat.infected(ids[i])
		if not enemy.is_alive(): continue
		var goal = decode_point(enemy.last_known_point)
		if enemy.mode == "wander":
			# Slow, deterministic local wandering. No new RNG calls during simulation.
			var anchor: Vector2 = SPAWNS[i%SPAWNS.size()]
			goal = anchor+Vector2(cos(float(minute+i*7)*0.07),sin(float(minute+i*7)*0.07))*0.6
		if goal == null or enemy.mode in ["attack","blocked","attack_barrier"]: continue
		var delta: Vector2 = goal-enemy.position
		if delta.length() <= 0.05: continue
		enemy.facing = delta.normalized()
		var speed := (0.25 if enemy.mode == "wander" else 0.52)*enemy.mobility()
		enemy.position = enemy.position.move_toward(goal,speed).clamp(Vector2(-4.8,-3.9),Vector2(4.8,3.8))
