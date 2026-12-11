extends RefCounted
## Pure, persistent narrative state. World actions own inventory and movement.
const PROMISE_MINUTES := 1440
const TRAVEL_MINUTES := 120
const END := 43200
static func fresh() -> Dictionary:
	return {"promise":"none","actor":"","due":0,"resolved":0,"trust":0,"destination":"","arrival":0,"reunion":false}

static func can_promise(p: Dictionary,minute: int) -> bool:
	var story: Dictionary = p["story"]
	return p["phase"] == "waiting" and story["promise"] == "none" and minute+5 < int(p["due"])

static func pledge(p: Dictionary,actor: String,minute: int) -> bool:
	if actor.is_empty() or not can_promise(p,minute): return false
	var story: Dictionary = p["story"]
	story["promise"] = "active"
	story["actor"] = actor
	story["due"] = mini(int(p["due"]),mini(END,minute+PROMISE_MINUTES))
	return true

static func resolve(p: Dictionary,kept: bool,minute: int) -> bool:
	var story: Dictionary = p["story"]
	if story["promise"] != "active": return false
	if kept and minute > int(story["due"]): return false
	story["promise"] = "kept" if kept else "broken"
	story["resolved"] = minute
	story["trust"] = clampi(int(story["trust"])+(10 if kept else -15),-100,100)
	return true

static func dialogue(p: Dictionary) -> String:
	var story: Dictionary = p["story"]
	var profession := str(p["profile"].get("profession_name",""))
	match p["phase"]:
		"waiting":
			if story["promise"] == "broken": return "Я думал, вы уже не придёте. Если лекарства всё-таки есть, я приму помощь."
			if story["promise"] == "active": return "Я подожду здесь до обещанного срока. Только не забудьте про меня."
			if "withdrawn" in p["profile"].get("negative_traits",[]): return "Не подходите близко. Мне нужен бинт и лекарство. Больше ничего."
			if "anxious" in p["profile"].get("negative_traits",[]): return "Вы настоящие? Я уже не понимаю, сколько времени здесь сижу. Помогите с раной, пожалуйста."
			return "Мне нужны лекарство и бинт. До всего этого я работал по профессии: "+profession+". Может, ещё пригожусь."
		"helped":
			if story["promise"] == "kept": return "Вы вернулись, как обещали. Спасибо. Теперь я хотя бы могу идти. Где мне безопаснее остаться?"
			return "Спасибо, мне полегче. Я могу пойти с вами или попробовать добраться до другого убежища."
		"settled":
			if story["reunion"]: return "Здесь пока держимся. Я помню, что вы для меня сделали."
			return "Это вы! Я добрался сюда. Рассказал бы местным, кому обязан тем, что ещё жив."
	return ""

static func valid(data: Variant,minute: int,ids: Array,factions: Dictionary) -> bool:
	if not data is Dictionary: return false
	if data.get("promise") not in ["none","active","kept","broken"] or not data.get("actor") is String or not data.get("destination") is String or not data.get("reunion") is bool: return false
	for k in ["due","resolved","trust","arrival"]:
		if typeof(data.get(k)) != TYPE_INT: return false
	if data["trust"] < -100 or data["trust"] > 100 or data["due"] < 0 or data["due"] > END or data["resolved"] < 0 or data["resolved"] > minute: return false
	if data["promise"] == "none":
		if data["actor"] != "" or data["due"] != 0 or data["resolved"] != 0: return false
	else:
		if data["actor"] not in ids or data["due"] <= 0 or data["due"] > minute+PROMISE_MINUTES: return false
		if data["promise"] == "active" and (data["due"] < minute or data["resolved"] != 0): return false
		if data["promise"] == "kept" and data["resolved"] > data["due"]: return false
	if data["destination"].is_empty(): return data["arrival"] == 0 and not data["reunion"]
	return factions.has(data["destination"]) and data["arrival"] > 0 and data["arrival"] <= minute+TRAVEL_MINUTES
