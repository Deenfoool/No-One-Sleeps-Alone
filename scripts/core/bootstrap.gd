extends Node
## Temporary debug scene. Not the campaign or the final HUD.
@onready var status: Label = $CanvasLayer/Status

func _process(_delta: float) -> void:
	status.text = "NO ONE SLEEPS ALONE — Godot foundation\nDay %d | %02d:%02d | x%d %s\nSpace: pause   F1/F2/F3: speed" % [
		GameClock.day(), GameClock.hour(), GameClock.minute(),
		GameClock.speed, "PAUSED" if GameClock.tactical_paused else ""
	]

func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("tactical_pause"):
		GameClock.toggle_tactical_pause()
	elif event.is_action_pressed("speed_1"):
		GameClock.set_speed(1)
	elif event.is_action_pressed("speed_2"):
		GameClock.set_speed(2)
	elif event.is_action_pressed("speed_4"):
		GameClock.set_speed(4)
