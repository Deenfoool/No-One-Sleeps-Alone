extends RefCounted
## World-driven events. No automatic spawning or calendar-scripted attacks.
const INTERVAL := 30
const ATTACK_COOLDOWN := 360
var current_minute: int = 0
var _rng := RandomNumberGenerator.new()
var _serial: int = 0
var _pending: Dictionary = {}
var _last: Dictionary = {}
var _flags: Dictionary = {}
var _history: Array[Dictionary] = []

func _init(seed_value: int = 0) -> void:
	_rng.seed = seed_value

func _emit(kind: String,data: Dictionary,cooldown: int) -> void:
	if current_minute-int(_last.get(kind,-1000000)) < cooldown: return
	for id in _pending:
		if _pending[id]["kind"] == kind: return
	_serial += 1
	var id: String = "event_%d" % _serial
	var event := {"id":id,"kind":kind,"minute":current_minute,"data":data.duplicate(true)}
	_pending[id] = event
	_last[kind] = current_minute

func step(minute: int,facts: Dictionary) -> bool:
	if minute != current_minute+1: return false
	current_minute = minute
	# Edge notifications are observed facts, not invented disasters.
	var power: bool = bool(facts.get("powered",false))
	if bool(_flags.get("power_initialized",false)) and bool(_flags.get("powered",false)) and not power:
		_emit("power_lost",{},60)
	_flags["powered"] = power
	_flags["power_initialized"] = true
	if minute % INTERVAL != 0: return true
	var residents: int = maxi(0,int(facts.get("residents",0)))
	var meals: int = maxi(0,int(facts.get("meals",0)))
	var cold: bool = residents > 0 and float(facts.get("coldest_occupied_room",20.0)) < 5.0
	var scarcity: bool = residents > 0 and meals < residents
	if scarcity and not bool(_flags.get("scarcity",false)): _emit("food_shortage",{"meals":meals,"residents":residents},120)
	if cold and not bool(_flags.get("cold",false)): _emit("cold_shelter",{},120)
	_flags["scarcity"] = scarcity
	_flags["cold"] = cold
	# Only actual eligible nearby, uncommitted infected can be requested.
	# High stock / player success / campaign day are deliberately not inputs.
	var nearby: Array = facts.get("eligible_infected_ids",[])
	var eligible: Array[String] = []
	for id in nearby:
		if id is String and not id.is_empty() and id not in eligible: eligible.append(id)
	eligible.sort()
	var noise: float = clampf(float(facts.get("noise",0.0)),0.0,1.0)
	if residents > 0 and not eligible.is_empty() and noise >= 0.20 and current_minute-int(_last.get("investigate_noise",-1000000)) >= ATTACK_COOLDOWN:
		if _rng.randf() < noise*0.55:
			_emit("investigate_noise",{"infected_id":eligible[_rng.randi_range(0,eligible.size()-1)],"noise":noise},ATTACK_COOLDOWN)
	return true

func pending() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in _pending: result.append(_pending[id].duplicate(true))
	return result

func resolve(id: String,accepted: bool) -> bool:
	# Scene rechecks availability, then accepts or declines. Director never spawns.
	if not _pending.has(id): return false
	var event: Dictionary = _pending[id]
	event["accepted"] = accepted
	event["resolved_minute"] = current_minute
	_history.append(event.duplicate(true))
	_pending.erase(id)
	return true

func snapshot() -> Dictionary:
	return {"minute":current_minute,"serial":_serial,"rng_state":_rng.state,"pending":_pending.duplicate(true),
		"last":_last.duplicate(),"flags":_flags.duplicate(),"history":_history.duplicate(true)}
