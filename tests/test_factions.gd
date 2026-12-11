extends SceneTree
const Factions = preload("res://scripts/events/faction_runtime.gd")
const Catalog = preload("res://scripts/events/faction_catalog.gd")
const Pack = preload("res://scripts/inventory/personal_inventory.gd")
var failures := 0

func _initialize() -> void:
	var a := Factions.new()
	var pack := Pack.new()
	pack.stock.add("meal",2)
	pack.stock.add("components",1)
	pack.stock.add("medicine",2)
	check(not a.execute("north","gift",pack,0),"unknown contact")
	a.discover(Catalog.ENTRIES["north"]["location"])
	check(a.execute("north","gift",pack,0),"gift")
	check(not a.execute("north","gift",pack,0),"gift once")
	check(a.execute("north","trade",pack,0),"unlocked barter")
	check(pack.stock.amount("components") == 0 and pack.stock.amount("meal") == 2,"trade conservation")
	check(a.execute("north","accept",pack,0),"accept request")
	check(a.records["north"]["stock"]["fuel"] == 3 and a.records["north"]["escrow"] == {"fuel":3},"reserved reward")
	var restored := Factions.new()
	check(restored.restore(a.snapshot(),1),"restore active request")
	check(restored.execute("north","deliver",pack,1),"deliver request")
	check(pack.stock.amount("fuel") == 3 and pack.stock.amount("medicine") == 0,"reward once")
	check(not restored.execute("north","deliver",pack,1),"no duplicate reward")
	check(restored.execute("north","pact",pack,1),"pact unlocked")
	a.step(1441)
	check(a.records["north"]["contract"] == "failed" and a.records["north"]["stock"]["fuel"] == 6,"expired escrow refund")
	check(not a.execute("north","deliver",pack,1441),"expired delivery denied")
	check(restored.restore(restored.snapshot(),1),"completed checkpoint")
	var b := Factions.new()
	b.discover(Catalog.ENTRIES["mechanics"]["location"])
	pack.stock.add("water",2)
	check(b.execute("mechanics","gift",pack,0),"mechanics gift")
	check(b.execute("mechanics","accept",pack,0),"second contract")
	check(b.execute("mechanics","cancel",pack,1),"cancel contract")
	check(b.records["mechanics"]["stock"]["components"] == 8,"cancel refund")
	print("Faction tests: failures=",failures)
	quit(0 if failures == 0 else 1)

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
