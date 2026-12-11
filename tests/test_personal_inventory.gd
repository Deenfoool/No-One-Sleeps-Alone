extends SceneTree
const Pack = preload("res://scripts/inventory/personal_inventory.gd")
const Stock = preload("res://scripts/inventory/stockpile.gd")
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
	var a := Pack.new()
	var b := Pack.new()
	var stock := Stock.new()
	stock.add("water",12)
	check(a.capacity() == 10000 and a.weight() == 0,"starter capacity")
	check(a.receive(stock,"water",9),"take nine")
	check(not a.receive(stock,"water",2) and stock.amount("water") == 3,"overweight leaves source unchanged")
	check(not a.unequip("back"),"cannot remove loaded backpack")
	check(a.transfer(b,"water",8) and a.stock.amount("water") == 1 and b.stock.amount("water") == 8,"peer transfer")
	check(a.unequip("back") and a.capacity() == 2000,"remove backpack")
	check(a.equip("backpack") and a.capacity() == 10000,"equip backpack")
	check(not a.equip("knife"),"cannot equip unowned weapon")
	stock.add("knife",1)
	check(a.receive(stock,"knife",1) and a.equip("knife") and a.weapon() == "melee","owned weapon")
	check(a.stock.amount("knife") == 0,"no equipped duplicate")
	var copy := Pack.new(false)
	check(copy.restore(a.snapshot()) and copy.snapshot() == a.snapshot(),"exact pack restore")
	check(not copy.restore({"items":{"water":999},"equipment":{}}),"reject overweight checkpoint")
	var r := Roster.new(42)
	var data := {"version":2,"seed":42,"profiles":r.snapshot(),"house":"preview_house","minute":0,"speed":1}
	var session := Session.new()
	root.add_child(session)
	check(session.restore(data),"session")
	var id: String = r.member(0).id
	var other: String = r.member(1).id
	check(not session.inventory_command(id,"take","water"),"remote storage denied")
	session.positions[id] = session.point("home","shelf")
	session.positions[other] = session.positions[id]
	var before: int = session.home.shelter.stock.amount("water")
	check(session.inventory_command(id,"take","water",2),"near storage allowed")
	check(session.inventory_command(id,"transfer","water",1,other),"near peer")
	check(session.home.shelter.stock.amount("water") == before-2,"stock conserved")
	check(session.inventories[id].weight() == 1000 and session.inventories[other].weight() == 1000,"personal weight")
	var trip: String = session.world.expeditions.start("preview_shop",[id])
	check(not trip.is_empty(),"trip")
	check(session.world.expeditions.cargo_capacity_grams(trip) == 9000,"personal load reduces cargo capacity")
	check(not session.inventory_command(id,"take","water"),"no remote storage on road")
	# Test persistence from a consistent home state, separate from direct trip fixture.
	session.free()
	var home := Session.new()
	root.add_child(home)
	check(home.restore(data),"fresh home")
	home.positions[id] = home.point("home","shelf")
	check(home.inventory_command(id,"take","water",2),"take for checkpoint")
	var saved := home.save_data()
	var restored := Session.new()
	root.add_child(restored)
	check(restored.restore(saved),"checkpoint")
	check(restored.inventories[id].snapshot() == home.inventories[id].snapshot(),"personal contents persisted")
	check(restored.world.expeditions.personal[id] == restored.inventories[id],"one inventory authority")
	restored.free()
	home.free()
	print("Personal inventory tests: failures=",failures)
	quit(0 if failures == 0 else 1)
