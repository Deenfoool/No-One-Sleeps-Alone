extends SceneTree
const External = preload("res://scripts/events/external_world.gd")
const Factions = preload("res://scripts/events/faction_runtime.gd")
const Trips = preload("res://scripts/world/expedition_simulation.gd")
const Location = preload("res://scripts/world/location_state.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Social = preload("res://scripts/characters/relationships/social_simulation.gd")
var failures := 0

func _initialize() -> void:
	var a := External.new()
	var b := External.new()
	a.setup(451)
	b.setup(451)
	var fa := Factions.new()
	var fb := Factions.new()
	var ta := fixture()
	var tb := fixture()
	for minute in range(1,43201):
		a.step(minute,fa,ta)
		b.step(minute,fb,tb)
		a.step_visitors(fa,ta,true,0.0,1.0,false)
		b.step_visitors(fb,tb,true,0.0,1.0,false)
	check(a.snapshot() == b.snapshot() and fa.snapshot() == fb.snapshot(),"30-day determinism")
	check(ta.location("safe").site.snapshot() == tb.location("safe").site.snapshot(),"world deterministic")
	for id in a.people: check(a.people[id]["phase"] == "departed","unmet people leave, no respawn")
	for id in fa.records:
		check(int(fa.records[id]["stock"].get("water",0)) == 0 and int(fa.records[id]["stock"].get("meal",0)) == 0,"finite supplies")
		check(a.settlements[id]["stability"] == 0,"depletion has consequences")
	check(ta.location("safe").site._containers["box"]["stock"].snapshot().is_empty(),"no replenishment")
	var social := Social.new()
	var actor := State.new()
	actor.survivor_id = "actor"
	var kind := State.new()
	kind.survivor_id = "kind"
	kind.traits.append("empathetic")
	var careful := State.new()
	careful.survivor_id = "careful"
	careful.traits.append("frugal")
	for p in [actor,kind,careful]: social.register_survivor(p)
	social.notify("choice","aid_stranger_scarce","actor","stranger",["actor","kind","careful"],0)
	check(social.relationship("kind","actor")["trust"] > 0.0 and social.relationship("careful","actor")["trust"] < 0.0,"moral disagreement")
	print("External campaign tests: failures=",failures)
	quit(0 if failures == 0 else 1)

func fixture() -> Trips:
	var trips := Trips.new()
	var loc := Location.new()
	loc.id = "safe"
	loc.title = "Safe fixture"
	loc.discovered = true
	loc.site.environment.add_room("room")
	loc.supplies.transact({},{"meal":6,"water":6})
	loc.add_container("box","room","box",{"meal":6,"water":6})
	trips.add_location(loc)
	return trips

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
