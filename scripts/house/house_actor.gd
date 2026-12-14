extends CharacterBody3D
## Real physics motion along authored floor/stair portals; arrival is measured, not timed.
signal arrived(success: bool)
var clock: Node
var route: Array=[]
var door_ready: Callable
var speed: float=2.4
var movement_mode:String="walk"
var interaction:String=""
var interaction_position:=Vector3.ZERO
var interaction_yaw:float=0.0
var interaction_plan:Dictionary={}
var presentation_locked:bool=false
var stuck: float=0
var previous:=Vector3.ZERO
var standing_height:float=0

func _update_stance()->void:
	var col:CollisionShape3D
	for child in get_children():
		if child is CollisionShape3D and child.shape is CapsuleShape3D:col=child;break
	if col==null:return
	if standing_height==0:standing_height=col.shape.height
	var crouched:float=maxf(col.shape.radius*2,.64*standing_height)
	if movement_mode!="crouch" and col.shape.height<standing_height-.01:
		var probe:=CapsuleShape3D.new();probe.radius=col.shape.radius;probe.height=standing_height-.06
		var query:=PhysicsShapeQueryParameters3D.new();query.shape=probe
		query.transform=Transform3D(global_basis,global_position+Vector3.UP*(standing_height/2+.03))
		query.collision_mask=collision_mask;query.exclude=[get_rid()]
		if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():movement_mode="crouch"
	col.shape.height=crouched if movement_mode=="crouch" else standing_height
	col.position.y=col.shape.height/2

func follow(points: Array) -> void:
	route=points.duplicate(true);stuck=0;previous=global_position
	if route.is_empty():arrived.emit(false)

func stop() -> void:
	if not route.is_empty() and route[0].get("hatch",false) and stuck<4:
		route.resize(1);return
	route.clear();velocity=Vector3.ZERO

func _physics_process(delta: float) -> void:
	if clock!=null and clock.tactical_paused:velocity=Vector3.ZERO;return
	if presentation_locked:velocity=Vector3.ZERO;return
	if not route.is_empty():movement_mode=str(route[0].get("mode","walk"))
	_update_stance()
	if route.is_empty():
		if not is_on_floor():velocity.y-=9.8*delta;move_and_slide()
		return
	var p:Vector3=route[0].position
	var hatch:bool=route[0].get("hatch",false)
	if global_position.distance_to(p)<(.002 if hatch else .035 if route[0].get("climb",false) else .20):
		route.pop_front();stuck=0
		if route.is_empty():velocity=Vector3.ZERO;arrived.emit(true)
		return
	var door: String=str(route[0].get("door",""))
	if not door.is_empty() and (hatch or global_position.distance_to(p)<1.6) and door_ready.is_valid():
		if not door_ready.call(door):
			velocity=Vector3.ZERO;stuck+=delta
			if stuck>4:stop();arrived.emit(false)
			return
	var mode_rate:float=1.85 if movement_mode=="run" else .48 if movement_mode=="crouch" else 1.0
	var rate:float=speed*mode_rate*float(clock.speed if clock!=null else 1)
	if route[0].get("climb",false):
		if hatch:rate=1.25*float(clock.speed if clock!=null else 1)
		velocity=global_position.direction_to(p)*minf(rate,global_position.distance_to(p)/delta)
		# Only the authored hatch segment crosses the continuous support slab.
		var mask:=collision_mask
		if hatch:collision_mask=mask & ~1
		move_and_collide(velocity*delta)
		collision_mask=mask
		if hatch:velocity=Vector3.ZERO
	else:
		var d:=p-global_position;d.y=0
		velocity.x=d.normalized().x*minf(rate,d.length()/delta);velocity.z=d.normalized().z*minf(rate,d.length()/delta)
		velocity.y=-.5 if is_on_floor() else velocity.y-9.8*delta
		move_and_slide()
	if global_position.distance_to(previous)<.002:stuck+=delta
	else:stuck=0
	previous=global_position
	if stuck>4:stop();arrived.emit(false)
