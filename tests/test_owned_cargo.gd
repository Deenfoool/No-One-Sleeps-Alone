extends SceneTree
const Trips = preload("res://scripts/world/expedition_simulation.gd")
const Location = preload("res://scripts/world/location_state.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Pack = preload("res://scripts/inventory/personal_inventory.gd")
const Stock = preload("res://scripts/inventory/stockpile.gd")
const Session = preload("res://scripts/core/preview_session.gd")
const Roster = preload("res://scripts/characters/starting_roster.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	var trips := Trips.new()
	var loc := Location.new()
	loc.id = "store"
	loc.title = "Store"
	loc.travel_minutes = 1
	loc.discovered = true
	loc.supplies.add("meal",12)
	loc.add_container("box","","box",{"meal":12})
	trips.add_location(loc)
	var a := State.new()
	var b := State.new()
	a.survivor_id = "a"
	b.survivor_id = "b"
	trips.register_survivor(a)
	trips.register_survivor(b)
	trips.personal = {"a":Pack.new(),"b":Pack.new()}
	var trip := trips.start("store",["a","b"])
	trips.step(1)
	check(trips.confirm_entry(trip),"entry")
	trips.search_container(trip,"a","box")
	check(trips.collect(trip,"a","box","meal",8),"owner limit")
	check(not trips.collect(trip,"a","box","meal",1),"cannot use peer capacity")
	check(trips.collect(trip,"b","box","meal",4),"peer collects")
	check(trips.owned_cargo(trip,"b") == {"meal":4},"ownership")
	check(trips.trade_cargo(trip,"b",{"meal":2},{"medicine":1}),"owner trade")
	check(trips.owned_cargo(trip,"a") == {"meal":8},"peer unaffected")
	a.apply_damage(100.0)
	trips.step(2)
	check(trips.trip(trip)["cargo"] == {"meal":2,"medicine":1},"dead cargo removed")
	check(trips.leave_site(trip),"leave")
	trips.step(3)
	var home := Stock.new()
	check(trips.confirm_return(trip,home),"return")
	check(home.snapshot() == {"meal":2,"medicine":1},"only living cargo delivered")
	check(not trips.confirm_return(trip,home),"no repeated delivery")
	var roster := Roster.new(42)
	var session := Session.new()
	root.add_child(session)
	check(session.restore({"version":2,"seed":42,"profiles":roster.snapshot(),"house":"preview_house","minute":0,"speed":1}),"session")
	var actor: String = roster.member(0).id
	var pack = session.inventories[actor]
	var survivor = session.group.get_state(actor)
	pack.stock.add("meal",1)
	var before: float = survivor.satiety
	survivor.energy = 80.0
	survivor.body_temperature = 37.0
	session.group.ai.configure(actor,true,false)
	check(session.inventory_command(actor,"use","meal"),"queue personal meal")
	check(pack.stock.amount("meal") == 1,"no instant debit")
	for i in range(10):
		session.clock.advance(1.0)
		if pack.stock.amount("meal") == 0: break
	check(survivor.satiety > before and pack.stock.amount("meal") == 0,"food effect and debit")
	check(not session.inventory_command(actor,"use","meal"),"no duplicate use")
	session.free()
	print("Owned cargo tests: failures=",failures)
	quit(0 if failures == 0 else 1)
