extends RefCounted
## UI-independent setup session. Reroll replaces one slot only.
const Profile = preload("res://scripts/characters/survivor_profile.gd")
const Generator = preload("res://scripts/characters/survivor_generator.gd")
const DEFAULT_SIZE := 4

var _generator: Generator
var _members: Array[Profile] = []

func _init(seed_value: int = 0) -> void:
	_generator = Generator.new(seed_value)
	for i in range(DEFAULT_SIZE):
		_members.append(_generator.roll())

func size() -> int:
	return _members.size()

func member(slot: int) -> Profile:
	if slot < 0 or slot >= _members.size():
		return null
	return _members[slot]

func reroll(slot: int) -> Profile:
	if slot < 0 or slot >= _members.size():
		return null
	_members[slot] = _generator.roll()
	return _members[slot]

func snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for p in _members:
		result.append(p.to_dict())
	return result
