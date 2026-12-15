extends Node3D
## Presentation only: animation follows measured physics motion, never drives simulation.
const MALE=preload("res://assets/characters/quaternius/UAL1_Standard.glb")
const DOMESTIC=preload("res://assets/characters/quaternius/UAL1_Domestic.glb")
const DOMESTIC2=preload("res://assets/characters/quaternius/UAL2_Domestic.glb")
const CLIMB=preload("res://assets/characters/quaternius/UAL2_Climb.glb")
const Domestic=preload("res://scripts/characters/domestic_presentation.gd")
const Motion=preload("res://scripts/characters/locomotion_policy.gd")
const FootContact=preload("res://scripts/characters/foot_contact_ik.gd")
const Actor=preload("res://scripts/house/house_actor.gd")
var feet:FootContact
var domestic:Domestic
# The roster preview accepts a plain CharacterBody3D; gameplay requires Actor.
var actor:CharacterBody3D
var model:Node3D
var player:AnimationPlayer
var skeleton:Skeleton3D
var state:String="idle"
var injured := false
var height_m:float=1.8
var _previous:=Vector3.ZERO
var _initialized:bool=false
var external_motion := false
var _playback_rate := 1.0
const Civilians = preload("res://scripts/characters/civilian_models.gd")

func bind(body:CharacterBody3D,profile:Dictionary,_index:int=0, preview:bool=false, external:bool=false, domestic_enabled:bool=true)->void:
	actor=body
	external_motion=external
	height_m=clampf(float(profile.get("appearance",{}).get("height_cm",175))/100.0,1.5,2.0)
	model=Civilians.create(profile)
	model.name="HumanoidModel";add_child(model)
	skeleton=model.find_child("Skeleton3D",true,false) as Skeleton3D
	player=model.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if player==null:
		player=AnimationPlayer.new();model.add_child(player);player.root_node=NodePath("..")
	else:
		for key in player.get_animation_library_list():player.remove_animation_library(key)
	var source=MALE.instantiate()
	var source_player:AnimationPlayer=source.find_child("AnimationPlayer",true,false)
	var source_skeleton:Skeleton3D=source.find_child("Skeleton3D",true,false)
	var library:=AnimationLibrary.new()
	for pair in [["idle","Idle"],["walk","Walk"],["jog","Jog_Fwd"],["run","Sprint"],["crouch_idle","Crouch_Idle"],["crouch_walk","Crouch_Fwd"],["interact","Interact"],["death","Death01"]]:
		if not source_player.has_animation(pair[1]):continue
		var animation:Animation=source_player.get_animation(pair[1]).duplicate(true)
		_retarget(animation,source_skeleton,skeleton)
		animation.loop_mode=Animation.LOOP_LINEAR if pair[0] not in ["interact","death"] else Animation.LOOP_NONE
		library.add_animation(pair[0],animation)
	source.free()
	var climb=CLIMB.instantiate()
	var climb_player:AnimationPlayer=climb.find_child("AnimationPlayer",true,false)
	var clip:Animation=climb_player.get_animation("ClimbUp_1m").duplicate(true)
	_retarget(clip,climb.find_child("Skeleton3D",true,false),skeleton)
	clip.loop_mode=Animation.LOOP_LINEAR;library.add_animation("climb",clip);climb.free()
	for pack in [DOMESTIC,DOMESTIC2]:
		var domestic=pack.instantiate()
		var dp:AnimationPlayer=domestic.find_child("AnimationPlayer",true,false)
		for pair in [["rest","Sitting_Idle"],["sit_enter","Sitting_Enter"],["sit_exit","Sitting_Exit"],["kneel","Fixing_Kneeling"],["sleep","LayToIdle"],["use","PickUp_Table"]]:
			if not dp.has_animation(pair[1]):continue
			var anim:Animation=dp.get_animation(pair[1]).duplicate(true)
			_retarget(anim,domestic.find_child("Skeleton3D",true,false),skeleton)
			if pair[0]=="sleep":
				for t in range(anim.get_track_count()):
					while anim.track_get_key_count(t)>1:anim.track_remove_key(t,anim.track_get_key_count(t)-1)
				anim.length=.1
			anim.loop_mode=Animation.LOOP_NONE if pair[0] in ["sit_enter","sit_exit"] else Animation.LOOP_LINEAR
			library.add_animation(pair[0],anim)
		domestic.free()
	# Shared rest-space clips. Animation tracks affect the skeleton only.
	var donor := (Civilians.CAST[0] as PackedScene).instantiate()
	var motion := donor.find_child("AnimationPlayer",true,false) as AnimationPlayer
	for key in ["walk","run","hurt_idle","hurt_walk"]:
		var anim := motion.get_animation(key).duplicate() as Animation
		anim.loop_mode = Animation.LOOP_LINEAR
		for t in range(anim.get_track_count()-1,-1,-1):
			var path := anim.track_get_path(t)
			if not path.get_subname_count():
				anim.remove_track(t)
			else:
				anim.track_set_path(t,NodePath(str(model.get_path_to(skeleton))+":"+str(path.get_subname(0))))
		if library.has_animation(key):
			library.remove_animation(key)
		library.add_animation(key,anim)
	donor.free()
	player.add_animation_library("locomotion",library)
	_previous=body.global_position;_initialized=true
	player.play("locomotion/idle");player.advance(0)
	if preview:
		set_physics_process(false)
		return
	if not external_motion:
		feet=FootContact.new()
		feet.name="FootContactIK";skeleton.add_child(feet)
	if domestic_enabled:
		domestic=Domestic.new();add_child(domestic);domestic.bind(self)
	if external_motion: set_physics_process(false)

