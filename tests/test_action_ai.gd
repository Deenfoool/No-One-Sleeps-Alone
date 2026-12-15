extends SceneTree
const State = preload("res://scripts/characters/survivor_state.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const Offer = preload("res://scripts/characters/ai/action_offer.gd")
const AI = preload("res://scripts/characters/ai/action_controller.gd")
const Clock = preload("res://scripts/core/game_clock.gd")
const Group = preload("res://scripts/core/survivor_simulation.gd")
var failures: int = 0

func _initialize() -> void:
	test_queue_and_execution()
	test_reservations()
	test_emergencies()
	test_failure()
	test_replacement_and_no_escape()
	test_clock()
	test_invalid_replacement()
	test_occupied_replacement()
	test_duty_cancel()
	test_queued_prerequisite()
	print("Action AI: failures=",failures)
	quit(0 if failures == 0 else 1)

func person(id: String) -> State:
	var s := State.new()
	s.survivor_id = id
	return s

func offer(id: String, kind: String, slot: String = "", duration: int = 2) -> Offer:
	var o := Offer.new()
	o.id = id
	o.kind = kind
	o.target_id = id
	o.slot_id = slot
	o.duration_minutes = duration
	o.activity = "sleep" if kind == "sleep" else "light_work"
	return o

func setup(ai: AI,s: State,offers: Array,autonomous: bool = true) -> void:
	check(ai.register_actor(s),"register")
	check(ai.set_offers(s.survivor_id,offers),"offers")
	check(ai.configure(s.survivor_id,true,autonomous),"enable")

func tick(ai: AI,id: String,c: Context,minute: int) -> void:
	ai.sync_time(minute)
	ai.tick_actor(id,c,null)

func task(ai: AI,id: String) -> Dictionary:
	return ai.snapshot(id)["active"]

func test_queue_and_execution() -> void:
	var ai := AI.new()
	var s := person("a")
	var c := Context.new()
	setup(ai,s,[offer("one","move"),offer("two","work")],false)
	check(ai.submit_order("a","one") and ai.submit_order("a","two",true),"FIFO submit")
	tick(ai,"a",c,1)
	var token: String = task(ai,"a")["token"]
	check(task(ai,"a")["action_id"] == "one","first command")
	check(not ai.report_result("a",token,true),"no result before arrival")
	tick(ai,"a",c,2)
	check(task(ai,"a")["phase"] == "travel","no automatic arrival")
	check(ai.report_arrival("a",token,true),"arrival")
	tick(ai,"a",c,3)
	check(task(ai,"a")["phase"] == "work","work continues")
	tick(ai,"a",c,3)
	check(task(ai,"a")["remaining"] == 1,"duplicate tick cannot advance work")
	tick(ai,"a",c,4)
	check(task(ai,"a")["phase"] == "result","await result")
	check(ai.can_report_result("a",token),"result token valid")
	check(ai.report_result("a",token,true),"result")
	check(not ai.can_report_result("a",token),"completed token invalid")
	check(not ai.report_result("a",token,true),"stale result rejected")
	tick(ai,"a",c,5)
	check(task(ai,"a")["action_id"] == "two","second command")
	ai.cancel_orders("a")
	check(task(ai,"a").is_empty(),"cancel active manual")

func test_reservations() -> void:
	var ai := AI.new()
	var a := person("a")
	var b := person("b")
	var c := Context.new()
	a.energy = 20.0
	b.energy = 20.0
	var bed := offer("bed","sleep","bed:slot")
	setup(ai,a,[bed])
	setup(ai,b,[bed])
	tick(ai,"a",c,1)
	tick(ai,"b",c,1)
	check(not task(ai,"a").is_empty() and task(ai,"b").is_empty(),"exclusive bed")
	var occupied:=ai.order_availability("b",bed,c)
	check(occupied["enabled"] and occupied["waiting"],"occupied slot is queueable, not forbidden")
	bed.reachable=false
	check(ai.order_availability("b",bed,c)["reason"]=="path_failed","context gives route failure")
	bed.reachable=true
	ai.remove_actor("a")
	tick(ai,"b",c,2)
	check(not task(ai,"b").is_empty(),"released slot reused")
	b.apply_damage(100.0)
	tick(ai,"b",c,3)
	check(ai.reservations.snapshot().is_empty(),"death releases slot")

func test_emergencies() -> void:
	var ai := AI.new()
	var s := person("a")
	var c := Context.new()
	var work := offer("work","work")
	var food := offer("food","eat","meal")
	var escape := offer("escape","escape")
	setup(ai,s,[work,food,escape])
	ai.submit_order("a","work")
	tick(ai,"a",c,1)
	s.satiety = 2.0
	tick(ai,"a",c,2)
	check(task(ai,"a")["kind"] == "eat","critical hunger interrupts order")
	check(ai.snapshot("a")["queue"] == ["work"],"manual order retained")
	c.perceived_threat = 1.0
	tick(ai,"a",c,3)
	check(task(ai,"a")["kind"] == "escape","danger outranks hunger")
	check(ai.reservations.snapshot().is_empty(),"interruption releases meal")
	var token: String = task(ai,"a")["token"]
	ai.report_arrival("a",token,true)
	c.perceived_threat = 0.0
	# It may leave escape for a higher tier once danger clears.
	tick(ai,"a",c,4)
	check(task(ai,"a")["kind"] == "eat","critical need resumes")
	token = task(ai,"a")["token"]
	ai.report_arrival("a",token,true)
	tick(ai,"a",c,5)
	tick(ai,"a",c,6)
	check(s.satiety == 2.0,"AI cannot create food")
	s.eat()
	ai.report_result("a",token,true)
	tick(ai,"a",c,7)
	check(task(ai,"a")["kind"] == "work","manual task resumes")

func test_failure() -> void:
	var ai := AI.new()
	var s := person("a")
	var c := Context.new()
	s.energy = 10.0
	var bed := offer("bed","sleep","bed")
	setup(ai,s,[bed])
	tick(ai,"a",c,1)
	var token: String = task(ai,"a")["token"]
	ai.report_arrival("a",token,false)
	tick(ai,"a",c,2)
	check(task(ai,"a").is_empty(),"path retry cooldown")
	check(not ai.report_arrival("a",token,true),"stale arrival ignored")
	check(ai.reservations.snapshot().is_empty(),"failure releases slot")
	bed.reachable = false
	ai.set_offers("a",[bed])
	bed.reachable = true
	ai.set_offers("a",[bed])
	tick(ai,"a",c,3)
	check(not task(ai,"a").is_empty(),"world change permits retry")
	ai.set_offers("a",[])
	tick(ai,"a",c,4)
	check(task(ai,"a").is_empty(),"removed target cancels")

func test_replacement_and_no_escape() -> void:
	var ai := AI.new()
	var s := person("a")
	var c := Context.new()
	setup(ai,s,[offer("one","work","slot"),offer("two","move")],false)
	ai.submit_order("a","one")
	tick(ai,"a",c,1)
	var old: String = task(ai,"a")["token"]
	ai.submit_order("a","two")
	tick(ai,"a",c,2)
	check(task(ai,"a")["action_id"] == "two","replacement interrupts prior order")
	check(ai.reservations.snapshot().is_empty(),"replacement releases slot")
	check(not ai.report_arrival("a",old,true),"old token rejected")
	c.perceived_threat = 1.0
	tick(ai,"a",c,3)
	check(task(ai,"a").is_empty(),"danger interrupts even with no escape")
	check(ai.snapshot("a")["queue"] == ["two"],"interrupted command preserved")
	c.perceived_threat = 0.0
	tick(ai,"a",c,4)
	check(task(ai,"a")["action_id"] == "two","order resumes when safe")

func test_clock() -> void:
	var clock := Clock.new()
	var group := Group.new()
	var s := person("a")
	var c := Context.new()
	group.bind_clock(clock)
	group.register_survivor(s,c)
	group.ai.set_offers("a",[offer("move","move")])
	group.ai.configure("a",true,false)
	clock.toggle_tactical_pause()
	check(group.ai.submit_order("a","move"),"orders during pause")
	clock.advance(10.0)
	check(task(group.ai,"a").is_empty(),"pause no start")
	clock.toggle_tactical_pause()
	clock.set_speed(4)
	clock.advance(0.25)
	check(group.ai.current_minute == 1 and not task(group.ai,"a").is_empty(),"clock drives AI")
	group.free()
	clock.free()

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func test_invalid_replacement() -> void:
	var ai := AI.new()
	var s := person("a")
	var c := Context.new()
	var work := offer("work","work")
	var next := offer("next","move")
	setup(ai,s,[work,next],false)
	ai.submit_order("a","work")
	tick(ai,"a",c,1)
	var token: String = task(ai,"a")["token"]
	ai.submit_order("a","next")
	ai.set_offers("a",[work])
	tick(ai,"a",c,2)
	check(task(ai,"a").get("token","") == token,"invalid replacement does not cancel valid action")
	check(ai.snapshot("a")["queue"].is_empty(),"invalid command removed")

func test_occupied_replacement() -> void:
	var ai:=AI.new()
	var a:=person("a")
	var b:=person("b")
	var c:=Context.new()
	var work:=offer("work","work","bench",4)
	var bed:=offer("bed","sleep","bed",4)
	setup(ai,a,[work,bed],false)
	setup(ai,b,[bed],false)
	ai.submit_order("a","work")
	ai.submit_order("b","bed")
	tick(ai,"a",c,1)
	tick(ai,"b",c,1)
	var old:String=task(ai,"a")["token"]
	ai.submit_order("a","bed")
	tick(ai,"a",c,2)
	check(task(ai,"a").get("token")==old and ai.snapshot("a")["queue"]==["bed"],"busy replacement retains useful current work")
	ai.cancel_orders("b")
	tick(ai,"a",c,3)
	check(task(ai,"a").get("action_id")=="bed","replacement starts when slot released")

func test_duty_cancel() -> void:
	var ai:=AI.new()
	var a:=person("a")
	var c:=Context.new()
	var work:=offer("duty","work","bench",5)
	work.assigned=true
	work.duty_bonus=48.0
	setup(ai,a,[work])
	tick(ai,"a",c,1)
	check(task(ai,"a").get("action_id")=="duty","assigned duty starts")
	work.autonomous=false
	work.assigned=false
	ai.set_offers("a",[work])
	tick(ai,"a",c,2)
	check(task(ai,"a").is_empty() and ai.reservations.snapshot().is_empty(),"disabled duty releases work slot")
	work.autonomous=true
	work.assigned=true
	ai.set_offers("a",[work])
	tick(ai,"a",c,3)
	ai.set_autonomous("a",false)
	tick(ai,"a",c,4)
	check(task(ai,"a").is_empty(),"ordinary autonomy stops")
	a.satiety=2.0
	var food:=offer("food","eat","food")
	ai.set_offers("a",[food])
	tick(ai,"a",c,5)
	check(task(ai,"a").get("kind")=="eat","critical hunger still works")

func test_queued_prerequisite() -> void:
	var ai:=AI.new()
	var a:=person("a")
	var c:=Context.new()
	var cook:=offer("cook","work","stove",2)
	var meal:=offer("meal","eat","shelf",2)
	setup(ai,a,[cook,meal],false)
	ai.submit_order("a","cook")
	ai.submit_order("a","meal",true)
	tick(ai,"a",c,1)
	meal.enabled=false
	ai.set_offers("a",[cook,meal])
	var token:String=task(ai,"a")["token"]
	ai.report_arrival("a",token,true)
	tick(ai,"a",c,2)
	check(ai.snapshot("a")["queue"]==["meal"],"later action waits for current producer")
	tick(ai,"a",c,3)
	meal.enabled=true
	ai.set_offers("a",[cook,meal])
	ai.report_result("a",token,true)
	tick(ai,"a",c,4)
	check(task(ai,"a").get("action_id")=="meal","queued prerequisite is rechecked after production")
