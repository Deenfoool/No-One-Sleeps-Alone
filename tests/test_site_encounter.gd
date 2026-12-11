extends SceneTree
const Encounter = preload("res://scripts/zombies/site_encounter.gd")
const City = preload("res://scripts/world/city_locations.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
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
	check(Encounter.count(0.18,"normal") == 1 and Encounter.count(0.7,"extreme") == 5,"difficulty counts")
	check(Encounter.count(0.18,"normal",true) == 0,"starter shop safe")
	var id := "a148d73d-101c-40d8-a77f-a100a897b5c1"
	var loc := City.create(id,"normal",42)
	check(loc.site.combat._infected.size() == 3,"population")
	var z = loc.site.combat.infected("infected_1")
	z.position = Vector2.ZERO
	z.facing = Vector2.RIGHT
	check(Encounter.sees(z,Vector2(4,0),1.0),"front lit")
	check(not Encounter.sees(z,Vector2(-4,0),1.0),"behind")
	check(not Encounter.sees(z,Vector2(4,0),0.0),"darkness")
	check(Encounter.audible(0.85,4.0,0.0) > Encounter.audible(0.04,4.0,0.0),"running louder")
	var actor := State.new()
	actor.survivor_id = "a"
	loc.site.combat.register_survivor(actor)
	Encounter.observe(loc,{"a":Vector2(-2,0)},{"a":"run"})
	var observations: Array = loc.site.combat._observations[z.id]
	check(not observations.is_empty() and not observations[0].has("target_id"),"hearing not identity")
	loc.site.combat.step(1,loc.site.environment)
	check(z.mode == "investigate","investigate sound")
	var old: Vector2 = z.position
	Encounter.move(loc,1,true)
	check(z.position.distance_to(Vector2(-2,0)) < old.distance_to(Vector2(-2,0)),"moves toward heard point")
	Encounter.observe(loc,{}, {})
	for minute in range(2,15): loc.site.combat.step(minute,loc.site.environment)
	check(z.mode == "wander" and z.last_known_point.is_empty(),"memory expires")
	# A fresh close contact, not remembered or heard position, permits an attack.
	z.position = Vector2.ZERO
	Encounter.observe(loc,{"a":Vector2(1,0)},{"a":"idle"})
	var health_before := actor.health
	loc.site.combat.step(15,loc.site.environment)
	check(actor.health < health_before and z.mode == "attack","contact attack causes damage")
	check(loc.site.combat.can_defend("a",z.id,loc.site.environment),"contact allows defense")
	Encounter.observe(loc,{"a":Vector2(4,0)},{"a":"idle"})
	check(not loc.site.combat.can_defend("a",z.id,loc.site.environment),"no melee from stale contact")
	z.damage(100.0)
	Encounter.move(loc,15,true)
	check(not z.is_alive(),"dead stay dead")
	var r := Roster.new(42)
	var data := {"version":2,"seed":42,"profiles":r.snapshot(),"house":"preview_house","minute":0,"speed":1}
	var a := Session.new()
	root.add_child(a)
	check(a.restore(data),"session")
	var enemy = a.world.expeditions.location(id).site.combat.infected("infected_1")
	enemy.position = Vector2(1,2)
	enemy.damage(100.0)
	var b := Session.new()
	root.add_child(b)
	check(b.restore(a.save_data()),"restore")
	var restored = b.world.expeditions.location(id).site.combat.infected("infected_1")
	check(restored.position == Vector2(1,2) and not restored.is_alive(),"position and death persisted")
	b.free()
	a.free()
	print("Site encounter tests: failures=",failures)
	quit(0 if failures == 0 else 1)
