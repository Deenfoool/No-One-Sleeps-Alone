extends RefCounted
## Fixed authored-room sockets, separate model center and worker approach.
## Coordinates are meters in the imported house scene. Keep main corridors clear.
const FAMILY := {
	"build_a":{"label":"Гостиная","position":Vector3(-8.1,.02,-1.45),"approach":Vector3(-8.1,.02,.30),"allowed":["bed","heater","workbench","lamp"]},
	"build_b":{"label":"Кухня","position":Vector3(1.0,.02,-1.45),"approach":Vector3(1.0,.02,.30),"allowed":["heater","workbench","lamp"]},
	"build_c":{"label":"Гараж","position":Vector3(17.5,.02,-1.65),"approach":Vector3(17.5,.02,.10),"allowed":["workbench","lamp"]},
	"build_d":{"label":"Спальня · 2 этаж","position":Vector3(-1.0,3.32,-1.45),"approach":Vector3(-1.0,3.32,.30),"allowed":["bed","lamp"]},
	"build_e":{"label":"Двор · оборудование","position":Vector3(-20.0,.02,-1.45),"approach":Vector3(-20.0,.02,.30),"allowed":["generator"]}
}
const COTTAGE := {
	"build_a":{"label":"Прихожая","position":Vector3(-8.8,.60,-.70),"approach":Vector3(-8.8,.60,.50),"allowed":["workbench","lamp"]},
	"build_b":{"label":"Чердак · слева","position":Vector3(-2.45,3.435,-.75),"approach":Vector3(-2.45,3.435,.50),"allowed":["workbench","lamp"]},
	"build_c":{"label":"Чердак · справа","position":Vector3(1.65,3.435,-.80),"approach":Vector3(1.65,3.435,.50),"allowed":["bed","lamp"]}
}

static func for_house(id: String) -> Dictionary:
	return (COTTAGE if id=="village_cottage" else FAMILY).duplicate(true)
