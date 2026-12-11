extends SceneTree
const Session = preload("res://scripts/core/preview_session.gd")
const Roster = preload("res://scripts/characters/starting_roster.gd")
const Launch = preload("res://scripts/core/session_launch.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var roster := Roster.new(42)
	var a := Session.new()
	root.add_child(a)
	check(a.restore({"version":2,"seed":42,"profiles":roster.snapshot(),"house":"preview_house","minute":0,"speed":1}),"start")
	for p in a.profiles:
		var state = a.group.get_state(p["id"])
		state.health = 100.0
		state.energy = 95.0
		state.satiety = 95.0
		state.hydration = 95.0
		state.body_temperature = 37.0
		a.group.ai.configure(p["id"],true,false)
	var actor: String = roster.member(0).id
	var candidate := "refugee_1"
	var location: String = a.external.people[candidate]["location"]
	var loc = a.world.expeditions.location(location)
	for enemy in loc.site.combat._infected.values(): enemy.damage(100.0)
	a.inventories[actor].stock.add("medicine",1)
	a.inventories[actor].stock.add("bandage",1)
	a.positions[actor] = Session.EXIT
	var members: Array[String] = [actor]
	var trip: String = a.world.depart(location,members)
	check(not trip.is_empty(),"depart")
	for i in range(160):
		if a.actor_zone(actor) == "site": break
		a.clock.advance(1.0)
	check(a.actor_zone(actor) == "site" and a.external.people[candidate]["known"],"actual discovery")
	check(a.apply_command({"kind":"order","actor":actor,"action":"refugee:"+candidate+":aid","append":false}),"aid order")
	for i in range(40):
		if a.external.people[candidate]["phase"] == "helped": break
		a.clock.advance(1.0)
	check(a.external.people[candidate]["phase"] == "helped","timed treatment")
	check(a.apply_command({"kind":"order","actor":actor,"action":"refugee:"+candidate+":invite","append":false}),"invite order")
	for i in range(20):
		if a.external.people[candidate]["phase"] == "escorting": break
		a.clock.advance(1.0)
	check(a.external.people[candidate]["phase"] == "escorting" and a.profiles.size() == 4,"escort not instant recruit")
	var b := Session.new()
	root.add_child(b)
	check(b.restore(a.save_data()),"escort checkpoint")
	check(b.external.people[candidate]["phase"] == "escorting" and b.profiles.size() == 4,"escort survives load")
	check(b.apply_command({"kind":"exit","trip":trip}),"return order")
	for i in range(180):
		if b.profiles.size() == 5: break
		b.clock.advance(1.0)
	check(b.profiles.size() == 5 and b.external.people[candidate]["phase"] == "joined","recruit after arrival")
	check(b.inventories.has(candidate) and b.group.get_state(candidate) != null,"full registration")
	var launcher := Launch.new()
	check(launcher.valid(b.save_data()),"expanded roster checkpoint valid")
	var c := Session.new()
	root.add_child(c)
	check(c.restore(b.save_data()) and c.profiles.size() == 5,"expanded roster roundtrip")
	if c.group.get_state(candidate) != null:
		for memory in c.group.social.memories(candidate): check(not str(memory["kind"]).begins_with("intro_"),"no false intro memories")
	launcher.free()
	c.free()
	b.free()
	a.free()
	print("Recruitment tests: failures=",failures)
	quit(0 if failures == 0 else 1)

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
