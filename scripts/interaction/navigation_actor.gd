extends Node
## Opt-in adapter for the real 3D scenes. The preview grid is not replaced.
## Body origin must be at feet; markers identify actual reachable interaction points.
const AI = preload("res://scripts/characters/ai/action_controller.gd")
const Clock = preload("res://scripts/core/game_clock.gd")
@export var body: CharacterBody3D
@export var agent: NavigationAgent3D
@export var walking_speed: float = 1.8
@export var arrival_distance: float = 0.3
@export var gravity: float = 9.8
var _ai: AI
var _clock: Clock
var _actor: String = ""
var _markers: Dictionary = {}
var _token: String = ""
var _target_id: String = ""
var _target: Vector3
var _path_requested: bool = false

func _ready() -> void:
	set_physics_process(not _token.is_empty())

func bind_actor(controller: AI,clock: Clock,actor_id: String,markers: Dictionary) -> bool:
	if controller == null or clock == null or actor_id.is_empty() or _ai != null or not is_instance_valid(body) or not is_instance_valid(agent): return false
	if agent.get_parent() != body: return false
	if not is_finite(walking_speed) or walking_speed <= 0.0 or not is_finite(arrival_distance) or arrival_distance <= 0.0: return false
	_ai = controller
	_clock = clock
	_actor = actor_id
	_markers = markers.duplicate()
	agent.avoidance_enabled = false # optional avoidance is a separate integration
	agent.target_desired_distance = arrival_distance
	_ai.travel_requested.connect(_on_travel)
	_ai.action_finished.connect(_on_finished)
	# On scene reload a saved travelling action may exist without a new signal.
	var active: Dictionary = _ai.snapshot(_actor).get("active",{})
	if active.get("phase") == "travel":
		_on_travel(_actor,active["token"],active["target_id"])
	return true

func _exit_tree() -> void:
	if _ai != null:
		if _ai.travel_requested.is_connected(_on_travel): _ai.travel_requested.disconnect(_on_travel)
		if _ai.action_finished.is_connected(_on_finished): _ai.action_finished.disconnect(_on_finished)
	_stop()

func _on_travel(actor_id: String,token: String,target_id: String) -> void:
	if actor_id != _actor: return
	var marker = _markers.get(target_id)
	if not marker is Node3D or not is_instance_valid(marker):
		_ai.report_arrival(actor_id,token,false)
		return
	_token = token
	_target_id = target_id
	_target = marker.global_position
	_path_requested = false
	set_physics_process(true)

func _on_finished(actor_id: String,token: String,_action_id: String,_reason: String) -> void:
	if actor_id == _actor and token == _token: _stop()

func _stop() -> void:
	_token = ""
	_target_id = ""
	_path_requested = false
	if is_instance_valid(body): body.velocity = Vector3.ZERO
	set_physics_process(false)

func _finish(success: bool) -> void:
	var token: String = _token
	_stop()
	if not token.is_empty() and _ai != null: _ai.report_arrival(_actor,token,success)

func _physics_process(delta: float) -> void:
	if _token.is_empty() or _ai == null or not is_instance_valid(_clock) or not is_instance_valid(body) or not is_instance_valid(agent):
		_stop()
		return
	if not _ai.is_travelling(_actor,_token):
		_stop()
		return
	if _clock.tactical_paused:
		body.velocity = Vector3.ZERO
		return
	var marker = _markers.get(_target_id)
	if not marker is Node3D or not is_instance_valid(marker):
		_finish(false)
		return
	var fresh: bool = not _path_requested
	if fresh:
		var map := agent.get_navigation_map()
		if not map.is_valid() or NavigationServer3D.map_get_iteration_id(map) == 0: return
		_target = marker.global_position
		agent.target_position = _target
		_path_requested = true
	if marker.global_position.distance_to(_target) > arrival_distance:
		# Marker moved; request once on the next physics frame, not every frame.
		_path_requested = false
		body.velocity = Vector3.ZERO
		return
	if body.global_position.distance_to(marker.global_position) <= arrival_distance:
		_finish(true)
		return
	if not fresh and agent.is_navigation_finished():
		# End of an incomplete path is NOT arrival.
		_finish(false)
		return
	# Exactly one path update per physics frame.
	var next := agent.get_next_path_position()
	if agent.is_navigation_finished():
		_finish(body.global_position.distance_to(marker.global_position) <= arrival_distance)
		return
	var direction := next-body.global_position
	direction.y = 0.0
	var desired: Vector3 = direction.normalized()*minf(walking_speed*float(_clock.speed),direction.length()/maxf(delta,0.0001))
	body.velocity.x = desired.x
	body.velocity.z = desired.z
	if body.is_on_floor(): body.velocity.y = 0.0
	else: body.velocity.y -= gravity*delta
	body.move_and_slide()
