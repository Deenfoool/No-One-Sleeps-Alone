extends Node
## Opt-in adapter to SurvivorSimulation. The scene owns navigation/knowledge/position.
const Group = preload("res://scripts/core/survivor_simulation.gd")
const Shelter = preload("res://scripts/core/shelter_state.gd")
const Actions = preload("res://scripts/interaction/shelter_actions.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
var shelter := Shelter.new()
var actions: Actions
var _group: Group
var _contexts: Dictionary = {}
var away_actors: Dictionary = {}
var external_offer_actors: Dictionary = {} # CombatRuntime merges offers for these actors.

func bind_group(group: Group) -> bool:
	if group == null or is_instance_valid(_group): return false
	_group = group
	actions = Actions.new(shelter,group.ai)
	group.before_survivor_tick.connect(_on_tick)
	group.ai.result_requested.connect(_on_result)
	return true

func _exit_tree() -> void:
	if is_instance_valid(_group):
		if _group.before_survivor_tick.is_connected(_on_tick): _group.before_survivor_tick.disconnect(_on_tick)
		if _group.ai.result_requested.is_connected(_on_result): _group.ai.result_requested.disconnect(_on_result)

func register_actor(state: State, context: Context, skills: Dictionary = {}, interests: Dictionary = {}) -> bool:
	if not is_instance_valid(_group) or state == null or context == null or _group.get_state(state.survivor_id) != state: return false
	if not actions.register_actor(state,skills,interests): return false
	_contexts[state.survivor_id] = context
	_group.set_context(state.survivor_id,context)
	return true

func remove_actor(id: String) -> void:
	_contexts.erase(id)
	external_offer_actors.erase(id)
	away_actors.erase(id)
	if actions != null: actions.remove_actor(id)

func _on_tick(_minute: int) -> void:
	shelter.step_minute()
	var ids: Array = _contexts.keys()
	ids.sort()
	for id in ids:
		if _group.get_state(id) == null:
			remove_actor(id)
			continue
		if away_actors.has(id): continue
		var c: Context = _contexts[id]
		var room_id: String = actions.location(id)
		var room: Dictionary = shelter.room(room_id)
		c.inside_shelter = not room.is_empty()
		c.ambient_temperature = float(room.get("temperature",shelter.exposed_temperature()))
		c.light_level = float(room.get("light",shelter.daylight))
		c.other_survivors_in_shelter = actions.other_living_in_shelter(id) if c.inside_shelter else 0
		if not external_offer_actors.has(id):
			actions.refresh(id)

func _on_result(actor_id: String, token: String, action_id: String) -> void:
	if _contexts.has(actor_id) and not away_actors.has(actor_id) and not action_id.begins_with("combat:defend:") and not action_id.begins_with("site:") and not action_id.begins_with("preview:move:") and not action_id.begins_with("personal:") and not action_id.begins_with("build:work:") and not action_id.begins_with("home:") and not action_id.begins_with("social:") and not action_id.begins_with("dialogue:"):
		actions.execute_result(actor_id,token,action_id)
