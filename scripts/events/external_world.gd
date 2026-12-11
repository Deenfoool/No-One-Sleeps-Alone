extends RefCounted
## Persistent agents and world-driven opportunities. No population spawned by the director.
const Story = preload("res://scripts/events/refugee_story.gd")
const Generator = preload("res://scripts/characters/survivor_generator.gd")
const Portraits = preload("res://scripts/characters/portrait_catalog.gd")
const Stock = preload("res://scripts/inventory/stockpile.gd")
const Items = preload("res://scripts/inventory/item_catalog.gd")
const Factions = preload("res://scripts/events/faction_runtime.gd")
const FactionCatalog = preload("res://scripts/events/faction_catalog.gd")
const MAX_ROSTER := 6
const INTERVAL := 360
const REFUGEE_LOCATIONS := ["d1f4c1af-7d96-46c7-828b-abd7bc60c6fc","76e724d9-a043-4ab4-9935-f424e27c362b","2a536aa3-1e54-4be7-8dea-18d8506b1b3e","afb29dc8-5ca4-4126-aa26-6a1701dd53a3"]
const AID_COST := {"medicine":1,"bandage":1}
var people: Dictionary = {}
var settlements: Dictionary = {}
var current_minute: int = 0
var visitor: Dictionary = {}
var visit_serial: int = 0
var last_visit: Dictionary = {}
signal news(message: String)
signal promise_resolved(person: String,actor: String,performer: String,kept: bool,minute: int)

