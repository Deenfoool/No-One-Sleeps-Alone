extends RefCounted
const Catalog = preload("res://scripts/characters/memory/social_event_catalog.gd")
var _entries: Array[Dictionary] = []
var _seen: Dictionary = {}
var _known_deaths: Dictionary = {}

func has_event(id: String) -> bool:
	return _seen.has(id)

func knows_death(subject: String) -> bool:
	return _known_deaths.has(subject)

func record(memory: Dictionary) -> bool:
	var id: String = memory["event_id"]
	var subject: String = memory["subject_id"]
	if id.is_empty() or has_event(id):
		return false
	if memory["kind"] == "death" and knows_death(subject):
		return false
	_seen[id] = true
	if memory["kind"] == "death":
		_known_deaths[subject] = true
	_entries.append(memory.duplicate(true))
	return true

func memories() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for memory in _entries:
		result.append(memory.duplicate(true))
	return result

func opinion_of(subject: String, minute: int) -> Dictionary:
	var trust: float = 0.0
	var affinity: float = 0.0
	var attachment: float = 0.0
	for memory in _entries:
		if memory["subject_id"] != subject:
			continue
		var strength: float = Catalog.strength(memory, minute)
		trust += float(memory["trust"]) * strength
		affinity += float(memory["affinity"]) * strength
		attachment += float(memory["attachment"]) * strength
	return {"trust":clampf(trust,-100.0,100.0), "affinity":clampf(affinity,-100.0,100.0),
		"attachment":clampf(attachment,0.0,100.0)}

func grief_penalty(minute: int) -> float:
	var total: float = 0.0
	for memory in _entries:
		if memory["kind"] != "death":
			continue
		var age: float = float(maxi(0, minute - int(memory["learned_minute"])))
		total += float(memory["grief"]) * maxf(0.0, 1.0 - age / Catalog.GRIEF_MINUTES)
	return clampf(total, 0.0, Catalog.GRIEF_MAX)
