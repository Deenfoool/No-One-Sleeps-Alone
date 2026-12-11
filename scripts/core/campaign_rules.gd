extends RefCounted
## Pure campaign policy, selected once. Legacy campaigns use normal difficulty.
const DEFAULT := "normal"
const ORDER := ["easy","normal","hard","extreme"]
const DURATION_MINUTES := 30*1440
const BASE_STOCK := {"meal":12,"raw_food":10,"water":10,"wood":12,"metal":4,"cloth":4,"components":3,"medicine":4,"bandage":4,"boards":4,"fuel":3,"ammo":0}
const PRESETS := {
	"easy":{"title":"Выжившие","description":"Больше стартовых припасов и добычи. Менее суровый мороз.","stock":1.5,"loot":1.3,"cold":3.0},
	"normal":{"title":"На грани","description":"Обычные запасы и зимняя погода.","stock":1.0,"loot":1.0,"cold":0.0},
	"hard":{"title":"Без надежды","description":"Меньше припасов и добычи, более сильный мороз.","stock":0.65,"loot":0.75,"cold":-3.0},
	"extreme":{"title":"Последняя ночь","description":"Крайний дефицит ресурсов и суровый мороз.","stock":0.4,"loot":0.5,"cold":-6.0}
}

static func valid_id(id: Variant) -> bool:
	return id is String and PRESETS.has(id)

static func preset(id: String) -> Dictionary:
	return PRESETS.get(id,PRESETS[DEFAULT]).duplicate(true)

static func scaled_stock(source: Dictionary,factor: float) -> Dictionary:
	var result := {}
	for item in source:
		var count := int(source[item])
		if count > 0: result[item] = maxi(1,roundi(count*factor))
	return result

static func starting_stock(id: String) -> Dictionary:
	return scaled_stock(BASE_STOCK,float(preset(id)["stock"]))

static func site_stock(id: String,source: Dictionary) -> Dictionary:
	return scaled_stock(source,float(preset(id)["loot"]))

static func remaining_minutes(elapsed: int) -> int:
	return maxi(0,DURATION_MINUTES-maxi(0,elapsed))

static func remaining_days(elapsed: int) -> int:
	return ceili(float(remaining_minutes(elapsed))/1440.0)

# Legacy checkpoints lack an identity; derive a stable one from seed and roster.
static func valid_campaign_id(id: Variant) -> bool:
	if not id is String or id.length() != 64: return false
	for ch in id:
		if not "0123456789abcdef".contains(ch): return false
	return true

static func campaign_identity(data: Dictionary) -> String:
	if valid_campaign_id(data.get("campaign_id")): return str(data["campaign_id"])
	var parts: Array[String] = [str(data.get("seed",0)),str(data.get("house",""))]
	var profiles: Array = data.get("profiles",[])
	for i in range(mini(4,profiles.size())):
		parts.append(str(profiles[i].get("id","")))
	return "|".join(parts).sha256_text()
