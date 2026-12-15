extends Node
## Session launch and local save slots. New checkpoints never replay history.
const Store = preload("res://scripts/saving/slot_store.gd")
const Session = preload("res://scripts/core/preview_session.gd")
const LEGACY_PATH := "user://preview_session.dat"
const VERSION := 2
const Rules = preload("res://scripts/core/campaign_rules.gd")
const MANUAL_SLOTS := ["manual_1","manual_2","manual_3","manual_4","manual_5"]
const AUTOSAVE_MINUTES := 60
var store := Store.new()
var pending: Dictionary = {}
var last_error: String = ""
var last_notice: String = ""

func new_game(seed_value: int,profiles: Array[Dictionary],house: String,ironman: bool = false,difficulty: String = Rules.DEFAULT,tutorial_enabled: bool = true) -> bool:
	if ironman and store.exists("ironman"):
		last_error = "Сначала завершите или удалите существующую кампанию Ironman."
		return false
	var identity := Crypto.new().generate_random_bytes(32).hex_encode()
	var candidate := {"campaign_id":identity,"critical_pause_enabled":true,"version":VERSION,"seed":seed_value,"profiles":profiles.duplicate(true),"house":house,"minute":0,"speed":1,"ironman":ironman,"difficulty":difficulty,"tutorial_enabled":tutorial_enabled}
	if not valid(candidate):
		last_error = "Не удалось создать кампанию: проверьте состав группы и убежище."
		return false
	pending = candidate
	last_error = ""
	last_notice = ""
	return true

func valid(data: Variant) -> bool:
	if not data is Dictionary: return false
	if not data.get("ironman",false) is bool: return false
	if not Rules.valid_id(data.get("difficulty",Rules.DEFAULT)): return false
	if not data.get("tutorial_enabled",false) is bool: return false
	if not data.get("critical_pause_enabled",false) is bool: return false
	if data.has("campaign_id") and not Rules.valid_campaign_id(data["campaign_id"]): return false
	if data.has("slot") and bool(data.get("ironman",false)) != (data["slot"] == "ironman"): return false
	if data.get("version") not in [1,VERSION] or data.get("house") not in ["preview_house","family_house","village_cottage"]: return false
	if typeof(data.get("seed")) != TYPE_INT or typeof(data.get("minute")) != TYPE_INT: return false
	if data["minute"] < 0 or data["minute"] > Rules.DURATION_MINUTES or data.get("speed") not in [1,2,4]: return false
	var profiles = data.get("profiles")
	if not profiles is Array or profiles.size() < 4 or profiles.size() > 6: return false
	if profiles.size() != 4 and (data.get("version") != VERSION or not data.has("state")): return false
	var ids: Dictionary = {}
	for p in profiles:
		if not p is Dictionary or not p.get("id") is String or p["id"].is_empty() or ids.has(p["id"]): return false
		for key in ["first_name","last_name","profession_name","sex","childhood","adulthood"]:
			if not p.get(key) is String: return false
		for key in ["skills","interests","appearance"]:
			if not p.get(key) is Dictionary: return false
			if key in ["skills","interests"]:
				for value in p[key].values():
					if typeof(value) != TYPE_INT or value < 0 or value > 20: return false
		for key in ["positive_traits","negative_traits","mixed_traits","health_conditions"]:
			if not p.get(key) is Array: return false
			for trait_id in p[key]:
				if not trait_id is String: return false
		if typeof(p.get("age")) != TYPE_INT or p["age"] < 18 or p["age"] > 65: return false
		ids[p["id"]] = true
	if data["version"] == VERSION:
		if not data.has("state"): return data["minute"] == 0 and not data.has("slot")
		if not data["state"] is Dictionary: return false
		var clock = data["state"].get("clock")
		if not clock is Dictionary or clock.get("minute") != data["minute"] or clock.get("speed") != data["speed"]: return false
		if data.has("view"):
			var view = data["view"]
			if not view is Dictionary or view.get("zone") not in ["home","site"] or not view.get("camera_position") is Vector3 or not view["camera_position"].is_finite() or not view.get("camera_rotation") is Vector3 or not view["camera_rotation"].is_finite(): return false
			if view["camera_position"].length()>1000.0:return false
			if not view.get("fov") is float or not is_finite(view["fov"]) or view["fov"] < 24.0 or view["fov"] > 70.0 or not view.get("selected") is Array: return false
			var selected_ids: Dictionary={}
			for id in view["selected"]:
				if not id is String or not ids.has(id) or selected_ids.has(id):return false
				selected_ids[id]=true
		return true
	var commands = data.get("commands")
	if not commands is Array or commands.size() > 20000: return false
	var previous: int = 0
	for cmd in commands:
		if not cmd is Dictionary or typeof(cmd.get("minute")) != TYPE_INT or cmd["minute"] < previous or cmd["minute"] > data["minute"]: return false
		if cmd.get("kind") not in ["order","depart","exit","cancel"]: return false
		if cmd["kind"] in ["order","cancel"] and not ids.has(cmd.get("actor")): return false
		if cmd["kind"] == "order" and (not cmd.get("action") is String or typeof(cmd.get("append")) != TYPE_BOOL): return false
		if cmd["kind"] == "depart":
			if cmd.get("location") != "preview_shop" or not cmd.get("members") is Array or cmd["members"].is_empty() or cmd["members"].size() > 4: return false
			var seen: Dictionary = {}
			for id in cmd["members"]:
				if not ids.has(id) or seen.has(id): return false
				seen[id] = true
		if cmd["kind"] == "exit" and not cmd.get("trip") is String: return false
		previous = cmd["minute"]
	return true

