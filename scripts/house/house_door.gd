extends Node
## One AnimationPlayer per door. No global clip changes other doors.
var parts:Array=[]
var player:AnimationPlayer
var opened:bool=false
var progress:float=0
var collider:StaticBody3D
var presentation_open:bool=false
var clock:Node

func bind(root:Node3D,data:Dictionary,lookup:Dictionary)->void:
	player=AnimationPlayer.new();root.add_child(player);player.root_node=player.get_path_to(root)
	var library:=AnimationLibrary.new()
	for clip in ["open","close"]:
		var anim:=Animation.new();anim.length=.55
		for part in data.parts:
			if not lookup.has(part.node):continue
			var node:Node3D=lookup[part.node]
			var a:Dictionary=part.closed if clip=="open" else part.open
			var b:Dictionary=part.open if clip=="open" else part.closed
			var track:=anim.add_track(Animation.TYPE_POSITION_3D);anim.track_set_path(track,root.get_path_to(node))
			anim.position_track_insert_key(track,0,Vector3(a.position[0],a.position[1],a.position[2]));anim.position_track_insert_key(track,.55,Vector3(b.position[0],b.position[1],b.position[2]))
			track=anim.add_track(Animation.TYPE_ROTATION_3D);anim.track_set_path(track,root.get_path_to(node))
			anim.rotation_track_insert_key(track,0,Quaternion(a.rotation[0],a.rotation[1],a.rotation[2],a.rotation[3]));anim.rotation_track_insert_key(track,.55,Quaternion(b.rotation[0],b.rotation[1],b.rotation[2],b.rotation[3]))
		library.add_animation(clip,anim)
	player.add_animation_library("",library)
	player.play("close");player.seek(.55,true);player.stop(true)

func set_open(value:bool,immediate:bool=false)->void:
	value=value or presentation_open
	if value==opened and not immediate:return
	opened=value;player.play("open" if value else "close")
	if immediate:player.seek(.55,true);player.stop(true);progress=1 if value else 0
	if collider:collider.collision_layer=0 if value else 2

func _process(delta:float)->void:
	if clock!=null:
		player.speed_scale=0 if clock.tactical_paused else float(clock.speed)
		if clock.tactical_paused:return
		delta*=float(clock.speed)
	progress=move_toward(progress,1 if opened else 0,delta/.55)
