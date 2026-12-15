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
	clock.advance(NAN)
	check(clock.hour() == 0,"non-finite delta rejected")
	clock.advance_frame(1000.0)
	check(clock.elapsed_minutes == 1440 and is_equal_approx(clock._fraction,0.25),"bounded frame catch-up")
	clock.set_speed(4)
	clock.advance_frame(1.0,1441)
	check(clock.elapsed_minutes == 1441,"campaign cap")
	clock.advance_frame(1.0,1441)
	check(clock.elapsed_minutes == 1441,"no overshoot")
	clock.set_tactical_pause(true)
	clock.set_tactical_pause(true)
	check(clock.tactical_paused,"idempotent pause")
	clock.set_tactical_pause(false)
	check(not clock.tactical_paused,"explicit resume")
	var before_dialogue: int = clock.elapsed_minutes
	clock.presentation_paused = true
	clock.advance(10.0)
	check(clock.elapsed_minutes==before_dialogue and clock.is_paused() and not clock.tactical_paused,"dialogue freezes time without changing saved tactical pause")
	clock.set_tactical_pause(true)
	clock.presentation_paused = false
	check(clock.is_paused(),"dialogue close preserves player pause")
	clock.set_tactical_pause(false)
	check(not clock.is_paused(),"resume after both pause reasons cleared")
	clock.elapsed_minutes = 450
	check(clock.period() == "Рассвет","dawn boundary")
	clock.elapsed_minutes = 510
	check(clock.period() == "День","day boundary")
	clock.elapsed_minutes = 990
	check(clock.period() == "Сумерки","dusk boundary")
	clock.elapsed_minutes = 1050
	check(clock.period() == "Ночь","night boundary")
	clock.free()
	print("Clock tests: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)
