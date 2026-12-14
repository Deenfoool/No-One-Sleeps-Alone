extends RefCounted

static func proportions(profile: Dictionary) -> Vector3:
	var appearance: Dictionary = profile.get("appearance", {})
	var height := clampf(float(appearance.get("height_cm", 175)), 150, 200) / 100.0
	var base_height := 1.808 if profile.get("sex") == "female" else 1.829
	var default_width: float = {"slim": 0.9, "broad": 1.12}.get(appearance.get("body_type"), 1.0)
	var width := clampf(float(appearance.get("body_width", default_width)), 0.82, 1.22)
	var depth := clampf(float(appearance.get("body_depth", default_width)), 0.82, 1.22)
	return Vector3(width, 1, depth) * (height / base_height)
