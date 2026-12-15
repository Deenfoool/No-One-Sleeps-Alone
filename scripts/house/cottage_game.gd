extends "res://scripts/house/house_game.gd"
const CottageSession=preload("res://scripts/house/cottage_session.gd")
const COTTAGE=preload("res://assets/environment/cottage/village_cottage.glb")
const ReferenceCamera=preload("res://scripts/ui/reference_house_camera.gd")
var _last_feedback:String=""
var move_point:=Vector3.ZERO
const Lighting=preload("res://scripts/house/cottage_lighting.gd")
var lighting:Lighting
var zoom_goal:=0.0
var fire_light:OmniLight3D
var fire_meshes:Array=[]
var fire_materials:Array=[]
var fire_seconds:float=0
var stove_handle:MeshInstance3D
var ready_log:MeshInstance3D
var arrival: Tween

func _end_arrival() -> void:
	if arrival == null: return
	arrival.kill()
	arrival = null
	camera.h_offset = 0.0
	hud.modulate.a = 1.0

func _input(event: InputEvent) -> void:
	if arrival != null and event.is_pressed():
		_end_arrival()
const PICK_POINTS={"cottage_cooker":Vector3(-4.57,1.15,-2.35),"cottage_fridge":Vector3(-7.25,1.5,-2.7),"cottage_heater":Vector3(1.7,1.5,-1.87),"cottage_bed_left":Vector3(2.83,1.05,-1.4),"cottage_bed_right":Vector3(5.17,1.05,-1.4),"cottage_sofa":Vector3(-2.4,1.2,-1.8)}

func _unhandled_input(event:InputEvent)->void:
	if _ready_ok and zone=="home" and not modal_pause and not is_instance_valid(settings_menu) and not _confirm.visible and not is_instance_valid(hud._overlay) and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		var steps:float=-2.0 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 2.0
		if steps>0 and camera_goal.z<ReferenceCamera.TARGET.z+ReferenceCamera.OFFSET.z-.01:
			var travel:=minf(2.2,ReferenceCamera.TARGET.z+ReferenceCamera.OFFSET.z-camera_goal.z)
			camera_goal+=ReferenceCamera.OFFSET*travel/ReferenceCamera.OFFSET.z
			return
		zoom_goal=clampf((zoom_goal if zoom_goal>0 else camera.fov)+steps,ReferenceCamera.MIN_FOV,ReferenceCamera.MAX_FOV)
		return
	if _ready_ok and zone=="home" and not selected.is_empty() and not modal_pause and not is_instance_valid(settings_menu) and not _confirm.visible and not is_instance_valid(hud._overlay):
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
			if not _pick_pawn(event.position).is_empty():
				super._unhandled_input(event);return
			if _try_build_pick(event.position):return
			if _try_fixture_pick(event.position):return
			if zone=="home":
				var origin:=camera.project_ray_origin(event.position)
				var ray:=camera.project_ray_normal(event.position)
				if absf(ray.z)>.001:
					var hit:=origin+ray*((2.1-origin.z)/ray.z)
					if hit.y>=-1.87 and hit.y<.36 and hit.x>=-7.8 and hit.x<=-4.5:
						_move_selected(Vector3(hit.x,-1.64,.5),event);return
					if hit.y>=3.29 and hit.y<=6.8-absf(hit.x-.35)*.38 and hit.x>=-7.8 and hit.x<=8:
						_move_selected(Vector3(hit.x,3.435,.5),event);return
	super._unhandled_input(event)

func _extra_fixture_picks() -> Dictionary:
	var result:=PICK_POINTS.duplicate()
	for i in range(Lighting.FIXTURES.size()):result["cottage_light_"+str(i)]=Lighting.FIXTURES[i][0]
	return result

func _create_house_session()->Node:return CottageSession.new()

func _save_payload()->Dictionary:
	for id in _home_pawns:
		(session as CottageSession).presentation_states[id]=_home_pawns[id].get_node("HumanoidVisual").domestic.snapshot()
	var data:Dictionary=super._save_payload()
	data.view["framing_version"]=ReferenceCamera.VERSION
	return data

