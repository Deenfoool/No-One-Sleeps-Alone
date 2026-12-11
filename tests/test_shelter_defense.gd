extends SceneTree
const Defense = preload("res://scripts/zombies/shelter_defense.gd")
const Shelter = preload("res://scripts/core/shelter_state.gd")
const Obj = preload("res://scripts/interaction/world_object.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Session = preload("res://scripts/core/preview_session.gd")
const Roster = preload("res://scripts/characters/starting_roster.gd")
var failures := 0
var warnings: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := Shelter.new()
	world.add_room("room")
	var window := Obj.new()
	window.id = Defense.WINDOW
	window.kind = "window"
	window.room_id = "room"
	window.barricaded = true
	world.add_object(window)
	var defense := Defense.new()
	defense.setup(world,"normal",42)
	defense.warning.connect(func(message): warnings.append(message))
	check(defense.neighbors.size() == 3,"finite local population")
	var actor := State.new()
	actor.survivor_id = "a"
	defense.site.site.combat.register_survivor(actor)
	for m in range(1,31): defense.step(m,{"a":Vector2.ZERO},{"a":"idle"},true)
	check(warnings.is_empty() and window.integrity == 100.0,"quiet home no attack")
	for m in range(31,40): defense.step(m,{"a":Vector2.ZERO},{"a":"heavy_work"},true)
	check(not warnings.is_empty(),"guard early warning")
	for m in range(40,55): defense.step(m,{"a":Vector2.ZERO},{"a":"idle"},true)
	check(window.integrity < 100.0 and actor.health == 100.0,"barrier protects residents")
	window.opened = true
	defense.step(55,{"a":Defense.ENTRY},{"a":"idle"},true)
	check(defense.neighbors["home_infected_1"]["phase"] == "inside","open barrier permits entry")
	check(defense.restore(defense.snapshot()),"persistent approach state")
	check(defense.neighbors.size() == 3,"no respawn")
	var roster := Roster.new(42)
	var data := {"version":2,"seed":42,"profiles":roster.snapshot(),"house":"preview_house","minute":0,"speed":1}
	var a := Session.new()
	root.add_child(a)
	check(a.restore(data),"session")
	var actor_id: String = roster.member(0).id
	check(a.home.actions.duties.set_priority(actor_id,"guard",1),"guard assignment")
	a.defense.neighbors["home_infected_1"]["phase"] = "approach"
	a.defense.neighbors["home_infected_1"]["remaining"] = 9
	a.defense.noise = 0.4
	var b := Session.new()
	root.add_child(b)
	check(b.restore(a.save_data()),"checkpoint restore")
	check(b.defense.snapshot() == a.defense.snapshot(),"approach and noise roundtrip")
	check(b.home.actions.duties.priority(actor_id,"guard") == 1,"guard persisted")
	check(b.defense.site.site.combat.personal[actor_id] == b.inventories[actor_id],"one personal stock authority")
	b.free()
	a.free()
	print("Shelter defense tests: failures=",failures)
	quit(0 if failures == 0 else 1)

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
