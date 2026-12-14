extends Node
## A cancellable presentation state machine; resources and reservations belong to simulation.
const Contact=preload("res://scripts/characters/hand_contact_ik.gd")
var visual:Node3D
var actor:CharacterBody3D
var ik:SkeletonModifier3D
var phase:String=""
var kind:String=""
var elapsed:float=0
var cycle:float=0
var plan:Dictionary={}
var log_prop:MeshInstance3D
var spoon:MeshInstance3D
var body_mesh:MeshInstance3D
var grip_shape:=-1
var door_open:bool=false
var handle_provider:Callable
var _origin:=Vector3.ZERO
var _start_yaw:float=0

func snapshot()->Dictionary:
	if phase.is_empty():return {}
	return {"phase":phase,"kind":kind,"elapsed":elapsed,"cycle":cycle,"plan":plan.duplicate(true),"origin":_origin,"start_yaw":_start_yaw,"offset":visual.position,"yaw":visual.rotation.y,"clip":visual.state,"clip_time":visual.player.current_animation_position}

func restore(data:Dictionary)->void:
	if data.is_empty():return
	phase=data.phase;kind=data.kind;elapsed=data.elapsed;cycle=data.cycle;plan=data.plan.duplicate(true)
	_origin=data.origin;_start_yaw=data.start_yaw;visual.position=data.offset;visual.rotation.y=data.yaw
	visual.state=data.clip;visual.player.play("locomotion/"+data.clip,0);visual.player.seek(data.clip_time,true)
	actor.presentation_locked=kind=="bed"
	door_open=kind=="fuel" and fmod(cycle,5.5)>.45 and fmod(cycle,5.5)<4.8
	# A tactically paused load still needs its held prop and contact targets immediately.
	actor.interaction_plan=plan.duplicate(true);actor.interaction="sleep" if kind=="bed" else "interact"
	actor.interaction_yaw=float(plan.get("side_yaw",PI/2))
	update(0)

func bind(v:Node3D)->void:
	visual=v;actor=v.actor;ik=Contact.new();ik.name="HandContactIK";v.skeleton.add_child(ik)
	ik.influence=0
	body_mesh=v.model.find_children("*","MeshInstance3D",true,false)[0]
	grip_shape=body_mesh.find_blend_shape_by_name("Grip")
	log_prop=MeshInstance3D.new();log_prop.name="CarriedFirewood"
	var wood:=CylinderMesh.new();wood.height=.32;wood.top_radius=.038;wood.bottom_radius=.045;wood.radial_segments=9;log_prop.mesh=wood
	var bark:=StandardMaterial3D.new();bark.albedo_color=Color("765038");bark.roughness=1;wood.material=bark
	actor.get_parent().add_child(log_prop);log_prop.rotation.x=PI/2;log_prop.hide()
	spoon=MeshInstance3D.new();spoon.name="CookingWoodenSpoon"
	var stick:=CapsuleMesh.new();stick.height=.27;stick.radius=.009;stick.material=bark;spoon.mesh=stick
	actor.get_parent().add_child(spoon);spoon.hide()
	var bowl:=MeshInstance3D.new();var oval:=SphereMesh.new();oval.radius=.024;oval.height=.048;oval.material=bark
	bowl.mesh=oval;bowl.scale=Vector3(1,1.4,.18);bowl.position.y=-.135;spoon.add_child(bowl)

func _exit_tree()->void:
	if is_instance_valid(ik):ik.active=false;ik.targets.clear()
	if is_instance_valid(log_prop):log_prop.queue_free()
	if is_instance_valid(spoon):spoon.queue_free()

func _clip(name:String,blend:float=.15,backwards:bool=false)->void:
	if visual.state==name:return
	visual.state=name
	visual.player.play("locomotion/"+name,blend,-1 if backwards else 1,backwards)

func _pose(position:Vector3,yaw:float,t:float)->void:
	visual.position=_origin.lerp(position-actor.global_position,smoothstep(0,1,clampf(t,0,1)))
	visual.rotation.y=lerp_angle(_start_yaw,yaw,smoothstep(0,1,clampf(t,0,1)))

func _phase(next:String)->void:
	phase=next;elapsed=0;_origin=visual.position;_start_yaw=visual.rotation.y

func _hands(left:Vector3,right:Vector3,weight:float=1)->void:
	ik.targets={"l":left,"r":right};ik.influence=weight
	if grip_shape>=0:body_mesh.set_blend_shape_value(grip_shape,ik.grip*weight)
	var outward:Vector3=Vector3.RIGHT.rotated(Vector3.UP,visual.rotation.y)
	ik.poles={"l":actor.global_position+Vector3.UP*.9+outward*.7,"r":actor.global_position+Vector3.UP*.9-outward*.7}

func _clear()->void:
	if grip_shape>=0:body_mesh.set_blend_shape_value(grip_shape,0)
	ik.targets.clear();ik.providers.clear();ik.influence=0;ik.torso_straighten=0;ik.grip=0;ik.pillow_lift=0;door_open=false;log_prop.hide();spoon.hide();actor.presentation_locked=false