func _house_scene()->PackedScene:return COTTAGE
var ladder_sections:Dictionary={}
func _build_transitions()->void:
	_box_collision(scenery,Vector3(-6.15,-1.76,-.10),Vector3(3.3,.22,4.9),1)
	_box_collision(scenery,Vector3(.1,3.4125,-.65),Vector3(15.8,.025,5.5),1)
	_box_collision(scenery,Vector3(-6.225,.549,-1.025),Vector3(1.1,.10,1.15),1)
	ladder_sections.clear()
	for key in (session as CottageSession).manifest.roles:
		var source:String=(session as CottageSession).manifest.roles[key].source
		if source.begins_with("Attic_Ladder_Section_") and lookup.has(key):
			ladder_sections[lookup[key]]=[lookup[key].global_transform,int(source.right(1))]

func _extend_ladder()->void:
	if not doors.has("Attic_Hatch"):return
	var t:float=doors.Attic_Hatch.progress
	for part in ladder_sections:
		var rest:Transform3D=ladder_sections[part][0]
		var index:int=ladder_sections[part][1]
		var turn:=Basis(Vector3.RIGHT,-PI*.5*minf(1,t*2))
		var pivot:=Vector3(-.9,3.43,-.77)
		part.global_transform=Transform3D(turn*rest.basis,pivot+turn*(rest.origin-pivot)-Vector3.UP*.94*index*maxf(0,t*2-1))


func _ready()->void:
	if _launch_service.pending.is_empty() and "--cottage-test" in OS.get_cmdline_user_args():
		var roster=preload("res://scripts/characters/starting_roster.gd").new(1042)
		_launch_service.new_game(1042,roster.snapshot(),"village_cottage")
	var view:Dictionary=_launch_service.pending.get("view",{}).duplicate(true)
	var fresh:bool = not _launch_service.pending.has("state") and not _launch_service.pending.has("view")
	super._ready()
	if not _ready_ok:return
	if zone=="home":
		if view.get("framing_version",0) in [2,ReferenceCamera.VERSION]:
			camera.position=view.camera_position;camera.rotation=view.camera_rotation;camera.fov=clampf(view.fov,ReferenceCamera.MIN_FOV,ReferenceCamera.MAX_FOV)
		else:ReferenceCamera.reset(camera)
	camera_goal=camera.position
	if status.text.begins_with("Убежище") or status.text=="УБЕЖИЩЕ":status.text="ПКМ по полу — шаг / бег / присяд; по мебели — действие. Space — пауза."
	_last_feedback=status.text
	if not status.text.is_empty():hud.show_notice(status.text)
	status.hide()
	_update_hud()
	if fresh and zone == "home":
		# Presentation offsets never enter the saved view or the simulation.
		camera.h_offset = -0.65
		hud.modulate.a = 0.0
		arrival = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		arrival.tween_property(camera, "h_offset", 0.0, 0.85)
		arrival.tween_property(hud, "modulate:a", 1.0, 0.52).set_delay(0.18)
		arrival.finished.connect(func(): arrival = null)

func _switch_zone()->void:
	var previous:String=zone
	super._switch_zone()
	if zone!=previous:
		if zone=="home":ReferenceCamera.reset(camera)
		camera_goal=camera.position

func _focus(id:String)->void:
	if session.actor_zone(id)!="home":super._focus(id);return
	if zone!="home":
		zone="home"
		_rebuild()
	camera_goal=ReferenceCamera.focus_position((session as CottageSession).positions3d[id])
	zoom_goal=ReferenceCamera.FOV
	_select(id,false)

func _reset_home_camera() -> void:
	ReferenceCamera.reset(camera)
	camera_goal=camera.position

func _rebuild()->void:
	camera.environment=null
	zoom_goal=0
	super._rebuild()
	for child in get_children():
		if child is DirectionalLight3D:child.visible=zone!="home"
	if zone=="home" and lighting:
		camera.environment=lighting.environment
		_refresh_light()

