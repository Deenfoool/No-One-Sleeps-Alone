extends SceneTree
const Social = preload("res://scripts/characters/relationships/social_simulation.gd")
const Interactions = preload("res://scripts/characters/relationships/group_interactions.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
var failures := 0

func _initialize() -> void:
	var social := Social.new()
	var rules := Interactions.new()
	var states := {}
	for id in ["a","b","c"]:
		var p := State.new()
		p.survivor_id = id
		states[id] = p
		social.register_survivor(p)
	check(rules.record(social,"shared_food","a","b"),"gift")
	check(not rules.record(social,"shared_food","a","b"),"gift cooldown")
	check(social.relationship("b","a")["trust"] > 0.0 and social.relationship("a","b")["trust"] == 0.0,"direction")
	check(rules.record(social,"shared_work","a","b"),"work")
	check(not rules.record(social,"shared_work","b","a"),"pair cooldown")
	social.advance_to(360)
	check(rules.record(social,"shared_food","a","b"),"cooldown expired")
	states["a"].apply_damage(100.0)
	rules.death(social,"a",["b"])
	check(social.knows_death("b","a") and not social.knows_death("c","a"),"witness only")
	social.advance_to(390)
	rules.share_news(social,["b","c"])
	check(social.knows_death("c","a"),"news spread")
	var morale: float = states["c"].morale
	rules.share_news(social,["b","c"])
	check(states["c"].morale == morale,"no repeated grief")
	var copy := Interactions.new()
	check(copy.restore(rules.snapshot(),390,states.keys()) and copy.snapshot() == rules.snapshot(),"checkpoint")
	check(not copy.record(social,"comfort","b","a"),"dead recipient denied")
	check(copy.record(social,"comfort","b","c"),"support alive recipient")
	check(not copy.record(social,"comfort","b","c"),"support cooldown")
	var bad := copy.snapshot()
	bad["last"]["comfort|b|c"] = 9999
	check(not Interactions.new().restore(bad,390,states.keys()),"reject future cooldown")
	print("Group interactions: failures=",failures)
	quit(0 if failures == 0 else 1)

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