func _retarget(animation:Animation,source:Skeleton3D,target:Skeleton3D)->void:
	# Map rotations in rest-space so clothes stay on the generated skeleton.
	for track in range(animation.get_track_count() - 1, -1, -1):
		var path := animation.track_get_path(track)
		if path.get_subname_count() == 0:
			animation.remove_track(track)
			continue
		var bone := String(path.get_subname(0))
		var from := source.find_bone(bone)
		var to := target.find_bone(bone)
		var type := animation.track_get_type(track)
		if from < 0 or to < 0 or (type != Animation.TYPE_ROTATION_3D and bone != "pelvis"):
			animation.remove_track(track)
			continue
		animation.track_set_path(track, NodePath(str(model.get_path_to(target)) + ":" + bone))
		var from_rest := source.get_bone_rest(from)
		var to_rest := target.get_bone_rest(to)
		var offset := _rest_alignment(source, target, from, to)
		var parent_offset := Quaternion.IDENTITY
		var target_parent := target.get_bone_parent(to)
		if target_parent >= 0:
			var source_parent := source.find_bone(target.get_bone_name(target_parent))
			if source_parent >= 0:
				parent_offset = _rest_alignment(source, target, source_parent, target_parent)
		for key in range(animation.track_get_key_count(track)):
			if type == Animation.TYPE_ROTATION_3D:
				var value: Quaternion = animation.track_get_key_value(track, key)
				if bone == "pelvis":
					var delta := from_rest.basis.get_rotation_quaternion().inverse() * value
					value = to_rest.basis.get_rotation_quaternion() * offset.inverse() * delta * offset
				else:
					value = parent_offset.inverse() * value * offset
				animation.track_set_key_value(track, key, value.normalized())
			elif type == Animation.TYPE_POSITION_3D:
				var value: Vector3 = animation.track_get_key_value(track, key)
				animation.track_set_key_value(track, key, to_rest.origin + value - from_rest.origin)

