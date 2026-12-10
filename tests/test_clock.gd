extends SceneTree
const Clock = preload("res://scripts/core/game_clock.gd")
var failures := 0

func _initialize() -> void:
	var clock = Clock.new()
	check(clock.day() == 1, "initial day")
	clock.advance(60.0)
	check(clock.hour() == 1, "one hour")
	clock.set_speed(4)
	clock.advance(15.0)
	check(clock.hour() == 2, "speed x4")
	clock.toggle_tactical_pause()
	clock.advance(100.0)
	check(clock.hour() == 2, "pause")
	clock.toggle_tactical_pause()
	clock.set_speed(1)
	clock.advance(1320.0)
	check(clock.day() == 2 and clock.hour() == 0, "day rollover")
	clock.set_speed(99)
	check(clock.speed == 1, "invalid speed rejected")
	clock.free()
	print("Clock tests: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)