func slot_label(slot: String) -> String:
	if slot == "auto": return "Автосохранение"
	if slot == "ironman": return "Железный человек"
	if slot == "legacy": return "Старое сохранение (формат 1)"
	return "Слот "+slot.trim_prefix("manual_")

func _legacy() -> Dictionary:
	for path in [LEGACY_PATH,LEGACY_PATH+".bak"]:
		if not FileAccess.file_exists(path): continue
		var f := FileAccess.open(path,FileAccess.READ)
		if f == null or f.get_length() > Store.MAX_BYTES: continue
		var data = f.get_var(false)
		f.close()
		if valid(data) and data["version"] == 1: return data
	return {}

func _candidates(slot: String) -> Array[Dictionary]:
	if slot == "legacy":
		var old := _legacy()
		return [] if old.is_empty() else [{"data":old,"recovered":false}]
	var result: Array[Dictionary] = []
	for candidate in store.candidates(slot):
		var data: Dictionary = candidate["data"]
		if data.get("version") == VERSION and data.has("state") and typeof(data.get("saved_at")) == TYPE_INT and valid(data): result.append(candidate)
	return result

func slot_info(slot: String) -> Dictionary:
	var candidates := _candidates(slot)
	var label := slot_label(slot)
	if candidates.is_empty():
		return {"id":slot,"title":label,"exists":store.exists(slot),"available":false,"detail":"Повреждено или несовместимо" if store.exists(slot) else "Пустой слот","saved_at":0}
	var data: Dictionary = candidates[0]["data"]
	var date: int = int(data.get("saved_at",0))
	var stamp: int = int(data.get("saved_at_ms",date*1000))
	var m: int = data["minute"]
	var alive: int = 4
	if data.has("state"):
		var states = data["state"].get("survivors",{})
		if states is Dictionary:
			alive = 0
			for s in states.values():
				if s is Dictionary and float(s.get("health",0)) > 0.0: alive += 1
	var detail: String = "День %d · %02d:%02d · живых %d" % [floori(float(m)/1440.0)+1,floori(float(m%1440)/60.0),m%60,alive]
	detail += " · "+str(Rules.preset(str(data.get("difficulty",Rules.DEFAULT)))["title"])
	if date > 0: detail += " · "+Time.get_datetime_string_from_unix_time(date,true)+" UTC"
	if candidates[0]["recovered"]: detail += " · восстановление после сбоя" if candidates[0].get("source")=="temporary" else " · резервная копия"
	return {"id":slot,"title":label,"exists":true,"available":true,"detail":detail,"saved_at":stamp}

func slots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for slot in Store.SLOTS: result.append(slot_info(slot))
	if not _legacy().is_empty(): result.append(slot_info("legacy"))
	return result

func latest_slot() -> String:
	var latest: String = ""
	var stamp: int = -1
	for info in slots():
		if info["available"] and int(info["saved_at"]) > stamp:
			stamp = info["saved_at"]
			latest = info["id"]
	return latest

