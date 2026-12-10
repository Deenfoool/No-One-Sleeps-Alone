extends Node
## Default bindings approved in GDD. Gameplay handlers are still to be implemented.

func _ready() -> void:
	_key("camera_up", KEY_W)
	_key("camera_left", KEY_A)
	_key("camera_down", KEY_S)
	_key("camera_right", KEY_D)
	_key("tactical_pause", KEY_SPACE)
	_key("speed_1", KEY_F1)
	_key("speed_2", KEY_F2)
	_key("speed_4", KEY_F3)
	_key("cancel_or_menu", KEY_ESCAPE)
	var digits := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]
	for i in range(digits.size()):
		_key("select_survivor_%d" % (i + 1), digits[i])
	_mouse("select", MOUSE_BUTTON_LEFT)
	_mouse("select_additive", MOUSE_BUTTON_LEFT, false, true)
	_mouse("context_order", MOUSE_BUTTON_RIGHT)
	_mouse("queue_order", MOUSE_BUTTON_RIGHT, true)
	_mouse("camera_zoom_in", MOUSE_BUTTON_WHEEL_UP)
	_mouse("camera_zoom_out", MOUSE_BUTTON_WHEEL_DOWN)

func _key(action: StringName, code: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	_register(action, event)

func _mouse(action: StringName, button: int, shift: bool = false, ctrl: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	_register(action, event)

func _register(action: StringName, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)
