extends RefCounted
## Deterministic proposals, actual majority, persistent authority. UI never commits decisions.
const INTERVAL := 180
const DURATION := 10
const BASIC := ["equal","need","open","closed"]
var leader: String = ""
var admissions_open: bool = true
var last_minute: int = -INTERVAL
var serial: int = 0
var history: Array = []

func ready(minute: int) -> bool:
	return minute-last_minute >= INTERVAL

func proposals(members: Dictionary) -> Array:
	var result := ["equal","need","closed" if admissions_open else "open"]
	var ids := members.keys()
	ids.sort()
	for id in ids:
		if id != leader: result.append("elect:"+id)
	if not leader.is_empty() and members.has(leader): result.append("recall:"+leader)
	return result

static func ration_plan(proposal: String,members: Dictionary,stock: int) -> Dictionary:
	var ids: Array = []
	for id in members:
		var p: Dictionary = members[id]
		if int(p["meal"]) > 0: continue
		if proposal == "equal":
			if not p["can_receive"]: return {}
			ids.append(id)
		elif proposal == "need" and float(p["satiety"]) <= 60.0 and p["can_receive"]: ids.append(id)
	if proposal == "equal" and stock < ids.size(): return {}
	ids.sort_custom(func(a,b):
		var x := float(members[a]["satiety"])
		var y := float(members[b]["satiety"])
		return x < y if x != y else str(a) < str(b))
	var result := {}
	for i in range(mini(stock,ids.size())): result[ids[i]] = 1
	return result

static func _has(p: Dictionary,trait_id: String) -> bool:
	return trait_id in p.get("traits",[])

static func ballot(proposal: String,id: String,members: Dictionary,food: int,water: int,allocation: Dictionary) -> Dictionary:
	var p: Dictionary = members[id]
	var score := 0.0
	var reason := ""
	var hungry: bool = float(p["satiety"]) < 40.0
	var altruistic := _has(p,"caring") or _has(p,"empathetic") or _has(p,"selfless")
	var cautious := _has(p,"frugal") or _has(p,"anxious")
	if proposal.begins_with("recall:"):
		var incumbent := proposal.trim_prefix("recall:")
		score = -float(p.get("trust",{}).get(incumbent,0.0))-10.0
		if incumbent == id: score = -100.0
		reason = "Я больше не доверяю этому человеку. Нам нужен другой ответственный." if score > 0.0 else "Не вижу смысла менять ответственного прямо сейчас."
	elif proposal.begins_with("elect:"):
		var candidate := proposal.trim_prefix("elect:")
		var c: Dictionary = members[candidate]
		score = float(p.get("trust",{}).get(candidate,0.0))
		score += 12.0 if _has(c,"organized") else 0.0
		score += 5.0 if _has(c,"calm") else 0.0
		score -= 10.0 if _has(c,"aggressive") or _has(c,"impulsive") else 0.0
		score += 10.0 if candidate == id else 0.0
		reason = "Мне нужен человек, который умеет организовать работу. Слова не заменят дела." if score >= 5.0 else "Не уверен, что стоит отдавать этому человеку право решать за остальных."
		score -= 5.0
	elif proposal in ["equal","need"]:
		var mine := allocation.has(id) or int(p["meal"]) > 0
		var remains := food-allocation.size()
		score = (8.0 if mine else -8.0) if hungry else 2.0
		if proposal == "equal":
			score += 3.0
			reason = "У каждого должен быть свой паёк. Так хотя бы понятно, что никого не обошли."
		else:
			score += 10.0 if altruistic else 0.0
			reason = "В первую очередь надо накормить тех, кто уже еле стоит на ногах."
		if not mine and hungry and not altruistic: reason = "То есть я опять останусь без еды? Мне тоже надо как-то дотянуть до завтра."
		if remains < members.size() and cautious and not hungry:
			score -= 7.0
			reason = "Если сейчас всё раздадим, на завтра почти ничего не останется. Нужен запас."
		elif not mine and hungry and altruistic and proposal == "need" and score > 0.0:
			reason = "Я потерплю, если кому-то действительно хуже. Только не забудьте потом и про меня."
	else:
		var scarce := food < members.size()*2 or water < members.size()*2
		score = -6.0 if scarce else 5.0
		if altruistic: score += 9.0
		if cautious: score -= 4.0
		if hungry: score -= 4.0
		if proposal == "closed": score = -score
		if proposal == "open":
			reason = "Если есть место и припасы, нельзя заранее отказывать каждому встречному." if score > 0.0 else "Мы сами на грани. Ещё один человек — ещё один рот. Сначала обеспечим своих."
		else:
			reason = "Пока не пополним запасы, новых людей принимать нельзя." if score > 0.0 else "Запретить принимать вообще всех? Даже если человек может помочь? Это уже перебор."
	return {"id":id,"yes":score>0.0,"reason":reason}

