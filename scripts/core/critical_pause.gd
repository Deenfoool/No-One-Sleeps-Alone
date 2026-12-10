extends RefCounted
## Edge-triggered warnings, persisted to avoid repeated pauses on load.
var enabled: bool = false
var previous: Dictionary = {}
func observe(actor: String,flags: Array) -> Array[String]:
	var fresh: Array[String] = []
	var old: Array = previous.get(actor,[])
	for flag in flags:
		if flag in ["dead","starving","severe_cold","ongoing_damage","danger"] and flag not in old: fresh.append(flag)
	previous[actor] = flags.duplicate()
	return fresh
