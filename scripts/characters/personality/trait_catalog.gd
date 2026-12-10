extends RefCounted
## Effect keys are semantic hooks, not active numerical bonuses.
const POSITIVE := {
	"hardworking": {"name":"Трудолюбие", "effect":"work_speed"},
	"calm": {"name":"Хладнокровие", "effect":"panic_resistance"},
	"empathetic": {"name":"Эмпатия", "effect":"support_others"},
	"robust": {"name":"Крепкий организм", "effect":"illness_resistance"},
	"frugal": {"name":"Экономность", "effect":"material_efficiency"},
	"fast_learner": {"name":"Быстрое обучение", "effect":"learning"},
	"optimistic": {"name":"Оптимизм", "effect":"morale_recovery"},
	"enduring": {"name":"Выносливость", "effect":"fatigue_resistance"},
	"patient": {"name":"Терпеливость", "effect":"conflict_resistance"},
	"organized": {"name":"Организованность", "effect":"task_planning"},
	"caring": {"name":"Заботливость", "effect":"care_others"},
	"brave": {"name":"Храбрость", "effect":"danger_resistance"},
	"vigilant": {"name":"Бдительность", "effect":"threat_awareness"},
	"observant": {"name":"Наблюдательность", "effect":"perception"},
	"handy": {"name":"Умелые руки", "effect":"manual_work"}
}
const NEGATIVE := {
	"hot_tempered": {"name":"Вспыльчивость", "effect":"conflict_risk"},
	"cowardly": {"name":"Трусость", "effect":"panic_risk"},
	"lazy": {"name":"Лень", "effect":"work_avoidance"},
	"pessimistic": {"name":"Пессимизм", "effect":"morale_loss"},
	"squeamish": {"name":"Брезгливость", "effect":"disgust_stress"},
	"withdrawn": {"name":"Замкнутость", "effect":"social_difficulty"},
	"cold_sensitive": {"name":"Чувствительность к холоду", "effect":"cold_intolerance"},
	"claustrophobic": {"name":"Клаустрофобия", "effect":"confined_stress"},
	"impulsive": {"name":"Импульсивность", "effect":"rash_decisions"},
	"inexperienced": {"name":"Неопытность", "effect":"unfamiliar_task_risk"},
	"aggressive": {"name":"Агрессивность", "effect":"hostile_reaction"},
	"anxious": {"name":"Тревожность", "effect":"anticipatory_stress"},
	"stubborn": {"name":"Упрямство", "effect":"adaptation_difficulty"}
}
const MIXED := {
	"selfless": {"name":"Самоотверженность", "effect":"help_at_personal_risk"},
	"perfectionist": {"name":"Перфекционизм", "effect":"quality_vs_time"}
}
const HABITS := {"smoker":{"name":"Курение", "effect":"nicotine_withdrawal"}}
const CONDITIONS := {
	"insomnia":{"name":"Бессонница", "effect":"sleep_recovery"},
	"back_pain":{"name":"Больная спина", "effect":"lifting_difficulty"}
}
const CONFLICTS := [
	["hardworking","lazy"], ["calm","hot_tempered"], ["calm","anxious"],
	["optimistic","pessimistic"], ["brave","cowardly"], ["patient","hot_tempered"],
	["patient","impulsive"], ["organized","impulsive"]
]

static func conflicts(a: String, b: String) -> bool:
	if a == b:
		return true
	for pair in CONFLICTS:
		if (pair[0] == a and pair[1] == b) or (pair[1] == a and pair[0] == b):
			return true
	return false

static func compatible(candidate: String, selected: Array[String]) -> bool:
	for existing in selected:
		if conflicts(candidate, existing):
			return false
	return true

static func get_entry(id: String) -> Dictionary:
	for catalog in [POSITIVE, NEGATIVE, MIXED, HABITS, CONDITIONS]:
		if catalog.has(id):
			return catalog[id].duplicate(true)
	return {}
