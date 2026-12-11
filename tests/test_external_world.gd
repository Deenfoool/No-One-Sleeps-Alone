extends SceneTree
const External = preload("res://scripts/events/external_world.gd")
const Factions = preload("res://scripts/events/faction_runtime.gd")
const Pack = preload("res://scripts/inventory/personal_inventory.gd")
const Trips = preload("res://scripts/world/expedition_simulation.gd")
const Location = preload("res://scripts/world/location_state.gd")
var failures := 0

func _initialize() -> void:
	var a := External.new()
	var b := External.new()
	a.setup(42)
	b.setup(42)
	check(a.snapshot() == b.snapshot(),"deterministic finite people")
	check(a.people.size() == 2,"finite population")
	var id := "refugee_1"
	var pack := Pack.new()
	pack.stock.add("medicine",1)
	pack.stock.add("bandage",1)
	check(not a.decide(id,"aid","actor","trip",pack,4),"unknown person denied")
	a.discover(a.people[id]["location"])
	check(a.decide(id,"aid","actor","trip",pack,4),"treat")
	check(pack.stock.amount("medicine") == 0 and pack.stock.amount("bandage") == 0,"exact cost")
	check(not a.decide(id,"aid","actor","trip",pack,4),"cannot repeat aid")
	check(not a.decide(id,"invite","actor","trip",pack,6),"roster cap")
	check(a.decide(id,"invite","actor","trip",pack,4),"escort")
	check(a.returning("trip") == [id] and a.returning("other").is_empty(),"specific escort")
	a.joined(id)
	check(a.returning("trip").is_empty(),"no duplicate recruit")
	var factions := Factions.new()
	var trips := Trips.new()
	var loc := Location.new()
	loc.id = "safe"
	loc.title = "Safe fixture"
	loc.discovered = true
	loc.site.environment.add_room("room")
	loc.supplies.add("water",4)
	loc.add_container("box","room","box",{"water":4})
	trips.add_location(loc)
	factions.records["north"]["stock"]["water"] = 1
	a.step(360,factions,trips)
	check(a.settlements["north"]["job"].get("location","") == "safe","finite offscreen search")
	a.step(480,factions,trips)
	check(factions.records["north"]["stock"]["water"] == 3 and loc.site._containers["box"]["stock"].amount("water") == 2,"conserved resources")
	a.step(720,factions,trips)
	check(factions.records["north"]["stock"]["water"] == 2,"settlement consumption")
	factions.discover("83a50cd9-66a5-42db-b519-b00b280bb5a4")
	factions.records["north"]["stock"]["water"] = 1
	pack.stock.add("water",2)
	check(a.support(factions,"north","aid",pack,0),"need-driven aid")
	check(not a.support(factions,"north","aid",pack,0),"aid cooldown")
	var visitor_site := Location.new()
	visitor_site.id = "83a50cd9-66a5-42db-b519-b00b280bb5a4"
	visitor_site.title = "North fixture"
	visitor_site.discovered = true
	trips.add_location(visitor_site)
	factions.records["north"]["trust"] = 20
	factions.records["north"]["stock"]["water"] = 1
	a.step(1440,factions,trips)
	a.step_visitors(factions,trips,true,0.0,1.0,false)
	check(a.visitor.get("phase","") == "outbound","visitor travels")
	if not a.visitor.is_empty():
		var arrival := int(a.visitor["due"])
		a.step(arrival,factions,trips)
		a.step_visitors(factions,trips,true,0.0,1.0,false)
		check(a.public_visit().get("phase","") == "waiting","visit is known on arrival")
		var visit_id := str(a.visitor["id"])
		pack.stock.add("water",2)
		var before: int = int(factions.records["north"]["stock"].get("water",0))
		check(a.visit_decide(factions,visit_id,"aid",pack),"aid visitor")
		check(pack.stock.amount("water") == 0 and int(factions.records["north"]["stock"].get("water",0)) == before,"cargo travels, no teleport")
		check(not a.visit_decide(factions,visit_id,"aid",pack),"one decision")
		var returned_at := int(a.visitor["due"])
		a.step(returned_at,factions,trips)
		a.step_visitors(factions,trips,true,0.0,1.0,false)
		check(a.visitor.is_empty() and int(factions.records["north"]["stock"].get("water",0)) == before+2,"aid arrives once")
	print("External world: failures=",failures)
	quit(0 if failures == 0 else 1)

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
