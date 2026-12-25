class_name PlayerInput
extends Node
## 키보드와 게임패드를 조향, 가속, 제동 값으로 바꾼다.

var car: Vehicle
var race: Race
## 마지막으로 만진 장치. 시험 기록에 남긴다.
static var device := "keyboard"


func _init() -> void:
	process_physics_priority = -10


static func register_actions() -> void:
	_action("steer_left", [KEY_A, KEY_LEFT], [], JOY_AXIS_LEFT_X, -1.0)
	_action("steer_right", [KEY_D, KEY_RIGHT], [], JOY_AXIS_LEFT_X, 1.0)
	_action("throttle", [KEY_W, KEY_UP], [], JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_action("brake", [KEY_S, KEY_DOWN, KEY_SPACE], [], JOY_AXIS_TRIGGER_LEFT, 1.0)
	_action("restart", [KEY_R], [JOY_BUTTON_Y])
	_action("camera", [KEY_C], [JOY_BUTTON_X])
	_action("look_left", [KEY_Z], [], JOY_AXIS_RIGHT_X, -1.0)
	_action("look_right", [KEY_X], [], JOY_AXIS_RIGHT_X, 1.0)
	_action("look_up", [], [], JOY_AXIS_RIGHT_Y, -1.0)
	_action("look_down", [], [], JOY_AXIS_RIGHT_Y, 1.0)
	_action("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])
	_action("shift_up", [KEY_E], [JOY_BUTTON_RIGHT_SHOULDER])
	_action("shift_down", [KEY_Q], [JOY_BUTTON_LEFT_SHOULDER])
	_action("music", [KEY_M], [JOY_BUTTON_DPAD_UP])
	_action("tuning", [KEY_TAB], [JOY_BUTTON_BACK])


static func _action(action: String, keys: Array, buttons: Array, axis := -1, axis_value := 0.0) -> void:
	if InputMap.has_action(action):
		return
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


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		device = "keyboard"
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.3):
		device = "pad"


func _physics_process(_dt: float) -> void:
	if race and not race.can_drive():
		coast_to_stop(car)
		return
	car.steer_input = Input.get_axis("steer_left", "steer_right")
	car.throttle = Input.get_action_strength("throttle")
	car.brake = Input.get_action_strength("brake")
	if Input.is_action_just_pressed("shift_up"):
		car.shift(1)
	if Input.is_action_just_pressed("shift_down"):
		car.shift(-1)


## 출발 전과 경기가 끝난 뒤. 정지 상태에서 제동을 밟으면 후진하므로 멈추면 뗀다.
static func coast_to_stop(target: Vehicle) -> void:
	target.steer_input = 0.0
	target.throttle = 0.0
	target.brake = 0.6 if target.forward_speed > 1.0 else 0.0
