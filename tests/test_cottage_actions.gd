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
	for i in 4:
		data.profiles[i].sex="female" if i==2 else "male"
		data.profiles[i].appearance.cast_id=i
		data.profiles[i].appearance.outfit_variant=[0,3,2,4][i]
	data.profiles[0].appearance.merge({"height_cm": 193, "body_width": 1.16, "body_depth": 0.91}, true)
	var session:=Session.new();check(session.restore(data),"new cottage initializes")
	var id:String=session.profiles[0].id
	check(session.home.shelter.get_object("cottage_bed_left").kind=="bed","authored bed registered")
	for i in range(7):check(session.home.shelter.get_object("cottage_light_"+str(i)).kind=="lamp","logical cottage fixture "+str(i))
	check(session.home.shelter.get_object("Fridge_Control_refrigerator_door_main")==null,"fridge leaf is not a structural door")
	check(session.home.shelter.get_object("Window_Кухня_Наружная_Leaf_0").kind=="window","one logical window")
	check(session.home.shelter.get_object("Window_Кухня_Внутренняя_Leaf_0")==null,"duplicate window excluded")
	var access_offer:=false
	for offer in session.group.ai.available_offers(id):
		if offer.id=="cottage_fridge|access_storage|0":access_offer=not offer.autonomous and offer.reachable
	check(access_offer,"storage access is a manual physical action")
	session.home.shelter.get_object("cottage_light_2").switched_on=false
	check(not session.request_move_mode(id,Vector3.ZERO,false,"fly"),"invalid locomotion rejected")
	check(session.routes.route(Vector3(-6,.6,.5),Vector3(4,.6,.5),{"Partition_3_Door":true}).is_empty(),"blocked room remains unreachable")
	check(session.request_move_mode(id,Vector3(-6,.6,.5),false,"crouch"),"crouch order accepted")
	var saved:=session.save_data();var restored:=Session.new()
	check(restored.restore(saved),"cottage checkpoint restores")
	check(not restored.home.shelter.get_object("cottage_light_2").switched_on,"light switch state survives save")
	check(restored.profiles[0].appearance == session.profiles[0].appearance, "custom appearance survives save and load")
	check(restored.point_modes==session.point_modes,"locomotion queue survives checkpoint")
	var legacy:=saved.duplicate(true)
	legacy.state.home.objects.erase("cottage_light_2")
	var old_leaf:=legacy.state.home.objects["Entrance_Left_Door"].duplicate(true)
	old_leaf["id"]="Fridge_Control_refrigerator_door_main"
	legacy.state.home.objects[old_leaf["id"]]=old_leaf
	var migrated:=Session.new()
	check(migrated.restore(legacy),"older furniture snapshot migrates")
	check(migrated.home.shelter.get_object("cottage_light_2")!=null and migrated.home.shelter.get_object(old_leaf["id"])==null,"missing lamp restored; decorative door removed")
	migrated.free()
	var bad:=saved.duplicate(true);bad.house_state.point_modes["walk_1"]="fly"
	var invalid:=Session.new();check(not invalid.restore(bad),"malformed movement rejected")
	session.free();restored.free()
	for n in [invalid.clock,invalid.group,invalid.home,invalid.weather,invalid.world]:n.free()
	invalid.free()
	root.get_node("SessionLaunch").pending=data
	var game=Scene.instantiate();root.add_child(game);await process_frame
	check(game._ready_ok,"cottage scene initialized")
	if not game._ready_ok:game.free();quit(1);return
	game.session.home.shelter.get_object("cottage_light_2").switched_on=false
	game._refresh_light()
	check(not game.lighting.bulbs[2].visible,"actual room bulb follows logical switch")
	check(game.doors["Fridge_Control_refrigerator_door_main"].collider==null,"fridge animation does not create doorway obstacle")
	check(game.fixture_view.picks.has("cottage_pantry"),"cellar shelf resolves to physical fixture")
	for i in 4:
		var profile=game.session.profiles[i]
		var visual=game.pawns[profile.id].get_node("HumanoidVisual")
		check(visual.model.scene_file_path.ends_with("cast%d.glb"%[2,3,0,1][i]),"archive model instantiated")
	check(game.arrival != null,"fresh arrival presents the cottage")
	var interrupt := InputEventKey.new()
	interrupt.pressed = true
	interrupt.keycode = KEY_SPACE
	game._input(interrupt)
	check(game.arrival == null and game.camera.h_offset == 0 and game.hud.modulate.a == 1,"first input ends presentation")
	var portrait: Texture2D = game._avatar_portrait(game.session.profiles[0])
	check(portrait is ViewportTexture, "gameplay uses avatar render as portrait")
	check(portrait == game._avatar_portrait(game.session.profiles[0]), "portrait is reused on HUD refresh")
	check(game.camera.position.is_equal_approx(game.ReferenceCamera.TARGET+game.ReferenceCamera.OFFSET),"legacy view migrates to reference framing")
	var pick_id:String=game.session.profiles[0].id
	var pick_actor:Node3D=game.pawns[pick_id]
	var body_click:=InputEventMouseButton.new()
	body_click.button_index=MOUSE_BUTTON_LEFT
	body_click.pressed=true
	body_click.position=game.camera.unproject_position(pick_actor.global_position+Vector3.UP*1.35)
	check(game._pick_pawn(body_click.position)==pick_id,"upper body is pickable")
	game._unhandled_input(body_click)
	check(pick_id in game.selected and pick_actor.get_node("SelectionRing").visible,"body click selects and marks pawn")
	var move_click:=InputEventMouseButton.new()
	move_click.button_index=MOUSE_BUTTON_RIGHT
	move_click.pressed=true
	game._move_selected(pick_actor.global_position,move_click)
	check(not is_instance_valid(game.hud._context),"floor move does not open context")
	var wallpapers:int=0
	for key in game.session.manifest.roles:
		var source:String=game.session.manifest.roles[key].source
		if not source in ["RearWall_Кухня","RearWall_Зал","RearWall_Спальня"]:continue
		var mesh:MeshInstance3D=game.lookup[key];var material:Material=mesh.get_active_material(0)
		check(material is StandardMaterial3D and material.albedo_texture!=null,"wallpaper exports as textured PBR: "+source)
		if material is StandardMaterial3D and material.albedo_texture!=null:
			var image:Image=material.albedo_texture.get_image()
			if image.is_compressed():image.decompress()
			var sample:Color=image.get_pixel(image.get_width()/2,image.get_height()/2)
			check(sample.r+sample.g+sample.b>.4 and sample.a>.99,"wallpaper is opaque and retains palette: "+source)
			wallpapers+=1
	check(wallpapers==3,"all room wallpapers connected")
	id=game.session.profiles[0].id
	var avatar: Node3D = game.pawns[id].get_node("HumanoidVisual").model
	var avatar_mesh := avatar.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	check(avatar_mesh.mesh.get_surface_count() >= 8, "civilian has distinct garment, skin, hair and eye surfaces")
	var civilian_visual = game.pawns[id].get_node("HumanoidVisual")
	var walk: Animation = civilian_visual.player.get_animation("locomotion/walk")
	var walk_path := NodePath(str(avatar.get_path_to(civilian_visual.skeleton)) + ":upperarm_l")
	check(walk.find_track(walk_path, Animation.TYPE_ROTATION_3D) >= 0, "walk targets the imported civilian skeleton")
	check(is_equal_approx(avatar.scale.x / avatar.scale.y, 1.16), "custom width reaches animated pawn")
	check(is_equal_approx(avatar.scale.z / avatar.scale.y, 0.91), "custom depth reaches animated pawn")
	game._select(id,false)
	var click:=InputEventMouseButton.new();click.button_index=MOUSE_BUTTON_RIGHT;click.pressed=true
	click.position=game.camera.unproject_position(game.PICK_POINTS.cottage_cooker)
	game._unhandled_input(click)
	check(is_instance_valid(game.hud._context),"visible cooker opens contextual actions through mouse input")
	game.hud.close_context()
	game.session.critical.enabled=false
	for p in game.session.profiles:
		var state=game.session.group.get_state(p.id);state.energy=90;state.fear=0;state.pain=0;state.health=100
	game.session.clock.set_tactical_pause(false)
	game.session.clock.minutes_per_real_second=4
	game.pawns[id].speed=8
	for mode in ["run","crouch","walk"]:
		var goal:=Vector3(-5.4 if mode!="crouch" else -6.3,.60,.5)
		check(game.session.request_move_mode(id,goal,false,mode),"mode accepted "+mode)
		var reached:bool=false;var animated:bool=false
		for i in range(600):
			await physics_frame
			var visual=game.pawns[id].get_node("HumanoidVisual")
			if visual.state in (["run","jog"] if mode=="run" else ["crouch_walk"] if mode=="crouch" else ["walk","run","jog"]):animated=true
			if game.pawns[id].global_position.distance_to(goal)<.25:reached=true;break
		check(reached,"physical arrival "+mode);check(animated,"measured locomotion clip "+mode)
		if mode=="crouch":
			var capsule:CollisionShape3D=game.pawns[id].get_child(0)
			check(capsule.shape.height<game.pawns[id].standing_height*.7,"crouch changes physical clearance")
	game.session.clock.set_tactical_pause(true)
	var still:Vector3=game.pawns[id].global_position
	check(game.session.request_move_mode(id,Vector3(-6,.60,.5),false,"run"),"paused order accepted")
	for i in range(10):await physics_frame
	check(game.pawns[id].global_position.is_equal_approx(still),"pause keeps physical position")
	game.session.clock.set_tactical_pause(false)
	var stock=game.session.home.shelter.stock
	stock.add("raw_food",4);stock.add("water",3);stock.add("wood",5)
	var meals:int=stock.amount("meal")
	check(game.session.apply_command({"kind":"order","actor":id,"action":"cottage_cooker|recipe:cook_meals|0","append":false}),"cook command accepted")
	var cooked:bool=false
	for i in range(1400):
		await physics_frame
		if stock.amount("meal")==meals+3:cooked=true;break
	check(cooked,"physical approach, cooking and recipe result")
	check(game.session.apply_command({"kind":"order","actor":id,"action":"cottage_heater|switch_on|0","append":false}),"ignite command accepted")
	for i in range(1400):
		await physics_frame
		if game.session.home.shelter.get_object("cottage_heater").switched_on:break
	check(game.session.home.shelter.get_object("cottage_heater").switched_on,"heater actually ignites after approach")
	for i in range(60):
		await physics_frame
		if game.session.home.shelter._burn.has("cottage_heater"):break
	var wood_before:int=stock.amount("wood")
	var fuel_before:int=int(game.session.home.shelter._burn.get("cottage_heater",0))
	check(game.session.apply_command({"kind":"order","actor":id,"action":"cottage_heater|refuel|0","append":false}),"manual refuel order accepted")
	var refuelled:bool=false
	for i in range(600):
		await physics_frame
		if stock.amount("wood")==wood_before-1 and int(game.session.home.shelter._burn.get("cottage_heater",0))>fuel_before:refuelled=true;break
	check(refuelled,"refuel consumes one wood and adds real burn time")
	check(game.session.apply_command({"kind":"order","actor":id,"action":"cottage_bed_left|sleep|0","append":false}),"bed order accepted")
	var sleeping:bool=false
	for i in range(1400):
		await physics_frame
		if game.pawns[id].interaction=="sleep":sleeping=true;break
	check(sleeping,"reaches bedroom and uses bed")
	var other:String=game.session.profiles[1].id
	check(game.session.apply_command({"kind":"order","actor":other,"action":"cottage_bed_left|sleep|0","append":false}),"second bed request queued")
	for i in range(25):await physics_frame
	check(game.pawns[other].interaction!="sleep","one bed cannot host two actors")
	check(game.session.apply_command({"kind":"order","actor":other,"action":"cottage_bed_right|sleep|0","append":false}),"second independent bed order accepted")
	var second_sleeping:bool=false
	for i in range(1200):
		await physics_frame
		if game.pawns[other].get_node("HumanoidVisual").domestic.phase=="hold":second_sleeping=true;break
	check(second_sleeping,"second actor lies on the right bed independently")
	saved=game._save_payload();restored=Session.new();check(restored.restore(saved),"working actions restore")
	check(restored.group.ai.snapshot(id).active.get("phase")=="work","sleep phase restored")
	check(restored.presentation_states.has(id),"interaction presentation saved independently from simulation")
	check(restored.presentation_states[other].phase=="hold","lying phase preserved across save")
	restored.free()
	game.session.group.ai.cancel_orders(id,true);await physics_frame;await physics_frame
	check(game.pawns[id].interaction=="","cancellation releases visual pose")
	check(not game.session.group.ai.reservations.snapshot().has("cottage_bed_left:0"),"cancellation releases occupied bed")
	game.camera.position+=Vector3(.8,.3,0);game.camera_goal=game.camera.position;game.camera.fov=34
	var camera_position:Vector3=game.camera.position
	saved=game._save_payload()
	check(saved.view.framing_version==game.ReferenceCamera.VERSION,"save includes camera framing migration version")
	game.free();await process_frame;await process_frame
	root.get_node("SessionLaunch").pending=saved
	var loaded=Scene.instantiate();root.add_child(loaded);await process_frame
	check(loaded.arrival == null and loaded.hud.modulate.a == 1,"load bypasses introduction")
	for i in 4:
		check(loaded.session.profiles[i].appearance.cast_id==i,"cast identity restored")
	check(loaded._ready_ok and loaded.camera.position.is_equal_approx(camera_position) and loaded.camera.fov==34,"saved reference view restores without resetting player pan or zoom")
	loaded.free();await process_frame;await process_frame
	print("Cottage actions: failures=",failures);quit(0 if failures==0 else 1)

