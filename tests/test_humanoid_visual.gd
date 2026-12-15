extends SceneTree
const Visual=preload("res://scripts/characters/humanoid_visual.gd")
const Actor=preload("res://scripts/house/house_actor.gd")
const Clock=preload("res://scripts/core/game_clock.gd")
const Motion=preload("res://scripts/characters/locomotion_policy.gd")
var failures:int=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	if not ok:failures+=1;push_error(label)
func run()->void:
	var clock:=Clock.new();clock.set_process(false);root.add_child(clock)
	check(Motion.gait(2.85,"walk","walk",false)=="walk","gait hysteresis near boundary")
	check(Motion.gait(2.85,"walk","jog",false)=="jog","gait stays jog across boundary")
	check(Motion.gait(.7,"crouch","idle",false)=="crouch_walk","crouch animation takes precedence")
	check(Motion.gait(1.05,"run","walk",false)=="run","explicit run uses running clip at simulation speed")
	check(Motion.follow_position(Vector3.ZERO,Vector3.RIGHT,0.25,1.0,false).is_equal_approx(Vector3(.25,0,0)),"interpolates discrete position")
	check(Motion.follow_position(Vector3.ZERO,Vector3.RIGHT,0.25,1.0,true)==Vector3.ZERO,"paused external motion frozen")
	check(Motion.follow_position(Vector3.ZERO,Vector3(5,0,0),0.25,1.0,false)==Vector3(5,0,0),"zone transition snaps")
	var actors:Array=[]
	for i in range(2):
		var actor:=Actor.new();actor.clock=clock;root.add_child(actor);actor.set_physics_process(false)
		var visual:=Visual.new();actor.add_child(visual)
		visual.bind(actor,{"sex":"male" if i==0 else "female","appearance":{"height_cm":192 if i==0 else 165}},i)
		visual.set_physics_process(false);actors.append(actor)
		check(visual.skeleton.get_bone_count()==65,"complete skinned skeleton")
		check(is_equal_approx(visual.height_m,1.92 if i==0 else 1.65),"profile height preserved")
		for clip in ["idle","walk","jog","run","climb","death","crouch_idle","crouch_walk","rest","sleep","use"]:check(visual.player.has_animation("locomotion/"+clip),"imported clip "+clip)
		actor.position.x+=.2;visual._physics_process(.1)
		check(visual.state=="walk","measured walking selects imported walk")
		var position:=actor.global_position;var bone:int=visual.skeleton.find_bone("thigh_l")
		check(bone>=0,"leg bone exists")
		visual.player.advance(.12);var a:Quaternion=visual.skeleton.get_bone_pose_rotation(bone)
		visual.player.advance(.20);var b:Quaternion=visual.skeleton.get_bone_pose_rotation(bone)
		check(not a.is_equal_approx(b),"walk changes actual leg pose")
		check(actor.global_position==position,"in-place asset cannot move physics body")
		visual.injured=true
		visual._physics_process(.1)
		check(visual.state=="hurt_idle","injured posture")
		actor.position.x+=.2
		visual._physics_process(.1)
		check(visual.state=="hurt_walk","injured gait")
		visual.injured=false
		actor.position.x+=.52
		visual._physics_process(.1)
		check(visual.state=="run","running after recovery")
		for key in ["hurt_idle","hurt_walk","run","walk"]:
			var animation=visual.player.get_animation("locomotion/"+key)
			check(animation.get_track_count()>=18,"animated joints "+key)
			for track in animation.get_track_count():
				var path=animation.track_get_path(track)
				check(path.get_subname_count()==1 and visual.skeleton.find_bone(path.get_subname(0))>=0,"only skeleton tracks")
		clock.tactical_paused=true;visual._physics_process(.1)
		check(visual.player.speed_scale==0,"tactical pause freezes pose")
		clock.tactical_paused=false;visual._physics_process(.1)
		check(visual.state=="idle","stationary actor returns to idle")
	check(actors[0].get_child(0).player!=actors[1].get_child(0).player,"independent animation players")
	var external:=Actor.new();external.clock=clock;root.add_child(external);external.set_physics_process(false)
	var ext_visual:=Visual.new();external.add_child(ext_visual)
	ext_visual.bind(external,{"sex":"male","appearance":{"height_cm":175}},0,false,true,false)
	check(ext_visual.feet==null and ext_visual.domestic==null and not ext_visual.is_physics_processing(),"external marker has no redundant contact probes or domestic props")
	external.position.x+=.1;ext_visual._physics_process(.1)
	check(ext_visual.state=="walk","external marker animates measured displacement")
	external.free()
	for actor in actors:actor.free()
	clock.free();await process_frame
	print("Humanoid visuals: failures=",failures)
	quit(0 if failures==0 else 1)
