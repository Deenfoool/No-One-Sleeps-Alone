extends "res://scripts/ui/preview_game.gd"
const HouseSession=preload("res://scripts/house/house_session.gd")
const BuildVisual=preload("res://scripts/house/construction_visual.gd")
const FixtureView=preload("res://scripts/house/authored_fixture_view.gd")
var fixture_view: FixtureView
var building_visual: BuildVisual
const Actor=preload("res://scripts/house/house_actor.gd")
const HumanoidVisual=preload("res://scripts/characters/humanoid_visual.gd")
const Door=preload("res://scripts/house/house_door.gd")
const HOUSE=preload("res://assets/environment/house/family_house.glb")
var imported:Node3D
var lookup:Dictionary={}
var doors:Dictionary={}
var lamp_nodes:Dictionary={}
var camera_goal:=Vector3(-4,12,52)
var _home_ready:bool=false
var _home_scene: Node3D
var _home_pawns: Dictionary = {}
var _site_scene: Node3D
var _home_snow: Array[GPUParticles3D] = []

func _ready()->void:
	for unused in [session.clock,session.group,session.home,session.weather,session.world]:unused.free()
	session.free()
	session=_create_house_session()
	if _launch_service.pending.is_empty() and "--house-test" in OS.get_cmdline_user_args():
		var roster=preload("res://scripts/characters/starting_roster.gd").new(1042)
		_launch_service.new_game(1042,roster.snapshot(),"family_house")
	var restored_view:bool=_launch_service.pending.has("view")
	super._ready()
	if not _ready_ok:return
	if zone=="home" and not restored_view: _reset_home_camera()
	else:camera_goal=camera.position
	_update_atmosphere()
	
	if status.text=="УБЕЖИЩЕ":
		status.text="Убежище · ПКМ по комнате — идти; ПКМ по двери — действия" if zone=="home" else "Экспедиция"
	_home_ready=true

func _box_collision(parent:Node3D,center:Vector3,size:Vector3,layer:int=2)->StaticBody3D:
	var body:=StaticBody3D.new();body.collision_layer=layer;body.collision_mask=0;parent.add_child(body);body.position=center
	var shape:=CollisionShape3D.new();var cube:=BoxShape3D.new();cube.size=size;shape.shape=cube;body.add_child(shape)
	return body

func _collect(n:Node)->void:
	lookup[str(n.name)]=n
	for child in n.get_children():_collect(child)

func _reset_home_camera() -> void:
	camera_goal=Vector3(-4,12,52)
	camera.position=camera_goal
	camera.look_at(Vector3(-4,2,0))

func _rebuild()->void:
	if not is_instance_valid(_home_scene):
		var initial_zone := zone
		zone="home"
		_build_home_scene()
		_home_scene=scenery
		_home_pawns=pawns
		_home_snow.assign(atmosphere.snow)
		zone=initial_zone
	if zone=="site":
		_home_scene.hide()
		if not is_instance_valid(_site_scene):
			_site_scene=Node3D.new()
			_site_scene.name="ExpeditionScene"
			add_child(_site_scene)
		scenery=_site_scene
		pawns={}
		_site_scene.show()
		super._rebuild()
		return
	var returning := scenery!=_home_scene
	if is_instance_valid(_site_scene):
		remove_child(_site_scene)
		_site_scene.queue_free()
		_site_scene=null
	scenery=_home_scene
	pawns=_home_pawns
	infected_markers.clear()
	_home_scene.show()
	atmosphere.snow.assign(_home_snow)
	atmosphere.last.clear()
	if returning: _reset_home_camera()