func _rest_alignment(source: Skeleton3D, target: Skeleton3D, from: int, to: int) -> Quaternion:
	var a := source.get_bone_global_rest(from)
	var b := target.get_bone_global_rest(to)
	var alignment := Quaternion.IDENTITY
	var bone := String(target.get_bone_name(to))
	# MakeHuman's arms are lowered and bent in the bind pose. Match limb
	# directions before transferring motion from Quaternius's T-pose.
	if bone.begins_with("upperarm_") or bone.begins_with("lowerarm_") or bone.begins_with("hand_") or bone.begins_with("thigh_") or bone.begins_with("calf_"):
		var next := {
			"upperarm": "lowerarm", "lowerarm": "hand", "hand": "middle_01",
			"thigh": "calf", "calf": "foot"
		}[bone.get_slice("_", 0)] as String
		var child_name := next + "_" + bone.right(1)
		var source_child := source.find_bone(child_name)
		var target_child := target.find_bone(child_name)
		if source_child >= 0 and target_child >= 0:
			var source_direction := source.get_bone_global_rest(source_child).origin - a.origin
			var target_direction := target.get_bone_global_rest(target_child).origin - b.origin
			alignment = Quaternion(target_direction.normalized(), source_direction.normalized())
	return (a.basis.get_rotation_quaternion().inverse() * alignment * b.basis.get_rotation_quaternion()).normalized()

func reset_motion() -> void:
	_previous=actor.global_position
	_playback_rate=1.0
	if is_instance_valid(feet):
		feet.anchors.clear()
		feet.surfaces.clear()

func _physics_process(delta:float)->void:
	if not _initialized or not is_instance_valid(actor) or not actor is Actor:return
	var body := actor as Actor
	var displacement:Vector3=actor.global_position-_previous
	var motion:Vector3=displacement/maxf(delta,.0001)
	_previous=actor.global_position
	if displacement.length()>2.8:
		motion=Vector3.ZERO
		reset_motion()
	var paused:bool=body.clock!=null and body.clock.is_paused()
	if paused:
		player.speed_scale=0
		return
	var multiplier:float=float(body.clock.speed) if body.clock!=null else 1.0
	if is_instance_valid(domestic) and domestic.update(delta*multiplier):
		if is_instance_valid(feet): feet.sample(body,"idle" if domestic.kind=="cook" else "domestic")
		_playback_rate=multiplier
		player.speed_scale=multiplier
		return
	var horizontal:=Vector2(motion.x,motion.z).length()
	var climbing:bool=not body.route.is_empty() and body.route[0].get("climb",false) and motion.length()>.05
	var normal_speed:=horizontal/maxf(multiplier,1.0)
	var next:String=Motion.gait(normal_speed,body.movement_mode,state,injured)
	var rate:float=multiplier
	if not body.interaction.is_empty():
		next="use" if body.interaction=="interact" else body.interaction
		rotation.y=lerp_angle(rotation.y,body.interaction_yaw,1-exp(-10*delta*multiplier))
	elif climbing:
		next="climb"
		rate=clampf(motion.length()/1.2,.6,6)
		rotation.y=lerp_angle(rotation.y,PI,1-exp(-12*delta*multiplier))
	elif horizontal>Motion.MOVE_THRESHOLD*multiplier:
		rate=clampf(horizontal/Motion.stride_speed(next),.18 if external_motion else .35,8.0)
		rotation.y=lerp_angle(rotation.y,atan2(motion.x,motion.z),1-exp(-12*delta*multiplier))
	var offset:=Vector3.ZERO
	if body.interaction in ["sleep","rest"]:offset=body.interaction_position-actor.global_position
	position=position.lerp(offset,1-exp(-7*delta*multiplier))
	if not player.has_animation("locomotion/"+next):next="idle"
	if next!=state:
		var blend:float=Motion.blend_time(state,next)
		state=next
		player.play("locomotion/"+state,blend)
		_playback_rate=rate
	else:
		_playback_rate=lerpf(_playback_rate,rate,1-exp(-15*delta))
	if is_instance_valid(feet): feet.sample(body,state)
	player.speed_scale=_playback_rate
