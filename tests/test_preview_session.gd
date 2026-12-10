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
	check(b.restore(saved),"direct restore")
	check(a.home.shelter.snapshot() == b.home.shelter.snapshot(),"stock and room state restored")
	check(a.weather.weather.snapshot() == b.weather.weather.snapshot(),"weather restored")
	check(a.positions == b.positions,"positions restored")
	for p in a.profiles:
		check(a.group.get_state(p["id"]).snapshot() == b.group.get_state(p["id"]).snapshot(),"survivor restored")
		check(a.group.ai.snapshot(p["id"]) == b.group.ai.snapshot(p["id"]),"AI restored")
	a.free()
	b.free()
	test_trip(data)
	print("Preview session tests: failures=",failures)
	quit(0 if failures == 0 else 1)

func test_trip(data: Dictionary) -> void:
	var a := Session.new()
	root.add_child(a)
	check(a.restore(data),"trip setup")
	var id: String = a.profiles[0]["id"]
	check(a.apply_command({"kind":"depart","location":"preview_shop","members":[id]}),"depart command")
	for i in range(100):
		a.clock.advance(1.0)
		if a.actor_zone(id) == "site": break
	check(a.actor_zone(id) == "site","group reaches playable site")
	if a.actor_zone(id) == "site":
		check(a.apply_command({"kind":"order","actor":id,"action":"site:loot|shop_shelf|search","append":false}),"search command")
		for i in range(25): a.clock.advance(1.0)
		var loc = a.world.expeditions.location("preview_shop")
		check(loc.site.container_info("shop_shelf")["searched"],"real search")
		check(a.apply_command({"kind":"order","actor":id,"action":"site:loot|shop_shelf|take:meal","append":false}),"take command")
		for i in range(10): a.clock.advance(1.0)
		var trip: String = a.world.expeditions.trip_of(id)
		check(a.world.expeditions.trip(trip)["cargo"].get("meal",0) == 1,"cargo collected")
		check(a.apply_command({"kind":"exit","trip":trip}),"return command")
		for i in range(50):
			a.clock.advance(1.0)
			if a.actor_zone(id) == "home": break
		check(a.actor_zone(id) == "home","group returns")
	var b := Session.new()
	root.add_child(b)
	check(b.restore(a.save_data()),"trip restore")
	check(a.world.expeditions.snapshot() == b.world.expeditions.snapshot(),"site and trip state restored")
	check(a.home.shelter.snapshot() == b.home.shelter.snapshot(),"home resources restored")
	a.free()
	b.free()

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