func _build_home_scene()->void:
	for child in scenery.get_children():scenery.remove_child(child);child.queue_free()
	pawns.clear();infected_markers.clear();lookup.clear();doors.clear();lamp_nodes.clear()
	imported=_house_scene().instantiate();scenery.add_child(imported);_collect(imported)
	var h=session as HouseSession
	for id in h.manifest.roles:
		if not lookup.has(id):continue
		var node=lookup[id];var data:Dictionary=h.manifest.roles[id]
		if data.cutaway and node is GeometryInstance3D:node.visible=false
		if node is MeshInstance3D and data.role in ["wall","floor"]:
			var body:=StaticBody3D.new();body.collision_layer=1 if data.role=="floor" else 2;body.collision_mask=0;node.add_child(body)
			var col:=CollisionShape3D.new();col.shape=node.mesh.create_trimesh_shape();body.add_child(col)
		# Yard and outbuilding floors remain physical even though their authored role is detail.
		if node is MeshInstance3D and (str(data.source).contains("Двор_слева") or str(data.source).contains("Проезд_справа") or str(data.source).contains("Дорожка")):
			var body:=StaticBody3D.new();body.collision_layer=1;body.collision_mask=0;node.add_child(body)
			var col:=CollisionShape3D.new();col.shape=node.mesh.create_trimesh_shape();body.add_child(col)
	for data in h.manifest.doors:
		var d:=Door.new();scenery.add_child(d);d.bind(scenery,data,lookup);d.clock=h.clock;doors[data.id]=d
		var obj=h.home.shelter.get_object(data.id)
		if obj!=null and obj.kind=="door":
			if str(data.label).contains("рольставня"):
				d.collider=_box_collision(scenery,Vector3(22.89,1.67,.25),Vector3(.1,3.35,3.8),6)
			elif lookup.has(data.node):
				var leaf=lookup[data.node]
				if leaf is MeshInstance3D:
					var bounds:AABB=leaf.get_aabb()
					d.collider=_box_collision(leaf,bounds.get_center(),bounds.size.max(Vector3(.07,.07,.07)),6)
				elif str(data.label).contains("калитка"):
					d.collider=_box_collision(scenery,Vector3(-15.7,1,3.2),Vector3(1.1,2,.08),6)
			if d.collider:d.collider.set_meta("object_id",data.id)
		d.set_open(obj!=null and obj.opened,true)
	_build_transitions()
	# Attic ladder: a reserved transition, not a walkable vertical navmesh surface.
	for i in range(h.manifest.lights.size()):
		var data:Dictionary=h.manifest.lights[i];var lamp:=OmniLight3D.new();scenery.add_child(lamp)
		lamp.position=Vector3(data.position[0],data.position[1],data.position[2]);lamp.light_energy=data.energy*.65;lamp.omni_range=7
		lamp.light_color=Color(data.color[0],data.color[1],data.color[2]);lamp.set_meta("nominal_energy",lamp.light_energy);lamp_nodes["lamp_"+str(i)]=lamp
	for p in h.profiles: _spawn_home_actor(p,scenery,pawns)
	_room_targets()
	fixture_view=FixtureView.new()
	fixture_view.name="AuthoredFurniture"
	scenery.add_child(fixture_view)
	fixture_view.build(h,lookup)
	building_visual=BuildVisual.new()
	building_visual.name="ConstructionFixtures"
	scenery.add_child(building_visual)
	building_visual.configure(h.build_sockets)
	building_visual.sync(h.construction.sites,h.home.shelter)
	_tag(scenery,"ВЫХОД НА ВЫЛАЗКУ",h._home_exit_position()+Vector3(0,1.05,0))
	var cottage:bool=str(h.manifest.get("location_id",""))=="village_cottage"
	LocationDressing.new().dress_house(scenery,cottage)
	if cottage: atmosphere.build_snow(scenery,Vector3.ZERO,10.5,-8.0,-4.0,2.2,8.0)
	else: atmosphere.build_snow(scenery,Vector3(-5,0,0),30.0,-12.0,-5.0,3.0,11.0)

func _ramp(a:Vector3,b:Vector3,width:float)->void:
	var vertices:=PackedVector3Array([a+Vector3(0,0,-width/2),b+Vector3(0,0,-width/2),b+Vector3(0,0,width/2),a+Vector3(0,0,width/2)])
	var hull:=ConvexPolygonShape3D.new();var vs:=vertices.duplicate()
	for v in vertices:vs.append(v-Vector3(0,.15,0))
	hull.points=vs;var body:=StaticBody3D.new();body.collision_layer=1;body.collision_mask=0;scenery.add_child(body)
	var shape:=CollisionShape3D.new();shape.shape=hull;body.add_child(shape)

func _spawn_home_actor(p: Dictionary,parent: Node3D,target: Dictionary) -> void:
	var h := session as HouseSession
	var actor:=Actor.new();actor.name="Survivor_"+str(p.id);parent.add_child(actor)
	actor.position=h.positions3d[p.id];actor.clock=h.clock;actor.door_ready=_door_ready
	actor.collision_layer=8;actor.collision_mask=3;actor.floor_snap_length=.35;actor.safe_margin=.01
	var collision:=CollisionShape3D.new();var cap:=CapsuleShape3D.new();cap.radius=.22;cap.height=1.65;collision.shape=cap;collision.position.y=.825;actor.add_child(collision)
	var visual:=HumanoidVisual.new();visual.name="HumanoidVisual";actor.add_child(visual)
	visual.bind(actor,p,target.size())
	cap.height=visual.height_m;collision.position.y=visual.height_m/2
	_tag(actor,p.first_name,Vector3(0,visual.height_m+.22,0))
	var label=actor.get_child(actor.get_child_count()-1)
	label.font_size=22;label.pixel_size=.008
	actor.arrived.connect(_actor_arrived.bind(p.id));target[p.id]=actor
	actor.visible=h.actor_zone(p.id)=="home" and h.group.get_state(p.id).is_alive()
	if not actor.visible: actor.collision_layer=0
	actor.set_physics_process(actor.visible)
	visual.set_physics_process(actor.visible)

