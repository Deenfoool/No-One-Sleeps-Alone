extends RefCounted
## Deterministic discontent. No random punishment for being successful.
const INTERVAL := 30
const WARNING := 180
const CRISIS := 720
const LIMIT := 1440
var records: Dictionary = {}
signal changed(id: String,reason: String,phase: String)

static func refusal(state,context,offer) -> String:
	# Never block eating, drinking, healing, warming, resting or retreat.
	if offer.kind == "defend":
		if state.fear >= (95.0 if state.has_trait("brave") else (75.0 if state.has_trait("cowardly") else 90.0)): return "refuse_panic"
		if state.health < 15.0 or state.energy < 8.0: return "refuse_exhaustion"
	if offer.activity == "heavy_work" or offer.kind == "work":
		if state.energy < 12.0 or state.health < 20.0: return "refuse_exhaustion"
		if state.satiety < 8.0 or state.hydration < 8.0: return "refuse_needs"
		if state.body_temperature < 34.0: return "refuse_cold"
	return ""

func discretionary_refusal(id: String,action: String) -> String:
	var r: Dictionary = records.get(id,{})
	# Protest only blocks nonessential construction; emergency survival and escape remain available.
	if r.get("phase","") == "crisis" and r.get("reason","") in ["leadership","morale"] and action.begins_with("build:work:"): return "refuse_protest"
	return ""

static func expedition_refusal(state,threat: float) -> String:
	if state.health < 25.0 or state.energy < 15.0: return "refuse_exhaustion"
	if state.satiety < 10.0 or state.hydration < 10.0: return "refuse_needs"
	if state.body_temperature < 34.5: return "refuse_cold"
	var threshold := 90.0 if state.has_trait("brave") else (65.0 if state.has_trait("cowardly") else 80.0)
	if state.fear >= threshold and threat >= 0.25: return "refuse_panic"
	return ""

static func line(reason: String,rough: bool = false) -> String:
	match reason:
		"refuse_exhaustion","rest": return "Я, блядь, еле на ногах стою. Дай передохнуть." if rough else "У меня больше нет сил. Дайте мне немного отдохнуть."
		"refuse_needs","food": return "Сначала надо поесть. Я не могу работать на пустой желудок."
		"water": return "Мне нужна вода. Я уже не могу нормально сосредоточиться."
		"refuse_cold","warmth": return "Я замерзаю. Мне нужно согреться, иначе от меня не будет никакой пользы."
		"refuse_panic": return "Нет. Я туда сейчас не пойду. Мне страшно, и я не смогу нормально действовать."
		"refuse_protest": return "Нет. Строить сейчас не буду. Сначала давайте разберёмся, что происходит в группе."
		"leadership": return "Мы постоянно обсуждаем, что нужно делать, а потом наше мнение ничего не значит. Я больше не хочу так жить."
		"morale": return "Я не вывожу. Мне нужно хотя бы немного времени, чтобы прийти в себя."
	return "Сейчас я не могу этого сделать."

static func pressure(state,trust: float,has_leader: bool) -> String:
	if not state.is_alive(): return ""
	if state.hydration < 25.0: return "water"
	if state.satiety < 25.0: return "food"
	if state.body_temperature < 35.5: return "warmth"
	if state.energy < 20.0: return "rest"
	if has_leader and trust < -25.0: return "leadership"
	if state.morale < 25.0: return "morale"
	return ""

func step(id: String,reason: String,minute: int) -> void:
	if minute % INTERVAL != 0: return
	var old: Dictionary = records.get(id,{"reason":"","minutes":0,"phase":"calm"})
	var phase := str(old["phase"])
	if reason.is_empty():
		if records.has(id):
			records.erase(id)
			if phase != "calm": changed.emit(id,str(old["reason"]),"resolved")
		return
	var minutes := mini(LIMIT,int(old["minutes"])+INTERVAL) if old["reason"] == reason else INTERVAL
	var next := "crisis" if minutes >= CRISIS else ("warning" if minutes >= WARNING else "calm")
	records[id] = {"reason":reason,"minutes":minutes,"phase":next}
	if next != "calm" and (next != phase or reason != old["reason"]): changed.emit(id,reason,next)

func snapshot() -> Dictionary:
	return records.duplicate(true)

func restore(data: Variant,ids: Array) -> bool:
	if not data is Dictionary: return false
	for id in data:
		var r = data[id]
		if id not in ids or not r is Dictionary or r.get("reason") not in ["water","food","warmth","rest","leadership","morale"]: return false
		if typeof(r.get("minutes")) != TYPE_INT or r["minutes"] < INTERVAL or r["minutes"] > LIMIT or r["minutes"] % INTERVAL != 0: return false
		var expected := "crisis" if r["minutes"] >= CRISIS else ("warning" if r["minutes"] >= WARNING else "calm")
		if r.get("phase") != expected: return false
	records = data.duplicate(true)
	return true
