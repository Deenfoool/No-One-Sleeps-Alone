extends SceneTree
const State = preload("res://scripts/characters/survivor_state.gd")
const Social = preload("res://scripts/characters/relationships/social_simulation.gd")
const Needs = preload("res://scripts/characters/needs/needs_simulation.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const Group = preload("res://scripts/core/survivor_simulation.gd")
const Clock = preload("res://scripts/core/game_clock.gd")
var failures: int = 0

func _initialize() -> void:
	test_direction()
	test_decay_and_loss()
	test_intro()
	test_integration()
	print("Social simulation: failures=", failures)
	quit(0 if failures == 0 else 1)

func person(id: String) -> State:
	var state := State.new()
	state.survivor_id = id
	return state

func test_direction() -> void:
	var social := Social.new()
	var a := person("a")
	var b := person("b")
	var c := person("c")
	for state in [a,b,c]:
		check(social.register_survivor(state),"register")
	check(social.notify("rescue1","rescue","a","b",["a","b"],0) == 2,"record rescue")
	check(social.relationship("b","a")["trust"] > 0.0,"recipient trusts rescuer")
	check(social.relationship("a","b")["trust"] == 0.0,"not automatically reciprocal")
	check(social.memories("c").is_empty(),"unaware witness")
	var morale: float = b.morale
	check(social.notify("rescue1","rescue","a","b",["b","b"],0) == 0,"dedup")
	check(is_equal_approx(b.morale,morale),"no repeated morale")
	social.advance_to(60)
	check(social.notify("rescue1","rescue","a","b",["c"],0) == 1,"late witness learns")
	check(social.relationship("c","a")["trust"] == 0.0,"witness not recipient")
	check(social.notify("rescue1","betrayal","a","b",["c"],0) == 0,"event ID immutable")
	check(social.notify("bad","help","a","a",["a"],60) == 0,"no self relation")
	check(social.notify("future","help","a","b",["b"],61) == 0,"no future facts")
	check(social.notify("work1","shared_work","a","b",["a","b"],60) == 2,"mutual work")
	check(social.relationship("a","b")["trust"] > 0.0,"shared work mutual")
	var detached := social.memories("b")
	detached[0]["trust"] = 9999.0
	check(social.relationship("b","a")["trust"] < 100.0,"snapshot detached")
	check(social.notify("insult1","insult","a","b",["b"],60) == 1,"insult recorded")
	check(social.relationship("b","a")["affinity"] < 18.0,"insult lowers affinity")

func test_decay_and_loss() -> void:
	var social := Social.new()
	var a := person("a")
	var b := person("b")
	var c := person("c")
	for state in [a,b,c]:
		social.register_survivor(state)
	for i in range(3):
		social.notify("rescue%d" % i,"rescue","a","b",["b"],0)
	var prior: float = social.relationship("b","a")["trust"]
	social.advance_to(1440)
	check(social.relationship("b","a")["trust"] < prior,"memory decays gradually")
	check(not social.advance_to(0),"time never moves backward")
	check(social.notify("death_early","death","","a",["b"],1440) == 0,"living survivor cannot be declared dead")
	a.apply_damage(100.0)
	var b_morale: float = b.morale
	var c_morale: float = c.morale
	check(social.notify("death_a","death","","a",["b"],1440) == 1,"death learned")
	check(b.morale < b_morale and c.morale == c_morale,"only informed affected")
	check(social.knows_death("b","a") and not social.knows_death("c","a"),"knowledge separate")
	check(social.notify("death_a_again","death","","a",["b"],1440) == 0,"death cannot repeat under new ID")
	social.advance_to(1500)
	check(social.notify("death_a","death","","a",["c"],1440) == 1,"death learned later")
	check(social.grief_penalty("b") > social.grief_penalty("c"),"attachment increases grief")
	b.grief_penalty = social.grief_penalty("b")
	var needs := Needs.new()
	var healthy := person("healthy")
	healthy.energy = b.energy
	healthy.morale = b.morale
	check(needs.work_efficiency(b) < needs.work_efficiency(healthy),"grief impairs work")
	var context := Context.new()
	context.activity = "sleep"
	b.energy = 20.0
	healthy.energy = 20.0
	needs.advance_minutes(b,context,60)
	needs.advance_minutes(healthy,context,60)
	check(b.energy < healthy.energy,"grief impairs sleep")
	social.advance_to(1440 + 8 * 1440)
	check(is_zero_approx(social.grief_penalty("b")),"acute grief fades")
	check(not social.memories("b").is_empty(),"history retained")
	check(social.relationship("b","a")["trust"] > 0.0,"lasting influence")
	social.unregister_survivor("a")
	check(social.knows_death("b","a"),"departure does not erase memory")

func test_intro() -> void:
	var social := Social.new()
	var a := person("a")
	var b := person("b")
	social.register_survivor(a)
	social.register_survivor(b)
	a.apply_intro_state(1)
	b.apply_intro_state(2)
	var morale: float = a.morale
	check(social.apply_intro_memories(["a","b"],0) == 8,"four memories per survivor")
	check(social.apply_intro_memories(["a","b"],0) == 0,"intro idempotent")
	check(is_equal_approx(a.morale,morale),"no duplicate intro morale damage")
	check(social.knows_death("a","intro_fallen_npc"),"fallen NPC known")
	check(not social.knows_death("a","intro_decoy_npc"),"decoy fate unknown")
	check(social.relationship("a","intro_decoy_npc")["trust"] > 0.0,"remembers sacrifice")
	check(social.relationship("a","b")["trust"] == 0.0,"strangers not instant friends")

func test_integration() -> void:
	var clock := Clock.new()
	var group := Group.new()
	var a := person("a")
	var b := person("b")
	check(group.bind_clock(clock),"clock binding")
	check(group.register_survivor(a,Context.new()),"register a")
	check(group.register_survivor(b,Context.new()),"register b")
	check(group.social.notify("help","help","a","b",["b"],0) == 1,"social integration")
	var original: float = group.social.relationship("b","a")["trust"]
	a.apply_damage(100.0)
	group.social.notify("death","death","","a",["b"],0)
	clock.advance(1.0)
	check(b.grief_penalty > 0.0,"grief propagated before needs tick")
	clock.toggle_tactical_pause()
	var frozen: int = group.social.current_minute
	clock.advance(100.0)
	check(group.social.current_minute == frozen,"pause freezes social time")
	clock.toggle_tactical_pause()
	clock.set_speed(4)
	clock.advance(360.0)
	check(group.social.current_minute == 1441,"same game clock")
	check(group.social.relationship("b","a")["trust"] < original,"memory ages in game time")
	group.remove_survivor("b")
	check(not group.social.memories("b").is_empty(),"removal preserves history")
	group.free()
	clock.free()

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)