func _configure_new_home_actor(_actor: Actor) -> void:
	pass

func _room_targets()->void:
	for row in [[-2.9,[-2.5,7.2,13.0]],[0.0,[-13.0,-2.5,4.0,7.2,13.0]],[3.3,[-3.2,1.0,7.2,13.0]],[6.6,[-3.2,13.0]]]:
		var y:float=row[0];var cuts:Array=row[1]
		for i in range(cuts.size()-1):
			var left:float=cuts[i];var right:float=cuts[i+1]
			var pick:=_box_collision(scenery,Vector3((left+right)/2,y+1.25,3.3),Vector3(right-left-.12,2.4,.02),16)
			pick.set_meta("floor_y",y);pick.set_meta("hall",left>=7.0)
	for row in [[-34.0,-13.0,0.0,3.32],[13.0,23.0,0.0,3.55]]:
		var pick:=_box_collision(scenery,Vector3((row[0]+row[1])/2,row[2]+1.2,row[3]),Vector3(row[1]-row[0],2.35,.02),16);pick.set_meta("floor_y",row[2]);pick.set_meta("hall",false)

func _door_ready(id:String)->bool:
	var obj=session.home.shelter.get_object(id)
	if obj==null or obj.barricaded:return false
	if not obj.opened:obj.opened=true
	var d:Door=doors.get(id)
	if d==null:return false
	d.set_open(true)
	return d.progress>.85

func _actor_arrived(success:bool,id:String)->void:
	var h=session as HouseSession
	if not _home_pawns.has(id) or h.actor_zone(id)!="home":return
	h.positions3d[id]=_home_pawns[id].global_position;h.positions[id]=Vector2(h.positions3d[id].x,h.positions3d[id].z);h.report_physical_arrival(id,success)
	status.text="Пешка прибыла." if success else "Путь заблокирован."

func _physics_process(_delta:float)->void:
	if not _home_ready or not is_instance_valid(_home_scene):return
	var h=session as HouseSession
	for p in h.profiles:
		if not _home_pawns.has(p.id):
			_spawn_home_actor(p,_home_scene,_home_pawns)
			_configure_new_home_actor(_home_pawns[p.id])
			if zone=="home": _sync_selection_markers()
	for id in _home_pawns:
		var actor:Actor=_home_pawns[id]
		var visual := actor.get_node("HumanoidVisual") as HumanoidVisual
		var present:bool=h.actor_zone(id)=="home" and h.group.get_state(id).is_alive()
		if not present:
			actor.visible=false
			actor.collision_layer=0
			actor.set_physics_process(false)
			visual.set_physics_process(false)
			actor.route.clear()
			actor.velocity=Vector3.ZERO
			continue
		if not actor.visible:
			actor.position=h.positions3d[id]
			actor.route.clear()
			actor.velocity=Vector3.ZERO
			visual.reset_motion()
			actor.collision_layer=8
			actor.set_physics_process(true)
			visual.set_physics_process(true)
			actor.show()
		h.positions3d[id]=actor.global_position;h.positions[id]=Vector2(actor.position.x,actor.position.z)
		visual.injured = h.group.get_state(id).health < 65
		h.home.actions.set_location(id,h.routes.room_at(actor.global_position))
		if h.travel3d.has(id):
			if not h.travel3d[id].issued:
				# Arrival can emit synchronously (e.g. invalid/empty path); mark before dispatch.
				h.travel3d[id].issued=true
				actor.follow(h.travel3d[id].path)
		elif not actor.route.is_empty():actor.stop()
		actor.interaction=""
		var task: Dictionary=h.group.ai.snapshot(id).get("active",{})
		_apply_build_pose(actor,task)
		_apply_fixture_pose(actor,task)

