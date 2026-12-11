extends RefCounted
## Rules for real interactions, not arbitrary daily friendship rolls.
const Social = preload("res://scripts/characters/relationships/social_simulation.gd")
const COOLDOWN := {"comfort":180,"shared_food":360,"shared_work":240,"insult":360,"talk":360,"apology":1}
var last: Dictionary = {}
var deaths: Dictionary = {}
var serial: int = 0

func key(kind: String,a: String,b: String) -> String:
	if kind == "shared_work" and a > b: return kind+"|"+b+"|"+a
	return kind+"|"+a+"|"+b

func ready(kind: String,a: String,b: String,minute: int) -> bool:
	return a != b and COOLDOWN.has(kind) and minute-int(last.get(key(kind,a,b),-100000)) >= int(COOLDOWN[kind])

func record(social: Social,kind: String,a: String,b: String) -> bool:
	if not ready(kind,a,b,social.current_minute): return false
	if kind == "apology" and not apology_due(social,a,b): return false
	var actor = social._states.get(a)
	var target = social._states.get(b)
	if actor == null or target == null or not actor.is_alive() or not target.is_alive(): return false
	var next := serial+1
	var witnesses: Array[String] = [a,b]
	if social.notify("group:%d" % next,kind,a,b,witnesses,social.current_minute) == 0: return false
	serial = next
	last[key(kind,a,b)] = social.current_minute
	return true

func apology_due(social: Social,a: String,b: String) -> bool:
	var latest := -1
	for event in social.memories(b):
		if event["kind"] == "insult" and event["actor_id"] == a and event["target_id"] == b:
			latest = maxi(latest,int(event["occurred_minute"]))
	return latest >= 0 and latest > int(last.get(key("apology",a,b),-1))

func death(social: Social,id: String,witnesses: Array[String]) -> void:
	if not deaths.has(id): deaths[id] = social.current_minute
	social.notify("group:death:"+id,"death","",id,witnesses,int(deaths[id]))

func share_news(social: Social,people: Array[String]) -> void:
	for id in deaths:
		var known := false
		for person in people:
			if social.knows_death(person,id): known = true
		if known: death(social,id,people)

func snapshot() -> Dictionary:
	return {"last":last.duplicate(),"deaths":deaths.duplicate(),"serial":serial}

func restore(data: Variant,minute: int,ids: Array) -> bool:
	if not data is Dictionary or not data.get("last") is Dictionary or not data.get("deaths") is Dictionary or typeof(data.get("serial")) != TYPE_INT or data["serial"] < 0: return false
	for k in data["last"]:
		if not k is String: return false
		var parts: PackedStringArray = k.split("|")
		if parts.size() != 3 or not COOLDOWN.has(parts[0]) or parts[1] not in ids or parts[2] not in ids or parts[1] == parts[2]: return false
		if typeof(data["last"][k]) != TYPE_INT or data["last"][k] < 0 or data["last"][k] > minute: return false
	for id in data["deaths"]:
		if id not in ids or typeof(data["deaths"][id]) != TYPE_INT or data["deaths"][id] < 0 or data["deaths"][id] > minute: return false
	last = data["last"].duplicate()
	deaths = data["deaths"].duplicate()
	serial = data["serial"]
	return true
