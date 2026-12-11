extends SceneTree
const Content = preload("res://scripts/events/group_dialogue.gd")
const Social = preload("res://scripts/characters/relationships/social_simulation.gd")
const Interactions = preload("res://scripts/characters/relationships/group_interactions.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
var failures := 0

func _initialize() -> void:
	var data := {"profile":{"first_name":"Анна","profession_id":"nurse","negative_traits":["hot_tempered"]},"state":{"morale":20.0,"energy":20.0,"satiety":20.0,"hydration":20.0,"fear":60.0},"opinion":{"affinity":0.0,"trust":0.0},"offense":false,"grief_name":"","night":true}
	var offers := {"talk":{"id":"social:talk:b","enabled":true,"minutes":10}}
	var graph := Content.build(data,offers)
	check(str(graph["pages"]["root"]["lines"]).contains("нахуй"),"stress and temperament")
	check(not str(graph["pages"]["root"]["choices"]).contains("grief"),"no unknown grief")
	data["moral"] = {"kind":"aid_stranger_scarce","trust":-2.25}
	graph = Content.build(data,offers)
	check(str(graph["pages"]["root"]["choices"]).contains("moral"),"witnessed moral choice")
	check(str(graph["pages"]["moral"]["lines"]).contains("лекарство"),"scarcity disagreement")
	check(Content.moral_lines({"kind":"aid_stranger_scarce","trust":3.0}) != Content.moral_lines(data["moral"]),"opposite reactions")
	data["grief_name"] = "Иван"
	data["offense"] = true
	graph = Content.build(data,offers)
	check(str(graph["pages"]["root"]["choices"]).contains("grief") and str(graph["pages"]["root"]["choices"]).contains("conflict"),"known history")
	for page in graph["pages"].values():
		for c in page["choices"]:
			if c.has("next"): check(graph["pages"].has(c["next"]),"valid transition")
			else: check(c["action"] == "social:talk:b","real offer")
	var social := Social.new()
	var rules := Interactions.new()
	var a := State.new()
	var b := State.new()
	a.survivor_id = "a"
	b.survivor_id = "b"
	social.register_survivor(a)
	social.register_survivor(b)
	check(not rules.record(social,"apology","a","b"),"no fabricated offense")
	check(rules.record(social,"insult","a","b"),"actual insult")
	var affinity: float = social.relationship("b","a")["affinity"]
	check(rules.record(social,"apology","a","b"),"apologize")
	check(social.relationship("b","a")["affinity"] > affinity,"partial repair")
	check(social.relationship("b","a")["affinity"] < 0.0,"does not erase offense")
	social.advance_to(360)
	check(not rules.record(social,"apology","a","b"),"no repeated apology")
	check(rules.record(social,"talk","a","b"),"real conversation")
	check(not rules.record(social,"talk","a","b"),"cooldown")
	var restored := Interactions.new()
	check(restored.restore(rules.snapshot(),360,["a","b"]),"saved cooldowns")
	check(not restored.record(social,"apology","a","b"),"no reload exploit")
	print("Companion dialogue: failures=",failures)
	quit(0 if failures == 0 else 1)

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
