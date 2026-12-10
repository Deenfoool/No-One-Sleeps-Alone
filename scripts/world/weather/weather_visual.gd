extends Node3D
## Optional presentation bridge. Assign existing scene lights/particles in Inspector.
## Does not create assets or feed renderer brightness back into simulation.
const Runtime = preload("res://scripts/core/weather_runtime.gd")
@export var sun: DirectionalLight3D
@export var moon: DirectionalLight3D
@export var snow: GPUParticles3D
@export var wind_audio: AudioStreamPlayer
@export var sun_azimuth: float = -35.0
@export var snow_gravity: float = 1.8
@export var snow_wind_strength: float = 4.0
var _runtime: Runtime
var _material: ParticleProcessMaterial

func _ready() -> void:
	_prepare_particles()
	if is_instance_valid(_runtime) and _runtime.weather != null:
		apply_weather(_runtime.weather.snapshot())

func _prepare_particles() -> void:
	if is_instance_valid(snow) and _material == null and snow.process_material is ParticleProcessMaterial:
		_material = snow.process_material.duplicate() as ParticleProcessMaterial
		snow.process_material = _material

func bind_weather(runtime: Runtime) -> bool:
	if runtime == null or runtime.weather == null: return false
	if is_instance_valid(_runtime) and _runtime.weather_updated.is_connected(apply_weather):
		_runtime.weather_updated.disconnect(apply_weather)
	_runtime = runtime
	runtime.weather_updated.connect(apply_weather)
	apply_weather(runtime.weather.snapshot())
	return true

func _exit_tree() -> void:
	if is_instance_valid(_runtime) and _runtime.weather_updated.is_connected(apply_weather):
		_runtime.weather_updated.disconnect(apply_weather)

func apply_weather(data: Dictionary) -> void:
	_prepare_particles()
	var light: float = clampf(float(data["daylight"]),0.0,1.0)
	var cloud: float = clampf(float(data["cloud"]),0.0,1.0)
	var amount: float = clampf(float(data["snowfall"]),0.0,1.0)
	var wind: float = clampf(float(data["wind"]),0.0,1.0)
	var heading: float = float(data["wind_heading"])
	if is_instance_valid(sun):
		sun.rotation_degrees = Vector3(-maxf(0.5,float(data["sun_elevation"])),sun_azimuth,0.0)
		sun.light_energy = light*1.5
	if is_instance_valid(moon):
		moon.light_energy = (1.0-light)*0.12*(1.0-0.65*cloud)
	if is_instance_valid(snow):
		snow.amount_ratio = amount
		snow.emitting = amount > 0.015
	if _material != null:
		_material.gravity = Vector3(cos(heading)*wind*snow_wind_strength,-snow_gravity,sin(heading)*wind*snow_wind_strength)
	if is_instance_valid(wind_audio):
		wind_audio.volume_db = lerpf(-35.0,-5.0,wind)
		if wind_audio.stream != null and not wind_audio.playing:
			wind_audio.play()
