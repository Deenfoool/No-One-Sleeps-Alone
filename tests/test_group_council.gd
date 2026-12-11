extends SceneTree
const Council = preload("res://scripts/events/group_council.gd")
var failures := 0

func _initialize() -> void:
	var c := Council.new()
	var members := {
		"a":{"satiety":20.0,"meal":0,"can_receive":true,"traits":["organized","calm"],"trust":{}},
		"b":{"satiety":35.0,"meal":0,"can_receive":true,"traits":["caring"],"trust":{"a":10.0}},
		"c":{"satiety":80.0,"meal":0,"can_receive":true,"traits":["frugal"],"trust":{"a":0.0}},
		"d":{"satiety":80.0,"meal":1,"can_receive":true,"traits":["anxious"],"trust":{"a":0.0}}}
	check(Council.ration_plan("equal",members,2).is_empty(),"no partial equal allocation")
	check(Council.ration_plan("need",members,1) == {"a":1},"most hungry")
	check(Council.ration_plan("need",members,2) == {"a":1,"b":1},"no duplicate meals")
	var elect := c.evaluate("elect:a",members,3,3)
	check(elect["passed"],"candidate qualities")
	check(not c.can_force("a","elect:a"),"no unilateral election")
	check(c.record(elect,"a",true,0).is_empty(),"force election denied")
	check(not c.record(elect,"b",false,0).is_empty() and c.leader == "a","elected")
	check(not c.ready(179) and c.ready(180),"meeting cooldown")
	var close := c.evaluate("closed",members,0,0)
	check(close["passed"],"scarcity changes opinion")
	check(not c.record(close,"a",false,180).is_empty() and not c.admissions_open,"admission policy")
	var d := Council.new()
	check(d.restore(c.snapshot(),180,members.keys()) and d.leader == "a" and not d.admissions_open,"restore")
	var corrupt := c.snapshot()
	corrupt["history"][1]["yes"] = 99
	check(not d.restore(corrupt,180,members.keys()),"reject false counts")
	var reopen := c.evaluate("open",members,0,0)
	check(not reopen["passed"],"minority rejected")
	var rejected := c.record(reopen,"b",false,360)
	check(not rejected["passed"] and rejected["allocation"].is_empty() and not c.admissions_open,"rejection changes no policy")
	check(c.record(reopen,"b",true,540).is_empty(),"ordinary member cannot override")
	var forced := c.record(reopen,"a",true,540)
	check(forced["forced"] and c.admissions_open,"elected leader can override")
	check(d.restore(c.snapshot(),540,members.keys()),"forced history roundtrip")
	print("Council tests: failures=",failures)
	quit(0 if failures == 0 else 1)

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
