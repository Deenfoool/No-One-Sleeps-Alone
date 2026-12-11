extends SceneTree
const Dialogue = preload("res://scripts/events/dialogue_content.gd")
const Story = preload("res://scripts/events/refugee_story.gd")
const Factions = preload("res://scripts/events/faction_runtime.gd")
var failures := 0

func _initialize() -> void:
	var p := {"profile":{"first_name":"Тест","age":32,"profession_name":"Механик","negative_traits":["hot_tempered"]},"phase":"waiting","story":Story.fresh()}
	var offers := {"aid":{"id":"refugee:r:aid","enabled":false,"minutes":15},"promise":{"id":"refugee:r:promise","enabled":true,"minutes":5}}
	var before := p.duplicate(true)
	var graph := Dialogue.build("refugee",p,offers)
	check_graph(graph,offers)
	check(p == before,"render is pure")
	check(str(graph["pages"]["root"]["lines"]).contains("Чёртова"),"temperament")
	check(not graph["pages"]["help"]["choices"][0]["enabled"],"disabled resource choice")
	p["story"]["promise"] = "broken"
	check(str(Dialogue.build("refugee",p,offers)["pages"]["root"]["lines"]).contains("пообещать"),"memory affects text")
	var faction := Factions.new()
	for id in faction.records:
		var data := {"id":id,"record":faction.records[id],"settlement":{"stability":30}}
		check_graph(Dialogue.build("faction",data,{}),{})
	check_graph(Dialogue.build("visitor",{"name":"Северные","item":"water"},{}),{})
	check_graph(Dialogue.build("shop",{}),{})
	check(Dialogue.profession_line("mechanic") != Dialogue.profession_line("nurse"),"profession voice")
	check(Dialogue.outcome("refugee","aid",true,{"story":{"promise":"kept"}}).contains("сдержали"),"fulfilled promise response")
	check(not Dialogue.outcome("refugee","aid",false).contains("Спасибо"),"no false success dialogue")
	print("Dialogue content: failures=",failures)
	quit(0 if failures == 0 else 1)

func check_graph(graph: Dictionary,offers: Dictionary) -> void:
	var pages: Dictionary = graph["pages"]
	check(pages.has("root"),"root exists")
	var ids := []
	for value in offers.values(): ids.append(value["id"])
	for page in pages.values():
		check(not page["lines"].is_empty(),"authored text")
		for c in page["choices"]:
			check(not c.is_empty(),"no empty choice")
			if c.has("next"): check(pages.has(c["next"]),"valid transition")
			else: check(c.get("action") in ids,"no invented action")

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
