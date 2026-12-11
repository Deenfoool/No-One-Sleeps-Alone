extends RefCounted
## Stable identifiers; amounts are integer gameplay units, not kilograms.
const ITEMS := {
	"raw_food":"Сырые продукты",
	"meal":"Готовая еда",
	"water":"Чистая вода",
	"dirty_water":"Неочищенная вода",
	"wood":"Древесина",
	"metal":"Металл",
	"cloth":"Ткань",
	"components":"Компоненты",
	"medicine":"Медикаменты",
	"bandage":"Бинт",
	"fuel":"Топливо",
	"boards":"Доски",
	"ammo":"Боезапас",
	"backpack":"Рюкзак","winter_coat":"Зимняя куртка","insulated_coat":"Утеплённая куртка","knife":"Нож","knife_worn":"Изношенный нож","knife_broken":"Сломанный нож","pistol":"Пистолет","pistol_worn":"Изношенный пистолет","pistol_broken":"Неисправный пистолет"
}

static func valid(id: String) -> bool:
	return ITEMS.has(id)

# Integer grams per gameplay unit, tuning values rather than physical measurements.
const WEIGHTS := {"raw_food":400,"meal":450,"water":1000,"dirty_water":1000,"wood":1200,"metal":800,"cloth":250,"components":300,"medicine":150,"bandage":80,"fuel":900,"boards":1500,"ammo":40,"backpack":700,"winter_coat":1500,"insulated_coat":1900,"knife":250,"knife_worn":250,"knife_broken":250,"pistol":950,"pistol_worn":950,"pistol_broken":950}
const EQUIPMENT := {"backpack":{"slot":"back","capacity":8000},"winter_coat":{"slot":"body","insulation":0.5},"insulated_coat":{"slot":"body","insulation":0.8},"knife":{"slot":"hand","weapon":"melee"},"knife_worn":{"slot":"hand","weapon":"melee"},"knife_broken":{"slot":"hand","weapon":"unarmed"},"pistol":{"slot":"hand","weapon":"ranged"},"pistol_worn":{"slot":"hand","weapon":"ranged"},"pistol_broken":{"slot":"hand","weapon":"unarmed"}}

static func weight(items: Dictionary) -> int:
	var total := 0
	for id in items: total += int(WEIGHTS.get(id,0))*int(items[id])
	return total

# Condition tiers are stable item IDs, so storing or transferring cannot repair a weapon.
const WEAR_NEXT := {"knife":"knife_worn","knife_worn":"knife_broken","pistol":"pistol_worn","pistol_worn":"pistol_broken"}