func setup(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 73821
	var places: Array = REFUGEE_LOCATIONS.duplicate()
	var gen := Generator.new(seed_value ^ 43197)
	for i in range(2):
		var id := "refugee_%d" % (i+1)
		var profile := gen.roll()
		profile.id = id
		profile.appearance["portrait_id"] = Portraits.choose(profile.sex,profile.age,id)
		var location: String = places.pop_at(rng.randi_range(0,places.size()-1))
		people[id] = {"profile":profile.to_dict(),"location":location,"known":false,"phase":"waiting","health":rng.randi_range(40,58),"due":rng.randi_range(8,15)*1440,"trip":"","helper":"","story":Story.fresh()}
	for id in FactionCatalog.ENTRIES:
		settlements[id] = {"stability":75,"last_aid":-1440,"last_support":-1440,"job":{}}

func discover(location: String) -> void:
	for id in people:
		var p: Dictionary = people[id]
		if p["location"] != location or p["known"] or p["phase"] != "waiting": continue
		p["known"] = true
		news.emit("В укрытии замечен человек: "+str(p["profile"]["first_name"])+". Нужна помощь.")

func pending_recruits() -> int:
	var count := 0
	for p in people.values():
		if p["phase"] == "escorting": count += 1
	return count

func available(id: String,verb: String,pack,roster_size: int) -> bool:
	if not people.has(id) or pack == null: return false
	var p: Dictionary = people[id]
	if not p["known"] or p["phase"] not in ["waiting","helped","settled"] or (p["phase"] != "settled" and current_minute >= int(p["due"])): return false
	match verb:
		"aid": return p["phase"] == "waiting" and pack.stock.can_apply(AID_COST)
		"promise": return Story.can_promise(p,current_minute)
		"invite": return p["phase"] in ["helped","settled"] and int(p["story"]["trust"]) >= 0 and roster_size+pending_recruits() < MAX_ROSTER
		"refuse": return p["phase"] in ["waiting","helped"]
	return false

func decide(id: String,verb: String,actor: String,trip: String,pack,roster_size: int) -> bool:
	if actor.is_empty() or trip.is_empty() or not available(id,verb,pack,roster_size): return false
	var p: Dictionary = people[id]
	match verb:
		"promise":
			if not Story.pledge(p,actor,current_minute): return false
		"aid":
			if not pack.stock.transact(AID_COST): return false
			_resolve_promise(id,true,actor)
			p["story"]["trust"] = clampi(int(p["story"]["trust"])+20,-100,100)
			pack.revision += 1
			p["phase"] = "helped"
			p["health"] = mini(100,int(p["health"])+20)
			p["helper"] = actor
			p["due"] = mini(30*1440,maxi(int(p["due"]),current_minute+1440))
		"invite":
			p["phase"] = "escorting"
			p["trip"] = trip
		"refuse":
			_resolve_promise(id,false,actor)
			p["phase"] = "departed"
	news.emit(str(p["profile"]["first_name"])+": "+str({"promise":"группа пообещала вернуться с медикаментом и бинтом","aid":"рана обработана","invite":"согласие идти с группой","refuse":"выживший ушёл искать другое убежище"}[verb]))
	return true

func _resolve_promise(id: String,kept: bool,performer: String = "") -> void:
	var p: Dictionary = people[id]
	if not Story.resolve(p,kept,current_minute): return
	news.emit(str(p["profile"]["first_name"])+(": обещание выполнено." if kept else ": обещание не выполнено."))
	var actor := str(p["story"]["actor"])
	promise_resolved.emit(id,actor,actor if performer.is_empty() else performer,kept,current_minute)

func can_relocate(id: String,faction: String,factions: Factions,trips) -> bool:
	if not people.has(id) or not factions.records.has(faction): return false
	var p: Dictionary = people[id]
	var r: Dictionary = factions.records[faction]
	return p["phase"] == "helped" and p["known"] and p["story"]["destination"].is_empty() and current_minute < int(p["due"]) and current_minute+Story.TRAVEL_MINUTES <= Story.END and r["known"] and int(r["trust"]) >= 10 and int(settlements[faction]["stability"]) >= 35 and _safe_site(trips,FactionCatalog.ENTRIES[faction]["location"],false)

func relocate(id: String,faction: String,factions: Factions,trips) -> bool:
	if not can_relocate(id,faction,factions,trips): return false
	var p: Dictionary = people[id]
	p["phase"] = "relocating"
	p["story"]["destination"] = faction
	p["story"]["arrival"] = current_minute+Story.TRAVEL_MINUTES
	news.emit(str(p["profile"]["first_name"])+" отправился в другое убежище.")
	return true

func can_reunite(id: String) -> bool:
	return people.has(id) and people[id]["phase"] == "settled" and not people[id]["story"]["reunion"]

func reunite(id: String,factions: Factions) -> bool:
	if not can_reunite(id): return false
	var p: Dictionary = people[id]
	p["story"]["reunion"] = true
	var faction := str(p["story"]["destination"])
	factions.trust_change(factions.records[faction],5)
	news.emit(str(p["profile"]["first_name"])+" узнал спасителей. Рассказал о вашей помощи своим новым товарищам.")
	return true

func returning(trip_id: String) -> Array[String]:
	var result: Array[String] = []
	for id in people:
		if people[id]["phase"] == "escorting" and people[id]["trip"] == trip_id: result.append(id)
	return result

func joined(id: String) -> void:
	people[id]["phase"] = "joined"
	news.emit(str(people[id]["profile"]["first_name"])+" присоединился к группе.")

func _safe_site(trips,location_id: String,exclude_player: bool = true) -> bool:
	if exclude_player and trips._location_locks.has(location_id): return false
	var loc = trips.location(location_id)
	if loc == null or not loc.reachable: return false
	for enemy in loc.site.combat._infected.values():
		if enemy.is_alive(): return false
	return true

func _source(trips,location_id: String,item: String) -> Variant:
	if not _safe_site(trips,location_id): return null
	var loc = trips.location(location_id)
	for id in loc.site.container_ids():
		var stock: Stock = loc.site._containers[id]["stock"]
		if stock.amount(item) > 0: return stock
	return null

func _need(r: Dictionary) -> String:
	for item in ["water","meal"]:
		if int(r["stock"].get(item,0)) < 2: return item
	return ""

func support_item(factions: Factions,id: String,verb: String) -> String:
	if not settlements.has(id) or not factions.records.has(id): return ""
	var r: Dictionary = factions.records[id]
	var e: Dictionary = settlements[id]
	if not r["known"] or int(r["trust"]) <= FactionCatalog.HOSTILE_TRUST: return ""
	if verb == "aid" or verb.begins_with("aid_"):
		if current_minute-int(e["last_aid"]) < 720: return ""
		var needed := _need(r)
		return needed if verb == "aid" or verb == "aid_"+needed else ""
	if verb.begins_with("support_") and r["pact"] and current_minute-int(e["last_support"]) >= 1440:
		var item := verb.trim_prefix("support_")
		if item in ["meal","water"] and int(r["stock"].get(item,0)) >= 4: return item
	return ""

func can_support(factions: Factions,id: String,verb: String,pack,reserved: int) -> bool:
	var item := support_item(factions,id,verb)
	if item.is_empty() or pack == null: return false
	var cost: Dictionary = {item:2} if verb.begins_with("aid") else {}
	var output: Dictionary = {} if verb.begins_with("aid") else {item:2}
	return factions._exchange_possible(factions.records[id],pack,cost,output,reserved)

func support(factions: Factions,id: String,verb: String,pack,reserved: int) -> bool:
	if not can_support(factions,id,verb,pack,reserved): return false
	var item := support_item(factions,id,verb)
	var r: Dictionary = factions.records[id]
	var cost: Dictionary = {item:2} if verb.begins_with("aid") else {}
	var output: Dictionary = {} if verb.begins_with("aid") else {item:2}
	if not factions._exchange(r,pack,cost,output,reserved): return false
	if verb.begins_with("aid"):
		settlements[id]["last_aid"] = current_minute
		factions.trust_change(r,8)
	else: settlements[id]["last_support"] = current_minute
	news.emit(str(FactionCatalog.ENTRIES[id]["name"])+(": помощь принята." if verb.begins_with("aid") else ": союзники поделились запасами."))
	return true

func step(minute: int,factions: Factions,trips) -> void:
	if minute <= current_minute: return
	current_minute = minute
	for id in people:
		var p: Dictionary = people[id]
		if p["story"]["promise"] == "active" and minute > int(p["story"]["due"]): _resolve_promise(id,false)
		if p["phase"] == "relocating" and minute >= int(p["story"]["arrival"]):
			var faction := str(p["story"]["destination"])
			var destination: String = FactionCatalog.ENTRIES[faction]["location"]
			if _safe_site(trips,destination,false) and int(settlements[faction]["stability"]) >= 35 and int(factions.records[faction]["trust"]) >= 10:
				p["location"] = destination
				p["phase"] = "settled"
				news.emit(str(p["profile"]["first_name"])+" добрался до "+str(FactionCatalog.ENTRIES[faction]["name"])+".")
			else:
				p["phase"] = "departed"
				news.emit("Не удалось подтвердить прибытие "+str(p["profile"]["first_name"])+".")
		elif p["phase"] in ["waiting","helped"] and minute >= int(p["due"]):
			_resolve_promise(id,false)
			p["phase"] = "departed"
			if p["known"]: news.emit(str(p["profile"]["first_name"])+" больше не ждёт в прежнем укрытии.")
		elif p["phase"] == "escorting":
			var trip: Dictionary = trips.trip(p["trip"])
			if trip.get("phase","") == "lost":
				p["phase"] = "lost"
				news.emit("Сопровождаемый выживший пропал вместе с группой.")
	for id in settlements:
		var e: Dictionary = settlements[id]
		var r: Dictionary = factions.records[id]
		var job: Dictionary = e["job"]
		if not job.is_empty() and minute >= int(job["due"]):
			var source = _source(trips,str(job["location"]),str(job["item"]))
			var npc := factions._stock(r["stock"])
			if source != null and npc != null:
				var item := str(job["item"])
				var qty := mini(2,source.amount(item))
				if qty > 0 and npc.can_apply({}, {item:qty}) and source.take(item,qty):
					npc.add(item,qty)
					r["stock"] = npc.snapshot()
					if r["known"]: news.emit(str(FactionCatalog.ENTRIES[id]["name"])+": разведчики принесли припасы.")
			e["job"] = {}
		if minute % 720 == 0:
			var npc := factions._stock(r["stock"])
			if npc == null: continue
			var missing := 0
			for item in ["meal","water"]:
				if not npc.take(item,1): missing += 1
			r["stock"] = npc.snapshot()
			var before := int(e["stability"])
			e["stability"] = clampi(before+(3 if missing == 0 else -6*missing),0,100)
			if r["known"] and before >= 35 and int(e["stability"]) < 35: news.emit(str(FactionCatalog.ENTRIES[id]["name"])+": нехватка продовольствия угрожает поселению.")
		if minute % INTERVAL != 0 or not e["job"].is_empty() or int(e["stability"]) <= 0: continue
		var item := _need(r)
		if item.is_empty(): continue
		# Search finite, cleared locations. The source is revalidated at arrival.
		for location in trips.location_ids():
			if _source(trips,location,item) == null: continue
			e["job"] = {"location":location,"item":item,"due":minute+120}
			break

func step_visitors(factions: Factions,trips,residents: bool,wind: float,daylight: float,unsafe: bool) -> void:
	# A faction sends one actual, persistent emissary record, never a new random stranger.
	if not visitor.is_empty():
		var id := str(visitor["faction"])
		var verb := "aid_"+str(visitor["item"])
		match visitor["phase"]:
			"outbound":
				if current_minute >= int(visitor["due"]):
					if support_item(factions,id,verb).is_empty():
						_leave_visit()
					else:
						visitor["phase"] = "waiting"
						visitor["due"] = current_minute+120
						_announce_visit(residents,unsafe)
			"waiting":
				if current_minute >= int(visitor["due"]) or support_item(factions,id,verb).is_empty():
					if visitor["announced"]: news.emit("Посланник ушёл обратно.")
					_leave_visit()
				else: _announce_visit(residents,unsafe)
			"returning":
				if current_minute >= int(visitor["due"]):
					var cargo: Dictionary = visitor.get("cargo",{})
					var r: Dictionary = factions.records[id]
					var npc := factions._stock(r["stock"])
					if npc == null or not npc.transact({},cargo):
						visitor["due"] = current_minute+1
					else:
						r["stock"] = npc.snapshot()
						if not cargo.is_empty(): news.emit(str(FactionCatalog.ENTRIES[id]["name"])+": посланник доставил помощь.")
						visitor = {}
		return
	if current_minute % INTERVAL != 0 or daylight < 0.3 or wind > 0.7 or unsafe: return
	var ids: Array = settlements.keys()
	ids.sort()
	for id in ids:
		var r: Dictionary = factions.records[id]
		if not r["known"] or int(r["trust"]) < FactionCatalog.TRADE_TRUST or int(settlements[id]["stability"]) <= 0 or current_minute-int(last_visit.get(id,-100000)) < 2880: continue
		var item := support_item(factions,id,"aid")
		if item.is_empty(): continue
		var loc = trips.location(FactionCatalog.ENTRIES[id]["location"])
		if loc == null or not _safe_site(trips,loc.id): continue
		var travel := maxi(15,ceili(float(loc.travel_minutes)*(1.0+0.5*wind)))
		visit_serial += 1
		last_visit[id] = current_minute
		visitor = {"id":"visit_%d" % visit_serial,"faction":id,"item":item,"phase":"outbound","due":current_minute+travel,"travel":travel,"announced":false,"cargo":{}}
		break

func _announce_visit(residents: bool,unsafe: bool) -> void:
	if not residents or unsafe or visitor.get("announced",false): return
	visitor["announced"] = true
	var id := str(visitor["faction"])
	news.emit(str(FactionCatalog.ENTRIES[id]["name"])+": посланник ждёт у выхода. Просит "+str(Items.ITEMS[visitor["item"]])+" × 2.")

func _leave_visit() -> void:
	visitor["phase"] = "returning"
	visitor["due"] = current_minute+int(visitor["travel"])

func visit_available(factions: Factions,verb: String,pack) -> bool:
	if visitor.is_empty() or visitor["phase"] != "waiting" or not visitor["announced"] or current_minute >= int(visitor["due"]): return false
	if verb == "refuse": return true
	return verb == "aid" and can_support(factions,visitor["faction"],"aid_"+str(visitor["item"]),pack,0)

func visit_decide(factions: Factions,id: String,verb: String,pack) -> bool:
	if visitor.get("id","") != id or not visit_available(factions,verb,pack): return false
	if verb == "aid":
		var item := str(visitor["item"])
		var faction := str(visitor["faction"])
		if not pack.stock.transact({item:2}): return false
		pack.revision += 1
		visitor["cargo"] = {item:2}
		settlements[faction]["last_aid"] = current_minute
		factions.trust_change(factions.records[faction],8)
	news.emit("Посланник возвращается в своё убежище.")
	_leave_visit()
	return true

func public_visit() -> Dictionary:
	if visitor.is_empty() or visitor["phase"] != "waiting" or not visitor["announced"]: return {}
	var r := visitor.duplicate(true)
	r["name"] = FactionCatalog.ENTRIES[r["faction"]]["name"]
	r["remaining"] = maxi(0,int(r["due"])-current_minute)
	return r

func dialogue(id: String) -> String:
	return Story.dialogue(people[id]) if people.has(id) else ""

func public_people() -> Array:
	var result := []
	for id in people:
		var p: Dictionary = people[id]
		if not p["known"]: continue
		result.append({"id":id,"name":p["profile"]["first_name"],"profession":p["profile"]["profession_name"],"location":p["location"],"phase":p["phase"],"health":p["health"],"remaining":maxi(0,int(p["due"])-current_minute),"story":p["story"].duplicate(true)})
	return result

func snapshot() -> Dictionary:
	return {"minute":current_minute,"people":people.duplicate(true),"settlements":settlements.duplicate(true),"visitor":visitor.duplicate(true),"visit_serial":visit_serial,"last_visit":last_visit.duplicate()}

func restore(data: Variant,minute: int,profiles: Array,trips) -> bool:
	if not data is Dictionary or data.get("minute") != minute or not data.get("people") is Dictionary or not data.get("settlements") is Dictionary: return false
	var incoming: Dictionary = data["people"]
	if incoming.size() != people.size() or data["settlements"].size() != settlements.size(): return false
	if profiles.size() < 4 or profiles.size() > MAX_ROSTER: return false
	var roster := {}
	for i in range(profiles.size()):
		var p: Dictionary = profiles[i]
		if i < 4 and people.has(p["id"]): return false
		if i >= 4 and not people.has(p["id"]): return false
		roster[p["id"]] = p
	for id in people:
		if not incoming.get(id) is Dictionary: return false
		var p: Dictionary = incoming[id]
		p = p.duplicate(true)
		p["story"] = p.get("story",Story.fresh())
		if not Story.valid(p["story"],minute,roster.keys(),FactionCatalog.ENTRIES): return false
		if p.get("profile") != people[id]["profile"]: return false
		var destination := str(p["story"]["destination"])
		var origin: String = people[id]["location"]
		var moved: bool = not destination.is_empty() and p.get("location") == FactionCatalog.ENTRIES[destination]["location"]
		if p.get("location") != origin and not moved: return false
		if p.get("phase") == "settled" and (not moved or int(p["story"]["arrival"]) > minute): return false
		if p.get("phase") == "relocating" and (destination.is_empty() or p["location"] != origin or int(p["story"]["arrival"]) <= minute): return false
		if p["story"]["promise"] == "active" and p.get("phase") != "waiting": return false
		incoming[id] = p
		if not p.get("known") is bool or p.get("phase") not in ["waiting","helped","relocating","settled","escorting","joined","departed","lost"]: return false
		if typeof(p.get("health")) != TYPE_INT or p["health"] < 1 or p["health"] > 100 or typeof(p.get("due")) != TYPE_INT or p["due"] < 0 or p["due"] > 43200: return false
		if not p.get("trip") is String or not p.get("helper") is String: return false
		if p["phase"] == "joined":
			if roster.get(id) != p["profile"]: return false
			var t: Dictionary = trips.trip(p["trip"])
			if t.is_empty() or t["location"] != p["location"] or t["phase"] != "returned": return false
		elif roster.has(id): return false
		if p["phase"] == "escorting":
			var t: Dictionary = trips.trip(p["trip"])
			if t.is_empty() or t["location"] != p["location"] or t["phase"] in ["lost","returned"]: return false
		if p["phase"] in ["helped","relocating","settled","escorting","joined"] and (not p["known"] or not roster.has(p["helper"])): return false
	for id in settlements:
		var e = data["settlements"].get(id)
		if not e is Dictionary or typeof(e.get("stability")) != TYPE_INT or e["stability"] < 0 or e["stability"] > 100: return false
		for k in ["last_aid","last_support"]:
			if typeof(e.get(k)) != TYPE_INT or e[k] < -1440 or e[k] > minute: return false
		var job = e.get("job")
		if not job is Dictionary: return false
		if not job.is_empty() and (job.get("item") not in ["meal","water"] or trips.location(str(job.get("location",""))) == null or typeof(job.get("due")) != TYPE_INT or job["due"] <= minute or job["due"] > minute+120): return false
	var v = data.get("visitor",{})
	var vs = data.get("visit_serial",0)
	var lv = data.get("last_visit",{})
	if not v is Dictionary or typeof(vs) != TYPE_INT or vs < 0 or not lv is Dictionary: return false
	for id in lv:
		if not settlements.has(id) or typeof(lv[id]) != TYPE_INT or lv[id] < 0 or lv[id] > minute: return false
	if not v.is_empty():
		if v.get("id") != "visit_%d" % vs or not lv.has(v.get("faction")) or v.get("item") not in ["meal","water"] or v.get("phase") not in ["outbound","waiting","returning"] or not v.get("announced") is bool: return false
		if typeof(v.get("travel")) != TYPE_INT or v["travel"] < 15 or v["travel"] > 180 or typeof(v.get("due")) != TYPE_INT or v["due"] <= minute or v["due"] > minute+180: return false
		var cargo = v.get("cargo",{})
		if not cargo is Dictionary or (not cargo.is_empty() and (v["phase"] != "returning" or cargo != {v["item"]:2})): return false
		v = v.duplicate(true)
		v["cargo"] = cargo.duplicate()
	visitor = v.duplicate(true)
	visit_serial = vs
	last_visit = lv.duplicate()
	people = incoming.duplicate(true)
	settlements = data["settlements"].duplicate(true)
	current_minute = minute
	return true
