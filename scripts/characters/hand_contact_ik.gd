extends SkeletonModifier3D
## Solve in rig space, preserving bind lengths even for non-uniform avatar scale.
var targets:Dictionary={}
var measured:Dictionary={}
var poles:Dictionary={}
var providers:Dictionary={}
var torso_straighten:=0.0
var head_position:=Vector3.ZERO
var grip:=0.0
var pillow_lift:=0.0

static func aim(sk:Skeleton3D,bone:int,from:Vector3,to:Vector3)->void:
	if from.length_squared()<1e-10 or to.length_squared()<1e-10:return
	var basis:=sk.get_bone_global_pose(bone).basis.orthonormalized()
	var parent:=sk.get_bone_global_pose(sk.get_bone_parent(bone)).basis.orthonormalized()
	var delta:=Quaternion(from.normalized(),to.normalized())
	sk.set_bone_pose_rotation(bone,(parent.inverse()*Basis(delta)*basis).get_rotation_quaternion().normalized())

static func solve(sk:Skeleton3D,upper:int,lower:int,end:int,goal:Vector3,pole:Vector3)->Vector3:
	var root:=sk.get_bone_global_pose(upper).origin
	var elbow:=sk.get_bone_global_pose(lower).origin
	var tip:=sk.get_bone_global_pose(end).origin
	var a:=root.distance_to(elbow)
	var b:=elbow.distance_to(tip)
	var axis:=root.direction_to(goal)
	if axis.is_zero_approx() or minf(a,b)<.0001:return tip
	var distance:=clampf(root.distance_to(goal),absf(a-b)+.0001,a+b-.0001)
	var along:float=(a*a-b*b+distance*distance)/(2*distance)
	var bend:=(pole-root).slide(axis)
	if bend.length_squared()<.000001:bend=(elbow-root).slide(axis)
	if bend.length_squared()<.000001:bend=axis.cross(Vector3.UP if absf(axis.y)<.9 else Vector3.RIGHT)
	var joint:=root+axis*along+bend.normalized()*sqrt(maxf(0,a*a-along*along))
	aim(sk,upper,elbow-root,joint-root)
	elbow=sk.get_bone_global_pose(lower).origin
	aim(sk,lower,sk.get_bone_global_pose(end).origin-elbow,root+axis*distance-elbow)
	return sk.get_bone_global_pose(end).origin

func _process_modification()->void:
	var sk:=get_skeleton()
	if sk==null:return
	for side in providers:
		if providers[side].is_valid():targets[side]=providers[side].call()
	if torso_straighten>0:
		for name in ["spine_01","spine_02","spine_03"]:
			var bone:=sk.find_bone(name)
			var rest:=sk.get_bone_rest(bone).basis.get_rotation_quaternion()
			sk.set_bone_pose_rotation(bone,sk.get_bone_pose_rotation(bone).slerp(rest,torso_straighten))
	if pillow_lift>0:
		var chest:=sk.find_bone("spine_01")
		var neck:=sk.get_bone_global_pose(sk.find_bone("Head")).origin-sk.get_bone_global_pose(chest).origin
		var head_y:=sk.to_global(sk.get_bone_global_pose(sk.find_bone("Head")).origin).y
		var offset:=clampf(1.305-head_y,-.16,.11)
		aim(sk,chest,neck,neck+sk.global_basis.inverse()*Vector3.UP*offset)
	measured.clear()
	for side in targets:
		var hand:=sk.find_bone("hand_"+side)
		var upper:=sk.find_bone("upperarm_"+side)
		var lower:=sk.find_bone("lowerarm_"+side)
		var wrist:=solve(sk,upper,lower,hand,sk.to_local(targets[side]),sk.to_local(poles[side]))
		measured[side]=sk.to_global(wrist)
		if grip>0:
			# Hand-local Y is the finger axis. Orient the palm around the handle.
			var palm:=Basis(Vector3.DOWN,Vector3.RIGHT,Vector3.BACK) if side=="l" else Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP)
			var parent:=sk.get_bone_global_pose(lower).basis.orthonormalized()
			var local:=parent.inverse()*sk.global_basis.orthonormalized().inverse()*palm
			sk.set_bone_pose_rotation(hand,local.get_rotation_quaternion().normalized())
	head_position=sk.to_global(sk.get_bone_global_pose(sk.find_bone("Head")).origin)
