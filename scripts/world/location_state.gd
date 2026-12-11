extends RefCounted
## Map location with a persistent playable scene state.
const Stock = preload("res://scripts/inventory/stockpile.gd")
const Site = preload("res://scripts/world/site_state.gd")
var scene_path: String = ""
var site := Site.new()
var id: String = ""
var title: String = ""
var category: String = "house"
var discovered: bool = false
var explored: bool = false
var reachable: bool = true
var travel_minutes: int = 45
var search_minutes: int = 30
var risk: float = 0.2
var supplies := Stock.new()

func valid() -> bool:
	return not id.is_empty() and not title.is_empty() and travel_minutes > 0 and search_minutes > 0 and is_finite(risk) and risk >= 0.0 and risk <= 1.0

func add_container(id: String,room: String,point: String,contents: Dictionary) -> bool:
	return site.add_container(id,room,point,contents,supplies)

func public_info() -> Dictionary:
	var searched := 0
	var known := {}
	for container in site.container_ids():
		var info := site.container_info(container)
		if not info["searched"]: continue
		searched += 1
		for item in info["contents"]: known[item] = int(known.get(item,0))+int(info["contents"][item])
	var threats := 0
	for enemy in site.combat._infected.values():
		if enemy.is_alive(): threats += 1
	return {"observed_threats":threats if explored else null,"searched":searched,"containers":site.container_ids().size(),"known_stock":known,"id":id,"title":title,"category":category,"discovered":discovered,"explored":explored,
		"reachable":reachable,"travel_minutes":travel_minutes,"risk":risk if explored else null}

func snapshot() -> Dictionary:
	var data := public_info()
	data["risk"] = risk
	data["search_minutes"] = search_minutes
	data["supplies"] = supplies.snapshot()
	data["scene_path"] = scene_path
	data["site"] = site.snapshot()
	return data
