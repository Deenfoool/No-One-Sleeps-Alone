extends RefCounted
## Provisional tuning. Larger tiers preempt; within a tier utility decides only when idle.
const State = preload("res://scripts/characters/survivor_state.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const Offer = preload("res://scripts/characters/ai/action_offer.gd")
const THREAT := 0.65
const PANIC_THREAT := 0.25
const CRITICAL_FOOD := 10.0
const Balance = preload("res://scripts/characters/needs/needs_balance.gd")
const CRITICAL_ENERGY := 12.0
const CRITICAL_TEMP := 35.0
const CRITICAL_HEALTH := 30.0
const SAFE_TIER := 400
const CRITICAL_TIER := 300
const PLAYER_TIER := 200
const NORMAL_TIER := 100
const MIN_UTILITY := 15.0

func danger(state: State, context: Context) -> bool:
	return context.perceived_threat >= THREAT or (state.fear >= 80.0 and context.perceived_threat >= PANIC_THREAT)

func ongoing_damage(state: State) -> bool:
	for condition in state.conditions.values():
		if condition.damage_per_hour > 0.0:
			return true
	return false

func tier(state: State, context: Context, offer: Offer, player: bool) -> int:
	if offer.kind == "defend" and (player or offer.assigned) and danger(state,context) and state.fear < 90.0:
		return SAFE_TIER + 10
	if offer.kind == "escape" and danger(state,context):
		return SAFE_TIER
	if offer.kind == "drink" and state.hydration <= Balance.CRITICAL_HYDRATION:
		return CRITICAL_TIER
	if offer.kind == "eat" and state.satiety <= CRITICAL_FOOD:
		return CRITICAL_TIER
	if offer.kind in ["sleep","rest"] and state.energy <= CRITICAL_ENERGY:
		return CRITICAL_TIER
	if offer.kind == "warm" and state.body_temperature <= CRITICAL_TEMP:
		return CRITICAL_TIER
	if offer.kind == "treat" and (ongoing_damage(state) or state.health <= CRITICAL_HEALTH):
		return CRITICAL_TIER
	return PLAYER_TIER if player else NORMAL_TIER

func score(state: State, context: Context, offer: Offer, opinion: Dictionary) -> float:
	var value: float = 0.0
	match offer.kind:
		"interact":
			value = 30.0 if offer.assigned else 0.0
		"defend":
			value = 75.0 if offer.assigned else 0.0
		"escape":
			value = 100.0 if danger(state,context) else 0.0
		"drink":
			value = maxf(0.0,65.0-state.hydration)*1.6
		"eat":
			value = maxf(0.0,65.0-state.satiety)*1.5
		"sleep":
			value = maxf(0.0,75.0-state.energy)*1.35
		"rest":
			value = maxf(0.0,55.0-state.energy)*0.9 + state.pain*0.2
		"warm":
			value = maxf(0.0,36.8-state.body_temperature)*25.0
		"treat":
			value = (100.0-state.health)*0.6 + state.pain*0.5
			if ongoing_damage(state):
				value += 45.0
		"work":
			value = 38.0 if offer.assigned else 12.0
			value += clampf(offer.skill_level,0.0,20.0)*0.6 + clampi(offer.interest,0,2)*5.0
			value -= (100.0-state.energy)*0.18 + (100.0-state.morale)*0.12
			if state.has_trait("hardworking"): value += 12.0
			if state.has_trait("lazy"): value -= 12.0
		"comfort","help":
			value = 18.0 + clampf(float(opinion.get("affinity",0.0)),-100.0,100.0)*0.2
			if state.has_trait("empathetic"): value += 12.0
			if state.has_trait("caring"): value += 10.0
			if state.has_trait("selfless"): value += 8.0
			if state.has_trait("withdrawn"): value -= 12.0
		_:
			value = 0.0
	var risk_factor: float = 35.0 + state.fear*0.25
	if state.has_trait("cowardly"): risk_factor *= 1.4
	if state.has_trait("brave"): risk_factor *= 0.75
	return value + clampf(offer.duty_bonus,0.0,48.0) - float(offer.travel_minutes)*0.8 - clampf(offer.risk,0.0,1.0)*risk_factor
