extends SceneTree
const Story = preload("res://scripts/events/refugee_story.gd")
const External = preload("res://scripts/events/external_world.gd")
const Factions = preload("res://scripts/events/faction_runtime.gd")
const Pack = preload("res://scripts/inventory/personal_inventory.gd")
const Trips = preload("res://scripts/world/expedition_simulation.gd")
const Location = preload("res://scripts/world/location_state.gd")
const Roster = preload("res://scripts/characters/starting_roster.gd")
var failures := 0

func _initialize() -> void:
	var a := External.new()
	a.setup(42)
	var f := Factions.new()
	var trips := Trips.new()
	var roster := Roster.new(42)
	var actor: String = roster.member(0).id
	var id := "refugee_1"
	var p: Dictionary = a.people[id]
	var pack := Pack.new()
	a.discover(p["location"])
	check(a.decide(id,"promise",actor,"trip",pack,4),"pledge without items")
	check(a.dialogue(id).contains("обещанного"),"dialogue reflects promise")
	check(not a.decide(id,"promise",actor,"trip",pack,4),"no repeated promise")
	check(p["story"]["due"] == 1440,"deadline")
	var b := External.new()
	b.setup(42)
	check(b.restore(a.snapshot(),0,roster.snapshot(),trips),"active promise checkpoint")
	pack.stock.add("medicine",1)
	pack.stock.add("bandage",1)
	check(a.decide(id,"aid",actor,"trip",pack,4),"fulfill with actual cost")
	check(p["story"]["promise"] == "kept" and p["story"]["trust"] == 30,"kept outcome")
	b.step(1441,f,trips)
	check(b.people[id]["story"]["promise"] == "broken","deadline outcome")
	var loc := Location.new()
	loc.id = "83a50cd9-66a5-42db-b519-b00b280bb5a4"
	loc.title = "North"
	loc.discovered = true
	trips.add_location(loc)
	f.discover(loc.id)
	f.records["north"]["trust"] = 20
	check(a.relocate(id,"north",f,trips),"relocation")
	check(p["phase"] == "relocating" and p["location"] != loc.id,"not teleported")
	a.step(120,f,trips)
	check(p["phase"] == "settled" and p["location"] == loc.id,"arrived")
	check(a.dialogue(id).contains("добрался"),"reunion dialogue")
	check(a.reunite(id,f) and f.records["north"]["trust"] == 25,"remembered aid")
	check(not a.reunite(id,f),"one reunion")
	var c := External.new()
	c.setup(42)
	check(c.restore(a.snapshot(),120,roster.snapshot(),trips),"relocated identity checkpoint")
	check(c.people[id]["profile"] == p["profile"],"same person")
	var invalid := c.snapshot()
	invalid["people"][id]["story"]["destination"] = "unknown"
	check(not c.restore(invalid,120,roster.snapshot(),trips),"invalid destination rejected")
	print("Refugee story tests: failures=",failures)
	quit(0 if failures == 0 else 1)

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
