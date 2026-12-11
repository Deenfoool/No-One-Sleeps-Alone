extends SceneTree
const State = preload("res://scripts/characters/survivor_state.gd")
const Needs = preload("res://scripts/characters/needs/needs_simulation.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const Stock = preload("res://scripts/inventory/stockpile.gd")
const Recipes = preload("res://scripts/construction/recipe_catalog.gd")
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
	var sim := Needs.new()
	var a := State.new()
	var b := State.new()
	var c := Context.new()
	sim.advance_minutes(a,c,60)
	c.activity = "run"
	sim.advance_minutes(b,c,60)
	check(b.hydration < a.hydration,"activity consumes water")
	a.hydration = 0.0
	c.activity = "idle"
	sim.advance_minutes(a,c,60)
	check(a.health < 100.0 and "dehydrated" in sim.critical_flags(a),"dehydration consequences")
	check(a.drink() and a.hydration == 40.0,"bounded water recovery")
	check(a.drink(true) and a.conditions.has("water_illness"),"unsafe water illness")
	check(a.conditions["water_illness"].damage_per_hour > 0.0,"illness damage")
	check(a.treat_condition("water_illness",5.0),"treatment")
	check(a.conditions["water_illness"].damage_per_hour == 0.0,"damage stopped")
	var stock := Stock.new()
	stock.add("wood",2)
	for id in ["melt_snow","boil_water"]:
		var recipe := Recipes.entry(id)
		check(stock.transact(recipe["cost"],recipe["output"]),"water recipe "+id)
	check(stock.snapshot() == {"water":3},"finite material conversion")
	var r := Roster.new(42)
	var session := Session.new()
	root.add_child(session)
	check(session.restore({"version":2,"seed":42,"profiles":r.snapshot(),"house":"preview_house","minute":0,"speed":1}),"session")
	var actor: String = r.member(0).id
	var survivor = session.group.get_state(actor)
	survivor.hydration = 20.0
	survivor.energy = 90.0
	survivor.body_temperature = 37.0
	session.group.ai.configure(actor,true,false)
	session.inventories[actor].stock.add("water",1)
	check(session.inventory_command(actor,"use","water"),"queue drink")
	check(session.inventories[actor].stock.amount("water") == 1,"no instant debit")
	for i in range(6): session.clock.advance(1.0)
	check(session.inventories[actor].stock.amount("water") == 0 and survivor.hydration > 20.0,"timed personal drink")
	var saved := session.save_data()
	var restored := Session.new()
	root.add_child(restored)
	check(restored.restore(saved),"restore hydration")
	check(restored.group.get_state(actor).hydration == survivor.hydration,"exact hydration")
	saved["state"]["survivors"][actor].erase("hydration")
	var legacy := Session.new()
	root.add_child(legacy)
	check(legacy.restore(saved) and legacy.group.get_state(actor).hydration == 85.0,"legacy migration")
	legacy.free()
	restored.free()
	session.free()
	print("Water survival tests: failures=",failures)
	quit(0 if failures == 0 else 1)
