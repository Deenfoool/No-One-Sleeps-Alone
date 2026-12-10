extends Node
## Technical-session launch payload and one local replay save slot.
const PATH := "user://preview_session.dat"
const VERSION := 1
var pending: Dictionary = {}
var last_error: String = ""

func new_game(seed_value: int,profiles: Array[Dictionary],house: String) -> void:
	pending = {"version":VERSION,"seed":seed_value,"profiles":profiles.duplicate(true),"house":house,"minute":0,"commands":[],"speed":1}

func valid(data: Variant) -> bool:
	if not data is Dictionary: return false
	if data.get("version") != VERSION or data.get("house") != "preview_house": return false
	if typeof(data.get("seed")) != TYPE_INT or typeof(data.get("minute")) != TYPE_INT: return false
	if data["minute"] < 0 or data["minute"] > 43200 or data.get("speed") not in [1,2,4]: return false
	var profiles = data.get("profiles")
	var commands = data.get("commands")
	if not profiles is Array or profiles.size() != 4 or not commands is Array or commands.size() > 20000: return false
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
			for trait in p[key]:
				if not trait is String: return false
		if typeof(p.get("age")) != TYPE_INT or p["age"] < 18 or p["age"] > 65: return false
		ids[p["id"]] = true
	var previous: int = 0
	for cmd in commands:
		if not cmd is Dictionary or typeof(cmd.get("minute")) != TYPE_INT or cmd["minute"] < previous or cmd["minute"] > data["minute"]: return false
		if cmd.get("kind") not in ["order","depart","exit","cancel"]: return false
		if cmd["kind"] in ["order","cancel"] and not ids.has(cmd.get("actor")): return false
		if cmd["kind"] == "order" and (not cmd.get("action") is String or typeof(cmd.get("append")) != TYPE_BOOL): return false
		if cmd["kind"] == "depart":
			if cmd.get("location") != "preview_shop" or not cmd.get("members") is Array or cmd["members"].is_empty() or cmd["members"].size() > 4: return false
			var members_seen: Dictionary = {}
			for id in cmd["members"]:
				if members_seen.has(id): return false
				members_seen[id] = true
			for id in cmd["members"]:
				if not ids.has(id): return false
		if cmd["kind"] == "exit" and not cmd.get("trip") is String: return false
		previous = cmd["minute"]
	return true

func read_save() -> Dictionary:
	for path in [PATH,PATH+".bak"]:
		if not FileAccess.file_exists(path): continue
		var f := FileAccess.open(path,FileAccess.READ)
		if f == null or f.get_length() > 16000000: continue
		var data = f.get_var(false)
		f.close()
		if valid(data): return data
	return {}

func load_game() -> bool:
	pending = read_save()
	return not pending.is_empty()

func save_game(data: Dictionary) -> bool:
	if not valid(data): return false
	var f := FileAccess.open(PATH+".tmp",FileAccess.WRITE)
	if f == null: return false
	f.store_var(data,false)
	f.flush()
	var ok: bool = f.get_error() == OK
	f.close()
	if not ok: return false
	if FileAccess.file_exists(PATH):
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH),ProjectSettings.globalize_path(PATH+".bak")) != OK: return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH+".tmp"),ProjectSettings.globalize_path(PATH)) == OK
