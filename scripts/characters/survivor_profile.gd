extends RefCounted
## Pre-campaign identity. Runtime health/needs, memory and AI are separate systems.
const SKILL_IDS := ["mechanics", "construction", "medicine", "cooking", "shooting", "melee", "social"]

var id: String = ""
var first_name: String = ""
var last_name: String = ""
var age: int = 18
var sex: String = ""
var profession_id: String = ""
var profession_name: String = ""
var childhood_id: String = ""
var childhood: String = ""
var adulthood: String = ""
var skills: Dictionary = {}
var interests: Dictionary = {}
var positive_traits: Array[String] = []
var negative_traits: Array[String] = []
var mixed_traits: Array[String] = []
var habits: Array[String] = []
var health_conditions: Array[String] = []
var appearance: Dictionary = {}

func full_name() -> String:
	return first_name + " " + last_name

func to_dict() -> Dictionary:
	return {
		"id": id, "first_name": first_name, "last_name": last_name,
		"age": age, "sex": sex, "profession_id": profession_id,
		"profession_name": profession_name, "childhood_id": childhood_id,
		"childhood": childhood, "adulthood": adulthood,
		"skills": skills.duplicate(true), "interests": interests.duplicate(true),
		"positive_traits": positive_traits.duplicate(),
		"negative_traits": negative_traits.duplicate(),
		"mixed_traits": mixed_traits.duplicate(), "habits": habits.duplicate(),
		"health_conditions": health_conditions.duplicate(), "appearance": appearance.duplicate(true)
	}
