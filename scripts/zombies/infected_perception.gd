extends RefCounted
## Scene supplies actual observations, never a global list of survivor positions.
## Candidate: {target_id, point_id, distance, visible, audible, contact, barrier_id, barrier_contact}
const MEMORY_MINUTES := 12
const HEARING_THRESHOLD := 0.15
const VISION_DISTANCE := 24.0

func choose(observations: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_score: float = -1.0
	var sorted: Array = observations.duplicate()
	sorted.sort_custom(func(a,b): return str(a.get("target_id","")) + ":" + str(a.get("point_id","")) < str(b.get("target_id","")) + ":" + str(b.get("point_id","")))
	for raw in sorted:
		var item: Dictionary = raw
		var point: String = str(item.get("point_id",""))
		var distance: float = float(item.get("distance",0.0))
		var audible: float = float(item.get("audible",0.0))
		if point.is_empty() or not is_finite(distance) or not is_finite(audible) or distance < 0.0: continue
		var visible: bool = bool(item.get("visible",false)) and distance <= VISION_DISTANCE
		var target: String = str(item.get("target_id",""))
		if not visible and audible < HEARING_THRESHOLD: continue
		var score: float = (100.0 if visible and not target.is_empty() else 0.0)+clampf(audible,0.0,1.0)*30.0-distance
		if best.is_empty() or score > best_score:
			best = item.duplicate(true)
			best["visible"] = visible
			best_score = score
	return best
