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
	var used_faces: Array[int] = []
	for i in range(_members.size()):
		if i != slot and _members[i].sex == p.sex:
			used_faces.append(posmod(int(_members[i].appearance.get("face_variant", 0)), 4))
	var face := posmod(int(p.appearance.get("face_variant", 0)), 4)
	var previous := -1
	if slot >= 0 and _members[slot].sex == p.sex:
		previous = posmod(int(_members[slot].appearance.get("face_variant", 0)), 4)
	for offset in range(4):
		var candidate := (face + offset) % 4
		if candidate not in used_faces:
			p.appearance["face_variant"] = candidate
			if candidate != previous:
				break
	# Keep saved identities stable. Only newly rolled profiles get a cast slot.
	if p.sex == "male" or p.age >= 50:
		var cast := 2 if p.sex == "female" else (1 if p.age < 34 else (0 if p.age < 50 else 3))
		var available := true
		for member in _members:
			if int(member.appearance.get("cast_id",-1)) == cast:
				available = false
		if available:
			p.appearance["cast_id"] = cast
			# Avoid clipping the scanned hair through the knit cap.
			if p.appearance.outfit_variant in [1,5]:
				p.appearance.outfit_variant = 2 if p.appearance.outfit_variant == 5 else 3
	var used: Array[String] = []
	for member in _members:
		used.append(str(member.appearance.get("portrait_id", "")))
	p.appearance["portrait_id"] = Portraits.choose(p.sex,p.age,p.id,used)

func snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for p in _members:
		result.append(p.to_dict())
	return result
