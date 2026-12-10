extends Node
## Opt-in adapter. Attach after ShelterRuntime; world owns actual positions and observations.
const Group = preload("res://scripts/core/survivor_simulation.gd")
const ShelterRuntime = preload("res://scripts/core/shelter_runtime.gd")
const Combat = preload("res://scripts/combat/combat_simulation.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const Offer = preload("res://scripts/characters/ai/action_offer.gd")
var combat: Combat
var _group: Group
var _home: ShelterRuntime
var _contexts: Dictionary = {}
var _background: Dictionary = {}
var _away: Dictionary = {}

func bind_group(group: Group, home: ShelterRuntime, seed_value: int = 0) -> bool:
	if group == null or home == null or home.actions == null or is_instance_valid(_group): return false
	_group = group
	_home = home
	combat = Combat.new(seed_value)
	combat.current_minute = group.social.current_minute
	group.after_world_tick.connect(_on_tick)
	group.ai.result_requested.connect(_on_result)
	return true

func _exit_tree() -> void:
	if is_instance_valid(_group):
		if _group.after_world_tick.is_connected(_on_tick): _group.after_world_tick.disconnect(_on_tick)
		if _group.ai.result_requested.is_connected(_on_result): _group.ai.result_requested.disconnect(_on_result)
	if is_instance_valid(_home):
		for id in _contexts:
			_home.external_offer_actors.erase(id)

func register_actor(state: State, context: Context, weapon: String = "unarmed", skill: float = 0.0) -> bool:
	if not is_instance_valid(_group) or state == null or context == null or _group.get_state(state.survivor_id) != state: return false
	if not combat.register_survivor(state,weapon,skill): return false
	_contexts[state.survivor_id] = context
	_home.external_offer_actors[state.survivor_id] = true
	_background[state.survivor_id] = 0.0
	_group.set_context(state.survivor_id,context)
	return true

func set_background_threat(id: String, value: float) -> bool:
	if not _contexts.has(id) or not is_finite(value): return false
	_background[id] = clampf(value,0.0,1.0)
	return true

func set_away(id: String,away: bool) -> void:
	if not _contexts.has(id): return
	if away: _away[id] = true
	else: _away.erase(id)
	combat.set_away(id,away)

func refresh_offers(id: String) -> bool:
	if not _contexts.has(id) or _away.has(id): return false
	var offers: Array = _home.actions.offers_for(id)
	for target in combat.defense_targets(id,_home.shelter):
		var o := Offer.new()
		o.id = "combat:defend:"+target
		o.target_id = target
		o.kind = "defend"
		o.autonomous = _group.ai.combat_mode(id) == "defend"
		o.assigned = o.autonomous
		o.activity = "heavy_work"
		o.duration_minutes = 1
		offers.append(o)
	return _group.ai.set_offers(id,offers)

func _on_tick(minute: int) -> void:
	var ids: Array = _contexts.keys()
	for id in ids:
		if _group.get_state(id) == null:
			combat.remove_survivor(id)
			_home.external_offer_actors.erase(id)
			_contexts.erase(id)
			_background.erase(id)
			_away.erase(id)
	combat.step(minute,_home.shelter)
	ids = _contexts.keys()
	ids.sort()
	for id in ids:
		if _away.has(id): continue
		var c: Context = _contexts[id]
		c.perceived_threat = maxf(float(_background[id]),combat.threat_for(id))
		refresh_offers(id)

func _on_result(actor: String, token: String, action: String) -> void:
	if not action.begins_with("combat:defend:") or not _contexts.has(actor) or _away.has(actor): return
	if not _group.ai.can_report_result(actor,token): return
	var target: String = action.trim_prefix("combat:defend:")
	var success: bool = combat.defend(actor,target,_home.shelter)
	_group.ai.report_result(actor,token,success,"combat_target_unavailable")
