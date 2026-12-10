extends RefCounted
## UI-independent setup session. Reroll replaces one slot only.
const Portraits = preload("res://scripts/characters/portrait_catalog.gd")
const Profile = preload("res://scripts/characters/survivor_profile.gd")
const Generator = preload("res://scripts/characters/survivor_generator.gd")
const DEFAULT_SIZE := 4

var _generator: Generator
var _members: Array[Profile] = []

func _init(seed_value: int = 0) -> void:
	_generator = Generator.new(seed_value)
	for i in range(DEFAULT_SIZE):
		var p := _generator.roll()
		_assign_portrait(p,-1)
		_members.append(p)

func size() -> int:
	return _members.size()

func member(slot: int) -> Profile:
	if slot < 0 or slot >= _members.size():
		return null
	return _members[slot]

func reroll(slot: int) -> Profile:
	if slot < 0 or slot >= _members.size():
		return null
	var p := _generator.roll()
	_assign_portrait(p,slot)
	_members[slot] = p
	return p

func _assign_portrait(p: Profile,slot: int) -> void:
	var used: Array[String] = []
	for member in _members:
		used.append(str(member.appearance.get("portrait_id","")))
	p.appearance["portrait_id"] = Portraits.choose(p.sex,p.age,p.id,used)

func snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for p in _members:
		result.append(p.to_dict())
	return result
