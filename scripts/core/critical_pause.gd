extends RefCounted
## Edge-triggered warnings, persisted to avoid repeated pauses on load.
const PAUSE_FLAGS := ["dead","starving","dehydrated","severe_cold","ongoing_damage","danger"]
const LABELS := {"dead":"Погиб","starving":"Критический голод","dehydrated":"Критическое обезвоживание","thirsty":"Жажда","severe_cold":"Сильное переохлаждение","ongoing_damage":"Продолжающееся повреждение здоровья","danger":"Непосредственная угроза","exhausted":"Истощение","hypothermia":"Переохлаждение","panic":"Паника","low_morale":"Низкая мораль","severe_pain":"Сильная боль"}
var enabled: bool = false
var previous: Dictionary = {}
func observe(actor: String,flags: Array) -> Array[String]:
	var fresh: Array[String] = []
	var old: Array = previous.get(actor,[])
	for flag in flags:
		if flag in PAUSE_FLAGS and flag not in old and flag not in fresh: fresh.append(flag)
	previous[actor] = flags.duplicate()
	return fresh

static func label(flag: String) -> String:
	return str(LABELS.get(flag,flag))
