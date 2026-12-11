extends SceneTree
const Session = preload("res://scripts/core/preview_session.gd")
const Roster = preload("res://scripts/characters/starting_roster.gd")
const Condition = preload("res://scripts/characters/health/health_condition.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	var r := Roster.new(42)
	var data := {"version":2,"seed":42,"profiles":r.snapshot(),"house":"preview_house","minute":0,"speed":1}
	var a := Session.new()
	root.add_child(a)
	check(a.restore(data),"session")
	var id: String = r.member(0).id
	var state = a.group.get_state(id)
	state.energy = 90.0
	state.body_temperature = 37.0
	a.group.ai.configure(id,true,false)
	var pack = a.inventories[id]
	pack.stock.add("meal",2)
	check(a.inventory_command(id,"use","meal"),"queued")
	check(pack.stock.amount("meal") == 2,"no immediate consumption")
	a.clock.set_tactical_pause(true)
	a.clock.advance(30.0)
	check(a.clock.elapsed_minutes == 0 and pack.stock.amount("meal") == 2,"pause freezes")
	a.clock.set_tactical_pause(false)
	a.clock.advance(2.0)
	check(pack.stock.amount("meal") == 2,"not yet completed")
	check(a.group.ai.snapshot(id)["active"].get("action_id","") == "personal:eat","personal active")
	var b := Session.new()
	root.add_child(b)
	check(b.restore(a.save_data()),"mid-action restore")
	check(b.group.ai.snapshot(id) == a.group.ai.snapshot(id),"remaining time persists")
	a.group.ai.cancel_orders(id)
	check(pack.stock.amount("meal") == 2,"cancel no debit")
	check(a.inventory_command(id,"use","meal"),"requeue after cancellation")
	a.clock.advance(1.0)
	pack.stock.take("meal",2)
	for i in range(7): a.clock.advance(1.0)
	check(a.group.ai.snapshot(id)["active"].get("action_id","") != "personal:eat","missing supplies invalidate order")
	for i in range(5): b.clock.advance(1.0)
	check(b.inventories[id].stock.amount("meal") == 1,"exactly one consumed after restore")
	var bstate = b.group.get_state(id)
	bstate.add_condition(Condition.new("test_wound","bruise",10.0,0.0,12.0),5.0)
	b.inventories[id].stock.add("medicine",1)
	b.inventories[id].stock.add("bandage",1)
	check(b.inventory_command(id,"use","medicine",1,"test_wound"),"queue treatment")
	b.clock.advance(2.0)
	check(not bstate.conditions["test_wound"].treated,"not instant")
	for i in range(16): b.clock.advance(1.0)
	check(bstate.conditions["test_wound"].treated,"treatment completed")
	check(b.inventories[id].stock.amount("medicine") == 0 and b.inventories[id].stock.amount("bandage") == 0,"treatment debit")
	a.free()
	b.free()
	print("Timed supplies tests: failures=",failures)
	quit(0 if failures == 0 else 1)
