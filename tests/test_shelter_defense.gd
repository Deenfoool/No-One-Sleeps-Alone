extends SceneTree
const Defense = preload("res://scripts/zombies/shelter_defense.gd")
const Shelter = preload("res://scripts/core/shelter_state.gd")
const Obj = preload("res://scripts/interaction/world_object.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
var failures := 0
var warnings: Array[String] = []

func _initialize() -> void:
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
	print("Shelter defense tests: failures=",failures)
	quit(0 if failures == 0 else 1)

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