func evaluate(proposal: String,members: Dictionary,food: int,water: int) -> Dictionary:
	if members.size() < 2 or proposal not in proposals(members): return {}
	var allocation := ration_plan(proposal,members,food) if proposal in ["equal","need"] else {}
	if proposal in ["equal","need"] and allocation.is_empty(): return {}
	var ids := members.keys()
	ids.sort()
	var votes := []
	var yes := 0
	for id in ids:
		var vote := ballot(proposal,id,members,food,water,allocation)
		votes.append(vote)
		if vote["yes"]: yes += 1
	return {"proposal":proposal,"votes":votes,"yes":yes,"total":ids.size(),"passed":yes*2>ids.size(),"allocation":allocation}

func can_force(actor: String,proposal: String) -> bool:
	return not leader.is_empty() and actor == leader and proposal in BASIC

func record(result: Dictionary,actor: String,force: bool,minute: int) -> Dictionary:
	if not ready(minute) or result.is_empty(): return {}
	var present := false
	for vote in result["votes"]:
		if vote["id"] == actor: present = true
	if not present: return {}
	var proposal := str(result["proposal"])
	if force and not can_force(actor,proposal): return {}
	var applied: bool = result["passed"] or force
	var forced: bool = applied and not result["passed"]
	if applied:
		if proposal.begins_with("elect:"): leader = proposal.trim_prefix("elect:")
		elif proposal.begins_with("recall:"): leader = ""
		elif proposal in ["open","closed"]: admissions_open = proposal == "open"
	serial += 1
	last_minute = minute
	var entry := {"serial":serial,"minute":minute,"actor":actor,"proposal":proposal,"passed":applied,"forced":forced,"yes":result["yes"],"total":result["total"],"votes":result["votes"].duplicate(true),"allocation":result["allocation"].duplicate() if applied else {}}
	history.append(entry)
	if history.size() > 40: history.pop_front()
	return entry

func snapshot() -> Dictionary:
	return {"leader":leader,"admissions_open":admissions_open,"last_minute":last_minute,"serial":serial,"history":history.duplicate(true)}

func restore(data: Variant,minute: int,ids: Array) -> bool:
	if not data is Dictionary or not data.get("leader") is String or not data.get("admissions_open") is bool or not data.get("history") is Array: return false
	if data["leader"] != "" and data["leader"] not in ids: return false
	if typeof(data.get("last_minute")) != TYPE_INT or data["last_minute"] < -INTERVAL or data["last_minute"] > minute or typeof(data.get("serial")) != TYPE_INT or data["serial"] < 0: return false
	if data["history"].size() > 40 or data["history"].size() != mini(data["serial"],40): return false
	var previous: int = int(data["serial"])-data["history"].size()
	var last := -INTERVAL
	for entry in data["history"]:
		if not entry is Dictionary or entry.get("serial") != previous+1 or typeof(entry.get("minute")) != TYPE_INT or entry["minute"]-last < INTERVAL or entry["minute"] > minute or entry.get("actor") not in ids: return false
		var proposal = entry.get("proposal")
		if not proposal is String or (proposal not in BASIC and (not (proposal.begins_with("elect:") or proposal.begins_with("recall:")) or proposal.get_slice(":",1) not in ids)): return false
		if not entry.get("passed") is bool or not entry.get("forced") is bool or not entry.get("votes") is Array or not entry.get("allocation") is Dictionary: return false
		var seen := {}
		var yes := 0
		for vote in entry["votes"]:
			if not vote is Dictionary or vote.get("id") not in ids or seen.has(vote["id"]) or not vote.get("yes") is bool or not vote.get("reason") is String: return false
			seen[vote["id"]] = true
			if vote["yes"]: yes += 1
		if not seen.has(entry["actor"]) or seen.size() < 2 or entry.get("total") != seen.size() or entry.get("yes") != yes: return false
		if entry["forced"] and (not entry["passed"] or yes*2>seen.size() or proposal not in BASIC): return false
		if not entry["forced"] and entry["passed"] != (yes*2>seen.size()): return false
		if (not entry["passed"] or proposal not in ["equal","need"]) and not entry["allocation"].is_empty(): return false
		for id in entry["allocation"]:
			if not seen.has(id) or typeof(entry["allocation"][id]) != TYPE_INT or entry["allocation"][id] != 1: return false
		previous = entry["serial"]
		last = entry["minute"]
	if last != data["last_minute"]: return false
	leader = data["leader"]
	admissions_open = data["admissions_open"]
	last_minute = data["last_minute"]
	serial = data["serial"]
	history = data["history"].duplicate(true)
	return true
