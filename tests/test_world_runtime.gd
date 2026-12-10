extends SceneTree
const Location = preload("res://scripts/world/location_state.gd")
const Catalog = preload("res://scripts/world/location_catalog.gd")
const Trips = preload("res://scripts/world/expedition_simulation.gd")
const Director = preload("res://scripts/events/event_director.gd")
const Stock = preload("res://scripts/inventory/stockpile.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const Group = preload("res://scripts/core/survivor_simulation.gd")
const Home = preload("res://scripts/core/shelter_runtime.gd")
const Combat = preload("res://scripts/core/combat_runtime.gd")
const World = preload("res://scripts/core/world_runtime.gd")
const Clock = preload("res://scripts/core/game_clock.gd")
const Zombie = preload("res://scripts/zombies/infected_state.gd")
var failures: int = 0

func _initialize() -> void:
	test_trips()
	test_missing_and_loss()
	test_director()
	test_runtime()
	print("World tests: failures=",failures)
	quit(0 if failures == 0 else 1)

func person(id: String) -> State:
	var s := State.new()
	s.survivor_id = id
	return s

func place() -> Location:
	var l := Location.new()
	l.id = "shop"
	l.title = "Shop"
	l.travel_minutes = 2
	l.search_minutes = 2
	l.risk = 0.0
	l.supplies.add("meal",10)
	l.supplies.add("wood",3)
	return l

func test_trips() -> void:
	var sim := Trips.new(1)
	var s := person("a")
	var l := place()
	var stock := Stock.new()
	check(sim.add_location(l) and sim.register_survivor(s),"register")
	check(sim.start("shop",["a"]).is_empty(),"unknown location")
	sim.discover("shop")
	check(sim.start("shop",["a","a"]).is_empty(),"duplicate member")
	var id: String = sim.start("shop",["a"],["meal"])
	check(not id.is_empty(),"start")
	check(sim.start("shop",["a"]).is_empty(),"duplicate trip")
	check(sim.known_locations()[0]["risk"] == null,"unexplored risk hidden")
	for minute in range(1,5): sim.step(minute)
	check(sim.trip(id)["cargo"].get("meal",0) == 8,"capacity and priority")
	check(l.supplies.amount("meal") == 2 and stock.amount("meal") == 0,"loot finite and not home yet")
	check(not sim.confirm_return(id,stock),"not returned")
	sim.step(5)
	sim.step(6)
	check(sim.confirm_return(id,stock),"return")
	check(not sim.confirm_return(id,stock) and stock.amount("meal") == 8,"no duplicate cargo")
	var second: String = sim.start("shop",["a"])
	check(not second.is_empty(),"repeat visit")
	for minute in range(7,13): sim.step(minute)
	check(sim.confirm_return(second,stock),"second delivery")
	check(stock.amount("meal") == 10 and stock.amount("wood") == 3 and l.supplies.snapshot().is_empty(),"no loot respawn")
	var third: String = sim.start("shop",["a"])
	check(sim.recall(third),"recall")
	sim.step(13)
	check(sim.confirm_return(third,stock),"return recalled")
	check(not sim.step(13),"duplicate time")
	var t1 := Catalog.create("x","garage",123)
	var t2 := Catalog.create("x","garage",123)
	check(t1.snapshot() == t2.snapshot(),"seeded location")

func test_missing_and_loss() -> void:
	var found: bool = false
	for seed_value in range(256):
		var sim := Trips.new(seed_value)
		var s := person("a")
		var l := place()
		l.risk = 1.0
		l.discovered = true
		sim.add_location(l)
		sim.register_survivor(s)
		var id: String = sim.start("shop",["a"])
		for minute in range(1,5): sim.step(minute)
		if sim.phase_of("a") != "missing": continue
		found = true
		check(s.is_alive(),"missing not dead")
		check(not sim.recall(id),"missing cannot be recalled remotely")
		check(not sim.confirm_return(id,Stock.new()),"missing cannot deliver")
		check(sim.recover_missing(id),"confirmed contact resumes return")
		sim.step(5)
		sim.step(6)
		check(sim.confirm_return(id,Stock.new()),"recovered group returns")
		break
	check(found,"missing scenario covered across seeds")
	var lost := Trips.new(1)
	var l := place()
	l.discovered = true
	lost.add_location(l)
	var s := person("a")
	lost.register_survivor(s)
	var id: String = lost.start("shop",["a"])
	for minute in range(1,5): lost.step(minute)
	lost.unregister_survivor("a")
	lost.step(5)
	check(lost.trip(id)["phase"] == "lost","removed actor cannot deliver cargo")
	check(not lost.confirm_return(id,Stock.new()),"lost cargo unavailable")

func test_director() -> void:
	var d := Director.new(3)
	var facts := {"residents":2,"meals":10,"powered":true,"noise":1.0,"eligible_infected_ids":[]}
	for minute in range(1,301): d.step(minute,facts)
	check(d.pending().is_empty(),"no invented enemies")
	facts["powered"] = false
	d.step(301,facts)
	check(d.pending().size() == 1 and d.pending()[0]["kind"] == "power_lost","observed blackout")
	var event_id: String = d.pending()[0]["id"]
	check(d.resolve(event_id,true) and not d.resolve(event_id,true),"resolve once")
	facts["meals"] = 0
	facts["coldest_occupied_room"] = 0.0
	for minute in range(302,331): d.step(minute,facts)
	check(d.pending().size() == 2,"cold and scarcity")
	facts["eligible_infected_ids"] = ["z"]
	for minute in range(331,1001): d.step(minute,facts)
	var noise_count: int = 0
	for event in d.pending():
		if event["kind"] == "investigate_noise":
			noise_count += 1
			check(event["data"]["infected_id"] == "z","existing candidate only")
	check(noise_count == 1,"bounded pending investigation")

func test_runtime() -> void:
	var clock := Clock.new()
	var group := Group.new()
	var home := Home.new()
	var combat := Combat.new()
	var world := World.new()
	group.bind_clock(clock)
	home.bind_group(group)
	combat.bind_group(group,home,1)
	world.bind_group(group,home,combat,2)
	home.shelter.add_room("entry")
	var a := person("a")
	var b := person("b")
	var c := Context.new()
	var d := Context.new()
	for pair in [[a,c],[b,d]]:
		group.register_survivor(pair[0],pair[1])
		home.register_actor(pair[0],pair[1])
		combat.register_actor(pair[0],pair[1])
		world.register_actor(pair[0],pair[1])
		home.actions.set_location(pair[0].survivor_id,"entry")
		group.ai.configure(pair[0].survivor_id,true)
	world.expeditions.add_location(place())
	world.expeditions.discover("shop")
	var id: String = world.depart("shop",["a"])
	check(not id.is_empty() and not group.ai.enabled("a"),"away AI disabled")
	var z := Zombie.new()
	z.id = "z"
	combat.combat.register_infected(z)
	combat.combat.set_observations("z",[{"target_id":"a","point_id":"old","distance":1.0,"visible":true,"contact":true}])
	var energy: float = a.energy
	clock.advance(1.0)
	check(a.health == 100.0 and a.energy < energy,"away physiology without local attacks")
	check(not c.inside_shelter and d.other_survivors_in_shelter == 0,"away not company")
	var before := world.expeditions.snapshot()
	clock.toggle_tactical_pause()
	clock.advance(100.0)
	check(world.expeditions.snapshot() == before,"pause freezes trip")
	clock.toggle_tactical_pause()
	clock.advance(5.0)
	check(world.confirm_return(id,"entry"),"scene confirmed return")
	check(group.ai.enabled("a") and home.actions.location("a") == "entry","local control restored")
	check(home.shelter.stock.amount("meal") == 8,"cargo delivered")
	clock.advance(1.0)
	check(d.other_survivors_in_shelter == 1,"company restored")
	world.free()
	combat.free()
	home.free()
	group.free()
	clock.free()

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
