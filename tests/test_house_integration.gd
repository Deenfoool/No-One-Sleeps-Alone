extends SceneTree
const Routes=preload("res://scripts/house/house_routes.gd")
const Session=preload("res://scripts/house/house_session.gd")
const Roster=preload("res://scripts/characters/starting_roster.gd")
const House=preload("res://scenes/world/locations/family_house.tscn")
var failures:int=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	if not ok:failures+=1;push_error(label)
func run()->void:
	print("HOUSE TEST setup")
	var data:Dictionary={"version":2,"seed":1042,"house":"family_house","minute":0,"speed":1,"profiles":Roster.new(1042).snapshot()}
	var session:=Session.new();check(session.restore(data),"house setup")
	var first_id: String = session.profiles[0].id
	check(session.group.ai.snapshot(first_id)["autonomous"],"authored survivors have ordinary autonomy by default")
	var second_id:String=session.profiles[1].id
	var second_position:Vector3=session.positions3d[second_id]
	check(session._social_near(first_id,second_id),"same-room neighbors may interact")
	session.positions3d[second_id].y+=3.3
	check(not session._social_near(first_id,second_id),"social interaction cannot cross floors")
	session.positions3d[second_id]=second_position
	var meeting:String=session._council_target(first_id)
	check(not session.routes.route(session.positions3d[first_id],session.points[meeting]).is_empty(),"council has authored gathering point")
	check(not session.storage_access(first_id),"unbound storage returns false, not a null point error")
	var fixture_approach = session.fixture_approach(AABB(Vector3(-6,0,-1.7),Vector3(.8,1.8,.7)))
	check(fixture_approach is Vector3 and session.bind_authored_fixture("family_fridge",fixture_approach),"bind fridge from actual mesh bounds")
	check(session.home.shelter.get_object("family_fridge")!=null,"real fixture registered")
	check(not session.bind_authored_fixture("unregistered",Vector3.ZERO),"unknown fixture rejected")
	check(session.expedition_blocker().is_empty() and session.construction_blocker().is_empty(),"house exposes expedition exit and building sockets")
	check(not session.routes.route(session.positions3d[first_id],session._home_exit_position()).is_empty(),"authored exit is reachable in route graph")
	check(not session._actor_at_exit(first_id,"home"),"actor does not teleport to exit")
	var from:=Vector3(-8,0,.75);var to:=Vector3(-8,3.3,.75)
	print("HOUSE TEST routing")
	var route:Array=session.routes.route(from,to)
	check(not route.is_empty(),"route between floors")
	var has_half_landing:bool=false
	for p in route:
		if absf(p.position.y-1.65)<.01:has_half_landing=true
	check(has_half_landing,"route follows the stair landing")
	var blocked:Dictionary={}
	for d in session.manifest.doors:blocked[d.id]=true
	check(session.routes.route(from,to,blocked).is_empty(),"barricades block route")
	check(session.routes.room_at(Vector3(0,3.3,.75))=="bedroom1","central wing first bedroom boundary")
	check(session.routes.room_at(Vector3(5,3.3,.75))=="bedroom2","open upper room has no phantom partition")
	check(is_equal_approx(session.routes.nodes.ladder_bottom.position.x,7.95),"ladder follows revised Blender position")
	print("HOUSE TEST save")
	var saved:=session.save_data();var restored:=Session.new()
	check(restored.restore(saved),"house snapshot roundtrip")
	check(restored.positions3d==session.positions3d,"3D positions preserved")
	check(restored.fixture_points==session.fixture_points and restored.object_points.has("family_fridge"),"bound furniture positions survive snapshot")
	var bad:=saved.duplicate(true);bad.house_state.positions[session.profiles[0].id]=Vector3(NAN,0,0)
	var invalid:=Session.new();check(not invalid.restore(bad),"non-finite position rejected")
	# A physically travelling actor must restore the remaining path under the same token.
	check(session.group.ai.set_autonomous(first_id,false),"manual route test")
	check(session.request_move(first_id,Vector3(-8,3.3,.75),false),"queue 3D route")
	session.clock.set_tactical_pause(false)
	session.clock.advance(1.0)
	check(session.travel3d.has(first_id),"physical travel active")
	if session.travel3d.has(first_id):
		var travelling:=session.save_data()
		var route_copy:=Session.new()
		check(route_copy.restore(travelling),"in-flight 3D checkpoint")
		check(route_copy.travel3d.get(first_id,{}).get("token")==session.travel3d[first_id]["token"],"route token preserved")
		route_copy.free()
		var corrupted:=travelling.duplicate(true)
		corrupted.house_state.travel[first_id]["token"]="foreign:1"
		var corrupt_route:=Session.new()
		check(not corrupt_route.restore(corrupted),"foreign 3D route token rejected")
		corrupt_route.free()
	session.free();restored.free();invalid.free()
	print("HOUSE TEST scene")
	root.get_node("SessionLaunch").pending=data
	var game=House.instantiate();root.add_child(game)
	await process_frame
	check(game._ready_ok,"scene initialized")
	game.session.clock.set_tactical_pause(false)
	check(game.doors.size()==11,"all independent doors imported")
	check(game.fixture_view.picks.has("family_fridge") and game.fixture_view.picks.has("family_armchair"),"imported furniture resolves into actual interaction markers")
	var ids:Array=game.doors.keys()
	game.doors[ids[0]].set_open(true,true)
	check(game.doors[ids[0]].opened and not game.doors[ids[1]].opened,"opening one door leaves another closed")
	game.doors[ids[0]].set_open(false,true)
	var moving_door=game.doors[ids[0]]
	moving_door.set_open(true);moving_door._process(.10)
	var progress:float=moving_door.progress
	game.session.clock.set_tactical_pause(true);moving_door._process(.25)
	check(is_equal_approx(moving_door.progress,progress) and moving_door.player.speed_scale==0,"tactical pause freezes both door progress and animation")
	game.session.clock.set_tactical_pause(false)
	game.hud.show_dialogue(str(game.session.profiles[0].id),"",{"title":"Test","pages":{"root":{"lines":["Проверка"],"choices":[]}}})
	moving_door._process(.10)
	check(game.session.clock.presentation_paused and moving_door.player.speed_scale==0 and is_equal_approx(moving_door.progress,progress),"dialogue freezes door presentation")
	game.hud.close_window()
	check(not game.session.clock.presentation_paused and not game.session.clock.tactical_paused,"closing dialogue restores unpaused clock")
	game.session.clock.set_speed(4);moving_door._process(.10)
	check(moving_door.progress>progress+.6 and moving_door.player.speed_scale==4,"door animation follows game speed")
	game.session.clock.set_speed(1);moving_door.set_open(false,true)
	var actor_id:String=game.session.profiles[0].id
	game.pawns[actor_id].speed=14
	print("HOUSE TEST motion")
	check(game.session.request_move(actor_id,Vector3(7.7,3.3,-1.0),false),"upper floor command accepted")
	var reached:bool=false
	for i in range(2600):
		await physics_frame
		if game.pawns[actor_id].global_position.distance_to(Vector3(7.7,3.3,-1.0))<.32:reached=true;break
	check(reached,"physical capsule reaches upper floor through doors and stairs")
	if not reached:print("ACTOR_STOPPED_AT ",game.pawns[actor_id].global_position," route ",game.pawns[actor_id].route," state ",game.session.group.ai.snapshot(actor_id))
	for goal in [Vector3(-1,-2.9,.75),Vector3(-1,6.6,.75)]:
		check(game.session.request_move(actor_id,goal,false),"floor transition accepted")
		var success:bool=false
		for i in range(2600):
			await physics_frame
			if game.pawns[actor_id].global_position.distance_to(goal)<.32:success=true;break
		check(success,"physical arrival at floor "+str(goal.y))
		if not success:print("TRANSITION_STOPPED ",game.pawns[actor_id].position," ",game.pawns[actor_id].route)
	var original_home = game._home_scene
	var original_actor = game._home_pawns[actor_id]
	game.zone="site"
	game._rebuild()
	check(game._home_scene==original_home and game._home_pawns[actor_id]==original_actor and not original_home.visible,"site view retains hidden home and physical actors")
	game.zone="home"
	game._rebuild()
	check(game.pawns[actor_id]==original_actor and original_home.visible,"home view restores original scene rather than recreating actors")
	game.free();await process_frame;await process_frame
	print("House integration: failures=",failures)
	quit(0 if failures==0 else 1)
