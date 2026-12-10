extends RefCounted
const Portraits = preload("res://scripts/characters/portrait_catalog.gd")
const Profile = preload("res://scripts/characters/survivor_profile.gd")
const Traits = preload("res://scripts/characters/personality/trait_catalog.gd")
const Backgrounds = preload("res://scripts/characters/personality/background_catalog.gd")

var _rng := RandomNumberGenerator.new()
var _seed: int
var _serial: int = 0

func _init(seed_value: int = 0) -> void:
	_seed = seed_value
	_rng.seed = seed_value

func roll() -> Profile:
	var p := Profile.new()
	_serial += 1
	p.id = "survivor_%d_%d" % [_seed, _serial]
	p.age = _rng.randi_range(18, 65)
	p.sex = "female" if _rng.randi_range(0, 1) == 1 else "male"
	p.first_name = str(_pick(Backgrounds.FEMALE_NAMES if p.sex == "female" else Backgrounds.MALE_NAMES))
	p.last_name = str(_pick(Backgrounds.SURNAMES)) + ("а" if p.sex == "female" else "")
	var candidates: Array = []
	for job in Backgrounds.PROFESSIONS:
		if p.age >= int(job["min_age"]) and p.age <= int(job.get("max_age", 65)):
			candidates.append(job)
	var job: Dictionary = _pick(candidates)
	var childhood: Dictionary = _pick(Backgrounds.CHILDHOODS)
	p.profession_id = job["id"]
	p.profession_name = job["name"]
	p.childhood_id = childhood["id"]
	p.childhood = childhood["text"]
	p.adulthood = job["life"]
	_generate_skills(p, job, childhood)
	_generate_traits(p)
	_generate_appearance(p)
	p.appearance["portrait_id"] = Portraits.choose(p.sex,p.age,p.id)
	return p

func _generate_skills(p: Profile, job: Dictionary, childhood: Dictionary) -> void:
	for skill in Profile.SKILL_IDS:
		var professional: int = int(job["skills"].get(skill, 0))
		var early: int = int(childhood["skills"].get(skill, 0))
		var experience: int = mini(4, maxi(0, (p.age - int(job["min_age"])) / 5)) if professional > 0 else 0
		p.skills[skill] = clampi(_rng.randi_range(0, 3) + professional + early + experience, 0, 20)
		p.interests[skill] = 0
	# Select interests independently of current competence.
	var available: Array = Profile.SKILL_IDS.duplicate()
	for i in range(_rng.randi_range(0, 3)):
		var index := _rng.randi_range(0, available.size() - 1)
		var skill: String = available.pop_at(index)
		p.interests[skill] = 2 if _rng.randf() < 0.30 else 1

func _generate_traits(p: Profile) -> void:
	var selected: Array[String] = []
	p.positive_traits = _choose_traits(Traits.POSITIVE, _rng.randi_range(1, 3), selected)
	p.negative_traits = _choose_traits(Traits.NEGATIVE, _rng.randi_range(1, 3), selected)
	p.mixed_traits = _choose_traits(Traits.MIXED, _rng.randi_range(0, 2), selected)
	# Habits and conditions never substitute for mandatory negative personality traits.
	if _rng.randf() < 0.25:
		p.habits.append("smoker")
	if _rng.randf() < 0.12:
		p.health_conditions.append("insomnia")
	if _rng.randf() < (0.16 if p.age >= 45 else 0.06):
		p.health_conditions.append("back_pain")

func _choose_traits(catalog: Dictionary, count: int, selected: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for i in range(count):
		var candidates: Array[String] = []
		for key in catalog:
			if Traits.compatible(str(key), selected):
				candidates.append(str(key))
		if candidates.is_empty():
			break
		var candidate: String = _pick(candidates)
		selected.append(candidate)
		result.append(candidate)
	return result

func _generate_appearance(p: Profile) -> void:
	# Data only: future model/rig adapter maps stable appearance keys to assets.
	p.appearance = {
		"height_cm": _rng.randi_range(155, 185) if p.sex == "female" else _rng.randi_range(165, 195),
		"body_type": _pick(["slim","average","broad"]),
		"hair_style": _pick(["short","medium","long","shaved"]),
		"hair_color": _pick(["black","brown","blond","red","gray"] if p.age >= 40 else ["black","brown","blond","red"]),
		"eye_color": _pick(["brown","gray","blue","green"]),
		"face_variant": _rng.randi_range(0, 7),
		"skin_variant": _rng.randi_range(0, 5),
		"outfit_variant": _rng.randi_range(0, 5)
	}

func _pick(values: Array) -> Variant:
	return values[_rng.randi_range(0, values.size() - 1)]
