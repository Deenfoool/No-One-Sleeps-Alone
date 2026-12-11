extends RefCounted
## Room-level simulation, one game minute at a time. No scene dependencies.
const Stock = preload("res://scripts/inventory/stockpile.gd")
const Obj = preload("res://scripts/interaction/world_object.gd")
const Equipment = preload("res://scripts/core/equipment_catalog.gd")
const MINUTES_PER_FUEL := 120
const MINUTES_PER_WOOD := 90
const HEATER_GAIN_PER_MINUTE := 0.30
var stock := Stock.new()
var outside_temperature: float = -15.0
var daylight: float = 0.0
var wind: float = 0.0 # 0..1, gameplay wind intensity
var visibility_factor: float = 1.0

func exposed_temperature() -> float:
	return outside_temperature-8.0*clampf(wind,0.0,1.0)

var grid_power: bool = false
var powered: bool = false
var _rooms: Dictionary = {}
var _objects: Dictionary = {}
var _burn: Dictionary = {}
# Last completed minute, persisted for exact restoration of the next action.
var power_state: Dictionary = {}

func add_room(id: String, temperature: float = 10.0, insulation: float = 0.5, daylight_access: float = 0.5) -> bool:
	if id.is_empty() or _rooms.has(id) or not is_finite(temperature) or not is_finite(insulation) or not is_finite(daylight_access): return false
	_rooms[id] = {"temperature":temperature,"insulation":clampf(insulation,0.0,1.0),"daylight_access":clampf(daylight_access,0.0,1.0),"light":0.0}
	return true

func add_object(object: Obj) -> bool:
	if object == null or not object.valid() or _objects.has(object.id) or not _rooms.has(object.room_id): return false
	_objects[object.id] = object
	return true

func get_object(id: String) -> Obj:
	return _objects.get(id) as Obj

func room(id: String) -> Dictionary:
	var result: Dictionary = _rooms.get(id,{})
	return result.duplicate()

func object_ids() -> Array:
	var result: Array = _objects.keys()
	result.sort()
	return result

func remove_object(id: String) -> bool:
	if not _objects.has(id): return false
	_objects.erase(id)
	_burn.erase(id)
	return true

func damage_object(id: String, amount: float) -> bool:
	var o := get_object(id)
	if o == null or not is_finite(amount) or amount <= 0.0: return false
	o.integrity = maxf(0.0,o.integrity-amount)
	if not o.usable():
		o.switched_on = false
		o.barricaded = false
		if o.kind in ["door","window"]: o.opened = true
		_burn.erase(id)
	return true

func _burning(o: Obj, item: String, duration: int) -> bool:
	if not o.usable() or not o.switched_on: return false
	var remaining: int = int(_burn.get(o.id,0))
	if remaining <= 0:
		if not stock.take(item,1):
			o.switched_on = false
			_burn.erase(o.id)
			return false
		remaining = duration
	_burn[o.id] = remaining - 1
	return true

func power_fraction(id: String) -> float:
	var o := get_object(id)
	if o == null or not o.usable(): return 0.0
	if not o.electric: return 1.0
	if power_state.is_empty(): return 1.0 if powered else 0.0
	if Equipment.demand(o) <= 0: return 0.0
	return float(power_state.get("fraction",0.0))

func has_power(id: String) -> bool:
	return power_fraction(id) >= 0.999999

func can_switch_on(id: String) -> bool:
	var o := get_object(id)
	if o == null or not o.usable() or o.switched_on: return false
	if o.kind == "generator" or (o.kind == "lamp" and not o.electric):
		return int(_burn.get(id,0)) > 0 or stock.amount("fuel") > 0
	if o.kind == "heater" and not o.electric:
		return int(_burn.get(id,0)) > 0 or stock.amount("wood") > 0
	return true

func can_insulate(room_id: String) -> bool:
	return _rooms.has(room_id) and float(_rooms[room_id]["insulation"]) < Equipment.INSULATION_LIMIT-0.000001 and stock.can_apply(Equipment.INSULATION_COST)

func insulate(room_id: String) -> bool:
	if not can_insulate(room_id) or not stock.transact(Equipment.INSULATION_COST): return false
	_rooms[room_id]["insulation"] = minf(Equipment.INSULATION_LIMIT,float(_rooms[room_id]["insulation"])+Equipment.INSULATION_GAIN)
	return true

func wear(id: String,amount: float) -> void:
	if amount > 0.0: damage_object(id,amount)

