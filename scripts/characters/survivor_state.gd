extends RefCounted
## Eight runtime indicators, independent of visuals. The generated profile is not mutated.
const Profile = preload("res://scripts/characters/survivor_profile.gd")
const Condition = preload("res://scripts/characters/health/health_condition.gd")
const Balance = preload("res://scripts/characters/needs/needs_balance.gd")

var survivor_id: String = ""
var traits: Array[String] = []
var chronic_conditions: Array[String] = []
var health: float = 100.0
var satiety: float = 85.0
var hydration: float = 85.0
var energy: float = 85.0
var body_temperature: float = 37.0
var fear: float = 0.0
var morale: float = 65.0
var pain: float = 0.0
var conditions: Dictionary = {}
# Fictional N-17 progression; -1 means no exposure, otherwise elapsed game minutes.
var n17_minutes: int = -1
# Internal treatment bookkeeping, not an eighth need.
var recovery_credit: float = 0.0
var intro_applied: bool = false
# Derived from remembered loss, not an additional need.
var grief_penalty: float = 0.0

func _init(profile: Profile = null) -> void:
	if profile != null:
		survivor_id = profile.id
		traits.append_array(profile.positive_traits)
		traits.append_array(profile.negative_traits)
		traits.append_array(profile.mixed_traits)
		chronic_conditions.assign(profile.health_conditions)

func is_alive() -> bool:
	return health > 0.0

func expose_n17() -> bool:
	if not is_alive() or n17_minutes >= 0: return false
	n17_minutes = 0
	return true

func n17_stage() -> int:
	if n17_minutes < 360: return 0
	if n17_minutes < 1440: return 1
	return 2

func has_trait(id: String) -> bool:
	return id in traits

func apply_damage(amount: float) -> void:
	if amount > 0.0 and is_alive():
		health = maxf(0.0, health - amount)

func eat(amount: float = Balance.MEAL_SATIETY) -> bool:
	# Caller must reserve/consume actual food before invoking; no inventory yet.
	if not is_alive() or amount <= 0.0 or satiety >= 100.0:
		return false
	satiety = clampf(satiety + amount, 0.0, 100.0)
	return true

func drink(unsafe_water: bool = false) -> bool:
	# Gameplay-only illness and hydration, not a medical model.
	if not is_alive() or hydration >= 100.0: return false
	hydration = minf(100.0,hydration+Balance.DRINK_HYDRATION)
	if unsafe_water:
		const ILLNESS := "water_illness"
		if conditions.has(ILLNESS):
			var existing: Condition = conditions[ILLNESS]
			existing.treated = false
			existing.damage_per_hour = 0.6
			existing.recovery_hours_remaining = maxf(existing.recovery_hours_remaining,18.0)
			existing.pain = maxf(existing.pain,12.0)
			refresh_pain()
		else:
			add_condition(Condition.new(ILLNESS,"water_illness",12.0,0.6,18.0))
	return true

func change_morale(amount: float) -> void:
	if is_alive():
		morale = clampf(morale + amount, 0.0, 100.0)

func add_condition(condition: Condition, initial_damage: float = 0.0) -> bool:
	if not is_alive() or condition == null or condition.id.is_empty() or conditions.has(condition.id):
		return false
	# Keep per-survivor ownership; two actors cannot share the same mutable condition.
	var owned := Condition.new(condition.id, condition.kind, condition.pain,
		condition.damage_per_hour, condition.recovery_hours_remaining)
	owned.treated = condition.treated
	conditions[owned.id] = owned
	apply_damage(maxf(0.0, initial_damage))
	refresh_pain()
	return true

func treat_condition(id: String, recoverable_health: float = 0.0) -> bool:
	# A successful abstract treatment action; resources/skill checks belong to action executor.
	if not is_alive() or not conditions.has(id):
		return false
	var condition: Condition = conditions[id]
	if condition.treated:
		return false
	condition.treated = true
	condition.damage_per_hour = 0.0
	recovery_credit = minf(100.0 - health, recovery_credit + maxf(0.0, recoverable_health))
	return true

func refresh_pain() -> void:
	var total: float = 0.0
	for condition in conditions.values():
		total += condition.pain
	pain = clampf(total, 0.0, 100.0)

func apply_intro_state(seed_value: int) -> bool:
	# Both watched and skipped cutscene call this once. Values provisional.
	if intro_applied or not is_alive():
		return false
	intro_applied = true
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	satiety = rng.randf_range(45.0, 65.0)
	energy = rng.randf_range(25.0, 45.0)
	body_temperature = rng.randf_range(35.5, 36.4)
	fear = rng.randf_range(55.0, 75.0)
	morale = rng.randf_range(40.0, 60.0)
	# No additional RNG draws: existing injury generation remains reproducible.
	hydration = clampf(satiety+5.0,0.0,100.0)
	if rng.randf() < 0.55:
		add_condition(Condition.new("intro_bruise", "bruise", rng.randf_range(8.0, 18.0), 0.0, 12.0),
			rng.randf_range(3.0, 10.0))
	return true

func snapshot() -> Dictionary:
	var condition_data: Dictionary = {}
	for id in conditions:
		condition_data[id] = conditions[id].to_dict()
	return {"survivor_id":survivor_id, "health":health, "satiety":satiety, "hydration":hydration, "energy":energy,
		"body_temperature":body_temperature, "fear":fear, "morale":morale, "pain":pain,
		"traits":traits.duplicate(), "chronic_conditions":chronic_conditions.duplicate(),
		"conditions":condition_data, "n17_minutes":n17_minutes, "recovery_credit":recovery_credit, "intro_applied":intro_applied, "grief_penalty":grief_penalty}
