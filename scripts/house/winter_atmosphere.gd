extends RefCounted
## Presentation of the deterministic weather state; never changes the simulation.
const SKY = preload("res://scripts/house/winter_sky.gdshader")
var environment: Environment
var sky: ShaderMaterial
var key: DirectionalLight3D
var snow: Array[GPUParticles3D] = []
var last: Dictionary = {}
var last_pause := false
var last_speed := 1.0

static func sample(minute: int,weather: Dictionary) -> Dictionary:
	var t := posmod(minute,1440)
	var day := smoothstep(450.0,510.0,float(t))*(1.0-smoothstep(990.0,1050.0,float(t)))
	var cloud := clampf(float(weather.get("cloud",0.0)),0,1)
	var flakes := clampf(float(weather.get("snowfall",0.0)),0,1)
	var wind := clampf(float(weather.get("wind",0.0)),0,1)
	var heading := float(weather.get("wind_heading",0.0))
	return {"day":day,"dusk":4.0*day*(1.0-day),"cloud":cloud,"snow":flakes,
		"wind":wind,"heading":heading,"ambient":lerpf(.24,.56,day)*(1.0-.25*cloud),
		"key":lerpf(.23,.85,day)*(1.0-.50*cloud),
		"fog":lerpf(.0015,.008,flakes)*lerpf(.85,1.15,wind)}

static func configure(env: Environment) -> ShaderMaterial:
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	var mat := ShaderMaterial.new()
	mat.shader = SKY
	env.sky.sky_material = mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.10
	env.tonemap_white = 4.0
	env.ssao_enabled = true
	env.ssao_radius = .45
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = .32
	env.glow_bloom = .02
	env.glow_hdr_threshold = 1.25
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = .88
	env.fog_enabled = true
	env.fog_sky_affect = .18
	return mat

static func apply_sky(mat: ShaderMaterial,s: Dictionary) -> void:
	mat.set_shader_parameter("daylight",s["day"])
	mat.set_shader_parameter("dusk",s["dusk"])
	mat.set_shader_parameter("cloud_cover",s["cloud"])
	mat.set_shader_parameter("storm",s["snow"])

static func apply_fog(env: Environment,s: Dictionary,interior: bool = false) -> void:
	env.fog_enabled = true
	env.fog_density = float(s["fog"])*(.40 if interior else .70)
	env.fog_light_color = Color("#405571").lerp(Color("#b8c5ce"),float(s["day"]))
	env.fog_sky_affect = .18

func setup(env: Environment,sun: DirectionalLight3D) -> void:
	environment = env
	key = sun
	sky = configure(env)
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 55
	key.shadow_normal_bias = .5
	key.light_angular_distance = .8

func build_snow(parent: Node3D,center: Vector3,half_width: float,back_z: float,side_z: float,side_depth: float,roof_height: float) -> void:
	snow.clear()
	last.clear()
	# Only exterior strips; the visible cutaway interior is not a snow emitter.
	_emitter(parent,center+Vector3(0,roof_height,back_z),Vector3(half_width,2.0,1.7),280)
	for side in [-1,1]:
		_emitter(parent,center+Vector3(side*(half_width+2.8),roof_height,side_z),Vector3(1.0,2.0,side_depth),120)

func _emitter(parent: Node3D,at: Vector3,extent: Vector3,capacity: int) -> void:
	var particles := GPUParticles3D.new()
	particles.name = "ExteriorSnow"
	particles.amount = capacity
	particles.lifetime = 3.2
	particles.preprocess = 0.0
	particles.amount_ratio = 0.0
	particles.emitting = false
	particles.local_coords = true
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(-extent-Vector3(12,18,12),extent*2+Vector3(24,22,24))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = extent
	process.direction = Vector3.DOWN
	process.spread = 14.0
	process.initial_velocity_min = .7
	process.initial_velocity_max = 1.7
	process.gravity = Vector3(0,-1.2,0)
	process.scale_min = .6
	process.scale_max = 1.4
	particles.process_material = process
	var flake := QuadMesh.new()
	flake.size = Vector2(.034,.034)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_color = Color("#becbd6")
	flake.material = material
	particles.draw_pass_1 = flake
	parent.add_child(particles)
	particles.position = at
	snow.append(particles)

func update(minute: int,weather: Dictionary,paused: bool,speed: float,interior: bool = false) -> void:
	var s := sample(minute,weather)
	if s==last and paused==last_pause and is_equal_approx(speed,last_speed): return
	last = s
	last_pause = paused
	last_speed = speed
	if environment!=null and is_instance_valid(key):
		apply_sky(sky,s)
		apply_fog(environment,s,interior)
		environment.ambient_light_color = Color("#9aafd0").lerp(Color("#c6d3db"),float(s["day"]))
		environment.ambient_light_energy = s["ambient"]
		key.light_energy = s["key"]
		key.light_color = Color("#abc8f5").lerp(Color("#f4e9d1"),float(s["day"])).lerp(Color("#efb68e"),float(s["dusk"])*.5)
	for p in snow:
		if not is_instance_valid(p): continue
		var amount := float(s["snow"])
		p.amount_ratio = amount
		p.emitting = amount>.015
		p.speed_scale = 0.0 if paused else clampf(speed,1.0,2.0)
		var heading := float(s["heading"])
		var force := float(s["wind"])*.75
		var process := p.process_material as ParticleProcessMaterial
		process.gravity = Vector3(cos(heading)*force,-1.2,sin(heading)*force)
