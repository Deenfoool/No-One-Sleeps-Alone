extends SceneTree
const Launch = preload("res://scripts/core/session_launch.gd")
const Session = preload("res://scripts/core/preview_session.gd")
const Roster = preload("res://scripts/characters/starting_roster.gd")
const Rules = preload("res://scripts/core/campaign_rules.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	var launch := Launch.new()
	root.add_child(launch)
	launch.store.directory = "user://test_campaign_checkpoint_%d" % Time.get_ticks_usec()
	var roster := Roster.new(42)
	check(launch.new_game(42,roster.snapshot(),"preview_house"),"first campaign")
	var a := Session.new()
	root.add_child(a)
	check(a.restore(launch.pending),"first session")
	check(a.critical.enabled,"new campaigns default critical pause")
	check(Rules.valid_campaign_id(a.campaign_id),"valid identity")
	check(launch.autosave_game(a.save_data()),"initial checkpoint")
	check(launch.autosave_game(a.save_data()),"same campaign auto")
	check(launch.new_game(42,roster.snapshot(),"preview_house"),"second campaign same seed")
	var b := Session.new()
	root.add_child(b)
	check(b.restore(launch.pending),"second session")
	check(a.campaign_id != b.campaign_id,"unique despite same seed")
	check(not launch.autosave_game(b.save_data()),"foreign autosave rejected")
	check(launch.load_game("auto") and launch.pending["campaign_id"] == a.campaign_id,"first checkpoint preserved")
	check(launch.save_game(b.save_data(),"manual_1"),"second campaign manual save")
	check(launch.save_game(b.save_data(),"auto"),"explicit overwrite allowed")
	check(launch.autosave_game(b.save_data()),"second campaign now owns auto")
	check(launch.load_game("auto") and launch.pending["campaign_id"] == b.campaign_id,"second checkpoint persisted")
	var bad := b.save_data()
	bad["campaign_id"] = "invalid"
	check(not launch.valid(bad),"invalid id rejected")
	check(launch.delete_slot("auto") and launch.delete_slot("manual_1"),"cleanup")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(launch.store.directory))
	b.free()
	a.free()
	launch.free()
	print("Campaign checkpoint tests: failures=",failures)
	quit(0 if failures == 0 else 1)
