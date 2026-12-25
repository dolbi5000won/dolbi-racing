class_name PlayerInput
extends Node
## 키보드와 게임패드를 조향, 가속, 제동 값으로 바꾼다.

var car: Vehicle


func _init() -> void:
	process_physics_priority = -10


static func register_actions() -> void:
	_action("steer_left", [KEY_A, KEY_LEFT], [], JOY_AXIS_LEFT_X, -1.0)
	_action("steer_right", [KEY_D, KEY_RIGHT], [], JOY_AXIS_LEFT_X, 1.0)
	_action("throttle", [KEY_W, KEY_UP], [], JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_action("brake", [KEY_S, KEY_DOWN, KEY_SPACE], [], JOY_AXIS_TRIGGER_LEFT, 1.0)
	_action("restart", [KEY_R], [JOY_BUTTON_Y])
	_action("camera", [KEY_C], [JOY_BUTTON_X])
	_action("next_map", [KEY_M], [JOY_BUTTON_START])
	_action("tuning", [KEY_TAB], [JOY_BUTTON_BACK])


static func _action(action: String, keys: Array, buttons: Array, axis := -1, axis_value := 0.0) -> void:
	InputMap.add_action(action, 0.1)
	for key: Key in keys:
		var e := InputEventKey.new()
		e.physical_keycode = key
		InputMap.action_add_event(action, e)
	for button: JoyButton in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		InputMap.action_add_event(action, e)
	if axis >= 0:
		var e := InputEventJoypadMotion.new()
		e.axis = axis as JoyAxis
		e.axis_value = axis_value
		InputMap.action_add_event(action, e)


func _physics_process(_dt: float) -> void:
	car.steer_input = Input.get_axis("steer_left", "steer_right")
	car.throttle = Input.get_action_strength("throttle")
	car.brake = Input.get_action_strength("brake")
