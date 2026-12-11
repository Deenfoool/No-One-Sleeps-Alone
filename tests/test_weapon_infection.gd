extends SceneTree
const Combat = preload("res://scripts/combat/combat_simulation.gd")
const Infected = preload("res://scripts/zombies/infected_state.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Pack = preload("res://scripts/inventory/personal_inventory.gd")
const Shelter = preload("res://scripts/core/shelter_state.gd")
const Needs = preload("res://scripts/characters/needs/needs_simulation.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
var failures := 0

func _initialize() -> void:
	var a := State.new()
	a.survivor_id = "a"
	var enemy := Infected.new()
	enemy.id = "z"
	var combat := Combat.new(42)
	var pack := Pack.new()
	pack.stock.add("pistol",1)
	check(pack.equip("pistol"),"equip owned pistol")
	combat.register_survivor(a,"ranged")
	combat.register_infected(enemy)
	check(combat.bind_inventory("a",pack),"bind pack")
	var shelter := Shelter.new()
	shelter.stock.add("ammo",10)
	combat.set_contacts("a",{"z":{"distance":6.0,"visible":true}})
	check(not combat.can_defend("a","z",shelter),"no borrowing site ammo")
	pack.stock.add("ammo",2)
	check(combat.defend("a","z",shelter),"personal ammo defense")
	check(pack.stock.amount("ammo") == 1 and shelter.stock.amount("ammo") == 10,"single personal debit")
	check(not combat.defend("a","z",shelter),"duplicate attack rejected")
	var knife := Pack.new()
	knife.stock.add("knife",1)
	check(knife.equip("knife") and knife.wear_weapon(),"wear stage")
	check(knife.unequip("hand") and knife.give(shelter.stock,"knife_worn",1),"store worn item")
	var restored := Pack.new()
	check(restored.receive(shelter.stock,"knife_worn",1) and restored.equip("knife_worn"),"wear follows item")
	check(restored.weapon_efficiency() == 0.75 and restored.wear_weapon() and restored.weapon() == "unarmed","broken fallback")
	check(restored.restore(restored.snapshot()) and restored.weapon() == "unarmed","broken checkpoint")
	check(a.expose_n17() and not a.expose_n17(),"exposure once")
	var needs := Needs.new()
	var context := Context.new()
	a.n17_minutes = 359
	needs.step_minute(a,context)
	check(a.n17_stage() == 1 and "n17_symptoms" in needs.critical_flags(a),"symptoms boundary")
	a.n17_minutes = 1439
	var health := a.health
	needs.step_minute(a,context)
	check(a.n17_stage() == 2 and a.health < health and "n17_critical" in needs.critical_flags(a),"critical boundary")
	check(a.snapshot()["n17_minutes"] == 1440,"persistent progress")
	print("Weapon and infection tests: failures=",failures)
	quit(0 if failures == 0 else 1)

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
