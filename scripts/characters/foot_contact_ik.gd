extends SkeletonModifier3D
## Physics probes run on the fixed tick. Pose corrections never move the capsule.
const Chain=preload("res://scripts/characters/hand_contact_ik.gd")
const Actor=preload("res://scripts/house/house_actor.gd")
var surfaces:Dictionary={}
var anchors:Dictionary={}
var measured:Dictionary={}
var running:=false

func sample(actor:CharacterBody3D,state:String)->void:
	var body:=actor as Actor
	if body==null:return
	if body.clock!=null and body.clock.is_paused():return
	surfaces.clear()
	if not actor.is_on_floor() or state not in ["idle","walk","hurt_idle","hurt_walk","run","jog","crouch_idle","crouch_walk"]:
		anchors.clear()
		return
	running=state in ["run","jog"]
	var sk:=get_skeleton()
	if sk==null:return
	for side in ["l","r"]:
		var foot_index:=sk.find_bone("foot_"+side)
		if foot_index<0:
			anchors.erase(side)
			continue
		var at:=sk.to_global(sk.get_bone_global_pose(foot_index).origin)
		at.y=actor.global_position.y
		var ray:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.24,at-Vector3.UP*.26,1,[actor.get_rid()])
		var hit:=actor.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.normal.y>.75:
			surfaces[side]=hit.position.y
		else:anchors.erase(side)

func _process_modification()->void:
	measured.clear()
	if surfaces.is_empty():return
	var sk:=get_skeleton()
	var gaps:Dictionary={}
	var lowest:=INF
	var scale_y:=sk.global_basis.y.length()
	for side in surfaces:
		var foot:=sk.find_bone("foot_"+side)
		var ball:=sk.find_bone("ball_"+side)
		if foot<0 or ball<0:continue
		var heel:=sk.to_global(sk.get_bone_global_pose(foot).origin).y-.098*scale_y
		var toe:=sk.to_global(sk.get_bone_global_pose(ball).origin).y-.024*scale_y
		gaps[side]=minf(heel,toe)-surfaces[side]
		lowest=minf(lowest,gaps[side])
	if gaps.is_empty():return
	# Retain a flight phase in sprint clips. Lower hips only within a leg's reach.
	var correction:=clampf(lowest,-.055,.10)*(1.0-smoothstep(.095,.165,lowest) if running else 1.0)
	var pelvis:=sk.find_bone("pelvis")
	if pelvis<0 or scale_y<.001:return
	var parent_index:=sk.get_bone_parent(pelvis)
	if parent_index<0:return
	var parent:=sk.get_bone_global_pose(parent_index)
	sk.set_bone_pose_position(pelvis,sk.get_bone_pose_position(pelvis)-parent.basis.inverse()*Vector3.UP*correction/scale_y)
	for side in gaps:
		var foot:=sk.find_bone("foot_"+side)
		var pose:=sk.get_bone_global_pose(foot)
		var point:=sk.to_global(pose.origin)
		var gap:float=gaps[side]-correction
		var blend:=1.0-smoothstep(.012,.065,gap)
		if blend<=0.0:
			anchors.erase(side)
			continue
		var goal:=point-Vector3.UP*gap
		if not anchors.has(side) or goal.distance_to(anchors[side])>.17:anchors[side]=goal
		var shift:Vector3=anchors[side]-goal
		shift.y=0
		goal+=shift.limit_length(.065)
		var thigh:=sk.find_bone("thigh_"+side)
		var knee:=sk.find_bone("calf_"+side)
		if thigh<0 or knee<0:continue
		var pole:=sk.get_bone_global_pose(knee).origin+Vector3.BACK
		var tip:=Chain.solve(sk,thigh,knee,foot,sk.to_local(point.lerp(goal,blend)),pole)
		var shin:=sk.get_bone_global_pose(knee).basis.orthonormalized()
		sk.set_bone_pose_rotation(foot,(shin.inverse()*pose.basis.orthonormalized()).get_rotation_quaternion())
		measured[side]=sk.to_global(tip).y-point.y+gap
