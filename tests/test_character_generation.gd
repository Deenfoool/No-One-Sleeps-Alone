extends SceneTree
const Profile = preload("res://scripts/characters/survivor_profile.gd")
const Generator = preload("res://scripts/characters/survivor_generator.gd")
const Traits = preload("res://scripts/characters/personality/trait_catalog.gd")
const Backgrounds = preload("res://scripts/characters/personality/background_catalog.gd")
const Roster = preload("res://scripts/characters/starting_roster.gd")
var failures := 0

func _initialize() -> void:
	var all_jobs := {}
	for seed_value in range(100):
		var gen := Generator.new(seed_value)
		var other := Generator.new(seed_value)
		var ids := {}
		for i in range(30):
			var p := gen.roll()
			check(p.to_dict() == other.roll().to_dict(), "seed reproducibility")
			check(not ids.has(p.id), "unique id")
			ids[p.id] = true
			all_jobs[p.profession_id] = true
			validate(p)
	check(all_jobs.size() == Backgrounds.PROFESSIONS.size(), "profession coverage")
	var seen := {}
	for seed_value in 40:
		var group := Roster.new(seed_value)
		for slot in 4:
			group.reroll(slot)
			var active := {}
			for person in group.snapshot():
				var cast := int(person.appearance.get("cast_id",-1))
				if cast < 0:
					continue
				check(not active.has(cast),"distinct archive identities")
				check((person.sex == "female") == (cast == 2),"cast matches profile")
				check(person.appearance.outfit_variant not in [1,5],"no cap intersections")
				active[cast] = true
				seen[cast] = true
	check(seen.size()==4,"all archive identities reachable")
	var roster := Roster.new(77)
	var before := roster.snapshot()
	check(roster.size() == 4, "default roster size")
	var faces := {}
	for member in before:
		faces[[member.sex, member.appearance.face_variant]] = true
	check(faces.size() == 4, "all starting survivors have distinct face presets")
	check(roster.reroll(-1) == null and roster.reroll(4) == null, "invalid slots")
	check(roster.snapshot() == before, "invalid reroll does not mutate")
	var after := roster.reroll(1)
	check(after.id != before[1]["id"], "reroll creates new identity")
	check(after.appearance != before[1]["appearance"], "reroll assigns a new appearance")
	for i in [0, 2, 3]:
		check(roster.member(i).to_dict() == before[i], "other slots unchanged")
	var detached := roster.snapshot()
	detached[0]["skills"]["medicine"] = -999
	check(roster.member(0).skills["medicine"] >= 0, "snapshot independent")
	print("Character generation: 3000 profiles; failures=", failures)
	quit(0 if failures == 0 else 1)

func validate(p: Profile) -> void:
	check(p.age >= 18 and p.age <= 65, "age")
	check(not p.first_name.is_empty() and not p.last_name.is_empty(), "name")
	check(p.positive_traits.size() >= 1 and p.positive_traits.size() <= 3, "positive count")
	check(p.negative_traits.size() >= 1 and p.negative_traits.size() <= 3, "mandatory negative count")
	check(p.mixed_traits.size() <= 2, "mixed count")
	check(not p.childhood.is_empty() and not p.adulthood.is_empty(), "biography")
	var job := Backgrounds.profession(p.profession_id)
	var childhood := Backgrounds.childhood(p.childhood_id)
	check(not job.is_empty() and not childhood.is_empty(), "background exists")
	check(p.age >= int(job["min_age"]) and p.age <= int(job.get("max_age", 65)), "profession age")
	check(p.skills.size() == Profile.SKILL_IDS.size(), "skill count")
	check(p.interests.size() == Profile.SKILL_IDS.size(), "interest count")
	for skill in Profile.SKILL_IDS:
		var v: int = p.skills[skill]
		check(v >= 0 and v <= 20, "skill bounds")
		var base: int = int(job["skills"].get(skill, 0))
		var early: int = int(childhood["skills"].get(skill, 0))
		check(v >= base and v <= mini(20, base + early + 3 + (4 if base > 0 else 0)), "biography skill bounds")
		check(p.interests[skill] in [0, 1, 2], "interest bounds")
	var seen: Array[String] = []
	for group in [p.positive_traits, p.negative_traits, p.mixed_traits, p.habits, p.health_conditions]:
		for trait_id in group:
			check(Traits.compatible(trait_id, seen), "no contradictions or duplicates")
			check(not Traits.get_entry(trait_id).is_empty(), "trait catalog entry")
			seen.append(trait_id)
	for trait_id in p.negative_traits:
		check(Traits.NEGATIVE.has(trait_id), "negative is personality trait")
	check(p.appearance.has("height_cm") and p.appearance.has("face_variant"), "appearance data")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		if failures <= 20:
			push_error(label)