func _sync_furniture_leaves() -> void:
	var fridge_active:=false
	for id in _home_pawns:
		if session.actor_zone(id)!="home":continue
		var task: Dictionary=session.group.ai.snapshot(id).get("active",{})
		fridge_active=fridge_active or (task.get("phase")=="work" and task.get("target_id")=="cottage_fridge")
	for id in doors:
		if str(id)=="Fridge_Control_refrigerator_door_main":
			doors[id].set_open(fridge_active)
		elif str(id)=="Stove_Firebox_Door":
			# Domestic fuel animation owns presentation_open; this leaf is not a structural object.
			doors[id].set_open(false)
		elif str(id).begins_with("Window_") and session.home.shelter.get_object(id)==null:
			var master:=str(id).replace("_Внутренняя_","_Наружная_").replace("_Leaf_1","_Leaf_0")
			var window=session.home.shelter.get_object(master)
			if window!=null:doors[id].set_open(window.opened)

func _refresh_light()->void:
	var shelter=session.home.shelter
	var power:=float(shelter.power_state.get("fraction",1.0 if shelter.grid_power or shelter.powered else 0.0))
	var supplies: Dictionary={}
	for i in range(Lighting.FIXTURES.size()):
		var id: String="cottage_light_"+str(i)
		var obj=shelter.get_object(id)
		supplies[i]=shelter.power_fraction(id) if obj!=null and obj.switched_on else 0.0
	lighting.update(session.clock.elapsed_minutes,power,session.weather.weather.snapshot(),supplies)

func _process(delta:float)->void:
	super._process(delta)
	if is_instance_valid(_home_scene):_extend_ladder()
	if _ready_ok and is_instance_valid(_home_scene):_sync_furniture_leaves()
	if _ready_ok and zone=="home" and lighting:
		_refresh_light()
		if zoom_goal>0:
			camera.fov=lerpf(camera.fov,zoom_goal,1-exp(-14*delta))
			if absf(camera.fov-zoom_goal)<.01:
				camera.fov=zoom_goal
				zoom_goal=0
	if _ready_ok and status.text!=_last_feedback:
		_last_feedback=status.text;hud.show_notice(status.text)

func _configure_new_home_actor(actor: Actor) -> void:
	actor.get_node("HumanoidVisual").domestic.handle_provider=_firebox_handle_target
	for mesh in actor.get_node("HumanoidVisual").find_children("*","MeshInstance3D",true,false):
		mesh.set_layer_mask_value(2,true)

func _room_targets()->void:
	fire_meshes.clear();fire_materials.clear();stove_handle=null;ready_log=null
	for i in range(5):
		var left:float=CottageSession.CottageRoutes.CUTS[i];var right:float=CottageSession.CottageRoutes.CUTS[i+1]
		var pick:=_box_collision(scenery,Vector3((left+right)/2,1.8,2.1),Vector3(right-left-.15,2.4,.02),16)
		pick.set_meta("floor_y",.60);pick.set_meta("hall",false)
	for id in CottageSession.FIXTURES:
		var f:Dictionary=CottageSession.FIXTURES[id]
		var pick:=_box_collision(scenery,f.point+Vector3(0,.65,0),Vector3(.65,1.3,.25),4);pick.set_meta("object_id",id)
	# Explicit solid furniture bounds. The authored front corridor remains unobstructed.
	for data in [[Vector3(2.83,.95,-1.375),Vector3(.90,.70,2.05)],[Vector3(5.17,.95,-1.375),Vector3(.90,.70,2.05)],[Vector3(1.71,1.62,-1.87),Vector3(.8,2,1.12)]]:
		_box_collision(scenery,data[0],data[1],2)
	lighting=Lighting.new()
	lighting.build(scenery,imported)
	for pawn in pawns.values():
		for label in pawn.find_children("*","Label3D",true,false):
			label.outline_modulate=Color("090b10")
			label.outline_size=13
			label.render_priority=3
		for mesh in pawn.get_node("HumanoidVisual").find_children("*","MeshInstance3D",true,false):
			mesh.set_layer_mask_value(2,true)
	fire_light=OmniLight3D.new();scenery.add_child(fire_light);fire_light.position=Vector3(1.3,1.1,-1.85);fire_light.light_color=Color("ff681d");fire_light.omni_range=2.35;fire_light.shadow_enabled=true;fire_light.light_size=.07
	for key in (session as CottageSession).manifest.roles:
		if (session as CottageSession).manifest.roles[key].source=="Stove_Door_Latch" and lookup.has(key):stove_handle=lookup[key]
		if str((session as CottageSession).manifest.roles[key].source).begins_with("Stove_Animated_Fire") and lookup.has(key):
			var mesh:MeshInstance3D=lookup[key];fire_meshes.append(mesh)
			for surface in range(mesh.mesh.get_surface_count()):
				var original:Material=mesh.get_active_material(surface)
				if original is StandardMaterial3D:
					var m:StandardMaterial3D=original.duplicate();m.uv1_scale=Vector3(.2,.2,1)
					mesh.set_surface_override_material(surface,m);fire_materials.append(m)
	_build_domestic_props()
	for id in pawns:
		pawns[id].get_node("HumanoidVisual").domestic.handle_provider=_firebox_handle_target
		pawns[id].get_node("HumanoidVisual").domestic.restore((session as CottageSession).presentation_states.get(id,{}))
		if pawns[id].get_node("HumanoidVisual").domestic.door_open and doors.has("Stove_Firebox_Door"):
			doors.Stove_Firebox_Door.presentation_open=true;doors.Stove_Firebox_Door.set_open(true,true)