func _process(delta:float)->void:
	if not _ready_ok:return
	if is_instance_valid(building_visual):
		building_visual.sync(session.construction.sites,session.home.shelter)
		building_visual.select_slot(str(hud._construction_selection.get("slot","")) if zone=="home" and hud._window_name=="construction" else "")
	for id in doors:
		var o=session.home.shelter.get_object(id)
		if o!=null:doors[id].set_open(o.opened)
	if zone!="home":super._process(delta);return
	get_node("/root/Soundscape").set_context(zone,session.weather.weather.wind)
	if Rules.remaining_minutes(session.clock.elapsed_minutes)>0:
		if not session.clock.presentation_paused:session.clock.advance_frame(delta,Rules.DURATION_MINUTES)
	else:
		session.clock.set_tactical_pause(true)
		status.text="Наступил срок эвакуации. Завершение кампании ещё недоступно."
	if not modal_pause and not is_instance_valid(settings_menu) and not _confirm.visible:
		var direction:=Vector3(Input.get_action_strength("camera_right")-Input.get_action_strength("camera_left"),Input.get_action_strength("camera_up")-Input.get_action_strength("camera_down"),0)
		camera_goal+=direction*delta*maxf(5,camera.position.z*.25)
		camera_goal.x=clampf(camera_goal.x,-35,26);camera_goal.y=clampf(camera_goal.y,-1,20)
		camera.position=camera.position.lerp(camera_goal,1-exp(-8*delta))
	for id in lamp_nodes:
		var o=session.home.shelter.get_object(id)
		var supplied:float=session.home.shelter.power_fraction(id) if o!=null and o.switched_on else 0.0
		lamp_nodes[id].visible=supplied>.001
		lamp_nodes[id].light_energy=float(lamp_nodes[id].get_meta("nominal_energy",1.0))*supplied
	_update_atmosphere()
	_refresh_hud_if_changed()
	_autosave_if_due()

func _focus(id:String)->void:
	var next: String = session.actor_zone(id)
	if next!="home":super._focus(id);return
	if zone!="home":
		zone="home"
		_rebuild()
	var h=session as HouseSession
	var p:Vector3=h.positions3d[id];camera_goal=Vector3(p.x,p.y+5,24);camera.position=camera_goal;camera.look_at(p+Vector3.UP)
	_select(id,false)

func _save_payload() -> Dictionary:
	var data: Dictionary = super._save_payload()
	if data.has("house_state"):
		for id in data.house_state.travel:
			if _home_pawns.has(id) and data.house_state.travel[id].issued and not _home_pawns[id].route.is_empty():
				data.house_state.travel[id].path=_home_pawns[id].route.duplicate(true)
				data.house_state.positions[id]=_home_pawns[id].position
				var p: Vector3 = _home_pawns[id].position
				data.state.session.positions[id]=Vector2(p.x,p.z)
	return data

func _extra_fixture_picks() -> Dictionary:
	return {}

func _try_fixture_pick(at: Vector2) -> bool:
	if zone!="home" or not is_instance_valid(fixture_view):return false
	var id:=fixture_view.pick(camera,at,_extra_fixture_picks())
	if id.is_empty():return false
	_context(id,at)
	return true

func _apply_fixture_pose(actor: Actor,task: Dictionary) -> void:
	var target:=str(task.get("target_id",""))
	if task.get("phase","")!="work" or not (session as HouseSession).fixture_points.has(target) or not is_instance_valid(fixture_view):return
	var center: Vector3=fixture_view.picks.get(target,(session as HouseSession).fixture_points[target])
	var direction:=center-actor.global_position
	if direction.length()>.05:actor.interaction_yaw=atan2(direction.x,direction.z)
	actor.interaction="interact"
	if task.get("kind","")=="rest":
		actor.interaction="rest"
		actor.interaction_position=actor.global_position

func _try_build_pick(at: Vector2) -> bool:
	if zone!="home" or not is_instance_valid(building_visual):return false
	var slot:=building_visual.pick(camera,at)
	if slot.is_empty():return false
	if not session.construction.sites.get(slot,{}).get("complete",false):
		hud._construction_selection["slot"]=slot
		_construction_menu()
	else:_context(slot,at)
	return true

func _apply_build_pose(actor: Actor,task: Dictionary) -> void:
	var slot:=str(task.get("target_id",""))
	if task.get("phase","")!="work" or not (session as HouseSession).build_sockets.has(slot):return
	var socket: Dictionary=(session as HouseSession).build_sockets[slot]
	var center: Vector3=socket["position"]
	var direction:=center-actor.global_position
	actor.interaction_yaw=atan2(direction.x,direction.z)
	actor.interaction="interact"
	if task.get("kind","")=="sleep":
		actor.interaction="sleep"
		actor.interaction_position=center+Vector3(0,.48,0)

