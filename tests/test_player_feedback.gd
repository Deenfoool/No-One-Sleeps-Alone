extends SceneTree
const Duties = preload("res://scripts/characters/ai/duty_policy.gd")
const Critical = preload("res://scripts/core/critical_pause.gd")
const NPC = preload("res://scripts/events/npc_encounters.gd")
const Shelter = preload("res://scripts/core/shelter_state.gd")
const Obj = preload("res://scripts/interaction/world_object.gd")
const Offer = preload("res://scripts/characters/ai/action_offer.gd")
const Trips = preload("res://scripts/world/expedition_simulation.gd")
const Location = preload("res://scripts/world/location_state.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
var failures: int = 0

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	var duties := Duties.new()
	var home := Shelter.new()
	home.add_room("room")
	var stove := Obj.new()
	stove.id = "stove"
	stove.kind = "stove"
	stove.room_id = "room"
	home.add_object(stove)
	var o := Offer.new()
	o.id = "stove|recipe:cook_meals|0"
	o.target_id = "stove"
	o.autonomous = false
	check(duties.set_priority("a","cooking",1),"assign duty")
	duties.apply("a",o,home)
	check(o.autonomous and o.duty_bonus == 48.0,"low food priority")
	home.stock.add("meal",8)
	o.autonomous = false
	duties.apply("a",o,home)
	check(not o.autonomous,"target reached")
	check(duties.set_targets(8,3,2),"reserve targets")
	check(not duties.set_targets(8,3,-1),"reject negative fuel target")
	var restored := Duties.new()
	check(restored.restore(duties.snapshot()) and restored.snapshot() == duties.snapshot(),"policy roundtrip")
	var alert := Critical.new()
	check(alert.observe("a",["danger","danger"]).size() == 1,"first danger deduplicated")
	check(alert.observe("a",["danger"]).is_empty(),"no repeated pause")
	alert.observe("a",[])
	check(alert.observe("a",["danger"]).size() == 1,"new danger")
	var trips := Trips.new()
	var loc := Location.new()
	loc.id = "shop"
	loc.title = "Shop"
	loc.discovered = true
	loc.travel_minutes = 1
	loc.supplies.add("meal",6)
	loc.add_container("box","","box",{"meal":6})
	trips.add_location(loc)
	var actor := State.new()
	actor.survivor_id = "a"
	trips.register_survivor(actor)
	var trip := trips.start("shop",["a"])
	trips.step(1)
	trips.confirm_entry(trip)
	trips.search_container(trip,"a","box")
	check(trips.collect(trip,"a","box","meal",4),"take")
	check(trips.deposit(trip,"a","box","meal",1),"leave")
	check(not trips.deposit(trip,"a","box","meal",4),"no duplicate")
	check(loc.site.container_info("box")["contents"]["meal"] == 3,"container persistent")
	var npc := NPC.new()
	check(npc.discover("n","shop",1,{"medicine":1}),"contact")
	check(npc.trade("n",trip,"a",trips),"trade")
	check(not npc.trade("n",trip,"a",trips),"no repeat trade")
	check(trips.trip(trip)["cargo"] == {"meal":1,"medicine":1},"finite exchange")
	print("Player feedback tests: failures=",failures)
	quit(0 if failures == 0 else 1)
