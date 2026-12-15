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
	check(Build.chunk_minutes(10,20)==8 and Build.estimated_work_minutes(60,20)==48,"work estimate matches scheduler rounding")
	var preview_visual:=preload("res://scripts/house/construction_visual.gd").new()
	root.add_child(preview_visual)
	preview_visual.configure({"build_a":{"position":Vector3.ZERO}})
	var before_preview:=world.stock.snapshot()
	preview_visual.select_slot("build_a")
	check(is_instance_valid(preview_visual.selection_marker) and preview_visual.selection_marker.get_child_count()==8,"selected construction corners")
	check(preview_visual.find_children("*","CollisionObject3D",true,false).is_empty() and world.stock.snapshot()==before_preview,"visual selection has no world mutation")
	preview_visual.select_slot("")
	check(preview_visual.selection_marker==null,"selection marker cleared")
	preview_visual.free()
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
	check_authored(preload("res://scripts/house/house_session.gd"),"family_house")
	check_authored(preload("res://scripts/house/cottage_session.gd"),"village_cottage")
	print("Construction tests: failures=",failures)
	quit(0 if failures == 0 else 1)

func check_authored(script: GDScript,house_id: String) -> void:
	var a=script.new()
	root.add_child(a)
	var data: Dictionary={"version":2,"seed":42,"profiles":Roster.new(42).snapshot(),"house":house_id,"minute":0,"speed":1}
	if not a.restore(data):
		check(false,house_id+" setup")
		a.free()
		return
	var actor: String=a.profiles[0].id
	var slot: String="build_a"
	var socket: Dictionary=a.build_sockets[slot]
	var stock: Dictionary=a.home.shelter.stock.snapshot()
	var blocked_door: String="Partition_1_Door" if house_id=="village_cottage" else "door_0b2dd054bb"
	var blocked_slot: String="build_a" if house_id=="village_cottage" else "build_b"
	var door=a.home.shelter.get_object(blocked_door)
	if door!=null:
		door.barricaded=true
		check(not a.build_command(actor,"place",blocked_slot,"lamp") and a.home.shelter.stock.snapshot()==stock,house_id+" blocked route cannot reserve materials")
		door.barricaded=false
	check(not a.build_command(actor,"place",slot,"generator") and a.home.shelter.stock.snapshot()==stock,house_id+" incompatible blueprint never spends stock")
	a.home.shelter.stock.add("metal",2)
	a.home.shelter.stock.add("components",2)
	check(a.build_command(actor,"place",slot,"lamp"),house_id+" reserve at authored socket")
	if not a.construction.sites.has(slot):
		a.free()
		return
	check(a.object_points[slot]==socket["approach"],house_id+" actual approach registered")
	check(a.build_command(actor,"work",slot),house_id+" physical work order is registered")
	a.group.ai.cancel_orders(actor)
	check(not a._at_build_site(actor,slot),house_id+" cannot work from spawn")
	a.positions3d[actor]=socket["approach"]
	a.positions[actor]=Vector2(socket["approach"].x,socket["approach"].z)
	check(a._at_build_site(actor,slot),house_id+" physical approach accepted")
	a.positions3d[actor].y+=3.0
	check(not a._at_build_site(actor,slot),house_id+" another floor cannot complete work")
	a.positions3d[actor]=socket["approach"]
	a.home.actions.set_location(actor,a.routes.room_at(socket["approach"]))
	for i in range(3):check(a.construction.work(slot,a.home.shelter),house_id+" construction chunk")
	var fixture=a.home.shelter.get_object(slot)
	check(fixture!=null and fixture.room_id==a.routes.room_at(socket["approach"]),house_id+" fixture belongs to real room")
	if house_id=="family_house":
		check(a.construction.accepts("build_e","generator") and a.construction.anchor_defs["build_e"]["room"]=="yard",house_id+" generator has separate yard socket")
	else:check(not a.construction.accepts("build_a","generator"),house_id+" generator withheld until exterior socket exists")
	var copy=script.new()
	root.add_child(copy)
	check(copy.restore(a.save_data()),house_id+" constructed fixture snapshot")
	copy.free()
	a.free()
