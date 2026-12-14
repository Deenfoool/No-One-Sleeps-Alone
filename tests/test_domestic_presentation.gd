extends SceneTree
const Actor=preload("res://scripts/house/house_actor.gd")
const Visual=preload("res://scripts/characters/humanoid_visual.gd")
const Clock=preload("res://scripts/core/game_clock.gd")
var failures:int=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	if not ok:failures+=1;push_error(label)
func step(v:Node,frames:int)->void:
	for i in range(frames):
		v._physics_process(1.0/60);await process_frame
func run()->void:
	var clock:=Clock.new();clock.set_process(false);root.add_child(clock)
	for profile in [{"sex":"male","height":185},{"sex":"female","height":155},{"sex":"male","height":200},{"sex":"female","height":150}]:
		var sex:String=profile.sex
		var actor:=Actor.new();actor.clock=clock;root.add_child(actor);actor.set_physics_process(false)
		var visual:=Visual.new();actor.add_child(visual)
		visual.bind(actor,{"sex":sex,"appearance":{"height_cm":profile.height}});visual.set_physics_process(false)
		actor.position=Vector3(-5.10,.60,-2.35)
		actor.interaction="interact";actor.interaction_plan={"kind":"cook","token":"cook","pot":Vector3(-4.60,1.60,-2.35)}
		await step(visual,120)
		check(visual.domestic.spoon.visible,"spoon is used "+sex)
		for side in ["l","r"]:
			var ik=visual.domestic.ik
			var error:float=ik.measured.get(side,Vector3(999,999,999)).distance_to(ik.targets[side])
			print("COOK_CONTACT ",sex," ",side," ",error)
			check(error<.035,"hand reaches pan/spoon within 3.5cm "+sex+side)
		var max_cook_error:float=0
		var worst:Dictionary={}
		for frame in range(240):
			await step(visual,1)
			for side in ["l","r"]:
				var error:float=visual.domestic.ik.measured[side].distance_to(visual.domestic.ik.targets[side])
				if error>max_cook_error:
					max_cook_error=error;worst={"side":side,"target":visual.domestic.ik.targets[side],"shoulder":visual.skeleton.to_global(visual.skeleton.get_bone_global_pose(visual.skeleton.find_bone("upperarm_"+side)).origin)}
		print("COOK_CYCLE_MAX ",sex," ",max_cook_error)
		print("COOK_WORST ",worst)
		check(max_cook_error<.035,"hands stay in contact through stirring cycle "+sex)
		clock.tactical_paused=true
		var cooking_snapshot:Dictionary=visual.domestic.snapshot()
		visual.domestic.spoon.hide();visual.domestic.restore(cooking_snapshot)
		check(visual.domestic.spoon.visible and visual.domestic.ik.targets.size()==2,"paused load restores held spoon and contacts immediately")
		var cycle:float=visual.domestic.cycle;await step(visual,20)
		check(is_equal_approx(cycle,visual.domestic.cycle),"pause freezes interaction phase")
		clock.tactical_paused=false
		actor.interaction="";actor.interaction_plan={};await step(visual,35)
		check(visual.domestic.phase.is_empty() and not visual.domestic.spoon.visible,"cancel clears prop and IK")
		actor.position=Vector3(.80,.60,-1.85)
		actor.interaction="interact";actor.interaction_plan={"kind":"fuel","token":"fuel","wood":Vector3(.98,.72,-2.12)}
		await step(visual,195)
		check(visual.domestic.log_prop.visible and visual.domestic.door_open,"log is carried through open firebox")
		for side in ["l","r"]:
			var ik=visual.domestic.ik
			var error:float=ik.measured.get(side,Vector3(999,999,999)).distance_to(ik.targets[side])
			print("FUEL_CONTACT ",sex," ",side," ",error)
			check(error<.035,"hands grip firewood within 3.5cm "+sex+side)
		var max_fuel_error:float=0
		var max_head_x:float=-100
		for frame in range(65):
			await step(visual,1)
			if visual.domestic.log_prop.visible:
				for side in ["l","r"]:max_fuel_error=maxf(max_fuel_error,visual.domestic.ik.measured[side].distance_to(visual.domestic.ik.targets[side]))
				max_head_x=maxf(max_head_x,visual.domestic.ik.head_position.x)
		print("FUEL_CYCLE_MAX ",sex," ",max_fuel_error)
		print("HEAD_CLEARANCE ",sex," ",max_head_x)
		check(max_fuel_error<.035,"grip stays on log through deposit "+sex)
		check(max_head_x<1.20,"head stays outside masonry with clearance "+sex)
		actor.interaction="";actor.interaction_plan={};await step(visual,35)
		check(not visual.domestic.log_prop.visible and not visual.domestic.door_open,"cancel closes temporary presentation state")
		actor.position=Vector3(3.55,.60,-1)
		actor.interaction="sleep";actor.interaction_plan={"kind":"bed","token":"bed","bed":Vector3(2.83,1.12,-1.5),"seat":Vector3(3.12,.60,-1.1),"side_yaw":PI/2}
		await step(visual,60)
		check(visual.domestic.phase=="enter" and actor.presentation_locked,"sits before lying down")
		await step(visual,130)
		check(visual.domestic.phase=="hold" and visual.state=="sleep","lies down after transition")
		check((actor.global_position+visual.position).distance_to(Vector3(2.83,1.12,-1.5))<.02,"aligned with mattress")
		var saved:Dictionary=visual.domestic.snapshot()
		visual.domestic.phase="";visual.position=Vector3.ZERO
		visual.domestic.restore(saved)
		check(visual.domestic.phase=="hold" and (actor.global_position+visual.position).distance_to(Vector3(2.83,1.12,-1.5))<.02,"loaded pose remains on mattress without replaying entry")
		actor.interaction="";actor.interaction_plan={};await step(visual,25)
		check(visual.domestic.phase=="exit" and actor.presentation_locked,"rises before returning control")
		await step(visual,140)
		check(visual.domestic.phase.is_empty() and not actor.presentation_locked and visual.position.length()<.01,"stands at approach point without teleporting physics")
		visual.player.stop();visual.domestic.ik.active=false
		actor.queue_free();await process_frame;await process_frame
	clock.free();await process_frame
	print("Domestic presentation: failures=",failures);quit(0 if failures==0 else 1)
