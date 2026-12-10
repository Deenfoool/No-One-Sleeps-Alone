extends SceneTree
const Session = preload("res://scripts/core/preview_session.gd")
const Roster = preload("res://scripts/characters/starting_roster.gd")
var failures: int = 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var r := Roster.new(42)
	var data := {"version":1,"seed":42,"profiles":r.snapshot(),"house":"preview_house","minute":0,"commands":[],"speed":1}
	var a := Session.new()
	root.add_child(a)
	check(a.restore(data),"new session")
	var id: String = r.member(0).id
	check(a.apply_command({"kind":"order","actor":id,"action":"shelf|eat|0","append":false}),"real order")
	for i in range(25): a.clock.advance(1.0)
	var saved := a.save_data()
	var b := Session.new()
	root.add_child(b)
	check(b.restore(saved),"replay")
	check(a.home.shelter.snapshot() == b.home.shelter.snapshot(),"stock and room state restored")
	check(a.weather.weather.snapshot() == b.weather.weather.snapshot(),"weather restored")
	check(a.positions == b.positions,"positions restored")
	for p in a.profiles:
		check(a.group.get_state(p["id"]).snapshot() == b.group.get_state(p["id"]).snapshot(),"survivor restored")
		check(a.group.ai.snapshot(p["id"]) == b.group.ai.snapshot(p["id"]),"AI restored")
	a.free()
	b.free()
	print("Preview session tests: failures=",failures)
	quit(0 if failures == 0 else 1)

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
