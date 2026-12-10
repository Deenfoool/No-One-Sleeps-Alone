extends RefCounted
## Abstract game injury/illness. No infection transmission or anatomical system yet.
var id: String = ""
var kind: String = "injury"
var pain: float = 0.0
var damage_per_hour: float = 0.0
var recovery_hours_remaining: float = 0.0
var treated: bool = false

func _init(condition_id: String = "", condition_kind: String = "injury", initial_pain: float = 0.0,
		ongoing_damage: float = 0.0, recovery_hours: float = 0.0) -> void:
	id = condition_id
	kind = condition_kind
	pain = clampf(initial_pain, 0.0, 100.0)
	damage_per_hour = maxf(ongoing_damage, 0.0)
	recovery_hours_remaining = maxf(recovery_hours, 0.0)

func to_dict() -> Dictionary:
	return {"id":id, "kind":kind, "pain":pain, "damage_per_hour":damage_per_hour,
		"recovery_hours_remaining":recovery_hours_remaining, "treated":treated}
