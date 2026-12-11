extends RefCounted
## Only explicit knowledge notifications create memories.
const State = preload("res://scripts/characters/survivor_state.gd")
const Book = preload("res://scripts/characters/memory/memory_book.gd")
const Catalog = preload("res://scripts/characters/memory/social_event_catalog.gd")

var _states: Dictionary = {}
var _books: Dictionary = {}
var _signatures: Dictionary = {}
var current_minute: int = 0

func register_survivor(state: State) -> bool:
	if state == null or state.survivor_id.is_empty() or _states.has(state.survivor_id):
		return false
	var id: String = state.survivor_id
	_states[id] = state
	if not _books.has(id):
		_books[id] = Book.new()
	return true

func unregister_survivor(id: String) -> void:
	_states.erase(id)

func advance_to(minute: int) -> bool:
	if minute < current_minute:
		return false
	current_minute = minute
	return true

func grief_penalty(id: String) -> float:
	if not _books.has(id):
		return 0.0
	var book: Book = _books[id]
	return book.grief_penalty(current_minute)

func relationship(observer: String, subject: String) -> Dictionary:
	var result := {"trust":0.0,"affinity":0.0,"attachment":0.0,"label":"neutral"}
	if observer == subject or not _books.has(observer):
		return result
	var book: Book = _books[observer]
	result = book.opinion_of(subject,current_minute)
	var trust: float = result["trust"]
	var affinity: float = result["affinity"]
	var attachment: float = result["attachment"]
	var label: String = "neutral"
	if trust <= -60.0 or affinity <= -50.0:
		label = "hostile"
	elif trust <= -25.0 or affinity <= -20.0:
		label = "dislikes"
	elif trust >= 45.0 and affinity >= 40.0 and attachment >= 30.0:
		label = "close"
	elif trust >= 20.0 and affinity >= 15.0:
		label = "friend"
	elif trust >= 10.0:
		label = "trusts"
	result["label"] = label
	return result

func memories(observer: String) -> Array[Dictionary]:
	if not _books.has(observer):
		return []
	var book: Book = _books[observer]
	return book.memories()

func knows_death(observer: String, subject: String) -> bool:
	if not _books.has(observer):
		return false
	var book: Book = _books[observer]
	return book.knows_death(subject)

func notify(id: String, kind: String, actor: String, target: String,
		observers: Array[String], occurred_minute: int, apply_morale: bool = true) -> int:
	if id.is_empty() or not Catalog.EVENTS.has(kind) or occurred_minute < 0 or occurred_minute > current_minute:
		return 0
	if not _valid_participants(kind,actor,target):
		return 0
	var signature := [kind,actor,target,occurred_minute,apply_morale]
	if _signatures.has(id) and _signatures[id] != signature:
		return 0
	var effects: Array = Catalog.EVENTS[kind]
	var count: int = 0
	for observer in observers:
		if not _states.has(observer):
			continue
		var state: State = _states[observer]
		var book: Book = _books[observer]
		if not state.is_alive() or book.has_event(id):
			continue
		if kind == "death" and (observer == target or book.knows_death(target)):
			continue
		var subject: String = actor
		var scale: float = 0.0
		if kind == "shared_work" and observer == actor:
			subject = target
			scale = 1.0
		elif kind in ["external_promise_kept","external_promise_broken"]:
			scale = 1.0 if observer == actor or state.has_trait("empathetic") or state.has_trait("selfless") else 0.5
		elif kind.begins_with("aid_stranger") or kind.begins_with("refuse_stranger"):
			# Same choice, different witnesses. Scarcity creates a genuine disagreement.
			var altruistic := state.has_trait("empathetic") or state.has_trait("caring") or state.has_trait("selfless")
			var cautious := state.has_trait("frugal") or state.has_trait("anxious")
			if kind == "aid_stranger_scarce": scale = 1.0 if altruistic else (-0.75 if cautious else 0.0)
			elif kind == "refuse_stranger_scarce": scale = 0.35 if altruistic else (-0.5 if cautious else 0.0)
			else: scale = 1.0 if altruistic else (0.25 if kind == "aid_stranger" else 0.0)
		elif kind == "intro_sacrifice" and observer != actor:
			scale = 1.0
		elif observer == target and observer != actor and kind != "death":
			scale = 1.0
		var delta: float = float(effects[3]) * scale
		var grief: float = 0.0
		if kind == "death":
			subject = target
			var opinion := relationship(observer,target)
			var closeness: float = clampf((maxf(0.0,float(opinion["trust"])) + maxf(0.0,float(opinion["affinity"])) + float(opinion["attachment"])) / 300.0,0.0,1.0)
			grief = Catalog.GRIEF_MAX * (0.12 + 0.88 * closeness)
			delta = float(effects[3]) - Catalog.DEATH_MORALE_EXTRA * closeness
			if state.has_trait("empathetic"): delta *= 1.15
		elif delta < 0.0 and state.has_trait("pessimistic"):
			delta *= 1.15
		elif delta > 0.0 and state.has_trait("optimistic"):
			delta *= 1.15
		var memory := {
			"event_id":id,"kind":kind,"actor_id":actor,"target_id":target,"subject_id":subject,
			"occurred_minute":occurred_minute,"learned_minute":current_minute,
			"trust":float(effects[0])*scale,"affinity":float(effects[1])*scale,"attachment":float(effects[2])*scale,
			"days":effects[4],"floor":effects[5],"grief":grief,"morale_delta":delta if apply_morale else 0.0
		}
		if book.record(memory):
			count += 1
			if apply_morale:
				state.change_morale(delta)
	if count > 0:
		_signatures[id] = signature
	return count

func _valid_participants(kind: String, actor: String, target: String) -> bool:
	if kind in ["intro_crash","intro_shelter"]:
		return actor.is_empty() and target.is_empty()
	if kind == "intro_sacrifice":
		return not actor.is_empty() and target.is_empty()
	if kind == "death":
		if not actor.is_empty() or target.is_empty():
			return false
		if _states.has(target):
			var state: State = _states[target]
			return not state.is_alive()
		return true
	return not actor.is_empty() and not target.is_empty() and actor != target

func apply_intro_memories(observers: Array[String], minute: int, fallen: String = "intro_fallen_npc", decoy: String = "intro_decoy_npc") -> int:
	if minute != current_minute or fallen.is_empty() or decoy.is_empty() or fallen == decoy:
		return 0
	if _states.has(fallen) or _states.has(decoy):
		return 0
	var count: int = 0
	count += notify("intro:crash","intro_crash","","",observers,minute,false)
	count += notify("intro:fallen","death","",fallen,observers,minute,false)
	count += notify("intro:decoy","intro_sacrifice",decoy,"",observers,minute,false)
	count += notify("intro:shelter","intro_shelter","","",observers,minute,false)
	return count

func snapshot() -> Dictionary:
	var history: Dictionary = {}
	for id in _books:
		history[id] = memories(id)
	return {"current_minute":current_minute,"memories":history,"event_signatures":_signatures.duplicate(true)}
