extends RefCounted
## Canonical city content keyed by authored map IDs. Scene adapter is interchangeable.
const MapData = preload("res://scripts/ui/city_map_data.gd")
const Location = preload("res://scripts/world/location_state.gd")
const Rules = preload("res://scripts/core/campaign_rules.gd")
const Encounter = preload("res://scripts/zombies/site_encounter.gd")
const VERSION := 1
const HOME := "79c88138-3021-45bd-8bf1-7fc26af3c260"
const SHOP := "9e1e2480-a65c-434f-afa8-ed72b63ee4a7"
const SHOP_RUNTIME := "preview_shop"
const RISK := {"low":0.18,"medium":0.40,"high":0.70,"unknown":0.55}
# Two logical containers, not two physical rooms. Each will acquire its own authored mesh later.
const CONTENT := {
	"e82c31f9-520f-47ba-861c-e4b4efa58130":[["Торговый прилавок",{"meal":5,"water":6}],["Служебное хранилище",{"fuel":12,"components":3,"metal":2}]],
	"d1f4c1af-7d96-46c7-828b-abd7bc60c6fc":[["Медицинский шкаф",{"medicine":8,"bandage":10}],["Хозяйственный шкаф",{"cloth":6,"water":4}]],
	"b23f4ed5-e1dd-45c9-a2d1-69347bcd5f23":[["Продовольственные стеллажи",{"raw_food":48,"meal":24}],["Склад напитков",{"water":36,"wood":12,"boards":6}]],
	"afb29dc8-5ca4-4126-aa26-6a1701dd53a3":[["Аптечный склад",{"medicine":16,"bandage":20}],["Служебные запасы",{"cloth":12,"water":10,"meal":6}]],
	"76e724d9-a043-4ab4-9935-f424e27c362b":[["Кухонные шкафы",{"raw_food":12,"meal":8,"water":8}],["Хозяйственные запасы",{"wood":16,"boards":8,"cloth":6}]],
	"2a536aa3-1e54-4be7-8dea-18d8506b1b3e":[["Квартирные запасы",{"raw_food":20,"meal":12,"water":12}],["Кладовые",{"cloth":10,"wood":12,"components":4}]],
	"83a50cd9-66a5-42db-b519-b00b280bb5a4":[["Столовая",{"raw_food":18,"water":12,"meal":6}],["Мастерская",{"boards":12,"wood":12,"metal":5}]],
	"a148d73d-101c-40d8-a77f-a100a897b5c1":[["Служебный шкаф",{"bandage":6,"medicine":4,"knife":1}],["Склад имущества",{"ammo":12,"components":6,"insulated_coat":1,"pistol":1}]],
	"b9258627-af76-4ad5-8b07-d0a952000154":[["Кладовая экипировки",{"insulated_coat":2,"backpack":2,"knife":1}],["Технический склад",{"fuel":8,"metal":10,"components":8}]],
	"ef528f1e-5d86-432e-b609-1bad0deb4a09":[["Стеллаж деталей",{"metal":16,"components":12}],["Расходные материалы",{"fuel":10,"cloth":5,"wood":6}]]
}

static func center(id: String) -> Vector2:
	var loc := MapData.find(id)
	if loc.is_empty(): return Vector2.ZERO
	var points: Array = loc["footprint"]
	var result := Vector2.ZERO
	for p in points: result += Vector2(float(p[0]),float(p[1]))
	return result/float(points.size())

static func distance(id: String) -> float:
	var scale := Vector2(float(MapData.DATA["map"]["width"]),float(MapData.DATA["map"]["height"]))
	return ((center(id)-center(HOME))*scale).length()

static func base_minutes(id: String) -> int:
	# Calibrate the existing shop at 15 min. No road network has been authored.
	return clampi(roundi(15.0*distance(id)/maxf(1.0,distance(SHOP))),8,90)

static func travel_estimate(base: int,wind: float,visibility: float) -> int:
	return maxi(1,ceili(float(base)*(1.0+0.5*clampf(wind,0.0,1.0)+0.25*(1.0-clampf(visibility,0.0,1.0)))))

static func names(id: String) -> Array:
	if id == SHOP_RUNTIME: return ["Прилавок","Ящик"]
	var data: Array = CONTENT.get(id,[])
	return [data[0][0],data[1][0]] if data.size() == 2 else ["Контейнер 1","Контейнер 2"]

static func create(id: String,difficulty: String,seed_value: int) -> Location:
	if not CONTENT.has(id): return null
	var data := MapData.find(id)
	if data.is_empty(): return null
	var loc := Location.new()
	loc.id = id
	loc.title = str(data["name"])
	loc.category = str(data["type"])
	loc.discovered = true
	loc.travel_minutes = base_minutes(id)
	loc.risk = float(RISK.get(data["danger"],0.55))
	loc.search_minutes = 5+roundi(loc.risk*10.0)
	loc.site.combat._rng.seed = seed_value
	loc.site.combat.infection_enabled = true
	loc.site.environment.add_room("room",5.0,0.5,0.5)
	var groups: Array = CONTENT[id]
	var container_ids := ["shop_shelf","shop_box"]
	for i in range(2):
		var contents := Rules.site_stock(difficulty,groups[i][1])
		if not loc.supplies.transact({},contents) or not loc.add_container(container_ids[i],"room",container_ids[i],contents): return null
	Encounter.populate(loc,difficulty,seed_value)
	return loc
