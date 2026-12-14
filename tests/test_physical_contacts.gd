extends SceneTree

const Actor=preload("res://scripts/house/house_actor.gd")
const Visual=preload("res://scripts/characters/humanoid_visual.gd")
const Fixtures=preload("res://scripts/house/cottage_session.gd").FIXTURES
var failures:=0
var worst:=0.0

func _initialize():run.call_deferred()

func check(ok:bool,label:String):
	if not ok:
		failures+=1
		push_error(label)

func run():
	var floor_body:=StaticBody3D.new()
	root.add_child(floor_body)
	var collider:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(10,.2,10)
	collider.shape=shape
	floor_body.add_child(collider)
	floor_body.position.y=-.1
	for height in [155,193]:
		var a:=Actor.new()
		root.add_child(a)
		a.set_physics_process(false)
		var cap:=CollisionShape3D.new()
		cap.shape=CapsuleShape3D.new()
		cap.position.y=1
		a.add_child(cap)
		a.collision_layer=8
		var v:=Visual.new()
		a.add_child(v)
		v.bind(a,{"appearance":{"height_cm":height}},0)
		v.set_physics_process(false)
		var d=v.domestic
		check(d.grip_shape>=0,"hand closing morph imported")
		await physics_frame
		a.velocity=Vector3.DOWN
		a.move_and_slide()
		v.feet.sample(a,"walk")
		check(v.feet.surfaces.size()==2,"both foot probes hit floor")
		for clip in ["idle","walk","run","hurt_walk","crouch_walk"]:
			v.player.play("locomotion/"+clip,0)
			var contacts:=0
			for i in 12:
				v.player.seek(v.player.current_animation_length*i/12.0,true)
				v.player.pause()
				await physics_frame
				v.feet.sample(a,clip)
				await process_frame
				for gap in v.feet.measured.values():
					if absf(gap)<.025:contacts+=1
			check(contacts>1,clip+" has grounded support")
		v.feet.sample(a,"climb")
		check(v.feet.anchors.is_empty() and v.feet.surfaces.is_empty(),"ladder releases feet")
		for mode in ["cook","fuel"]:
			a.global_position=Fixtures["cottage_cooker" if mode=="cook" else "cottage_heater"].point
			a.interaction="interact"
			a.interaction_plan={"kind":mode,"token":1,"pot":Vector3(-4.60,1.6,-2.35),"wood":Vector3(.96,1.01,-2.38)}
			d.phase=""
			d.update(.01)
			for t in [1.6,1.95,2.6,3.55,3.97]:
				d.cycle=t;d.elapsed=t;d.update(0)
				v.player.stop()
				v.player.play("locomotion/"+v.state,0)
				v.player.seek(.52,true)
				v.player.pause()
				await process_frame
				await process_frame
				check(d.body_mesh.get_blend_shape_value(d.grip_shape)>.7,"hand closed while holding prop")
				for side in ["l","r"]:
					var err:float=d.ik.measured[side].distance_to(d.ik.targets[side])
					worst=maxf(worst,err)
					check(err<.035,"%d %s %s %.2f wrist error %.3f"%[height,mode,side,t,err])
			a.interaction=""
			d.update(.4)
			check(is_zero_approx(d.body_mesh.get_blend_shape_value(d.grip_shape)),"hand released")
			check(not d.spoon.visible and not d.log_prop.visible and not d.door_open,"props released")
		for key in ["cottage_bed_left","cottage_bed_right"]:
			var fixture:Dictionary=Fixtures[key]
			a.position=fixture.point
			a.interaction="sleep"
			a.interaction_plan={"kind":"bed","token":2,"bed":fixture.sleep,"seat":fixture.seat,"side_yaw":fixture.side_yaw}
			d.update(1.31);d.update(1.16);d.update(.1)
			v.player.stop()
			v.player.play("locomotion/sleep",0)
			v.player.seek(0,true)
			await process_frame
			await process_frame
			var head:Vector3=d.ik.head_position
			check(absf(head.z+2.025)<.19 and absf(head.x-fixture.sleep.x)<.2 and absf(head.y-1.30)<.09,"head on pillow "+str(head))
			a.interaction=""
			d.update(1.1);d.update(1.2)
			check(not a.presentation_locked and v.position.is_zero_approx(),"stand releases pawn")
		a.free()
	print("Contacts: failures=",failures," peak wrist error (m)=",worst)
	quit(0 if failures==0 else 1)


