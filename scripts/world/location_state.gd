extends RefCounted
## Abstract map location, finite supplies. Scene does not need to exist for a trip.
const Stock = preload("res://scripts/inventory/stockpile.gd")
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

func public_info() -> Dictionary:
	return {"id":id,"title":title,"category":category,"discovered":discovered,"explored":explored,
		"reachable":reachable,"travel_minutes":travel_minutes,"risk":risk if explored else null}

func snapshot() -> Dictionary:
	var data := public_info()
	data["risk"] = risk
	data["search_minutes"] = search_minutes
	data["supplies"] = supplies.snapshot()
	return data
