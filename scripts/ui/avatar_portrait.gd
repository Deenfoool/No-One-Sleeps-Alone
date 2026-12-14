extends SubViewport
## One render per profile. The viewport and its texture live with the screen that owns them.

const Civilians = preload("res://scripts/characters/civilian_models.gd")

func configure(profile: Dictionary, _index: int) -> void:
	size = Vector2i(192, 192)
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var model := Civilians.create(profile)
	add_child(model)
	var height := clampf(float(profile.get("appearance", {}).get("height_cm", 175)), 150, 200) / 100.0
	var target := Vector3(0, height - 0.145, 0)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.37
	add_child(camera)
	camera.position = target + Vector3(0.26, 0.015, 0.85)
	camera.look_at(target)
	camera.current = true
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("#282a2d")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("#dddfe8")
	world.environment.ambient_light_energy = 0.32
	add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-26, 22, 0)
	key.light_color = Color("#ffecd4")
	add_child(key)
