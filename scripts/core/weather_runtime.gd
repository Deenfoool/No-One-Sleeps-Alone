extends Node
## Opt-in weather authority; updates before heat/needs, independent of binding order.
const Group = preload("res://scripts/core/survivor_simulation.gd")
const Home = preload("res://scripts/core/shelter_runtime.gd")
const Weather = preload("res://scripts/world/weather/weather_simulation.gd")
var weather: Weather
var _group: Group
var _home: Home
signal weather_updated(snapshot: Dictionary)
signal front_changed(front: String)

func bind_group(group: Group,home: Home,seed_value: int = 0,opening_blizzard: bool = true,climate_offset: float = 0.0) -> bool:
	if group == null or home == null or home.actions == null or is_instance_valid(_group): return false
	_group = group
	_home = home
	weather = Weather.new(seed_value,opening_blizzard,climate_offset)
	# Reproduce the same stream if attached to an already advancing clock.
	for minute in range(1,group.social.current_minute+1):
		weather.step(minute)
	group.weather_tick.connect(_on_tick)
	_apply()
	return true

func _exit_tree() -> void:
	if is_instance_valid(_group) and _group.weather_tick.is_connected(_on_tick):
		_group.weather_tick.disconnect(_on_tick)

func _on_tick(minute: int) -> void:
	var previous: String = weather.front
	if not weather.step(minute): return
	_apply()
	if previous != weather.front: front_changed.emit(weather.front)

func _apply() -> void:
	if not is_instance_valid(_home): return
	_home.shelter.outside_temperature = weather.temperature
	_home.shelter.daylight = weather.daylight
	_home.shelter.wind = weather.wind
	_home.shelter.visibility_factor = weather.visibility_factor
	weather_updated.emit(weather.snapshot())
