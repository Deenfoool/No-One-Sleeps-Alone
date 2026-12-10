extends RefCounted
## Example map templates, not a fixed map or canonical stock balance.
const Location = preload("res://scripts/world/location_state.gd")
const TEMPLATES := {
	"house":{"title":"Заброшенный дом","travel":35,"search":25,"risk":0.18,"loot":{"raw_food":5,"cloth":4,"wood":3}},
	"shop":{"title":"Магазин","travel":55,"search":40,"risk":0.38,"loot":{"raw_food":12,"meal":3,"water":6}},
	"clinic":{"title":"Медпункт","travel":75,"search":45,"risk":0.45,"loot":{"medicine":5,"bandage":6,"cloth":3}},
	"garage":{"title":"Гаражи","travel":50,"search":35,"risk":0.30,"loot":{"metal":8,"components":4,"fuel":3}},
	"checkpoint":{"title":"Оставленный пост","travel":100,"search":45,"risk":0.60,"loot":{"ammo":6,"boards":4,"fuel":2}},
	"forest":{"title":"Лесной участок","travel":30,"search":40,"risk":0.12,"loot":{"wood":12}}
}

static func create(id: String, kind: String, seed_value: int) -> Location:
	if id.is_empty() or not TEMPLATES.has(kind): return null
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var data: Dictionary = TEMPLATES[kind]
	var location := Location.new()
	location.id = id
	location.site.combat = location.site.combat.get_script().new(seed_value+1)
	location.title = data["title"]
	location.category = kind
	location.travel_minutes = int(data["travel"])
	location.search_minutes = int(data["search"])
	location.risk = clampf(float(data["risk"])+rng.randf_range(-0.08,0.08),0.0,1.0)
	var loot: Dictionary = data["loot"]
	var keys: Array = loot.keys()
	keys.sort()
	for key in keys:
		var count: int = maxi(1,roundi(float(loot[key])*rng.randf_range(0.65,1.25)))
		location.supplies.add(key,count)
	return location
