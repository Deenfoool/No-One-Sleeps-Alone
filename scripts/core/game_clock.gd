extends Node
## Technical foundation. Time rate and starting day are provisional.
signal minute_changed(day: int, hour: int, minute: int)
signal speed_changed(multiplier: int)
signal tactical_pause_changed(paused: bool)

const VALID_SPEEDS := [1, 2, 4]
const MINUTES_PER_DAY := 1440
const MAX_FRAME_SECONDS := 0.25
var elapsed_minutes: int = 0
var speed: int = 1
var tactical_paused: bool = false
# Transient dialogue/council pause, deliberately excluded from save data.
var presentation_paused: bool = false
var minutes_per_real_second: float = 1.0
var _fraction: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	advance_frame(delta)

func advance_frame(real_seconds: float, limit_minute: int = -1) -> void:
	# Interactive catch-up is bounded; explicit advance remains available for tests.
	if not is_finite(real_seconds) or real_seconds <= 0.0: return
	var seconds: float = minf(real_seconds,MAX_FRAME_SECONDS)
	if limit_minute >= 0:
		if elapsed_minutes >= limit_minute: return
		var rate: float = minutes_per_real_second*speed
		if rate <= 0.0 or not is_finite(rate): return
		seconds = minf(seconds,maxf(0.0,(float(limit_minute-elapsed_minutes)-_fraction)/rate))
	advance(seconds)

func set_speed(multiplier: int) -> void:
	if multiplier not in VALID_SPEEDS:
		return
	if speed != multiplier:
		speed = multiplier
		speed_changed.emit(speed)

func set_tactical_pause(value: bool) -> void:
	if tactical_paused == value: return
	tactical_paused = value
	tactical_pause_changed.emit(tactical_paused)

func toggle_tactical_pause() -> void:
	set_tactical_pause(not tactical_paused)

func is_paused() -> bool:
	return tactical_paused or presentation_paused

func advance(real_seconds: float) -> void:
	if is_paused() or not is_finite(real_seconds) or real_seconds <= 0.0 or not is_finite(minutes_per_real_second) or minutes_per_real_second <= 0.0:
		return
	var increment: float = real_seconds * minutes_per_real_second * speed
	if not is_finite(increment) or not is_finite(_fraction+increment): return
	_fraction += increment
	while _fraction >= 1.0:
		_fraction -= 1.0
		elapsed_minutes += 1
		minute_changed.emit(day(), hour(), minute())
		if is_paused():
			_fraction = fmod(_fraction,1.0)
			break

func day() -> int:
	return floori(float(elapsed_minutes) / MINUTES_PER_DAY) + 1

func hour() -> int:
	return floori(float(elapsed_minutes % MINUTES_PER_DAY) / 60.0)

func minute() -> int:
	return elapsed_minutes % 60

# Descriptive periods only: no forced sleeping or locked activities.
func period() -> String:
	var m := elapsed_minutes % MINUTES_PER_DAY
	if m < 450 or m >= 1050: return "Ночь"
	if m < 510: return "Рассвет"
	if m < 990: return "День"
	return "Сумерки"
