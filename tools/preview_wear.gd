extends SceneTree
const Visual=preload("res://scripts/characters/humanoid_visual.gd")
func _initialize():run.call_deferred()
func run():
	var camera=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(0,1.0,5)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=2.24
	var light=DirectionalLight3D.new()
	root.add_child(light)
	light.rotation_degrees=Vector3(-32,-32,0)
	light.light_energy=2
	var world=WorldEnvironment.new()
	world.environment=Environment.new()
	world.environment.background_mode=Environment.BG_COLOR
	world.environment.background_color=Color("#545966")
	world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color=Color.WHITE
	world.environment.ambient_light_energy=0.68
	root.add_child(world)
	var group=[]
	for i in 6:
		var actor=CharacterBody3D.new()
		root.add_child(actor)
		actor.position.x=(i-2.5)*.81
		var visual=Visual.new()
		actor.add_child(visual)
		visual.bind(actor,{"appearance":{"outfit_variant":i,"face_variant":i%4},"sex":"male" if i%2==0 else "female"},i,true)
		group.append(visual)
	for mode in ["idle","run","back","crouch_walk"]:
		for v in group:
			v.rotation.y=0 if mode=="idle" else (1.22 if mode=="run" else (-.72 if mode=="crouch_walk" else PI))
			v.player.play("locomotion/"+mode if mode in ["run","crouch_walk"] else "locomotion/idle")
			v.player.seek(.17,true)
			v.player.pause()
		for n in 5:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("D:/NoOneSleepsAlone/intro-cutscene/wardrobe_"+mode+".png")
	quit()