func _context(target:String,at:Vector2)->void:
	if zone!="home":super._context(target,at);return
	var h=session as HouseSession
	var id:String=""
	for candidate in selected:
		if h.actor_zone(candidate)=="home" and h.group.get_state(candidate).is_alive():
			id=candidate
			break
	if id.is_empty():return
	h._refresh(id)
	var options:Array=[]
	for offer in h.group.ai.available_offers(id):
		if offer.target_id!=target:continue
		var verb:String=offer.id.get_slice("|",1)
		var caption: String="Продолжить строительство" if offer.id.begins_with("build:work:") else ("Обработать травму" if verb.begins_with("treat:") else str(LABELS.get(verb,verb)))
		options.append(_context_option(id,target,offer,caption))
	var title := str(h.object_labels.get(target,target))
	var obj=h.home.shelter.get_object(target)
	if obj!=null and obj.kind=="storage":
		if h.storage_access(id):options.push_front({"id":"ui:personal_inventory","label":"Инвентарь и общие запасы","enabled":true})
		options.append({"id":"ui:inventory","label":"Посмотреть общие запасы","enabled":true})
	if not _show_station_context(id,target,title,options,at): hud.show_context(id,title,options,at,"",str(session._profile(id).get("first_name",id)))

func _unhandled_input(event:InputEvent)->void:
	if zone!="home" or not event is InputEventMouseButton:super._unhandled_input(event);return
	if not _ready_ok or modal_pause or is_instance_valid(settings_menu) or _confirm.visible or is_instance_valid(hud._overlay):return
	if not event.pressed:return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		camera.fov=clampf(camera.fov+(-3 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 3),24,70);return
	var at:Vector2=event.position
	var picked := _pick_pawn(at)
	if not picked.is_empty():
		if event.button_index==MOUSE_BUTTON_LEFT:_select(picked,event.ctrl_pressed)
		elif event.button_index==MOUSE_BUTTON_RIGHT:_companion_context(picked,at)
		get_viewport().set_input_as_handled()
		return
	if event.button_index!=MOUSE_BUTTON_RIGHT:return
	if _try_build_pick(at):return
	if _try_fixture_pick(at):return
	# Thin doors are easier to select by their actual projected interaction positions.
	var h=session as HouseSession
	for d in h.manifest.doors:
		if h.home.shelter.get_object(d.id)==null:continue
		var p:=Vector3(d.position[0],d.position[1]+1,d.position[2])
		if camera.unproject_position(p).distance_to(at)<18:_context(d.id,at);return
	for id in lamp_nodes:
		if camera.unproject_position(lamp_nodes[id].global_position).distance_to(at)<14:_context(id,at);return
	var ray:=PhysicsRayQueryParameters3D.create(camera.project_ray_origin(at),camera.project_ray_origin(at)+camera.project_ray_normal(at)*300,1|4|16)
	var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():return
	var obj=hit.collider
	if obj.has_meta("object_id") and session.home.shelter.get_object(str(obj.get_meta("object_id")))!=null:_context(obj.get_meta("object_id"),at);return
	var p:Vector3=hit.position
	if obj.has_meta("floor_y"):
		p.y=float(obj.get_meta("floor_y"));p.z=.75
		if obj.get_meta("hall",false):p.x=7.7
	else:p.y+=.02
	_move_selected(p,event)

func _depart(location:String,members:Array[String])->void:
	super._depart(location,members)

func _create_house_session()->Node:
	return HouseSession.new()

func _house_scene()->PackedScene:
	return HOUSE

func _build_transitions()->void:
	# Smooth collision ramps below the visible steps avoid a capsule catching on each riser.
	for floor_data in [[-2.9,2.9],[0.0,3.3]]:
		var y:float=floor_data[0];var rise:float=floor_data[1]
		_ramp(Vector3(8.1,y,1.925),Vector3(11.9,y+rise/2,1.925),1.35)
		_ramp(Vector3(11.9,y+rise/2,.125),Vector3(8.1,y+rise,.125),1.35)
		_box_collision(scenery,Vector3(12.275,y+rise/2-.09,1.025),Vector3(.75,.18,3.15),1)

func _move_selected(p:Vector3,event:InputEventMouseButton)->void:
	if selected.is_empty():return
	var accepted:bool=false
	for id in selected:
		if session.actor_zone(id)=="home" and session.group.get_state(id).is_alive():
			accepted=(session as HouseSession).request_move(id,p,event.shift_pressed) or accepted
	status.text="Приказ перемещения принят." if accepted else "Путь недоступен."
