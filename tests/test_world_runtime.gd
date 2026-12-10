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
	check(l.add_container("shelf","","shelf_point",{"meal":10,"wood":3}),"finite allocation")
	check(not l.add_container("shelf","","shelf_point",{"meal":1}),"no duplicate container")
	check(l.site.container_info("shelf")["contents"].is_empty(),"unsearched contents hidden")
	check(sim.start("shop",["a"]).is_empty(),"unknown location")
	sim.discover("shop")
	check(sim.start("shop",["a","a"]).is_empty(),"duplicate member")
	var id: String = sim.start("shop",["a"],["meal"])
	check(not id.is_empty(),"start")
	check(not sim.confirm_entry(id),"no early entry")
	sim.step(1)
	sim.step(2)
	check(sim.trip(id)["phase"] == "awaiting_entry","await real entry")
	check(sim.confirm_entry(id),"enter")
	for minute in range(3,50): sim.step(minute)
	check(sim.trip(id)["phase"] == "on_site" and sim.trip(id)["cargo"].is_empty() and s.health == 100.0,"no automatic loot or injury")
	check(not sim.collect(id,"a","shelf","meal",1),"search required")
	check(sim.search_container(id,"a","shelf"),"search")
	check(not sim.collect(id,"a","shelf","meal",9),"capacity")
	check(sim.collect(id,"a","shelf","meal",8),"explicit loot")
	check(not sim.recall(id),"no remote exit")
	check(sim.leave_site(id),"exit")
	sim.step(50)
	sim.step(51)
	check(sim.confirm_return(id,stock) and stock.amount("meal") == 8,"delivery")
	check(not sim.confirm_return(id,stock),"no duplicate delivery")
	var second: String = sim.start("shop",["a"])
	sim.step(52)
	sim.step(53)
	sim.confirm_entry(second)
	check(l.site.container_info("shelf")["searched"],"search persists")
	check(l.site.container_info("shelf")["contents"]["meal"] == 2,"loot persists")
	check(sim.collect(second,"a","shelf","meal",2),"remaining loot")
	check(sim.collect(second,"a","shelf","wood",3),"remaining material")
	sim.leave_site(second)
	sim.step(54)
	sim.step(55)
	check(sim.confirm_return(second,stock),"second delivery")
	check(stock.amount("meal") == 10 and stock.amount("wood") == 3,"finite loot")
	check(l.site.container_info("shelf")["contents"].is_empty(),"empty remains empty")
	var t1 := Catalog.create("x","garage",123)
	var t2 := Catalog.create("x","garage",123)
	check(t1.snapshot() == t2.snapshot(),"seeded location")

func test_missing_and_loss() -> void:
	var sim := Trips.new(1)
	var s := person("a")
	var l := place()
	l.discovered = true
	sim.add_location(l)
	sim.register_survivor(s)
	var id: String = sim.start("shop",["a"])
	check(sim.mark_missing(id),"explicit road event")
	check(s.is_alive() and not sim.recall(id),"missing not dead or remotely recalled")
	check(sim.recover_missing(id),"actual contact restored")
	sim.step(1)
	sim.step(2)
	check(sim.confirm_return(id,Stock.new()),"recovered return")
	var lost: String = sim.start("shop",["a"])
	sim.unregister_survivor("a")
	sim.step(3)
	check(sim.trip(lost)["phase"] == "lost","removed actor cannot deliver")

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
	var loc := place()
	world.expeditions.add_location(loc)
	loc.add_container("shelf","","shelf_point",{"meal":10})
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
	clock.advance(1.0)
	check(world.confirm_site_entry(id,"","entry_point"),"scene entry confirmed")
	check(group.ai.enabled("a"),"local AI restored on site")
	var local_z := Zombie.new()
	local_z.id = "local_z"
	loc.site.combat.register_infected(local_z)
	local_z.damage(100.0)
	world.site_actions.set_access("a",{"shelf":{}})
	world.site_actions.set_position("a","","shelf_point")
	world.site_actions.refresh("a")
	check(group.ai.submit_order("a","site:loot|shelf|search"),"search order")
	clock.advance(1.0)
	var active: Dictionary = group.ai.snapshot("a")["active"]
	if active.has("token"):
		group.ai.report_arrival("a",active["token"],true)
		clock.advance(5.0)
	check(loc.site.container_info("shelf")["searched"],"search executed")
	world.site_actions.refresh("a")
	check(group.ai.submit_order("a","site:loot|shelf|take:meal"),"loot order")
	clock.advance(1.0)
	active = group.ai.snapshot("a")["active"]
	if active.has("token"):
		group.ai.report_arrival("a",active["token"],true)
		clock.advance(1.0)
	check(world.expeditions.trip(id)["cargo"].get("meal",0) == 1,"manual loot committed")
	check(home.shelter.stock.amount("meal") == 0,"cargo not home")
	check(not world.confirm_site_exit(id,"exit_point"),"cannot exit from wrong position")
	world.site_actions.set_position("a","","exit_point")
	check(world.confirm_site_exit(id,"exit_point"),"scene exit confirmed")
	clock.advance(2.0)
	check(world.confirm_return(id,"entry"),"scene confirmed return")
	check(not loc.site.combat.infected("local_z").is_alive(),"dead infected remains dead")
	check(group.ai.enabled("a") and home.actions.location("a") == "entry","local control restored")
	check(home.shelter.stock.amount("meal") == 1,"cargo delivered")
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
