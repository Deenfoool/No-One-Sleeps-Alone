extends RefCounted
## Existing GLB node identifiers from authored manifests. No estimated mesh centers.
const FAMILY := {
	"family_fridge":{"source":"n_2b16e33d23b2","kind":"storage","label":"Холодильник · запасы"},
	"family_armchair":{"source":"n_d5ebfba61a81","kind":"chair","label":"Кресло · отдых"},
	"family_boiler":{"source":"n_91db185704d8","kind":"heater","label":"Котёл · отопление"},
	"family_worktable":{"source":"n_2530f28ae4b7","kind":"workbench","label":"Кухонный стол · изготовление"},
	"family_radio":{"source":"n_2530f28ae4b7","kind":"radio","label":"Переносное радио","prop":"radio","offset":-.24},
	"family_first_aid":{"source":"n_2530f28ae4b7","kind":"medical_cabinet","label":"Аптечка","prop":"medical","offset":.24}
}
const COTTAGE := {
	"cottage_pantry":{"source":"c_328b041531e9","kind":"storage","label":"Полки погреба · запасы"},
	"cottage_armchair":{"source":"c_f6ebc3ab57a3","kind":"chair","label":"Кресло · отдых"},
	"cottage_worktable":{"source":"c_59f5a702c1a7","kind":"workbench","label":"Кухонный стол · изготовление"},
	"cottage_radio":{"source":"c_59f5a702c1a7","kind":"radio","label":"Переносное радио","prop":"radio","offset":-.24},
	"cottage_first_aid":{"source":"c_59f5a702c1a7","kind":"medical_cabinet","label":"Аптечка","prop":"medical","offset":.24}
}

static func entries(house_id: String) -> Dictionary:
	return (COTTAGE if house_id=="village_cottage" else FAMILY).duplicate(true)
