extends SceneTree
const Session = preload("res://scripts/core/preview_session.gd")
const Roster = preload("res://scripts/characters/starting_roster.gd")
const Launch = preload("res://scripts/core/session_launch.gd")
const Store = preload("res://scripts/saving/slot_store.gd")
const Snapshot = preload("res://scripts/saving/session_snapshot.gd")
var failures: int = 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	var r := Roster.new(42)
	var data := {"version":2,"seed":42,"profiles":r.snapshot(),"house":"preview_house","minute":0,"speed":1}
	var a := Session.new()
	root.add_child(a)
	check(a.restore(data),"new game")
	var id: String = r.member(0).id
	check(a.apply_command({"kind":"order","actor":id,"action":"shelf|eat|0","append":false}),"order")
	a.clock.advance(1.0)
	check(not a.group.ai.snapshot(id)["active"].is_empty(),"active order")
	# Values modified directly, intentionally absent from any replay history.
	a.group.get_state(id).morale = 43.125
	a.home.shelter.stock.add("wood",7)
	a.clock.set_speed(4)
	a.clock.advance(0.125)
	a.clock.toggle_tactical_pause()
	var saved := a.save_data()
	check(saved["version"] == 2 and not saved.has("commands"),"direct checkpoint")
	var decoded = bytes_to_var(var_to_bytes(saved))
	var copy := Session.new()
	root.add_child(copy)
	check(copy.restore(decoded),"binary roundtrip")
	check(Snapshot.capture(a) == Snapshot.capture(copy),"exact full snapshot")
	check(copy.clock.tactical_paused and copy.clock._fraction == a.clock._fraction,"clock fraction and pause")
	check(copy.group.get_state(id).morale == 43.125,"non-replay state")
	a.clock.toggle_tactical_pause()
	copy.clock.toggle_tactical_pause()
	for i in range(120):
		a.clock.advance(0.25)
		copy.clock.advance(0.25)
	check(Snapshot.capture(a) == Snapshot.capture(copy),"identical continuation")
	var broken: Dictionary = saved.duplicate(true)
	broken["state"]["survivors"][id]["health"] = -10.0
	var invalid := Session.new()
	root.add_child(invalid)
	check(not invalid.restore(broken),"invalid health rejected")
	invalid.free()
	var invalid_token: Dictionary=saved.duplicate(true)
	invalid_token.state.ai.agents[id].active.token="wrong_actor:1"
	var token_probe:=Session.new()
	root.add_child(token_probe)
	check(not token_probe.restore(invalid_token),"wrong active owner token rejected")
	token_probe.free()
	var launch := Launch.new()
	root.add_child(launch)
	launch.store.directory = "user://test_save_system_%d" % Time.get_ticks_usec()
	check(launch.save_game(saved,"manual_1"),"write first slot")
	check(launch.save_game(a.save_data(),"manual_2"),"write separate slot")
	check(launch.save_game(a.save_data(),"auto"),"write auto")
	check(launch.slot_info("manual_1")["available"],"metadata")
	check(launch.load_game("manual_1"),"preflight file load")
	check(launch.pending.get("state",{}) == saved["state"],"load exact checkpoint")
	check(launch.save_game(a.save_data(),"manual_1"),"overwrite")
	var path: String = launch.store._path("manual_1")
	var f := FileAccess.open(path,FileAccess.WRITE)
	if f != null:
		f.store_string("incomplete")
		f.close()
	else: check(false,"corruption setup")
	check(launch.load_game("manual_1"),"backup recovery")
	check(launch.pending.get("state",{}) == saved["state"],"previous snapshot recovered")
	check(not launch.last_notice.is_empty(),"recovery notice")
	check(launch.save_game(a.save_data(),"manual_1"),"overwrite damaged primary")
	check(launch.load_game("manual_2"),"other slot unaffected")
	# A checksum-valid but semantically invalid primary must not replace a good backup.
	check(launch.save_game(saved,"manual_3"),"backup test first")
	var malformed: Dictionary = saved.duplicate(true)
	malformed["state"]["survivors"][id]["health"] = -10.0
	malformed["slot"] = "manual_3"
	malformed["saved_at"] = 9999999999
	malformed["saved_at_ms"] = 9999999999000
	check(launch.store.write("manual_3",malformed),"inject invalid state")
	check(launch.load_game(),"continue skips invalid newest checkpoint")
	check(launch.save_game(a.save_data(),"manual_3"),"replace invalid primary")
	check(launch.store.candidates("manual_3").size() == 2,"backup retained")
	var retained: Dictionary = launch.store.candidates("manual_3")[1]["data"]
	check(retained["state"] == saved["state"],"invalid primary never becomes backup")
	# Simulate a crash after a complete staging write but before promotion.
	check(launch.save_game(saved,"manual_4"),"interrupted write fixture")
	var crash_path:String=launch.store._path("manual_4")
	check(DirAccess.rename_absolute(ProjectSettings.globalize_path(crash_path),ProjectSettings.globalize_path(crash_path+".tmp"))==OK,"simulate missing primary")
	check(launch.slot_info("manual_4")["available"] and launch.load_game("manual_4"),"verified temporary checkpoint recovered")
	check(launch.pending.get("state",{})==saved["state"] and "временное" in launch.last_notice,"recovery is explicit and exact")
	check(launch.save_game(a.save_data(),"manual_4"),"write after interrupted checkpoint")
	check(not FileAccess.file_exists(crash_path+".tmp") and not FileAccess.file_exists(crash_path+".stage"),"promotion cleans temporary files")
	check(launch.load_game("manual_4") and launch.pending["state"]==a.save_data()["state"],"new checkpoint survives recovery")
	var recovery_candidates:=launch.store.candidates("manual_4")
	check(recovery_candidates.size()==2 and recovery_candidates[1]["source"]=="backup" and recovery_candidates[1]["data"]["state"]==saved["state"],"verified recovery retained as backup")
	check(not launch.save_game(saved,"../outside"),"slot whitelist")
	check(not launch.load_game("manual_5"),"missing slot")
	check(launch.pending.is_empty(),"failed load clears pending")
	for slot in Store.SLOTS: check(launch.delete_slot(slot),"delete "+slot)
	check(not launch.slot_info("manual_1")["exists"],"delete backup too")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(launch.store.directory))
	launch.free()
	copy.free()
	a.free()
	print("Save system tests: failures=",failures)
	quit(0 if failures == 0 else 1)
