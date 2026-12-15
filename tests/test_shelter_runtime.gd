extends SceneTree
const Stock = preload("res://scripts/inventory/stockpile.gd")
const Shelter = preload("res://scripts/core/shelter_state.gd")
const Obj = preload("res://scripts/interaction/world_object.gd")
const Actions = preload("res://scripts/interaction/shelter_actions.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const AI = preload("res://scripts/characters/ai/action_controller.gd")
const Group = preload("res://scripts/core/survivor_simulation.gd")
const Runtime = preload("res://scripts/core/shelter_runtime.gd")
const Clock = preload("res://scripts/core/game_clock.gd")
var failures: int = 0

func _initialize() -> void:
	test_stock()
	test_environment()
	test_execution()
	test_competing_meals()
	test_runtime()
	test_duty_demand()
	print("Shelter tests: failures=",failures)
	quit(0 if failures == 0 else 1)

func object(id: String, kind: String, electric: bool = false) -> Obj:
	var o := Obj.new()
	o.id = id
	o.kind = kind
	o.room_id = "room"
	o.electric = electric
	return o

func person(id: String) -> State:
	var s := State.new()
	s.survivor_id = id
	return s

func test_stock() -> void:
	var stock := Stock.new()
	check(stock.add("wood",3),"seed")
	var before := stock.snapshot()
	check(not stock.transact({"wood":2,"metal":1},{"boards":3}),"missing material")
	check(stock.snapshot() == before,"atomic failure")
	check(not stock.add("wood",-1) and not stock.add("unknown",1),"invalid quantities")
	check(stock.transact({"wood":2},{"boards":3}),"craft")
	check(stock.amount("wood") == 1 and stock.amount("boards") == 3,"exact inventory")

func test_environment() -> void:
	var w := Shelter.new()
	w.add_room("room",15.0)
	w.outside_temperature = -10.0
	var g := object("gen","generator")
	var lamp := object("lamp","lamp",true)
	var heater := object("heater","heater",true)
	var window := object("window","window")
	for o in [g,lamp,heater,window]: w.add_object(o)
	g.switched_on = true
	lamp.switched_on = true
	heater.switched_on = true
	w.stock.add("fuel",1)
	w.step_minute()
	check(w.powered and w.stock.amount("fuel") == 0,"fuel starts generator")
	check(float(w.room("room")["light"]) > 0.0,"powered lamp")
	for i in range(119): w.step_minute()
	check(w.powered,"fuel lasts full 120 minutes")
	w.step_minute()
	check(not w.powered and not g.switched_on and w.room("room")["light"] == 0.0,"fuel exhaustion stops power/light")
	var closed := Shelter.new()
	var opened := Shelter.new()
	for world in [closed,opened]:
		world.add_room("room",20.0)
		world.outside_temperature = -10.0
		world.add_object(object("window","window"))
	opened.get_object("window").opened = true
	for i in range(30):
		closed.step_minute()
		opened.step_minute()
	check(opened.room("room")["temperature"] < closed.room("room")["temperature"],"open window loses heat faster")
	check(closed.damage_object("window",100.0) and closed.get_object("window").opened,"broken opening leaks")
	var hot := Shelter.new()
	hot.add_room("room",15.0,1.0)
	hot.outside_temperature = 15.0
	var stove := object("wood_heater","heater")
	stove.switched_on = true
	hot.add_object(stove)
	hot.stock.add("wood",1)
	hot.step_minute()
	check(hot.room("room")["temperature"] > 15.0,"wood heater warms room")
	var winter := Shelter.new()
	winter.add_room("room",5.0,0.5)
	winter.outside_temperature = -15.0
	var winter_heater := object("heater","heater")
	winter_heater.switched_on = true
	winter.add_object(winter_heater)
	winter.stock.add("wood",4)
	for i in range(240): winter.step_minute()
	check(winter.room("room")["temperature"] > 20.0,"heater can warm typical winter room")

func test_execution() -> void:
	var w := Shelter.new()
	w.add_room("room")
	w.add_object(object("shelf","storage"))
	w.add_object(object("stove","stove"))
	w.stock.add("meal",1)
	w.stock.add("raw_food",2)
	w.stock.add("water",1)
	var ai := AI.new()
	var actions := Actions.new(w,ai)
	var s := person("a")
	s.satiety = 30.0
	var c := Context.new()
	ai.register_actor(s)
	ai.configure("a",true,false)
	actions.register_actor(s)
	actions.set_location("a","room")
	actions.set_access("a",{"shelf":{},"stove":{}})
	actions.refresh("a")
	check(ai.submit_order("a","shelf|eat|0"),"order eat")
	ai.sync_time(1)
	ai.tick_actor("a",c,null)
	var token: String = ai.snapshot("a")["active"]["token"]
	check(w.stock.amount("meal") == 1 and s.satiety == 30.0,"no effect before arrival")
	check(not actions.execute_result("a",token,"shelf|eat|0"),"cannot execute early")
	ai.report_arrival("a",token,true)
	for minute in range(2,10):
		ai.sync_time(minute)
		ai.tick_actor("a",c,null)
	check(actions.execute_result("a",token,"shelf|eat|0"),"meal committed")
	check(s.satiety == 75.0 and w.stock.amount("meal") == 0,"meal consumed once")
	check(not actions.execute_result("a",token,"shelf|eat|0"),"stale token")
	actions.refresh("a")
	check(ai.submit_order("a","stove|recipe:cook_meals|0"),"cook order")
	ai.sync_time(10)
	ai.tick_actor("a",c,null)
	token = ai.snapshot("a")["active"]["token"]
	ai.report_arrival("a",token,true)
	for minute in range(11,36):
		ai.sync_time(minute)
		ai.tick_actor("a",c,null)
	check(actions.execute_result("a",token,"stove|recipe:cook_meals|0"),"cook committed")
	check(w.stock.amount("meal") == 3 and w.stock.amount("raw_food") == 0 and w.stock.amount("water") == 0,"recipe exact")
	actions.refresh("a")
	ai.submit_order("a","shelf|eat|0")
	ai.sync_time(36)
	ai.tick_actor("a",c,null)
	token = ai.snapshot("a")["active"]["token"]
	ai.report_arrival("a",token,true)
	for minute in range(37,45):
		ai.sync_time(minute)
		ai.tick_actor("a",c,null)
	w.stock.take("meal",3)
	check(not actions.execute_result("a",token,"shelf|eat|0"),"resource disappeared before completion")
	check(s.satiety == 75.0 and w.stock.amount("meal") == 0,"no free meal")
	check(ai.reservations.snapshot().is_empty(),"failed action releases slot")

func test_competing_meals() -> void:
	var w := Shelter.new()
	w.add_room("room")
	w.add_object(object("shelf1","storage"))
	w.add_object(object("shelf2","storage"))
	w.stock.add("meal",1)
	var ai := AI.new()
	var actions := Actions.new(w,ai)
	var a := person("a")
	var b := person("b")
	var c := Context.new()
	a.satiety = 30.0
	b.satiety = 30.0
	for s in [a,b]:
		ai.register_actor(s)
		ai.configure(s.survivor_id,true,false)
		actions.register_actor(s)
		actions.set_location(s.survivor_id,"room")
		actions.set_access(s.survivor_id,{"shelf1":{},"shelf2":{}})
		actions.refresh(s.survivor_id)
	ai.submit_order("a","shelf1|eat|0")
	ai.submit_order("b","shelf2|eat|0")
	ai.sync_time(1)
	ai.tick_actor("a",c,null)
	ai.tick_actor("b",c,null)
	var token_a: String = ai.snapshot("a")["active"]["token"]
	var token_b: String = ai.snapshot("b")["active"]["token"]
	ai.report_arrival("a",token_a,true)
	ai.report_arrival("b",token_b,true)
	for minute in range(2,10):
		ai.sync_time(minute)
		ai.tick_actor("a",c,null)
		ai.tick_actor("b",c,null)
	check(actions.execute_result("a",token_a,"shelf1|eat|0"),"first actor consumes last meal")
	check(not actions.execute_result("b",token_b,"shelf2|eat|0"),"second actor cannot duplicate meal")
	check(a.satiety == 75.0 and b.satiety == 30.0 and w.stock.amount("meal") == 0,"exactly one meal consumed")
	check(ai.reservations.snapshot().is_empty(),"both slots released")

func test_runtime() -> void:
	var clock := Clock.new()
	var group := Group.new()
	var runtime := Runtime.new()
	group.bind_clock(clock)
	runtime.bind_group(group)
	runtime.shelter.add_room("room",12.0)
	var a := person("a")
	var b := person("b")
	var c := Context.new()
	var d := Context.new()
	group.register_survivor(a,c)
	group.register_survivor(b,d)
	runtime.register_actor(a,c)
	runtime.register_actor(b,d)
	runtime.actions.set_location("a","room")
	runtime.actions.set_location("b","room")
	clock.advance(1.0)
	check(c.inside_shelter and c.other_survivors_in_shelter == 1,"company from location")
	check(is_equal_approx(c.ambient_temperature,runtime.shelter.room("room")["temperature"]),"room heat in needs context")
	b.apply_damage(100.0)
	clock.advance(1.0)
	check(c.other_survivors_in_shelter == 0,"dead not company")
	var before := runtime.shelter.snapshot()
	clock.toggle_tactical_pause()
	clock.advance(100.0)
	check(runtime.shelter.snapshot() == before,"pause freezes shelter")
	runtime.free()
	group.free()
	clock.free()

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func test_duty_demand() -> void:
	var w:=Shelter.new()
	w.add_room("room",15.0)
	for o in [object("stove","stove"),object("bench","workbench"),object("lamp","lamp",true),object("heater","heater")]:w.add_object(o)
	var ai:=AI.new()
	var actions:=Actions.new(w,ai)
	var s:=person("a")
	ai.register_actor(s)
	ai.configure("a",true)
	actions.register_actor(s)
	actions.set_location("a","room")
	actions.set_access("a",{"stove":{},"bench":{},"lamp":{},"heater":{}})
	for job in ["cooking","heating"]:actions.duties.set_priority("a",job,1)
	w.stock.add("raw_food",2)
	w.stock.add("water",1)
	var by_id:Dictionary={}
	for offer in actions.offers_for("a"):by_id[offer.id]=offer
	check(by_id["stove|recipe:cook_meals|0"].assigned,"cooking priority promotes real recipe")
	check(actions.duties.demand(by_id["bench|recipe:split_firewood|0"],w) and not by_id["bench|recipe:split_firewood|0"].enabled,"missing materials do not hide demand")
	check(actions.duties.applies_to(by_id["lamp|switch_on|0"],w).is_empty(),"lamp switch is not heating")
	w.stock.add("meal",8)
	for offer in actions.offers_for("a"):
		if offer.id=="stove|recipe:cook_meals|0":check(not offer.assigned and not actions.duties.demand(offer,w),"target reached stops cooking duty")
