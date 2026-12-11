extends SceneTree
const Build = preload("res://scripts/construction/construction_state.gd")
const Shelter = preload("res://scripts/core/shelter_state.gd")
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
	var world := Shelter.new()
	world.add_room("room")
	world.stock.add("boards",3)
	world.stock.add("cloth",2)
	var build := Build.new()
	check(not build.place("invalid","bed",world),"invalid anchor")
	check(build.place("build_a","bed",world),"reserve materials")
	check(world.stock.snapshot().is_empty(),"stock reserved")
	check(not build.place("build_a","bed",world),"occupied")
	check(not build.place("build_b","bed",world),"no double spend")
	check(build.work("build_a",world) and build.remaining("build_a") == 50,"work chunk")
	check(world.get_object("build_a") == null,"not functional early")
	var copy := Build.new()
	check(copy.restore(build.snapshot(),world),"restore partial")
	check(copy.cancel("build_a",world) and world.stock.snapshot() == {"boards":3,"cloth":2},"cancel refund")
	check(not copy.cancel("build_a",world),"no double refund")
	var old_action := build.action_id("build_a")
	check(copy.place("build_a","bed",world),"replace cancelled site")
	check(copy.action_id("build_a") != old_action,"old work token cannot target replacement")
	check(copy.cancel("build_a",world),"release replacement")
	check(copy.place("build_b","bed",world),"new placement")
	for i in range(6): check(copy.work("build_b",world),"work")
	check(world.get_object("build_b") != null and world.get_object("build_b").kind == "bed","functional bed")
	check(not copy.cancel("build_b",world) and not copy.work("build_b",world),"completed immutable")
	check(copy.restore(copy.snapshot(),world),"finished checkpoint")
	var roster := Roster.new(42)
	var data := {"version":2,"seed":42,"profiles":roster.snapshot(),"house":"preview_house","minute":0,"speed":1}
	var a := Session.new()
	root.add_child(a)
	check(a.restore(data),"session")
	var actor: String = roster.member(0).id
	check(a.build_command(actor,"place","build_a","bed"),"session placement")
	check(a.build_command(actor,"work","build_a"),"work order")
	var b := Session.new()
	root.add_child(b)
	check(b.restore(a.save_data()),"checkpoint with construction order")
	check(b.construction.snapshot() == a.construction.snapshot(),"reservation preserved")
	check(b.group.ai.snapshot(actor) == a.group.ai.snapshot(actor),"order preserved")
	b.free()
	a.free()
	print("Construction tests: failures=",failures)
	quit(0 if failures == 0 else 1)
