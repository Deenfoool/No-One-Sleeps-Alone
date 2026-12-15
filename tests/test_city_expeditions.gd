extends SceneTree
const City = preload("res://scripts/world/city_locations.gd")
const Session = preload("res://scripts/core/preview_session.gd")
const Roster = preload("res://scripts/characters/starting_roster.gd")
const House = preload("res://scripts/house/house_session.gd")
const Cottage = preload("res://scripts/house/cottage_session.gd")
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
	check_authored(House,"family_house")
	check_authored(Cottage,"village_cottage")
	print("City expedition tests: failures=",failures)
	quit(0 if failures == 0 else 1)

# Exercise the common world handoff without pretending to test physical collision.
# Physical arrival is injected at the authored anchor; the separate scene test covers routes.
func check_authored(script: GDScript,house_id: String) -> void:
	var a = script.new()
	root.add_child(a)
	var data := {"version":2,"seed":42,"profiles":Roster.new(42).snapshot(),"house":house_id,"minute":0,"speed":1}
	if not a.restore(data):
		check(false,house_id+" session setup")
		a.free()
		return
	a.critical.enabled=false
	var id: String = a.profiles[0].id
	var state = a.group.get_state(id)
	state.health=100;state.energy=90;state.satiety=90;state.hydration=90;state.body_temperature=36.8;state.fear=0
	var target := City.SHOP_RUNTIME
	var members: Array[String] = [id]
	check(a.expedition_blocker().is_empty(),house_id+" exit enabled")
	check(not a._actor_at_exit(id,"home"),house_id+" starts away from exit")
	var accepted: bool = a.apply_command({"kind":"depart","location":target,"members":members})
	check(accepted,house_id+" queues expedition")
	if not accepted:
		a.free()
		return
	a.clock.set_tactical_pause(false)
	a.clock.advance(1.0)
	check(a.actor_zone(id)=="home" and not a.pending_departure.is_empty(),house_id+" awaits physical arrival")
	a.positions3d[id]=a._home_exit_position()
	a.positions[id]=Vector2(a.positions3d[id].x,a.positions3d[id].z)
	if a.travel3d.has(id):a.report_physical_arrival(id,true)
	a.clock.advance(1.0)
	check(a.actor_zone(id)=="road" and a.active_trip().get("phase","")=="outbound",house_id+" leaves only after reaching physical exit")
	if a.active_trip().is_empty():
		a.free()
		return
	var trip: String = a.active_trip()["id"]
	var save: Dictionary = a.save_data()
	var restored = script.new()
	root.add_child(restored)
	check(restored.restore(save),house_id+" outbound snapshot restores")
	if restored.initialized:check(restored.actor_zone(id)=="road",house_id+" away zone persisted")
	restored.free()
	for i in range(120):
		if a.actor_zone(id)=="site":break
		a.clock.set_tactical_pause(false)
		a.clock.advance(1.0)
	check(a.actor_zone(id)=="site",house_id+" arrives at expedition")
	if a.actor_zone(id)=="site":
		check(a.apply_command({"kind":"exit","trip":trip}),house_id+" orders return")
		for i in range(120):
			if a.actor_zone(id)=="home":break
			a.clock.set_tactical_pause(false)
			a.clock.advance(1.0)
		check(a.actor_zone(id)=="home",house_id+" returns")
		check(a.positions3d[id].is_equal_approx(a._home_exit_position()),house_id+" returns at authored entrance")
		check(a.home.actions.location(id)==a._home_entry_room(),house_id+" correct entrance room")
	a.free()
