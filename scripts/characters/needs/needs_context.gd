extends RefCounted
## Values provided by the world/AI, not by screen brightness or frame delta.
## All defaults describe a safe, warm, lit room with company.
var ambient_temperature: float = 20.0
var clothing_insulation: float = 0.5 # normalized 0..1, abstract gameplay value
var light_level: float = 1.0 # normalized 0..1, includes daylight and artificial light
var inside_shelter: bool = true
var other_survivors_in_shelter: int = 1 # excludes self and dead survivors
var perceived_threat: float = 0.0 # normalized 0..1; not omniscient
var activity: String = "idle"

func has_company() -> bool:
	return inside_shelter and other_survivors_in_shelter > 0

func copy() -> RefCounted:
	var c = get_script().new()
	c.ambient_temperature = ambient_temperature
	c.clothing_insulation = clothing_insulation
	c.light_level = light_level
	c.inside_shelter = inside_shelter
	c.other_survivors_in_shelter = other_survivors_in_shelter
	c.perceived_threat = perceived_threat
	c.activity = activity
	return c
