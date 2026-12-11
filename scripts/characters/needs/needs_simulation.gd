extends RefCounted
## Deterministic one-game-minute simulation. No frame rate, navigation, or UI dependencies.
const State = preload("res://scripts/characters/survivor_state.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const B = preload("res://scripts/characters/needs/needs_balance.gd")
const Condition = preload("res://scripts/characters/health/health_condition.gd")

func advance_minutes(state: State, context: Context, minutes: int) -> void:
	for i in range(maxi(0, minutes)):
		if not state.is_alive():
			break
		step_minute(state, context)

func step_minute(state: State, context: Context) -> void:
	if not state.is_alive():
		return
	var dt: float = B.HOURS_PER_MINUTE
	var activity: Dictionary = B.ACTIVITY.get(context.activity, B.ACTIVITY["idle"])
	var cold: float = clampf((B.COLD_THRESHOLD - state.body_temperature) / 3.0, 0.0, 1.0)
	var hungry: float = clampf((B.HUNGER_THRESHOLD - state.satiety) / B.HUNGER_THRESHOLD, 0.0, 1.0)
	state.satiety = clampf(state.satiety - float(activity["food"]) * dt, 0.0, 100.0)
	var water_loss := float(B.HYDRATION_DRAIN.get(context.activity,B.HYDRATION_DRAIN["idle"]))
	if state.conditions.has("water_illness") and not state.conditions["water_illness"].treated: water_loss += 2.0
	state.hydration = clampf(state.hydration-water_loss*dt,0.0,100.0)
	var thirsty := clampf((B.THIRST_THRESHOLD-state.hydration)/B.THIRST_THRESHOLD,0.0,1.0)
	var energy_rate: float = float(activity["energy"])
	if energy_rate < 0.0:
		var recovery_factor: float = 1.0
		if context.activity == "sleep":
			recovery_factor -= B.SLEEP_PAIN_PENALTY * state.pain / 100.0
			recovery_factor -= B.SLEEP_FEAR_PENALTY * state.fear / 100.0
			recovery_factor -= B.SLEEP_COLD_PENALTY * cold
			recovery_factor -= clampf(state.grief_penalty, 0.0, 0.45)
			if "insomnia" in state.chronic_conditions:
				recovery_factor *= B.INSOMNIA_SLEEP_FACTOR
		energy_rate *= maxf(0.0, recovery_factor)
	elif state.has_trait("enduring"):
		energy_rate *= B.ENDURING_FATIGUE_FACTOR
	energy_rate += B.HUNGER_ENERGY_EXTRA * hungry + B.COLD_ENERGY_EXTRA * cold + B.THIRST_ENERGY_EXTRA * thirsty
	state.energy = clampf(state.energy - energy_rate * dt, 0.0, 100.0)
	_update_temperature(state, context, float(activity["heat"]), dt)
	_update_fear(state, context, dt)
	_update_morale(state, context, dt)
	_update_conditions(state, dt)
	if state.is_alive() and state.n17_minutes >= 0:
		state.n17_minutes += 1
		if state.n17_stage() >= 1:
			state.energy = maxf(0.0,state.energy-3.0*dt)
			state.fear = minf(100.0,state.fear+2.0*dt)
		if state.n17_stage() >= 2: state.apply_damage(4.0*dt)
	if state.hydration <= 0.001:
		state.apply_damage(B.DEHYDRATION_DAMAGE_PER_HOUR * dt)
	if state.satiety <= 0.001:
		state.apply_damage(B.STARVATION_DAMAGE_PER_HOUR * dt)
	if state.body_temperature < B.COLD_THRESHOLD:
		state.apply_damage((B.COLD_THRESHOLD - state.body_temperature) * B.COLD_DAMAGE_SCALE * dt)
	# Sleep alone never restores health. Treatment grants a bounded recovery budget.
	if state.is_alive() and state.recovery_credit > 0.0 and state.hydration >= 30.0 and state.satiety >= 40.0 and state.body_temperature >= 36.0 and state.fear < B.PANIC_THRESHOLD and context.perceived_threat <= 0.0 and context.activity in ["rest", "sleep"]:
		var healing: float = minf(B.HEALTH_RECOVERY_PER_HOUR * dt, minf(state.recovery_credit, 100.0 - state.health))
		state.health += healing
		state.recovery_credit -= healing
		if state.health >= 99.9999:
			state.health = 100.0
			state.recovery_credit = 0.0

func _update_temperature(state: State, context: Context, activity_heat: float, dt: float) -> void:
	var effective: float = context.ambient_temperature + clampf(context.clothing_insulation, 0.0, 1.0) * B.CLOTHING_WARMTH + activity_heat
	if state.has_trait("cold_sensitive"):
		effective -= B.COLD_SENSITIVE_WARMTH_PENALTY
	var target: float = B.NORMAL_TEMP - clampf((B.COMFORT_AMBIENT - effective) * B.COLD_TARGET_SCALE, 0.0, 9.0)
	# Activity/clothing warmth offsets cold; overheating model is deliberately not included in winter prototype.
	state.body_temperature = clampf(lerpf(state.body_temperature, target, clampf(B.THERMAL_RESPONSE * dt, 0.0, 1.0)), 25.0, 42.0)

func _fear_factor(state: State) -> float:
	var factor: float = 1.0
	if state.has_trait("cowardly"): factor *= B.COWARDLY_FEAR_FACTOR
	if state.has_trait("brave"): factor *= B.BRAVE_FEAR_FACTOR
	if state.has_trait("calm"): factor *= B.CALM_FEAR_FACTOR
	if state.has_trait("anxious"): factor *= B.ANXIOUS_FEAR_FACTOR
	return factor

func _update_fear(state: State, context: Context, dt: float) -> void:
	var light: float = clampf(context.light_level, 0.0, 1.0)
	var company: float = 1.0 if context.has_company() else 0.0
	var threat: float = clampf(context.perceived_threat, 0.0, 1.0)
	var factor: float = _fear_factor(state)
	if threat > 0.0:
		var rise: float = B.THREAT_BASE_RISE + B.THREAT_RISE_SCALE * threat - B.THREAT_LIGHT_REDUCTION * light - B.THREAT_COMPANY_REDUCTION * company
		state.fear = clampf(state.fear + maxf(1.0, rise * factor) * dt, 0.0, 100.0)
		return
	var target: float = clampf(B.DARK_ALONE_FEAR_TARGET * (1.0 - light) * lerpf(1.0, B.DARK_COMPANY_TARGET_FACTOR, company) * factor, 0.0, 100.0)
	var rate: float
	if state.fear < target:
		rate = B.FEAR_SAFE_RISE * (1.0 - 0.5 * light) * (1.0 - 0.5 * company) * factor
	else:
		rate = (B.FEAR_SAFE_RECOVERY + B.LIGHT_RECOVERY_BONUS * light + B.COMPANY_RECOVERY_BONUS * company) / factor
	state.fear = clampf(move_toward(state.fear, target, rate * dt), 0.0, 100.0)

func _update_morale(state: State, context: Context, dt: float) -> void:
	var loss: float = 0.0
	if state.satiety < B.HUNGER_THRESHOLD: loss += B.MORALE_HUNGER_LOSS
	if state.hydration < B.THIRST_THRESHOLD: loss += 0.8
	if state.energy < B.LOW_ENERGY: loss += B.MORALE_EXHAUSTION_LOSS
	if state.fear >= 50.0: loss += B.MORALE_FEAR_LOSS
	if state.pain >= 30.0: loss += B.MORALE_PAIN_LOSS
	if state.body_temperature < B.COLD_THRESHOLD: loss += B.MORALE_COLD_LOSS
	if state.has_trait("pessimistic"): loss *= B.PESSIMISTIC_LOSS_FACTOR
	var gain: float = 0.0
	if context.perceived_threat <= 0.0 and state.satiety >= 40.0 and state.hydration >= 30.0 and state.energy >= 30.0 and state.body_temperature >= 36.0 and state.fear < 30.0 and state.pain < 30.0:
		gain = B.MORALE_COMFORT_RECOVERY
		if context.has_company(): gain += B.MORALE_COMPANY_BONUS
	if state.has_trait("optimistic"): gain *= B.OPTIMISTIC_RECOVERY_FACTOR
	state.change_morale((gain - loss) * dt)

func _update_conditions(state: State, dt: float) -> void:
	var finished: Array[String] = []
	for id in state.conditions:
		var condition: Condition = state.conditions[id]
		state.apply_damage(condition.damage_per_hour * dt)
		# Non-damaging mild conditions may resolve naturally. Ongoing damage requires treatment.
		if condition.treated or condition.damage_per_hour <= 0.0:
			var before: float = condition.recovery_hours_remaining
			if before > 0.0:
				condition.recovery_hours_remaining = maxf(0.0, before - dt)
				condition.pain *= condition.recovery_hours_remaining / before
				if condition.recovery_hours_remaining <= 0.000001:
					finished.append(id)
	for id in finished:
		state.conditions.erase(id)
	state.refresh_pain()

func work_efficiency(state: State) -> float:
	if not state.is_alive(): return 0.0
	var value: float = lerpf(0.45, 1.0, state.energy / 100.0)
	value *= lerpf(0.65, 1.0, state.satiety / 100.0)
	value *= lerpf(0.6,1.0,state.hydration/100.0)
	value *= 1.0 - 0.55 * state.pain / 100.0
	value *= 1.0 - 0.35 * state.fear / 100.0
	value *= lerpf(0.7, 1.0, state.morale / 100.0)
	value *= lerpf(0.5, 1.0, clampf((state.body_temperature - 30.0) / 7.0, 0.0, 1.0))
	value *= 1.0 - clampf(state.grief_penalty, 0.0, 0.45)
	return clampf(value, 0.0, 1.0)

func movement_efficiency(state: State) -> float:
	if not state.is_alive(): return 0.0
	return clampf((1.0 - 0.6 * state.pain / 100.0) * lerpf(0.5, 1.0, state.energy / 100.0) * lerpf(0.5, 1.0, state.health / 100.0), 0.0, 1.0)

func reaction_efficiency(state: State) -> float:
	if not state.is_alive(): return 0.0
	return clampf(lerpf(0.4, 1.0, state.energy / 100.0) * (1.0 - 0.4 * state.fear / 100.0), 0.0, 1.0)

func conflict_risk(state: State) -> float:
	if not state.is_alive(): return 0.0
	var risk: float = 0.45 * (1.0 - state.morale / 100.0) + 0.30 * (1.0 - state.energy / 100.0) + 0.25 * (1.0 - state.satiety / 100.0)
	if state.has_trait("hot_tempered"): risk += 0.15
	if state.has_trait("patient"): risk -= 0.15
	return clampf(risk, 0.0, 1.0)

func critical_flags(state: State) -> Array[String]:
	var flags: Array[String] = []
	if not state.is_alive():
		flags.append("dead")
		return flags
	if state.n17_stage() == 1: flags.append("n17_symptoms")
	elif state.n17_stage() == 2: flags.append("n17_critical")
	if state.satiety <= B.CRITICAL_HUNGER: flags.append("starving")
	if state.hydration <= B.CRITICAL_HYDRATION: flags.append("dehydrated")
	elif state.hydration < B.THIRST_THRESHOLD: flags.append("thirsty")
	if state.energy <= B.LOW_ENERGY: flags.append("exhausted")
	if state.body_temperature <= B.COLD_THRESHOLD: flags.append("hypothermia")
	if state.body_temperature <= B.SEVERE_COLD: flags.append("severe_cold")
	if state.fear >= B.PANIC_THRESHOLD: flags.append("panic")
	if state.morale <= B.LOW_MORALE: flags.append("low_morale")
	if state.pain >= B.HIGH_PAIN: flags.append("severe_pain")
	for condition in state.conditions.values():
		if condition.damage_per_hour > 0.0:
			flags.append("ongoing_damage")
			break
	return flags
