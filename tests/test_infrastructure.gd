extends SceneTree
const Shelter = preload("res://scripts/core/shelter_state.gd")
const Obj = preload("res://scripts/interaction/world_object.gd")
const Snapshot = preload("res://scripts/saving/session_snapshot.gd")
var failures := 0
func _initialize() -> void:
	var w := Shelter.new()
	w.add_room("room",12.0,0.8)
	w.stock.add("fuel",1)
	w.stock.add("boards",4)
	w.stock.add("cloth",4)
	var generator := fixture(w,"generator","generator",false)
	var a := fixture(w,"heater_a","heater",true)
	var b := fixture(w,"heater_b","heater",true)
	var lamp := fixture(w,"lamp","lamp",true)
	w.step_minute()
	check(w.power_state["supply"] == 2000 and w.power_state["demand"] == 2460,"finite power")
	check(w.power_fraction(a.id) < 1.0 and is_equal_approx(w.power_fraction(a.id),w.power_fraction(b.id)),"proportional shortage")
	check(not w.has_power(a.id) and generator.integrity < 100.0 and lamp.integrity < 100.0,"wear and shortage")
	b.switched_on = false
	w.step_minute()
	check(w.has_power(a.id),"load shedding restores supply")
	check(w.insulate("room") and w.insulate("room"),"two insulation stages")
	check(not w.insulate("room") and is_equal_approx(w.room("room")["insulation"],0.95),"cap")
	check(w.stock.amount("boards") == 0 and w.stock.amount("cloth") == 0,"exact materials")
	var clone := Shelter.new()
	check(Snapshot._load_shelter(clone,Snapshot._shelter(w)),"snapshot restore")
	check(clone.snapshot() == w.snapshot(),"exact state")
	for i in range(120):
		w.step_minute()
		clone.step_minute()
	check(not w.powered and w.room("room")["light"] == 0.0,"fuel exhausted")
	check(clone.snapshot() == w.snapshot(),"deterministic continuation")
	print("Infrastructure tests: failures=",failures)
	quit(0 if failures == 0 else 1)

func fixture(w: Shelter,id: String,kind: String,electric: bool) -> Obj:
	var o := Obj.new()
	o.id = id
	o.kind = kind
	o.room_id = "room"
	o.electric = electric
	o.switched_on = true
	w.add_object(o)
	return o

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
