extends SubViewportContainer
## Isolated miniature uses the exact procedural fixture mesh; never creates a world object.
const Visual=preload("res://scripts/house/construction_visual.gd")
const Catalog=preload("res://scripts/construction/build_catalog.gd")

func configure(blueprint:String)->void:
	if not Catalog.ENTRIES.has(blueprint):return
	stretch=true
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	custom_minimum_size=Vector2(220,154)
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(440,308)
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	viewport.msaa_3d=Viewport.MSAA_2X
	add_child(viewport)
	var scene:=Visual.new()
	viewport.add_child(scene)
	var stage:=Node3D.new();scene.add_child(stage)
	scene._fixture(stage,blueprint,"preview")
	scene._box(scene,Vector3(0,-.045,0),Vector3(2.5,.09,2.4),Color("#39474c"))
	var environment:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR;env.background_color=Color("#182329")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#a8b8c5");env.ambient_light_energy=.7
	environment.environment=env;scene.add_child(environment)
	var key:=DirectionalLight3D.new()
	key.light_color=Color("#f5d6b1");key.light_energy=1.35;key.rotation_degrees=Vector3(-50,-35,0)
	scene.add_child(key)
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=2.65
	scene.add_child(camera);camera.position=Vector3(3.0,2.15,3.8)
	camera.look_at(Vector3(0,.42,0));camera.current=true
	resized.connect(func():
		if is_instance_valid(viewport):viewport.render_target_update_mode=SubViewport.UPDATE_ONCE)
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