func _prop(name:String,mesh:Mesh,at:Vector3,color:Color)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.name=name;n.mesh=mesh
	var material:=StandardMaterial3D.new();material.albedo_color=color;material.roughness=.65
	n.material_override=material;scenery.add_child(n);n.position=at;return n

func _firebox_handle_target()->Vector3:
	return stove_handle.global_transform*stove_handle.get_aabb().get_center()-Vector3(.07,0,0) if is_instance_valid(stove_handle) else Vector3(1.28,1.1,-1.97)

func _build_domestic_props()->void:
	var pot:=CylinderMesh.new();pot.top_radius=.105;pot.bottom_radius=.09;pot.height=.20;pot.radial_segments=32
	_prop("CookingEnamelPan",pot,Vector3(-4.60,1.57,-2.35),Color("c3c2a8"))
	var soup:=CylinderMesh.new();soup.top_radius=.098;soup.bottom_radius=.098;soup.height=.006
	_prop("PanContents",soup,Vector3(-4.60,1.672,-2.35),Color("53452c"))
	var rim:=TorusMesh.new();rim.inner_radius=.097;rim.outer_radius=.109
	_prop("PanBlueRim",rim,Vector3(-4.60,1.673,-2.35),Color("273b4a"))
	for side in [-1,1]:
		var handle:=TorusMesh.new();handle.inner_radius=.028;handle.outer_radius=.04
		_prop("PanHandle",handle,Vector3(-4.60,1.65,-2.35+side*.145),Color("273b4a"))
	var shelf:=BoxMesh.new();shelf.size=Vector3(.30,.03,.37)
	_prop("LogStand",shelf,Vector3(1.045,.951,-2.38),Color("543f31"))
	for x in [.925,1.165]:
		var bracket:=BoxMesh.new();bracket.size=Vector3(.025,.336,.32)
		_prop("LogSupport",bracket,Vector3(x,.768,-2.38),Color("393334"))
	for i in range(3):
		var wood:=CylinderMesh.new();wood.height=.32;wood.top_radius=.036;wood.bottom_radius=.044;wood.radial_segments=9
		var log_node:=_prop("StoveReadyWood",wood,Vector3(.96+i*.085,1.01,-2.38),Color("765038"));log_node.rotation.x=PI/2
		if i==0:ready_log=log_node

