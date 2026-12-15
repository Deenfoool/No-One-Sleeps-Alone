extends RefCounted
## Deterministic scheduler; world confirms arrival and results. No teleportation or free food.
const State = preload("res://scripts/characters/survivor_state.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const Offer = preload("res://scripts/characters/ai/action_offer.gd")
const Policy = preload("res://scripts/characters/ai/utility_policy.gd")
const Agency = preload("res://scripts/events/group_agency.gd")
const Queue = preload("res://scripts/commands/order_queue.gd")
const Reservations = preload("res://scripts/interaction/reservation_table.gd")
const Social = preload("res://scripts/characters/relationships/social_simulation.gd")

signal travel_requested(actor_id: String, token: String, target_id: String)
signal work_started(actor_id: String, token: String, action_id: String)
signal result_requested(actor_id: String, token: String, action_id: String)
signal action_finished(actor_id: String, token: String, action_id: String, reason: String)
signal order_failed(actor_id: String, action_id: String, reason: String)

const RETRY_MINUTES := 15
const MAX_TRAVEL_MINUTES := 120
const MAX_RESULT_WAIT := 10
var reservations := Reservations.new()
var _policy := Policy.new()
var _agents: Dictionary = {}
var _serial: int = 0
var current_minute: int = 0
var combat_modes: Dictionary = {}
var agency_guard: Callable

func _refusal(id: String,state: State,context: Context,offer: Offer) -> String:
	var reason := Agency.refusal(state,context,offer)
	if not reason.is_empty(): return reason
	if agency_guard.is_valid(): return str(agency_guard.call(id,offer))
	return ""

func set_combat_mode(id: String,mode: String) -> bool:
	if not _agents.has(id) or mode not in ["avoid","defend","hold"]: return false
	combat_modes[id] = mode
	return true

func combat_mode(id: String) -> String:
	return str(combat_modes.get(id,"avoid"))

func register_actor(state: State) -> bool:
	if state == null or state.survivor_id.is_empty() or _agents.has(state.survivor_id):
		return false
	_agents[state.survivor_id] = {"state":state,"offers":{},"queue":Queue.new(),"active":{},"retry":{},"enabled":false,"autonomous":true,"replace":false,"last_reason":"","last_tick":-1}
	return true

func remove_actor(id: String) -> void:
	if not _agents.has(id): return
	_finish(id,"removed",false)
	_agents.erase(id)

func configure(id: String, enabled: bool, autonomous: bool = true) -> bool:
	if not _agents.has(id): return false
	var a: Dictionary = _agents[id]
	a["enabled"] = enabled
	a["autonomous"] = autonomous
	if not enabled:
		_finish(id,"disabled",false)
	return true

func enabled(id: String) -> bool:
	return _agents.has(id) and bool(_agents[id]["enabled"])

func set_offers(id: String, offers: Array) -> bool:
	if not _agents.has(id): return false
	var result: Dictionary = {}
	for raw in offers:
		if not raw is Offer: return false
		var offer: Offer = raw
		if not offer.valid() or result.has(offer.id): return false
		result[offer.id] = offer.clone()
	var a: Dictionary = _agents[id]
	var previous: Dictionary = a["offers"]
	var retry: Dictionary = a["retry"]
	# Changed reachability/availability allows earlier retry; repeated identical snapshots do not.
	for key in result:
		if not previous.has(key) or previous[key].reachable != result[key].reachable or previous[key].enabled != result[key].enabled or previous[key].target_id != result[key].target_id or previous[key].slot_id != result[key].slot_id:
			retry.erase(key)
	a["offers"] = result
	return true

func available_offers(id: String) -> Array:
	var result: Array = []
	if not _agents.has(id): return result
	var offers: Dictionary = _agents[id]["offers"]
	var ids: Array = offers.keys()
	ids.sort()
	for key in ids: result.append(offers[key].clone())
	return result

func order_availability(id: String,offer: Offer,context: Context) -> Dictionary:
	if not enabled(id):return {"enabled":false,"reason":"disabled","waiting":false}
	if not offer.reachable:return {"enabled":false,"reason":"path_failed","waiting":false}
	if not offer.enabled:return {"enabled":false,"reason":"target_unavailable","waiting":false}
	var state: State=_agents[id]["state"]
	if not state.is_alive():return {"enabled":false,"reason":"dead","waiting":false}
	if context!=null:
		var refusal:=_refusal(id,state,context,offer)
		if not refusal.is_empty():return {"enabled":false,"reason":refusal,"waiting":false}
	var active:Dictionary=_agents[id]["active"]
	return {"enabled":true,"reason":"","waiting":not reservations.available(offer.slot_id,str(active.get("token","")))}

func submit_order(id: String, action_id: String, append: bool = false) -> bool:
	if not enabled(id): return false
	var a: Dictionary = _agents[id]
	var state: State = a["state"]
	var queue: Queue = a["queue"]
	if not state.is_alive() or not a["offers"].has(action_id): return false
	if not queue.submit(action_id,append): return false
	if not append: a["replace"] = true
	# Explicit new orders may retry a path; autonomous retries still respect cooldown.
	a["retry"].erase(action_id)
	return true

func set_autonomous(id: String,value: bool) -> bool:
	if not enabled(id): return false
	_agents[id]["autonomous"]=value
	return true

func cancel_orders(id: String, cancel_active: bool = true) -> bool:
	if not _agents.has(id): return false
	var a: Dictionary = _agents[id]
	var queue: Queue = a["queue"]
	queue.clear()
	a["replace"] = false
	if cancel_active and not a["active"].is_empty() and bool(a["active"]["player"]):
		_finish(id,"cancelled",false)
	elif a["active"].is_empty(): a["last_reason"]="cancelled"
	return true

func sync_time(minute: int) -> bool:
	if minute < current_minute: return false
	current_minute = minute
	return true

func tick_actor(id: String, context: Context, social: Social) -> void:
	if not enabled(id): return
	var a: Dictionary = _agents[id]
	var state: State = a["state"]
	if int(a["last_tick"]) == current_minute: return
	a["last_tick"] = current_minute
	for key in a["retry"].keys():
		if int(a["retry"][key]) <= current_minute: a["retry"].erase(key)
	if not state.is_alive():
		cancel_orders(id,false)
		_finish(id,"dead",false)
		return
	var danger: bool = _policy.danger(state,context)
	var candidate: Dictionary = _choose(id,context,social,danger)
	var active: Dictionary = a["active"]
	if not active.is_empty():
		var offer: Offer = active["offer"]
		var live: Offer = a["offers"].get(offer.id) as Offer
		var active_tier: int = _policy.tier(state,context,offer,bool(active["player"]))
		var invalid: bool = live == null or not live.enabled or not live.reachable
		if not invalid:
			invalid = live.target_id != offer.target_id or live.slot_id != offer.slot_id or live.kind != offer.kind
		var refusal := _refusal(id,state,context,offer)
		if not refusal.is_empty():
			_finish(id,refusal,false,true)
		elif invalid:
			_finish(id,"target_unavailable",false,true)
		elif not bool(active["player"]) and active_tier < Policy.CRITICAL_TIER and (not live.autonomous or not bool(a["autonomous"])):
			_finish(id,"duty_no_longer_needed",false)
		elif not bool(active["player"]) and ((offer.kind == "defend" and combat_mode(id) != "defend") or (combat_mode(id) == "hold" and active_tier < Policy.CRITICAL_TIER)):
			_finish(id,"cancelled",false)
		elif danger and offer.kind != "escape" and not (offer.kind == "defend" and (bool(active["player"]) or combat_mode(id) == "defend") and state.fear < 90.0):
			_finish(id,"interrupted_by_danger",true)
		elif bool(a["replace"]) and active_tier < Policy.CRITICAL_TIER and not candidate.is_empty() and bool(candidate["player"]):
			_finish(id,"replaced_by_order",false)
		elif not candidate.is_empty() and int(candidate["tier"]) > active_tier:
			_finish(id,"interrupted_by_higher_priority",true)
		else:
			_progress(id)
			return
	# Recompute after releases/requeues; new order replaces rather than resumes old one.
	candidate = _choose(id,context,social,danger)
	if not candidate.is_empty():
		_start(id,candidate)
	elif danger:
		a["last_reason"] = "danger_no_reachable_escape"
	elif not a["queue"].front().is_empty():
		var pending: Offer = a["offers"].get(a["queue"].front()) as Offer
		if pending!=null and not reservations.available(pending.slot_id):a["last_reason"]="waiting_for_slot"
		elif int(a["retry"].get(a["queue"].front(),0))>current_minute:a["last_reason"]="waiting_for_retry"
		else:a["last_reason"]="waiting_for_order"
	else:
		if a["last_reason"] in ["started","no_available_action","waiting_for_slot","waiting_for_retry","waiting_for_order",""]:
			a["last_reason"] = "no_available_action"

func _choose(id: String, context: Context, social: Social, danger: bool) -> Dictionary:
	var a: Dictionary = _agents[id]
	var state: State = a["state"]
	var queue: Queue = a["queue"]
	var offers: Dictionary = a["offers"]
	var head: String = queue.front()
	# Invalid queued intents fail explicitly; occupied slots wait instead of losing order.
	while not head.is_empty():
		var pending: Offer = offers.get(head) as Offer
		var refusal := "" if pending == null else _refusal(id,state,context,pending)
		# A queued resource-dependent action is revalidated at its turn, not while
		# the previous order is still making the required resource.
		if pending != null and pending.reachable and refusal.is_empty() and (pending.enabled or (not a["active"].is_empty() and not bool(a["replace"]))): break
		queue.pop_front()
		a["last_reason"] = "target_unavailable" if refusal.is_empty() else refusal
		order_failed.emit(id,head,str(a["last_reason"]))
		head = queue.front()
	if head.is_empty(): a["replace"] = false
	var best: Dictionary = {}
	var ids: Array = offers.keys()
	ids.sort()
	for key in ids:
		var offer: Offer = offers[key]
		var manual: bool = key == head
		if not offer.enabled or not offer.reachable or not reservations.available(offer.slot_id) or not _refusal(id,state,context,offer).is_empty():
			continue
		if int(a["retry"].get(key,0)) > current_minute: continue
		var tier: int = _policy.tier(state,context,offer,manual)
		if danger and offer.kind != "escape" and not (offer.kind == "defend" and (manual or combat_mode(id) == "defend") and state.fear < 90.0): continue
		if not danger and offer.kind == "escape" and not manual: continue
		if offer.kind == "defend" and not manual and combat_mode(id) != "defend": continue
		if not manual and not offer.autonomous: continue
		if not manual and combat_mode(id) == "hold" and tier < Policy.CRITICAL_TIER: continue
		if not manual and not bool(a["autonomous"]) and tier < Policy.CRITICAL_TIER: continue
		# Preserve FIFO while blocked, but allow emergency actions.
		if not head.is_empty() and not manual and tier < Policy.CRITICAL_TIER: continue
		var opinion: Dictionary = {} if social == null or offer.subject_id.is_empty() else social.relationship(id,offer.subject_id)
		var score: float = _policy.score(state,context,offer,opinion)
		if tier == Policy.NORMAL_TIER and score < Policy.MIN_UTILITY: continue
		if best.is_empty() or tier > int(best["tier"]) or (tier == int(best["tier"]) and score > float(best["score"])):
			best = {"offer":offer,"tier":tier,"score":score,"player":manual}
	return best

func _start(id: String, choice: Dictionary) -> void:
	var a: Dictionary = _agents[id]
	var offer: Offer = choice["offer"]
	_serial += 1
	var token: String = "%s:%d" % [id,_serial]
	if not reservations.acquire(offer.slot_id,token): return
	var queue: Queue = a["queue"]
	if bool(choice["player"]):
		queue.pop_front()
		a["replace"] = false
	var phase: String = "travel"
	a["active"] = {"offer":offer.clone(),"token":token,"phase":phase,"player":choice["player"],"remaining":offer.duration_minutes,"phase_minute":current_minute}
	a["last_reason"] = "started"
	# Even zero travel estimate needs actual arrival confirmation.
	travel_requested.emit(id,token,offer.target_id)

func is_travelling(id: String,token: String) -> bool:
	return not _matching(id,token,"travel").is_empty()

func report_arrival(id: String, token: String, success: bool) -> bool:
	var active: Dictionary = _matching(id,token,"travel")
	if active.is_empty(): return false
	if not success:
		_finish(id,"path_failed",false,true)
		return true
	active["phase"] = "work"
	active["phase_minute"] = current_minute
	var offer: Offer = active["offer"]
	work_started.emit(id,token,offer.id)
	return true

func _progress(id: String) -> void:
	var active: Dictionary = _agents[id]["active"]
	var phase: String = active["phase"]
	var elapsed: int = current_minute - int(active["phase_minute"])
	var offer: Offer = active["offer"]
	if phase == "travel" and elapsed >= maxi(MAX_TRAVEL_MINUTES,offer.travel_minutes*3):
		_finish(id,"travel_timeout",false,true)
	elif phase == "work" and elapsed > 0:
		active["remaining"] = maxi(0,int(active["remaining"])-1)
		if int(active["remaining"]) == 0:
			active["phase"] = "result"
			active["phase_minute"] = current_minute
			result_requested.emit(id,active["token"],offer.id)
	elif phase == "result" and elapsed >= MAX_RESULT_WAIT:
		_finish(id,"result_timeout",false,true)

func can_report_result(id: String, token: String) -> bool:
	# Synchronous world executor checks this immediately before applying side effects.
	return not _matching(id,token,"result").is_empty()

func report_result(id: String, token: String, success: bool, reason: String = "") -> bool:
	var active: Dictionary = _matching(id,token,"result")
	if active.is_empty(): return false
	# World commits actual food/craft/treatment/social effects before acknowledging success.
	_finish(id,"completed" if success else ("action_failed" if reason.is_empty() else reason),false,not success)
	return true

func _matching(id: String, token: String, phase: String) -> Dictionary:
	if not _agents.has(id): return {}
	var active: Dictionary = _agents[id]["active"]
	var state: State = _agents[id]["state"]
	if not state.is_alive() or active.is_empty() or active["token"] != token or active["phase"] != phase: return {}
	return active

func _finish(id: String, reason: String, resume: bool, retry: bool = false) -> void:
	var a: Dictionary = _agents[id]
	var active: Dictionary = a["active"]
	if active.is_empty(): return
	var offer: Offer = active["offer"]
	var token: String = active["token"]
	var queue: Queue = a["queue"]
	reservations.release(offer.slot_id,token)
	a["active"] = {}
	a["last_reason"] = reason
	if retry: a["retry"][offer.id] = current_minute + RETRY_MINUTES
	if resume and bool(active["player"]) and not bool(a["replace"]):
		queue.prepend(offer.id)
	elif retry and bool(active["player"]):
		order_failed.emit(id,offer.id,reason)
	action_finished.emit(id,token,offer.id,reason)

func activity(id: String) -> String:
	if not _agents.has(id): return "idle"
	var active: Dictionary = _agents[id]["active"]
	if active.is_empty(): return "idle"
	var offer: Offer = active["offer"]
	if active["phase"] == "travel":
		if offer.kind == "escape" or (offer.kind == "move" and offer.activity == "run"): return "run"
		return "light_work"
	if active["phase"] == "work": return offer.activity
	return "idle"

func snapshot(id: String) -> Dictionary:
	if not _agents.has(id): return {}
	var a: Dictionary = _agents[id]
	var queue: Queue = a["queue"]
	var active: Dictionary = a["active"]
	var task: Dictionary = {}
	if not active.is_empty():
		var offer: Offer = active["offer"]
		task = {"action_id":offer.id,"kind":offer.kind,"target_id":offer.target_id,"token":active["token"],"phase":active["phase"],"remaining":active["remaining"],"duration":offer.duration_minutes,"player":active["player"]}
	return {"enabled":a["enabled"],"autonomous":a["autonomous"],"queue":queue.snapshot(),"active":task,"last_reason":a["last_reason"],"retry":a["retry"].duplicate()}
