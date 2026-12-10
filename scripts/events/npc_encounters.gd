extends RefCounted
## A contact must be supplied by the actual scene. No scheduled NPC spawning.
var contacts: Dictionary = {}
func discover(id: String,location: String,minute: int,stock: Dictionary) -> bool:
	if id.is_empty() or location.is_empty() or contacts.has(id) or minute < 0: return false
	for item in stock:
		if typeof(stock[item]) != TYPE_INT or stock[item] <= 0: return false
	contacts[id] = {"id":id,"location":location,"minute":minute,"stock":stock.duplicate(),"trust":0,"status":"contact"}
	return true

func trade(id: String,trip: String,actor: String,trips) -> bool:
	var c: Dictionary = contacts.get(id,{})
	if c.is_empty() or c["status"] != "contact" or trips.phase_of(actor) != "on_site" or trips.trip_of(actor) != trip: return false
	var t: Dictionary = trips._trips[trip]
	if t["location"] != c["location"] or actor not in trips.living_members(trip): return false
	var meal: int = int(t["cargo"].get("meal",0))
	if meal < 2 or int(c["stock"].get("medicine",0)) < 1: return false
	if meal == 2: t["cargo"].erase("meal")
	else: t["cargo"]["meal"] = meal-2
	t["cargo"]["medicine"] = int(t["cargo"].get("medicine",0))+1
	c["stock"]["medicine"] -= 1
	c["stock"]["meal"] = int(c["stock"].get("meal",0))+2
	c["trust"] += 5
	c["status"] = "traded"
	return true

func decline(id: String) -> bool:
	if not contacts.has(id) or contacts[id]["status"] != "contact": return false
	contacts[id]["status"] = "declined"
	return true
