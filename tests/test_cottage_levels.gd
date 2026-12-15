extends SceneTree
const Session=preload("res://scripts/house/cottage_session.gd")
const Roster=preload("res://scripts/characters/starting_roster.gd")
const Scene=preload("res://scenes/world/locations/village_cottage.tscn")
var failures:int=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	if not ok:failures+=1;push_error(label)
func run()->void:
	var data:Dictionary={"version":2,"seed":1042,"house":"village_cottage","minute":0,"speed":1,"profiles":Roster.new(1042).snapshot()}
	root.get_node("SessionLaunch").pending=data
	var game=Scene.instantiate();root.add_child(game);await process_frame
	game._end_arrival()
	game.session.critical.enabled=false
	game.session.clock.set_tactical_pause(false)
	game.session.clock.minutes_per_real_second=4
	var id=game.session.profiles[0].id
	game._select(id,false)
	var actor=game.pawns[id]
	var cellar:=Vector3(-7,-1.64,.5)
	var attic:=Vector3(1,3.435,.5)
	check(game.session.routes.route(cellar,attic,{"Cellar_Hatch":true}).is_empty(),"blocked cellar")
	check(game.session.routes.route(attic,cellar,{"Attic_Hatch":true}).is_empty(),"blocked attic")
	check(game.ladder_sections.size()==3,"ladder sections")
	for goal in [cellar,attic,Vector3(-2,.6,.5)]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_RIGHT;event.pressed=true
		event.position=game.camera.unproject_position(Vector3(goal.x,goal.y+.55,2.1))
		game._unhandled_input(event)
		check(game.move_point.distance_to(goal)<.25,"click %s got %s"%[goal,game.move_point])
		check(not is_instance_valid(game.hud._context),"floor click orders directly")
		var saved:=false
		for i in 1200:
			await physics_frame
			if not saved and not actor.route.is_empty() and actor.route[0].get("hatch",false):
				var snapshot=game._save_payload()
				check(snapshot.house_state.travel[id].path[0].get("hatch",false),"save remaining route")
				var restored:=Session.new()
				check(restored.restore(snapshot) and not restored.travel3d[id].issued and restored.travel3d[id].path[0].get("hatch",false),"restore ladder")
				for node in [restored.clock,restored.group,restored.home,restored.weather,restored.world]:node.free()
				restored.free()
				saved=true
			if actor.position.distance_to(goal)<.25 and actor.route.is_empty():break
		print(goal," actual ",actor.position," ",game.status.text," ",actor.route.slice(0,1))
		check(saved and actor.position.distance_to(goal)<.25,"arrived %s"%goal)
	check(game.doors.Attic_Hatch.opened and game.doors.Cellar_Hatch.opened,"hatches opened")
	var direct:=InputEventMouseButton.new()
	direct.button_index=MOUSE_BUTTON_RIGHT
	direct.pressed=true
	game._move_selected(cellar,direct)
	var redirected:=false
	for i in 800:
		await physics_frame
		if not redirected and actor.position.y<-.42:
			game._move_selected(Vector3(-5.3,.6,.5),direct)
			redirected=true
		if redirected and actor.route.is_empty() and actor.position.distance_to(game.move_point)<.25:break
	check(redirected and actor.position.distance_to(game.move_point)<.25,"redirect on ladder %s"%actor.position)
	print("levels failures ",failures)
	game.free();quit(int(failures>0))
