extends SceneTree
const AI = preload("res://scripts/characters/ai/action_controller.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const Offer = preload("res://scripts/characters/ai/action_offer.gd")
const Clock = preload("res://scripts/core/game_clock.gd")
const Adapter = preload("res://scripts/interaction/navigation_actor.gd")
var failures: int = 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	var ai := AI.new()
	var state := State.new()
	state.survivor_id = "a"
	ai.register_actor(state)
	ai.configure("a",true,false)
	var offer := Offer.new()
	offer.id = "go"
	offer.kind = "move"
	offer.target_id = "missing"
	ai.set_offers("a",[offer])
	var clock := Clock.new()
	var body := CharacterBody3D.new()
	var agent := NavigationAgent3D.new()
	var adapter := Adapter.new()
	root.add_child(body)
	body.add_child(agent)
	body.add_child(adapter)
	adapter.body = body
	adapter.agent = agent
	check(adapter.bind_actor(ai,clock,"a",{}),"bind navigation bridge")
	ai.submit_order("a","go")
	ai.sync_time(1)
	ai.tick_actor("a",Context.new(),null)
	check(ai.snapshot("a")["active"].is_empty(),"missing target fails instead of teleport")
	check(ai.snapshot("a")["last_reason"] == "path_failed","failure reason")
	check(body.position == Vector3.ZERO,"body not moved")
	body.free()
	clock.free()
	print("Navigation contract: failures=",failures)
	quit(0 if failures == 0 else 1)
