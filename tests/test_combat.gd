extends SceneTree
const Combat = preload("res://scripts/combat/combat_simulation.gd")
const Infected = preload("res://scripts/zombies/infected_state.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Shelter = preload("res://scripts/core/shelter_state.gd")
const Obj = preload("res://scripts/interaction/world_object.gd")
const Group = preload("res://scripts/core/survivor_simulation.gd")
const Home = preload("res://scripts/core/shelter_runtime.gd")
const Runtime = preload("res://scripts/core/combat_runtime.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const Clock = preload("res://scripts/core/game_clock.gd")
var failures: int = 0

func _initialize() -> void:
	test_perception()
	test_barrier_and_wounds()
	test_defense()
	test_cross_site_wounds()
	test_integration()
	print("Combat tests: failures=",failures)
	quit(0 if failures == 0 else 1)

func person() -> State:
	var s := State.new()
	s.survivor_id = "a"
	return s

func zombie() -> Infected:
	var z := Infected.new()
	z.id = "z"
	return z

func test_perception() -> void:
	var sim := Combat.new(1)
	var z := zombie()
	var s := person()
	sim.register_infected(z)
	sim.register_survivor(s)
	sim.set_observations("z",[{"target_id":"a","point_id":"hidden","distance":2.0,"visible":false,"audible":0.0,"contact":false}])
	sim.step(1,null)
	check(z.mode == "wander" and z.target_id.is_empty(),"no omniscience")
	sim.set_observations("z",[{"point_id":"noise","distance":5.0,"audible":0.8}])
	sim.step(2,null)
	check(z.mode == "investigate" and z.target_id.is_empty(),"noise gives location not identity")
	sim.set_observations("z",[{"target_id":"a","point_id":"visible","distance":6.0,"visible":true}])
	sim.step(3,null)
	check(z.mode == "pursue" and z.target_id == "a","visible target")
	sim.set_observations("z",[])
	sim.step(4,null)
	check(z.mode == "search" and z.last_known_point == "visible","search remembered point")
	for minute in range(5,17): sim.step(minute,null)
	check(z.mode == "wander","memory expires")
	var mobility: float = z.mobility()
	z.temperature = 30.0
	z.damage(25.0)
	check(z.mobility() < mobility,"cold and wounds affect speed")
	z.damage(100.0)
	check(not z.is_alive() and z.mode == "dead" and z.mobility() == 0.0,"no resurrection")

func test_barrier_and_wounds() -> void:
	var sim := Combat.new(1)
	var z := zombie()
	var s := person()
	var w := Shelter.new()
	w.add_room("room")
	var door := Obj.new()
	door.id = "door"
	door.kind = "door"
	door.room_id = "room"
	door.barricaded = true
	door.integrity = 6.0
	w.add_object(door)
	sim.register_infected(z)
	sim.register_survivor(s)
	sim.set_observations("z",[{"target_id":"a","point_id":"door","distance":1.0,"visible":true,"contact":true,"barrier_id":"door","barrier_contact":false}])
	sim.step(1,w)
	check(door.integrity == 6.0 and s.health == 100.0,"no barrier hit without contact")
	sim.set_observations("z",[{"target_id":"a","point_id":"door","distance":1.0,"visible":true,"contact":true,"barrier_id":"door","barrier_contact":true}])
	sim.step(2,w)
	check(door.integrity == 2.0 and s.health == 100.0,"barricade resists and protects")
	sim.step(3,w)
	check(door.integrity == 2.0,"attack cooldown")
	sim.step(4,w)
	check(door.opened and not door.barricaded and s.health == 100.0,"breach before actor hit")
	# Stale blocked contact cannot harm the survivor even after breach.
	sim.step(5,w)
	sim.step(6,w)
	check(s.health == 100.0,"stale barrier observation cannot hit survivor")
	sim.set_observations("z",[{"target_id":"a","point_id":"inside","distance":1.0,"visible":true,"contact":true}])
	sim.step(7,w)
	check(s.health < 100.0 and s.pain > 0.0 and not s.conditions.is_empty(),"confirmed hit causes wound")
	var health: float = s.health
	check(not sim.step(7,w) and s.health == health,"duplicate tick rejected")

func test_defense() -> void:
	var sim := Combat.new(7)
	var z := zombie()
	var s := person()
	var w := Shelter.new()
	sim.register_infected(z)
	sim.register_survivor(s,"ranged",10.0)
	w.stock.add("ammo",1)
	sim.set_contacts("a",{"z":{"distance":6.0,"visible":false}})
	check(not sim.defend("a","z",w) and w.stock.amount("ammo") == 1,"no firing at unknown target")
	sim.set_contacts("a",{"z":{"distance":6.0,"visible":true,"blocked":true}})
	check(not sim.defend("a","z",w),"blocked line")
	sim.set_contacts("a",{"z":{"distance":6.0,"visible":true,"blocked":false}})
	check(sim.threat_for("a") > 0.0,"known threat")
	check(sim.defend("a","z",w) and w.stock.amount("ammo") == 0,"one attempt consumes ammo")
	check(not sim.defend("a","z",w),"duplicate attempt rejected")
	sim.step(1,w)
	check(not sim.defend("a","z",w),"no free ammo")
	sim.set_equipment("a","melee",10.0)
	check(not sim.defend("a","z",w),"no melee from distance")
	sim.set_contacts("a",{"z":{"distance":1.0,"visible":true,"contact":true}})
	check(sim.defend("a","z",w),"confirmed melee attempt")

func test_cross_site_wounds() -> void:
	var s := person()
	for i in range(2):
		var sim := Combat.new(i)
		var z := zombie()
		sim.register_survivor(s)
		sim.register_infected(z)
		sim.set_observations("z",[{"target_id":"a","point_id":"near","distance":1.0,"visible":true,"contact":true}])
		sim.step(1,null)
	check(s.health == 72.0 and s.conditions.size() == 2,"independent site serials do not suppress wounds")

func test_integration() -> void:
	var clock := Clock.new()
	var group := Group.new()
	var home := Home.new()
	var runtime := Runtime.new()
	group.bind_clock(clock)
	home.bind_group(group)
	runtime.bind_group(group,home,9)
	home.shelter.add_room("room")
	var s := person()
	var c := Context.new()
	group.register_survivor(s,c)
	home.register_actor(s,c)
	runtime.register_actor(s,c,"melee",12.0)
	var z := zombie()
	runtime.combat.register_infected(z)
	runtime.combat.set_contacts("a",{"z":{"distance":1.0,"visible":true,"contact":true}})
	group.ai.configure("a",true,true)
	runtime.refresh_offers("a")
	check(group.ai.submit_order("a","combat:defend:z"),"context defense order")
	clock.advance(1.0)
	check(c.perceived_threat == 1.0,"threat before needs")
	var active: Dictionary = group.ai.snapshot("a")["active"]
	check(active.get("kind","") == "defend","manual defense under danger")
	if active.has("token"):
		group.ai.report_arrival("a",active["token"],true)
		clock.advance(1.0)
		check(group.ai.snapshot("a")["last_reason"] == "completed","combat result routed")
	var snapshot := runtime.combat.snapshot()
	clock.toggle_tactical_pause()
	clock.advance(30.0)
	check(runtime.combat.snapshot() == snapshot,"pause freezes combat")
	runtime.free()
	home.free()
	group.free()
	clock.free()

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
