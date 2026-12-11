extends SceneTree
const City = preload("res://scripts/world/city_locations.gd")
const Session = preload("res://scripts/core/preview_session.gd")
const Roster = preload("res://scripts/characters/starting_roster.gd")
var failures := 0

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
	check(a.restore(data),"session")
	check(a.world.expeditions.location_ids().size() == 11,"11 destinations")
	check(City.base_minutes(City.SHOP) == 15,"shop calibration")
	check(City.travel_estimate(20,1.0,0.0) == 35,"weather estimate")
	for id in City.CONTENT:
		var loc = a.world.expeditions.location(id)
		check(loc != null and loc.site.container_ids().size() == 2,"persistent site "+id)
		check(loc.public_info()["known_stock"].is_empty(),"unsearched loot hidden")
	var target := "e82c31f9-520f-47ba-861c-e4b4efa58130"
	var actor: String = r.member(0).id
	check(a.apply_command({"kind":"depart","location":target,"members":[actor]}),"new location order")
	check(a.apply_command({"kind":"recall","trip":""}),"cancel gathering")
	check(a.pending_departure.is_empty(),"gather cancelled")
	var loc = a.world.expeditions.location(target)
	check(loc.site.search("shop_box"),"search reveals")
	check(loc.public_info()["known_stock"].has("fuel"),"thematic loot")
	check(loc.site.take("shop_box","fuel",1),"finite loot")
	var trip: String = a.world.expeditions.start(target,[actor],[],20)
	check(not trip.is_empty(),"timed route")
	for minute in range(1,6): a.world.expeditions.step(minute)
	check(a.world.expeditions.trip(trip)["remaining"] == 15,"five minutes travelled")
	check(a.world.expeditions.recall(trip) and a.world.expeditions.trip(trip)["remaining"] == 5,"recall uses distance travelled")
	# Return to a consistent simulation clock before testing session snapshots.
	a.free()
	a = Session.new()
	root.add_child(a)
	check(a.restore(data),"new session for snapshot")
	loc = a.world.expeditions.location(target)
	loc.site.search("shop_box")
	loc.site.take("shop_box","fuel",1)
	var b := Session.new()
	root.add_child(b)
	var saved := a.save_data()
	check(b.restore(saved),"restore full city")
	check(b.world.expeditions.location(target).site.snapshot() == loc.site.snapshot(),"depletion preserved")
	var old: Dictionary = saved.duplicate(true)
	old["state"].erase("city_version")
	for id in City.CONTENT: old["state"]["locations"].erase(id)
	var c := Session.new()
	root.add_child(c)
	check(c.restore(old) and c.world.expeditions.location_ids().size() == 11,"migrate old city")
	c.free()
	b.free()
	a.free()
	print("City expedition tests: failures=",failures)
	quit(0 if failures == 0 else 1)