func restore_power(data: Variant) -> bool:
	if not data is Dictionary: return false
	if data.is_empty():
		power_state = {}
		return true
	for key in ["supply","demand"]:
		if typeof(data.get(key)) != TYPE_INT or data[key] < 0: return false
	if not data.get("fraction") is float or not is_finite(data["fraction"]) or data["fraction"] < 0.0 or data["fraction"] > 1.0: return false
	var expected := 1.0 if int(data["demand"]) == 0 and int(data["supply"]) > 0 else (minf(1.0,float(data["supply"])/float(data["demand"])) if int(data["demand"]) > 0 else 0.0)
	if not is_equal_approx(expected,data["fraction"]) or powered != (int(data["supply"]) > 0): return false
	power_state = data.duplicate()
	return true

func infrastructure_info() -> Dictionary:
	var devices := []
	for id in object_ids():
		var o := get_object(id)
		devices.append({"id":id,"kind":o.kind,"integrity":o.integrity,"on":o.switched_on,"electric":o.electric,"burn":int(_burn.get(id,0)),"demand":Equipment.demand(o),"fraction":power_fraction(id)})
	return {"power":power_state.duplicate(),"rooms":_rooms.duplicate(true),"devices":devices,"wood":stock.amount("wood"),"fuel":stock.amount("fuel")}

func step_minute() -> void:
	var ids: Array = object_ids()
	var supply := Equipment.GRID_WATTS if grid_power else 0
	var demand := 0
	for id in ids:
		var o: Obj = _objects[id]
		if o.kind == "generator" and _burning(o,"fuel",MINUTES_PER_FUEL):
			supply += roundi(Equipment.GENERATOR_WATTS*Equipment.efficiency(o.integrity))
			wear(id,float(Equipment.WEAR_PER_MINUTE["generator"]))
		else: demand += Equipment.demand(o)
	powered = supply > 0
	var fraction := minf(1.0,float(supply)/float(demand)) if demand > 0 else (1.0 if powered else 0.0)
	power_state = {"supply":supply,"demand":demand,"fraction":fraction}
	var heat: Dictionary = {}
	var leaks: Dictionary = {}
	var lamps: Dictionary = {}
	for id in ids:
		var o: Obj = _objects[id]
		var r: String = o.room_id
		if o.kind == "heater" and o.usable() and o.switched_on:
			var running: float = power_fraction(id) if o.electric else (1.0 if _burning(o,"wood",MINUTES_PER_WOOD) else 0.0)
			if running > 0.0:
				heat[r] = float(heat.get(r,0.0)) + HEATER_GAIN_PER_MINUTE*running*Equipment.efficiency(o.integrity)
				wear(id,float(Equipment.WEAR_PER_MINUTE["heater"])*running)
		if o.kind == "lamp" and o.usable() and o.switched_on:
			var intensity := power_fraction(id) if o.electric else (1.0 if _burning(o,"fuel",Equipment.LAMP_MINUTES_PER_FUEL) else 0.0)
			if intensity > 0.0:
				lamps[r] = float(lamps.get(r,0.0)) + 0.75*intensity*Equipment.efficiency(o.integrity)
				wear(id,float(Equipment.WEAR_PER_MINUTE["lamp"])*intensity)
		if o.kind in ["door","window"]:
			var leak: float = 0.012 if o.opened or not o.usable() else (0.0004 if o.barricaded else 0.0015)+(1.0-o.integrity/100.0)*0.004
			leaks[r] = float(leaks.get(r,0.0)) + leak*(1.0+1.5*clampf(wind,0.0,1.0))
	for id in _rooms:
		var r: Dictionary = _rooms[id]
		var loss: float = 0.002 + (1.0-float(r["insulation"]))*0.006 + float(leaks.get(id,0.0))
		var t: float = float(r["temperature"])
		var next: float = t+(outside_temperature-t)*minf(loss,0.5)+float(heat.get(id,0.0))
		# Abstract thermostat: heating cannot push a room past 30 C.
		r["temperature"] = minf(next,maxf(maxf(t,outside_temperature),30.0))
		r["light"] = clampf(daylight*float(r["daylight_access"])+float(lamps.get(id,0.0)),0.0,1.0)

func snapshot() -> Dictionary:
	var objects: Dictionary = {}
	for id in _objects: objects[id] = _objects[id].snapshot()
	return {"stock":stock.snapshot(),"rooms":_rooms.duplicate(true),"objects":objects,"burn":_burn.duplicate(),"outside_temperature":outside_temperature,"daylight":daylight,"wind":wind,"visibility_factor":visibility_factor,"grid_power":grid_power,"powered":powered,"power_state":power_state.duplicate()}
