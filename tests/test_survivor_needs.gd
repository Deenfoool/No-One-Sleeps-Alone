extends SceneTree
const State = preload("res://scripts/characters/survivor_state.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const Needs = preload("res://scripts/characters/needs/needs_simulation.gd")
const Condition = preload("res://scripts/characters/health/health_condition.gd")
const Clock = preload("res://scripts/core/game_clock.gd")
const Group = preload("res://scripts/core/survivor_simulation.gd")
const Generator = preload("res://scripts/characters/survivor_generator.gd")

var failures: int = 0
var sim := Needs.new()

func _initialize() -> void:
	test_food_sleep_activity()
	test_cold_and_pain()
	test_fear()
	test_morale_and_traits()
	test_health()
	test_intro()
	test_clock_integration()
	print("Survivor needs tests: failures=", failures)
	quit(0 if failures == 0 else 1)

func test_food_sleep_activity() -> void:
	var c := Context.new()
	var a := State.new()
	var b := State.new()
	sim.advance_minutes(a, c, 60)
	c.activity = "run"
	sim.advance_minutes(b, c, 60)
	check(b.satiety < a.satiety and b.energy < a.energy, "running consumes more food/energy")
	check(a.eat() and a.satiety <= 100.0, "meal restores bounded satiety")
	check(not a.eat(), "cannot eat when full")
	var sleeper := State.new()
	sleeper.energy = 0.0
	c.activity = "sleep"
	sim.advance_minutes(sleeper, c, 480)
	check(sleeper.energy >= 99.0, "eight hours of comfortable sleep")
	var starving := State.new()
	starving.satiety = 0.0
	c.activity = "idle"
	sim.advance_minutes(starving, c, 60)
	check(starving.health < 100.0 and starving.energy < a.energy, "starvation costs health and energy")

func test_cold_and_pain() -> void:
	var c := Context.new()
	var naked := State.new()
	var dressed := State.new()
	c.ambient_temperature = -20.0
	c.clothing_insulation = 0.0
	sim.advance_minutes(naked, c, 360)
	c.clothing_insulation = 1.0
	sim.advance_minutes(dressed, c, 360)
	check(naked.body_temperature < dressed.body_temperature, "clothing helps against cold")
	check(naked.health < dressed.health and naked.energy < dressed.energy, "cold harms health and energy")
	check("hypothermia" in sim.critical_flags(naked), "cold flag")
	var healthy := State.new()
	var injured := State.new()
	injured.add_condition(Condition.new("wound", "injury", 70.0, 0.0, 24.0))
	healthy.energy = 20.0
	injured.energy = 20.0
	c = Context.new()
	c.activity = "sleep"
	sim.advance_minutes(healthy, c, 120)
	sim.advance_minutes(injured, c, 120)
	check(injured.energy < healthy.energy, "pain impairs sleep")
	check(sim.movement_efficiency(injured) < sim.movement_efficiency(healthy), "pain impairs movement")
	check(sim.work_efficiency(injured) < sim.work_efficiency(healthy), "pain impairs work")

func test_fear() -> void:
	var fears: Array[float] = []
	for light in [0.0, 1.0]:
		for company in [0, 1]:
			var s := State.new()
			var c := Context.new()
			c.light_level = light
			c.other_survivors_in_shelter = company
			s.fear = 30.0
			sim.advance_minutes(s, c, 60)
			fears.append(s.fear)
	check(fears[0] > fears[1] and fears[1] > fears[3] and fears[2] > fears[3], "light and company reduce fear")
	check(fears[2] < fears[0], "light alone helps")
	var safe := State.new()
	var c := Context.new()
	safe.fear = 60.0
	sim.advance_minutes(safe, c, 240)
	check(is_zero_approx(safe.fear), "safe lit company fear reaches zero gradually")
	c.perceived_threat = 1.0
	sim.advance_minutes(safe, c, 60)
	check(safe.fear > 0.0, "threat grows fear despite light/company")
	c.perceived_threat = 0.0
	c.light_level = 0.0
	c.other_survivors_in_shelter = 0
	safe.fear = 0.0
	sim.advance_minutes(safe, c, 60)
	check(safe.fear > 0.0, "darkness and solitude accumulate fear")
	c.other_survivors_in_shelter = 1
	var before: float = safe.fear
	c.light_level = 1.0
	sim.advance_minutes(safe, c, 60)
	check(safe.fear < before, "restoring light and company helps")
	var brave := State.new()
	var coward := State.new()
	brave.traits.append("brave")
	coward.traits.append("cowardly")
	c.perceived_threat = 0.7
	sim.advance_minutes(brave, c, 30)
	sim.advance_minutes(coward, c, 30)
	check(coward.fear > brave.fear, "personality modifies fear")
	var outside := State.new()
	var alone := State.new()
	c.perceived_threat = 0.0
	c.light_level = 0.0
	c.inside_shelter = false
	sim.advance_minutes(outside, c, 60)
	c.inside_shelter = true
	c.other_survivors_in_shelter = 0
	sim.advance_minutes(alone, c, 60)
	check(is_equal_approx(outside.fear, alone.fear), "people inside do not comfort survivor outside")

func test_morale_and_traits() -> void:
	var c := Context.new()
	var comfortable := State.new()
	var distressed := State.new()
	distressed.energy = 5.0
	distressed.satiety = 5.0
	distressed.fear = 90.0
	c.activity = "idle"
	sim.advance_minutes(comfortable, c, 60)
	c.perceived_threat = 1.0
	sim.advance_minutes(distressed, c, 60)
	check(distressed.morale < comfortable.morale, "bad conditions lower morale")
	check(sim.conflict_risk(distressed) > sim.conflict_risk(comfortable), "bad conditions raise conflict risk")
	check(sim.reaction_efficiency(distressed) < sim.reaction_efficiency(comfortable), "fatigue and fear impair reaction")
	check("panic" in sim.critical_flags(distressed), "panic flag")
	var regular := State.new()
	var resilient := State.new()
	resilient.traits.append("enduring")
	c.perceived_threat = 0.0
	c.activity = "heavy_work"
	sim.advance_minutes(regular, c, 60)
	sim.advance_minutes(resilient, c, 60)
	check(resilient.energy > regular.energy, "enduring trait reduces fatigue")
	var normal_sleep := State.new()
	var insomnia_sleep := State.new()
	normal_sleep.energy = 0.0
	insomnia_sleep.energy = 0.0
	insomnia_sleep.chronic_conditions.append("insomnia")
	c.activity = "sleep"
	sim.advance_minutes(normal_sleep, c, 120)
	sim.advance_minutes(insomnia_sleep, c, 120)
	check(insomnia_sleep.energy < normal_sleep.energy, "insomnia reduces sleep recovery")

func test_health() -> void:
	var c := Context.new()
	c.activity = "sleep"
	var s := State.new()
	s.add_condition(Condition.new("bleed", "injury", 60.0, 3.0, 4.0), 15.0)
	sim.advance_minutes(s, c, 60)
	check(s.health < 85.0, "ongoing damage")
	check("ongoing_damage" in sim.critical_flags(s), "damage flag")
	var before: float = s.health
	check(s.treat_condition("bleed", 10.0), "treatment accepted")
	check(not s.treat_condition("bleed", 10.0), "cannot duplicate treatment credits")
	check(is_equal_approx(s.health, before), "no instant health recovery")
	sim.advance_minutes(s, c, 120)
	check(s.health > before and s.health <= before + 2.0001, "bounded gradual healing")
	check(s.pain < 60.0, "treated pain decreases")
	var untreated := State.new()
	untreated.apply_damage(15.0)
	sim.advance_minutes(untreated, c, 120)
	check(is_equal_approx(untreated.health, 85.0), "sleep alone never heals health")
	untreated.apply_damage(999.0)
	var snapshot := untreated.snapshot()
	sim.advance_minutes(untreated, c, 1440)
	check(not untreated.is_alive() and not untreated.eat() and untreated.snapshot() == snapshot, "death terminal")
	var external := Condition.new("owned", "bruise", 10.0, 0.0, 3.0)
	var owner := State.new()
	check(owner.add_condition(external), "condition accepted")
	external.pain = 99.0
	check(is_equal_approx(owner.pain, 10.0), "condition ownership independent")
	check(not owner.add_condition(external), "duplicate condition rejected")

func test_intro() -> void:
	var p := Generator.new(77).roll()
	var a := State.new(p)
	var b := State.new(p)
	check(a.apply_intro_state(123) and b.apply_intro_state(123), "intro applied")
	check(a.snapshot() == b.snapshot(), "same intro state on skip or playback")
	check(not a.apply_intro_state(456), "intro idempotent")
	check(a.fear >= 55.0 and a.energy <= 45.0 and a.body_temperature < 37.0, "intro starting consequences")

func test_clock_integration() -> void:
	var clock := Clock.new()
	var adapter := Group.new()
	var a := State.new()
	a.survivor_id = "a"
	var c := Context.new()
	check(adapter.bind_clock(clock), "clock binding")
	check(adapter.register_survivor(a, c), "register survivor")
	check(not adapter.register_survivor(a, c), "duplicate survivor rejected")
	var reference := State.new()
	sim.advance_minutes(reference, c, 60)
	clock.advance(15.0)
	clock.set_speed(2)
	clock.advance(10.5)
	clock.set_speed(4)
	clock.advance(6.0)
	check(a.snapshot()["satiety"] == reference.snapshot()["satiety"], "x1 x2 x4 same 60 game minutes")
	check(a.snapshot()["energy"] == reference.snapshot()["energy"], "speed invariant energy")
	clock.toggle_tactical_pause()
	var before := a.snapshot()
	clock.advance(60.0)
	check(a.snapshot() == before, "tactical pause freezes needs")
	clock.toggle_tactical_pause()
	adapter.unbind_clock()
	clock.advance(15.0)
	check(a.snapshot() == before, "unbound simulation does not advance")
	adapter.free()
	clock.free()

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)