func update(delta:float)->bool:
	var requested:String=actor.interaction_plan.get("kind","") if not actor.interaction.is_empty() else ""
	if actor.interaction=="death":_clear();phase="";return false
	if phase.is_empty():
		if requested not in ["bed","cook","fuel"]:return false
		plan=actor.interaction_plan.duplicate(true);kind=requested;cycle=0;_phase("enter")
	elif requested!=kind or (not requested.is_empty() and actor.interaction_plan.get("token")!=plan.get("token")):
		if phase not in ["exit","stand"]:_phase("exit")
	if phase.is_empty():return false
	elapsed+=delta;cycle+=delta
	visual.player.speed_scale=1
	_clear()
	if kind=="bed":return _bed()
	if phase=="exit":
		_clip("idle",.30);_pose(actor.global_position,actor.interaction_yaw,elapsed/.35)
		if elapsed>=.35:visual.position=Vector3.ZERO;phase="";return false
		return true
	if kind=="cook":_cook()
	elif kind=="fuel":_fuel()
	return true

func _bed()->bool:
	actor.presentation_locked=true
	var seat:Vector3=plan.seat;var bed:Vector3=plan.bed
	var side_yaw:float=plan.side_yaw
	# Mattress top 1.11, pillow centre -2.025. Allow room for the heels.
	bed.z=-2.055+.47*visual.height_m
	bed.y=1.16-.018*(visual.height_m-1.75)
	var support:=0.0
	if phase=="enter":
		_clip("sit_enter",.18);_pose(seat,side_yaw,elapsed/1.3)
		if elapsed>=1.3:_phase("lie")
	elif phase=="lie":
		support=smoothstep(.35,1.15,elapsed)
		_clip("sleep",1.1);_pose(bed,0,elapsed/1.15)
		if elapsed>=1.15:_phase("hold")
	elif phase=="hold":
		support=1.0
		_clip("sleep");visual.position=bed-actor.global_position;visual.rotation.y=0
	elif phase=="exit":
		support=1.0-smoothstep(0,.8,elapsed)
		_clip("rest",.95);_pose(seat,side_yaw,elapsed/1.05)
		if elapsed>=1.05:_phase("stand")
	elif phase=="stand":
		_clip("sit_exit",.1);_pose(actor.global_position,side_yaw,elapsed/1.1)
		if elapsed>=1.1:_clear();visual.position=Vector3.ZERO;phase="";return false
	if phase in ["lie","exit"]:
		var x:float=seat.x;var z:float=seat.z;var side:=signf(side_yaw)
		_hands(Vector3(x,1.175,z-.25*side),Vector3(x,1.175,z+.25*side),.65*sin(PI*clampf(elapsed/1.1,0,1)))
	if support>0:
		ik.pillow_lift=.055*support
		ik.influence=maxf(ik.influence,support)
	return true

func _cook()->void:
	_clip("idle",.25)
	ik.grip=.95
	var lean:float=clampf(.09+(visual.height_m-1.75)*.27,.05,.16)
	_pose(Vector3(plan.pot.x-.50+lean,actor.global_position.y,plan.pot.z),PI/2,minf(1,elapsed/.5))
	var p:Vector3=plan.pot
	var angle:float=cycle*2.7+.24*sin(cycle*1.6)
	var tip:Vector3=p+Vector3(sin(angle)*.045,.04+.012*sin(2*angle),cos(angle)*.035)
	var grip:Vector3=tip+Vector3(-.11,.22,0)
	spoon.visible=elapsed>.32;spoon.global_position=(tip+grip)*.5
	spoon.quaternion=Quaternion(Vector3.UP,(grip-tip).normalized())
	_hands(p+Vector3(-.075,.055,-.145),grip+Vector3(-.08,0,.026),minf(1,elapsed/.45))

func _fuel()->void:
	_clip("kneel",.3)
	var t:=fmod(cycle,5.5)
	var lift:=smoothstep(1.6,2.6,t)
	var reach:=smoothstep(.75,1.52,t)*(1-lift)
	ik.torso_straighten=.58-.42*reach
	ik.grip=.78
	door_open=t>.45 and t<4.8
	var pickup:Vector3=plan.wood
	var handle:Vector3=handle_provider.call() if handle_provider.is_valid() else actor.interaction_plan.get("handle",Vector3(1.28,1.1,-1.97))
	var carried:=Vector3(1.125,1.19,-1.85)
	var deposit:=Vector3(1.415,1.115,-1.85)
	var p:=pickup.lerp(carried,lift).lerp(deposit,smoothstep(2.6,4.0,t))
	p.y+=.045*sin(PI*lift)
	var base:=Vector3(.88,actor.global_position.y,-1.85)
	base.x-=.10*lift*(1-smoothstep(2.6,3.8,t))
	base.x+=.10*smoothstep(2.6,3.8,t)*(1-smoothstep(4,4.7,t))
	base+=Vector3(-.15,0,pickup.z+1.90)*reach
	_pose(base,PI/2,elapsed/.7)
	log_prop.visible=t>=1.6 and t<4.05
	log_prop.global_position=p
	var palm_height:=clampf((visual.height_m-1.68)*.12,0,.03)
	var take:=smoothstep(.85,1.53,t)*(1-smoothstep(4.0,4.55,t))
	var left:=handle.lerp(p+Vector3(-.07,palm_height,-.10),take)
	var right:=(pickup+Vector3(-.07,palm_height,.10)).lerp(p+Vector3(-.07,palm_height,.10),smoothstep(1,1.55,t))
	right=right.lerp(Vector3(1.12,1.15,-1.72),smoothstep(4.0,4.6,t))
	_hands(left,right,smoothstep(0,.45,t)*(1-smoothstep(5,5.5,t)))
	if take==0 and handle_provider.is_valid():ik.providers["l"]=handle_provider