func _move_selected(p:Vector3,event:InputEventMouseButton)->void:
	if selected.is_empty():return
	hud.close_context()
	var level:String=(session as CottageSession).routes.room_at(p)
	var point:=Vector3(p.x,.60,.5)
	if level in CottageSession.CottageRoutes.LEVELS:
		var info:Dictionary=CottageSession.CottageRoutes.LEVELS[level]
		point=Vector3(clampf(p.x,info.bounds.x,info.bounds.y),info.outer.y,.5)
	move_point=point
	var mode:String="crouch" if event.alt_pressed else "run" if event.ctrl_pressed else "walk"
	var accepted:bool=false
	for id in selected:
		if session.actor_zone(id)==zone and session.group.get_state(id).is_alive():
			accepted=(session as CottageSession).request_move_mode(id,point,event.shift_pressed,mode) or accepted
	status.text="Приказ перемещения принят." if accepted else "Путь недоступен."

func _context(target:String,at:Vector2)->void:
	super._context(target,at)

func _physics_process(delta:float)->void:
	super._physics_process(delta)
	if not _home_ready or not is_instance_valid(_home_scene):return
	for id in _home_pawns:
		if session.actor_zone(id)!="home":continue
		var actor:Actor=_home_pawns[id];var task:Dictionary=session.group.ai.snapshot(id).get("active",{})
		actor.interaction=""
		actor.interaction_plan={}
		if task.get("phase")=="work":
			var f:Dictionary=CottageSession.FIXTURES.get(task.get("target_id"),{})
			if not f.is_empty():
				actor.interaction="sleep" if task.kind=="sleep" else "rest" if task.kind=="rest" else "interact"
				actor.interaction_yaw=f.face
				actor.interaction_position=f.get("sleep",f.get("seat",actor.global_position))
				if task.kind=="sleep":actor.interaction_plan={"kind":"bed","token":task.token,"bed":f.sleep,"seat":f.seat,"side_yaw":f.side_yaw}
				elif task.target_id=="cottage_cooker":actor.interaction_plan={"kind":"cook","token":task.token,"pot":Vector3(-4.60,1.60,-2.35)}
				elif task.target_id=="cottage_heater" and task.action_id.get_slice("|",1) in ["switch_on","refuel"]:
					var handle:Vector3=stove_handle.global_transform*stove_handle.get_aabb().get_center() if is_instance_valid(stove_handle) else Vector3(1.35,1.1,-1.97)
					actor.interaction_plan={"kind":"fuel","token":task.token,"wood":Vector3(.96,1.01,-2.38),"handle":handle-Vector3(.07,0,0)}
		_apply_build_pose(actor,task)
		_apply_fixture_pose(actor,task)
		if not session.group.get_state(id).is_alive():actor.interaction="death"
		(session as CottageSession).presentation_states[id]=actor.get_node("HumanoidVisual").domestic.snapshot()
	if doors.has("Stove_Firebox_Door"):
		var held_open:bool=false
		var carrying:=false
		for id in _home_pawns:
			if session.actor_zone(id)!="home":continue
			var d=_home_pawns[id].get_node("HumanoidVisual").domestic
			carrying=carrying or (d.kind=="fuel" and not d.phase.is_empty() and fmod(d.cycle,5.5)>=1.6)
		if is_instance_valid(ready_log):ready_log.visible=not carrying
		for id in _home_pawns:
			if session.actor_zone(id)=="home":held_open=held_open or _home_pawns[id].get_node("HumanoidVisual").domestic.door_open
		doors.Stove_Firebox_Door.presentation_open=held_open
	var heater=session.home.shelter.get_object("cottage_heater")
	var burning:bool=heater!=null and heater.switched_on and (session.home.shelter.stock.amount("wood")>0 or session.home.shelter._burn.has("cottage_heater"))
	if not session.clock.is_paused():fire_seconds+=delta*session.clock.speed
	if is_instance_valid(fire_light):fire_light.light_energy=1.12*(.9+.08*sin(fire_seconds*17)+.055*sin(fire_seconds*7.7)) if burning else 0
	for mesh in fire_meshes:mesh.visible=burning
	var frame:int=int(fire_seconds*12)%25
	for m in fire_materials:m.uv1_offset=Vector3((frame%5)*.2,(frame/5)*.2,0)
