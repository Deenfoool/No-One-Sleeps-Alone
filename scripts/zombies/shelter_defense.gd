extends RefCounted
## Finite local population. No calendar attacks, no extra spawns for rich players.
const Location = preload("res://scripts/world/location_state.gd")
const Infected = preload("res://scripts/zombies/infected_state.gd")
const Encounter = preload("res://scripts/zombies/site_encounter.gd")
const Shelter = preload("res://scripts/core/shelter_state.gd")
const WINDOW := "defense_window"
const ENTRY := Vector2(-4.8,0.0)
const POPULATION := {"easy":2,"normal":3,"hard":4,"extreme":5}
var site := Location.new()
var neighbors: Dictionary = {}
var noise: float = 0.0
var combat_noise: float = 0.0
signal warning(message: String)

func setup(world: Shelter,difficulty: String,seed_value: int) -> void:
	site.id = "home_defense"
	site.site.environment = world
	site.site.combat._rng.seed = seed_value
	site.site.combat.infection_enabled = true
	site.site.combat.noise_emitted.connect(_on_noise)
	for i in range(int(POPULATION.get(difficulty,3))):
		var enemy := Infected.new()
		enemy.id = "home_infected_%d" % (i+1)
		enemy.position = ENTRY
		site.site.combat.register_infected(enemy)
		neighbors[enemy.id] = {"phase":"outside","remaining":0,"threshold":0.23+float(i)*0.12,"warned":false}

func _on_noise(_actor: String,intensity: float) -> void:
	combat_noise = maxf(combat_noise,intensity)

func outside_ids() -> Array:
	var result := []
	for id in neighbors:
		if neighbors[id]["phase"] != "inside": result.append(id)
	return result

func sense(actors: Dictionary,activities: Dictionary) -> void:
	var combat := site.site.combat
	Encounter.observe(site,actors,activities,outside_ids())

func step(minute: int,actors: Dictionary,activities: Dictionary,watching: bool) -> void:
	var world := site.site.environment
	var combat := site.site.combat
	var window := world.get_object(WINDOW)
	if window == null: return
	var sealed := window.usable() and not window.opened
	var sound := combat_noise
	combat_noise = 0.0
	for actor in activities:
		sound = maxf(sound,float(Encounter.NOISE.get(activities[actor],0.04)))
	for id in world.object_ids():
		var obj := world.get_object(id)
		if obj.kind == "generator" and obj.switched_on and int(world._burn.get(id,0)) > 0:
			sound = maxf(sound,0.68)
	var outside_sound := sound*(0.6 if sealed else 1.0)*(1.0-0.25*world.wind)
	noise = maxf(outside_sound,maxf(0.0,noise-0.015))
	var ids: Array = neighbors.keys()
	ids.sort()
	for id in ids:
		var record: Dictionary = neighbors[id]
		var enemy := combat.infected(id)
		if not enemy.is_alive(): continue
		match record["phase"]:
			"outside":
				if noise >= float(record["threshold"]):
					record["phase"] = "approach"
					record["remaining"] = 15+ids.find(id)*5
			"approach":
				record["remaining"] = maxi(0,int(record["remaining"])-1)
				if watching and record["remaining"] <= 8 and not record["warned"]:
					record["warned"] = true
					warning.emit("Дежурный заметил приближение заражённого.")
				if record["remaining"] == 0:
					record["phase"] = "barrier"
					if not record["warned"]:
						record["warned"] = true
						warning.emit("Заражённый у окна убежища.")
			"barrier":
				if not sealed:
					record["phase"] = "inside"
					enemy.position = ENTRY
					warning.emit("Заражённый проник в убежище!")
	sense(actors,activities)
	for id in ids:
		var record: Dictionary = neighbors[id]
		if record["phase"] == "barrier" and combat.infected(id).is_alive():
			combat.set_observations(id,[{"point_id":Encounter.point_id(ENTRY),"distance":0.0,"visible":false,"audible":1.0,"barrier_id":WINDOW,"barrier_contact":true}])
	combat.step(minute,world)
	Encounter.move(site,minute,not actors.is_empty(),outside_ids())
	sense(actors,activities)

func visible(actors: Dictionary) -> Dictionary:
	var result := {}
	var combat := site.site.combat
	for actor in actors:
		for id in combat._contacts.get(actor,{}):
			var enemy := combat.infected(id)
			if enemy != null and enemy.is_alive() and combat._contacts[actor][id].get("visible",false):
				result[id] = {"position":enemy.position,"mode":enemy.mode,"health":enemy.health}
	return result

func info() -> Dictionary:
	var nearby := 0
	var inside := 0
	for id in neighbors:
		if not site.site.combat.infected(id).is_alive(): continue
		if neighbors[id]["phase"] == "inside": inside += 1
		elif neighbors[id]["warned"]: nearby += 1
	return {"noise":noise,"nearby":nearby,"inside":inside}

func snapshot() -> Dictionary:
	return {"neighbors":neighbors.duplicate(true),"noise":noise,"combat_noise":combat_noise}

func restore(data: Variant) -> bool:
	if not data is Dictionary or not data.get("neighbors") is Dictionary: return false
	for key in ["noise","combat_noise"]:
		if not data.get(key) is float or not is_finite(data[key]) or data[key] < 0.0 or data[key] > 1.0: return false
	var records: Dictionary = data["neighbors"]
	if records.size() != site.site.combat._infected.size(): return false
	for id in records:
		var r = records[id]
		if site.site.combat.infected(id) == null or not r is Dictionary: return false
		if r.get("phase") not in ["outside","approach","barrier","inside"] or typeof(r.get("remaining")) != TYPE_INT or r["remaining"] < 0 or r["remaining"] > 35 or not r.get("warned") is bool: return false
		if not r.get("threshold") is float or not is_finite(r["threshold"]) or r["threshold"] < 0.0 or r["threshold"] > 1.0: return false
	neighbors = records.duplicate(true)
	noise = data["noise"]
	combat_noise = data["combat_noise"]
	return true
