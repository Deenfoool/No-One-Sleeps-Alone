extends RefCounted
## Deterministic winter weather; game tuning, not an actual meteorological model.
const DAY_MINUTES := 1440
const DAWN_START := 450
const SUNRISE := 510
const SUNSET := 990
const DUSK_END := 1050
const FRONT_BLEND := 0.035
const FRONTS := {
	"clear":{"cloud":0.12,"snow":0.0,"wind":0.12,"offset":-3.0,"duration_min":180,"duration_max":480},
	"overcast":{"cloud":0.80,"snow":0.0,"wind":0.25,"offset":1.0,"duration_min":150,"duration_max":420},
	"snowfall":{"cloud":0.90,"snow":0.45,"wind":0.35,"offset":0.0,"duration_min":90,"duration_max":300},
	"heavy_snow":{"cloud":0.98,"snow":0.78,"wind":0.58,"offset":-2.0,"duration_min":60,"duration_max":240},
	"blizzard":{"cloud":1.0,"snow":1.0,"wind":0.95,"offset":-6.0,"duration_min":60,"duration_max":180}
}
# Weighted neighbouring fronts; no difficulty/stock/day-number input.
const NEXT := {
	"clear":["clear","overcast","overcast","snowfall"],
	"overcast":["clear","overcast","snowfall","snowfall","heavy_snow"],
	"snowfall":["overcast","snowfall","heavy_snow","heavy_snow"],
	"heavy_snow":["snowfall","snowfall","heavy_snow","blizzard"],
	"blizzard":["heavy_snow","heavy_snow","snowfall"]
}
var current_minute: int = 0
var front: String = "blizzard"
var front_until: int = 0
var temperature: float = -20.0
var cloud: float = 1.0
var snowfall: float = 1.0
var wind: float = 0.95
var wind_heading: float = 0.0
var snow_depth_cm: float = 12.0
var daylight: float = 0.0
var sun_elevation: float = -20.0
var visibility_factor: float = 0.25
var _offset: float = -6.0
var _target_heading: float = 0.0
var _temperature_bias: float = 0.0
# Immutable campaign policy; reconstructed from saved difficulty before restoring RNG/weather state.
var climate_offset: float = 0.0
var _rng := RandomNumberGenerator.new()

func _init(seed_value: int = 0,opening_blizzard: bool = true,climate: float = 0.0) -> void:
	climate_offset = clampf(climate,-6.0,3.0) if is_finite(climate) else 0.0
	_rng.seed = seed_value
	front = "blizzard" if opening_blizzard else "overcast"
	var f: Dictionary = FRONTS[front]
	cloud = f["cloud"]
	snowfall = f["snow"]
	wind = f["wind"]
	_offset = f["offset"]
	front_until = _rng.randi_range(f["duration_min"],f["duration_max"])
	wind_heading = _rng.randf_range(0.0,TAU)
	_target_heading = wind_heading
	_temperature_bias = _rng.randf_range(-2.0,2.0)
	temperature = _temperature_target()
	_update_light()

func _minute_of_day() -> int:
	return current_minute % DAY_MINUTES

func _temperature_target() -> float:
	# Minimum around 05:00, maximum around 17:00; simplified daily curve.
	var daily: float = cos(TAU*(float(_minute_of_day())-1020.0)/1440.0)*3.0
	return clampf(-14.0 + daily + _offset + _temperature_bias + climate_offset,-35.0,-2.0)

func _update_light() -> void:
	var m: int = _minute_of_day()
	var geometric: float = 0.0
	if m >= DAWN_START and m < SUNRISE:
		geometric = smoothstep(float(DAWN_START),float(SUNRISE),float(m))
	elif m >= SUNRISE and m <= SUNSET:
		geometric = 1.0
	elif m > SUNSET and m < DUSK_END:
		geometric = 1.0-smoothstep(float(SUNSET),float(DUSK_END),float(m))
	daylight = geometric*(1.0-0.60*cloud)
	# Low winter sun, continuous across midnight; visual adapter consumes elevation.
	sun_elevation = -5.0 + 25.0*cos(TAU*(float(m)-750.0)/1440.0)
	visibility_factor = clampf((1.0-0.68*snowfall)*(0.35+0.65*geometric)*(1.0-0.18*wind),0.08,1.0)

func _change_front() -> void:
	var options: Array = NEXT[front]
	front = str(options[_rng.randi_range(0,options.size()-1)])
	var f: Dictionary = FRONTS[front]
	front_until = current_minute+_rng.randi_range(f["duration_min"],f["duration_max"])
	_target_heading = fposmod(wind_heading+_rng.randf_range(-PI/2.0,PI/2.0),TAU)
	_temperature_bias = _rng.randf_range(-2.0,2.0)

func step(minute: int) -> bool:
	if minute != current_minute+1: return false
	current_minute = minute
	if current_minute >= front_until: _change_front()
	var f: Dictionary = FRONTS[front]
	cloud = lerpf(cloud,float(f["cloud"]),FRONT_BLEND)
	snowfall = lerpf(snowfall,float(f["snow"]),FRONT_BLEND)
	wind = lerpf(wind,float(f["wind"]),FRONT_BLEND)
	_offset = lerpf(_offset,float(f["offset"]),FRONT_BLEND)
	wind_heading = fposmod(lerp_angle(wind_heading,_target_heading,FRONT_BLEND),TAU)
	temperature = lerpf(temperature,_temperature_target(),0.012)
	# Abstract accumulation. No physical snow mesh or footprints yet.
	snow_depth_cm = clampf(snow_depth_cm+snowfall*0.018-0.002*(1.0-snowfall),0.0,80.0)
	_update_light()
	return true

func snapshot() -> Dictionary:
	return {"minute":current_minute,"front":front,"front_until":front_until,"temperature":temperature,
		"cloud":cloud,"snowfall":snowfall,"wind":wind,"wind_heading":wind_heading,"snow_depth_cm":snow_depth_cm,
		"daylight":daylight,"sun_elevation":sun_elevation,"visibility_factor":visibility_factor,
		"offset":_offset,"target_heading":_target_heading,"temperature_bias":_temperature_bias,"rng_state":_rng.state}