func read_save() -> Dictionary:
	var slot := latest_slot()
	if slot.is_empty(): return {}
	var data := _candidates(slot)
	return {} if data.is_empty() else data[0]["data"]

func _restore_candidate(data: Dictionary) -> bool:
	var candidate: Node
	if data.get("house") == "village_cottage": candidate = preload("res://scripts/house/cottage_session.gd").new()
	else: candidate = preload("res://scripts/house/house_session.gd").new() if data.get("house") == "family_house" else Session.new()
	var ok: bool = candidate.restore(data)
	candidate.free()
	return ok

func load_game(slot: String = "") -> bool:
	last_notice = ""
	last_error = ""
	pending.clear()
	var candidates: Array[Dictionary] = []
	if slot.is_empty():
		# Continue may fall back across slots, not just to the backup of the newest.
		for id in Store.SLOTS: candidates.append_array(_candidates(id))
		candidates.append_array(_candidates("legacy"))
		candidates.sort_custom(func(a,b):
			var x: Dictionary = a["data"]
			var y: Dictionary = b["data"]
			var tx: int = int(x.get("saved_at_ms",int(x.get("saved_at",0))*1000))
			var ty: int = int(y.get("saved_at_ms",int(y.get("saved_at",0))*1000))
			if tx != ty: return tx > ty
			if bool(a["recovered"]) != bool(b["recovered"]): return not bool(a["recovered"])
			return str(x.get("slot","legacy")) < str(y.get("slot","legacy")))
	else:
		candidates = _candidates(slot)
	if candidates.is_empty():
		last_error = "Нет доступных сохранений."
		return false
	for i in range(candidates.size()):
		var candidate: Dictionary = candidates[i]
		var data: Dictionary = candidate["data"]
		if not _restore_candidate(data): continue
		pending = data.duplicate(true)
		if candidate["recovered"]: last_notice = "Восстановлено полностью записанное временное сохранение после сбоя." if candidate.get("source")=="temporary" else "Загружена резервная копия."
		elif i > 0: last_notice = "Последнее сохранение недоступно. Загружено более раннее."
		if data["version"] == 1: last_notice = "Старый формат загружен. Сохраните игру в новом слоте."
		return true
	last_error = "Не удалось восстановить сохранение. Текущая игра не изменена."
	return false

func autosave_game(data: Dictionary) -> bool:
	# Automatic writes must never replace a checkpoint from another campaign.
	var slot := "ironman" if bool(data.get("ironman",false)) else "auto"
	if store.exists(slot):
		var previous := _candidates(slot)
		if previous.is_empty() or Rules.campaign_identity(previous[0]["data"]) != Rules.campaign_identity(data):
			last_error = "Автосохранение занято другой кампанией или повреждено. Выберите слот вручную."
			return false
	return save_game(data,slot)

func save_game(data: Dictionary,slot: String = "manual_1") -> bool:
	last_error = ""
	if bool(data.get("ironman",false)) != (slot == "ironman"):
		last_error = "Для Ironman используется только отдельный слот."
		return false
	if slot not in Store.SLOTS or data.get("version") != VERSION or not data.has("state") or not valid(data):
		last_error = "Некорректное состояние или слот."
		return false
	if not _restore_candidate(data):
		last_error = "Состояние не прошло проверку восстановления. Старый файл сохранён."
		return false
	var payload := data.duplicate(true)
	payload["slot"] = slot
	var now: float = Time.get_unix_time_from_system()
	payload["saved_at"] = int(now)
	payload["saved_at_ms"] = int(now*1000.0)
	var primary: Dictionary = store.read_file(store._path(slot))
	var keep_primary: bool = not primary.is_empty() and primary.get("slot") == slot and primary.get("version") == VERSION and primary.has("state") and valid(primary) and _restore_candidate(primary)
	var protected_suffix: String=""
	if not keep_primary:
		for candidate in _candidates(slot):
			if candidate.get("source")=="temporary" and _restore_candidate(candidate["data"]):
				protected_suffix=str(candidate.get("suffix",""))
				break
	if not store.write(slot,payload,keep_primary,protected_suffix):
		last_error = "Не удалось записать файл сохранения."
		return false
	return true

func delete_slot(slot: String) -> bool:
	return store.erase(slot)
