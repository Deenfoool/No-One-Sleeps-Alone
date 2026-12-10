extends RefCounted
## Stable identifiers; amounts are integer gameplay units, not kilograms.
const ITEMS := {
	"raw_food":"Сырые продукты",
	"meal":"Готовая еда",
	"water":"Вода",
	"wood":"Древесина",
	"metal":"Металл",
	"cloth":"Ткань",
	"components":"Компоненты",
	"medicine":"Медикаменты",
	"bandage":"Бинт",
	"fuel":"Топливо",
	"boards":"Доски",
	"ammo":"Боезапас"
}

static func valid(id: String) -> bool:
	return ITEMS.has(id)
