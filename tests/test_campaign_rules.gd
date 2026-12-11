extends SceneTree
const Rules = preload("res://scripts/core/campaign_rules.gd")
const Roster = preload("res://scripts/characters/starting_roster.gd")
const Session = preload("res://scripts/core/preview_session.gd")
const Launch = preload("res://scripts/core/session_launch.gd")
const Snapshot = preload("res://scripts/saving/session_snapshot.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	var r := Roster.new(42)
	var launch := Launch.new()
	var previous_meals := 100
	var previous_temperature := 100.0
	for difficulty in Rules.ORDER:
		check(launch.new_game(42,r.snapshot(),"preview_house",false,difficulty),"valid launch "+difficulty)
		var data := launch.pending.duplicate(true)
		var a := Session.new()
		root.add_child(a)
		check(a.restore(data),"new campaign "+difficulty)
		var meals: int = a.home.shelter.stock.amount("meal")
		check(meals < previous_meals,"ordered starting stock "+difficulty)
		previous_meals = meals
		check(a.weather.weather.temperature < previous_temperature,"ordered climate "+difficulty)
		previous_temperature = a.weather.weather.temperature
		check(a.home.shelter.stock.amount("ammo") == 0,"no free ammo")
		var loc = a.world.expeditions.location("preview_shop")
		check(loc.site._containers["shop_shelf"]["stock"].amount("meal") == Rules.site_stock(difficulty,{"meal":8})["meal"],"container stock matches policy")
		check(loc.supplies.amount("meal") == 0,"container allocation does not duplicate stock")
		var saved := a.save_data()
		var b := Session.new()
		root.add_child(b)
		check(b.restore(saved),"restore "+difficulty)
		check(b.difficulty == difficulty,"difficulty persisted")
		check(Snapshot.capture(a) == Snapshot.capture(b),"exact checkpoint")
		for i in range(60):
			a.clock.advance(1.0)
			b.clock.advance(1.0)
		check(Snapshot.capture(a) == Snapshot.capture(b),"deterministic continuation "+difficulty)
		a.free()
		b.free()
	check(not launch.new_game(42,r.snapshot(),"preview_house",false,"invalid"),"invalid difficulty rejected")
	var legacy := {"version":2,"seed":42,"profiles":r.snapshot(),"house":"preview_house","minute":0,"speed":1}
	check(launch.valid(legacy),"old format accepted")
	var old := Session.new()
	root.add_child(old)
	check(old.restore(legacy) and old.difficulty == Rules.DEFAULT,"legacy default")
	old.free()
	check(Rules.remaining_days(0) == 30 and Rules.remaining_days(1439) == 30 and Rules.remaining_days(1440) == 29,"day boundaries")
	check(Rules.remaining_days(43199) == 1 and Rules.remaining_days(43200) == 0 and Rules.remaining_days(44000) == 0,"deadline boundary")
	launch.free()
	print("Campaign rules tests: failures=",failures)
	quit(0 if failures == 0 else 1)
