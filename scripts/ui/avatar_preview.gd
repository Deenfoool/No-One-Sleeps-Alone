extends VBoxContainer

const Visual = preload("res://scripts/characters/humanoid_visual.gd")

var _pivot: Node3D

func configure(profile: Dictionary, index: int) -> void:
	var preview := SubViewportContainer.new()
	preview.stretch = true
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.custom_minimum_size = Vector2(220, 210)
	preview.gui_input.connect(_rotate)
	add_child(preview)

	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	preview.add_child(viewport)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#24282e")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#cad6e4")
	environment.environment.ambient_light_energy = 0.32
	viewport.add_child(environment)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0.99, 3.2)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.13
	viewport.add_child(camera)
	camera.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -30, 0)
	light.light_color = Color("#ffecd4")
	light.light_energy = 0.94
	viewport.add_child(light)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-24, 136, 0)
	rim.light_color = Color("#acc9f3")
	rim.light_energy = 1.16
	viewport.add_child(rim)
	_pivot = Node3D.new()
	viewport.add_child(_pivot)
	_pivot.rotation.y = -0.34
	var stand := CharacterBody3D.new()
	_pivot.add_child(stand)
	var visual := Visual.new()
	stand.add_child(visual)
	visual.bind(stand, profile, index, true)

func _rotate(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_pivot.rotate_y(event.relative.x * 0.012)
