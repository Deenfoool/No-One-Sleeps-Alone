extends Node
## Campaign adapter. Attach explicitly to a GameClock and register survivors once gameplay starts.
## Every tick uses the latest context. No automatic demo roster or scene coupling.
const State = preload("res://scripts/characters/survivor_state.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const Needs = preload("res://scripts/characters/needs/needs_simulation.gd")
const Social = preload("res://scripts/characters/relationships/social_simulation.gd")

signal survivor_updated(survivor_id: String)
var _clock: Node
var _states: Dictionary = {}
var _contexts: Dictionary = {}
var _needs := Needs.new()
var social := Social.new()

func bind_clock(clock: Node) -> bool:
	if clock == null or not clock.has_signal("minute_changed") or not ("elapsed_minutes" in clock):
		return false
	if not social.advance_to(int(clock.get("elapsed_minutes"))):
		return false
	unbind_clock()
	_clock = clock
	_clock.connect("minute_changed", _on_minute_changed)
	return true

func unbind_clock() -> void:
	if is_instance_valid(_clock) and _clock.is_connected("minute_changed", _on_minute_changed):
		_clock.disconnect("minute_changed", _on_minute_changed)
	_clock = null

func _exit_tree() -> void:
	unbind_clock()

func register_survivor(state: State, context: Context) -> bool:
	if state == null or context == null or state.survivor_id.is_empty() or _states.has(state.survivor_id):
		return false
	if not social.register_survivor(state):
		return false
	_states[state.survivor_id] = state
	_contexts[state.survivor_id] = context
	return true

func remove_survivor(id: String) -> void:
	social.unregister_survivor(id)
	_states.erase(id)
	_contexts.erase(id)

func get_state(id: String) -> State:
	return _states.get(id) as State

func set_context(id: String, context: Context) -> bool:
	if not _states.has(id) or context == null:
		return false
	_contexts[id] = context
	return true

func _on_minute_changed(_day: int, _hour: int, _minute: int) -> void:
	if not social.advance_to((_day - 1) * 1440 + _hour * 60 + _minute):
		return
	var ids: Array = _states.keys()
	ids.sort()
	for id in ids:
		if _states.has(id) and _contexts.has(id):
			var state: State = _states[id]
			if state.is_alive():
				state.grief_penalty = social.grief_penalty(id)
			_needs.step_minute(state, _contexts[id])
	for id in ids:
		if _states.has(id):
			survivor_updated.emit(id)
