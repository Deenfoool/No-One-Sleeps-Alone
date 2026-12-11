extends RefCounted
## Provisional quantities/durations. Station and skill tags consumed by the world adapter.
const RECIPES := {
	"melt_snow":{"station":"stove","cost":{"wood":1},"output":{"dirty_water":3},"minutes":25,"skill":"cooking","power":false},
	"boil_water":{"station":"stove","cost":{"dirty_water":3,"wood":1},"output":{"water":3},"minutes":20,"skill":"cooking","power":false},
	"cook_meals":{"station":"stove","cost":{"raw_food":2,"water":1},"output":{"meal":3},"minutes":25,"skill":"cooking","power":false},
	"split_firewood":{"station":"workbench","cost":{"boards":3},"output":{"wood":1},"minutes":12,"skill":"construction","power":false},
	"saw_boards":{"station":"workbench","cost":{"wood":2},"output":{"boards":3},"minutes":20,"skill":"construction","power":false},
	"make_bandage":{"station":"workbench","cost":{"cloth":2},"output":{"bandage":1},"minutes":10,"skill":"medicine","power":false},
	"salvage_components":{"station":"workbench","cost":{"metal":2},"output":{"components":1},"minutes":30,"skill":"mechanics","power":false}
}

static func entry(id: String) -> Dictionary:
	var result: Dictionary = RECIPES.get(id,{})
	return result.duplicate(true)
