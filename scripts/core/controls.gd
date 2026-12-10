extends Node
## Default bindings approved in GDD. Gameplay handlers are still to be implemented.

const PATH := "user://keybindings.cfg"
var defaults: Dictionary = {}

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
	_load_bindings()

func _key(action: StringName, code: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	defaults[str(action)] = code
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

func binding(action: String) -> int:
	if not defaults.has(action): return 0
	for event in InputMap.action_get_events(action):
		if event is InputEventKey: return event.physical_keycode
	return int(defaults[action])

func rebind(action: String,code: int) -> bool:
	if not defaults.has(action) or code == 0 or code == KEY_ESCAPE or action == "cancel_or_menu" or code in [KEY_SHIFT,KEY_CTRL,KEY_ALT,KEY_META,KEY_ENTER,KEY_TAB]: return false
	for other in defaults:
		if other != action and binding(other) == code: return false
	_set_binding(action,code)
	return true

func _set_binding(action: String,code: int) -> void:
	InputMap.action_erase_events(action)
	var e := InputEventKey.new()
	e.physical_keycode = code
	InputMap.action_add_event(action,e)

func reset_bindings() -> void:
	for action in defaults: _set_binding(action,defaults[action])

func save_bindings() -> Error:
	var cfg := ConfigFile.new()
	for action in defaults: cfg.set_value("keys",action,binding(action))
	return cfg.save(PATH)

func _load_bindings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK: return
	var used: Dictionary = {}
	var proposed: Dictionary = {}
	for action in defaults:
		var code: int = int(cfg.get_value("keys",action,defaults[action]))
		if code == 0 or (code == KEY_ESCAPE and action != "cancel_or_menu") or used.has(code): return
		if action == "cancel_or_menu" and code != KEY_ESCAPE: return
		used[code] = true
		proposed[action] = code
	for action in proposed: _set_binding(action,proposed[action])
