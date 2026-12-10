extends RefCounted
## Room-level simulation, one game minute at a time. No scene dependencies.
const Stock = preload("res://scripts/inventory/stockpile.gd")
const Obj = preload("res://scripts/interaction/world_object.gd")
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

func step_minute() -> void:
	var ids: Array = object_ids()
	powered = grid_power
	# All running generators consume fuel, even when grid power is present.
	for id in ids:
		var o: Obj = _objects[id]
		if o.kind == "generator" and _burning(o,"fuel",MINUTES_PER_FUEL):
			powered = true
	var heat: Dictionary = {}
	var leaks: Dictionary = {}
	var lamps: Dictionary = {}
	for id in ids:
		var o: Obj = _objects[id]
		var r: String = o.room_id
		if o.kind == "heater" and o.usable() and o.switched_on:
			var running: bool = powered if o.electric else _burning(o,"wood",MINUTES_PER_WOOD)
			if running: heat[r] = float(heat.get(r,0.0)) + HEATER_GAIN_PER_MINUTE
		if o.kind == "lamp" and o.usable() and o.switched_on and (powered or not o.electric):
			lamps[r] = float(lamps.get(r,0.0)) + 0.75
		if o.kind in ["door","window"]:
			var leak: float = 0.012 if o.opened or not o.usable() else (0.0004 if o.barricaded else 0.0015)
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
	return {"stock":stock.snapshot(),"rooms":_rooms.duplicate(true),"objects":objects,"burn":_burn.duplicate(),"outside_temperature":outside_temperature,"daylight":daylight,"wind":wind,"visibility_factor":visibility_factor,"grid_power":grid_power,"powered":powered}
