extends SceneTree
const Agency = preload("res://scripts/events/group_agency.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const Offer = preload("res://scripts/characters/ai/action_offer.gd")
const Council = preload("res://scripts/events/group_council.gd")
var failures := 0

func _initialize() -> void:
	var st := State.new()
	var ctx := Context.new()
	var offer := Offer.new()
	offer.kind = "work"
	st.energy = 8.0
	check(Agency.refusal(st,ctx,offer) == "refuse_exhaustion","unfit work")
	offer.kind = "eat"
	check(Agency.refusal(st,ctx,offer).is_empty(),"survival actions not blocked")
	offer.kind = "escape"
	check(Agency.refusal(st,ctx,offer).is_empty(),"escape not blocked")
	check(Agency.expedition_refusal(st,0.0) == "refuse_exhaustion","expedition denied")
	st.energy = 90.0
	st.fear = 80.0
	st.traits.append("cowardly")
	offer.kind = "defend"
	check(Agency.refusal(st,ctx,offer) == "refuse_panic","trait threshold")
	st.fear = 0.0
	st.satiety = 15.0
	var a := Agency.new()
	for minute in range(30,721,30): a.step("a",Agency.pressure(st,0.0,false),minute)
	check(a.records["a"]["phase"] == "crisis","continuous pressure")
	check(a.discretionary_refusal("a","build:work:bed").is_empty(),"hunger not political protest")
	var protest := Agency.new()
	for minute in range(30,721,30): protest.step("a","leadership",minute)
	check(protest.discretionary_refusal("a","build:work:bed") == "refuse_protest","crisis blocks discretionary work")
	check(protest.discretionary_refusal("a","site:route:exit").is_empty(),"protest cannot block return")
	protest.step("a","",750)
	check(protest.discretionary_refusal("a","build:work:bed").is_empty(),"recovery ends protest")
	var b := Agency.new()
	check(b.restore(a.snapshot(),["a"]),"save pressure")
	st.satiety = 85.0
	b.step("a",Agency.pressure(st,0.0,false),750)
	check(b.records.is_empty(),"actual recovery")
	var council := Council.new()
	council.leader = "a"
	var members := {"a":{"satiety":85.0,"meal":0,"can_receive":true,"trust":{}},"b":{"satiety":85.0,"meal":0,"can_receive":true,"trust":{"a":-40.0}},"c":{"satiety":85.0,"meal":0,"can_receive":true,"trust":{"a":-40.0}}}
	var vote := council.evaluate("recall:a",members,10,10)
	check(vote["passed"] and not council.can_force("a","recall:a"),"recall majority")
	check(not council.record(vote,"b",false,0).is_empty() and council.leader.is_empty(),"leader removed")
	print("Group agency failures=",failures)
	quit(0 if failures == 0 else 1)

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
