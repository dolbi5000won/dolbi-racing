class_name TuningPanel
extends CanvasLayer
## 달리면서 수치를 바꾸는 창. 바꾸는 즉시 다음 물리 프레임부터 적용된다.

const NAMES := {
	"min_speed": "진입 최저 속도 (m/s)", "entry_steer": "진입 조향량", "entry_time": "진입 시간 (초)",
	"entry_rear_grip": "진입 뒷바퀴 접지", "hold_rear_grip": "유지 뒷바퀴 접지",
	"angle_coast_deg": "각도: 가속 뗌", "angle_power_deg": "각도: 가속 최대",
	"hold_response": "각도 반응 속도", "counter_steer": "반대 조향 도움", "align_time": "탈출 정렬 시간 (초)",
	"accel": "가속", "brake": "제동", "top_speed": "최고 속도", "rear_drive": "뒷바퀴 구동 비율",
	"steer_low_deg": "조향각: 저속", "steer_high_deg": "조향각: 고속", "steer_response": "조향 반응",
	"grip_scale": "전체 접지 배율", "loose_grip": "흙길 접지 배율", "traction": "구동 접지 배율", "force_coupling": "가속 중 옆힘 감소", "spring": "스프링", "damper": "댐퍼",
	"body_roll": "차체 기울기", "wall_keep_graze": "벽 스침 속도 유지", "wall_keep_head_on": "벽 정면 속도 유지",
	"grip": "접지 계수", "slip_limit_deg": "접지 한계각", "rumble": "진동",
}
## 1을 넘으면 의미가 없거나 물리가 불안정해지는 비율 값.
const RATIOS := ["entry_steer", "entry_rear_grip", "hold_rear_grip", "counter_steer", "rear_drive",
	"force_coupling", "body_roll", "wall_keep_graze", "wall_keep_head_on", "rumble"]
const HIDDEN := ["mass", "reverse_speed", "color"]

var _list: VBoxContainer
var _status: Label


func _ready() -> void:
	visible = false
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -430
	panel.offset_bottom = -90
	add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	_button(buttons, "저장", func() -> void: _status.text = Tuning.save())
	_button(buttons, "저장값 불러오기", func() -> void: _reload(true))
	_button(buttons, "기본값", func() -> void: _reload(false))
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_status.text = "바꾸면 바로 적용됩니다."
	column.add_child(_status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	rebuild()


func _reload(use_saved: bool) -> void:
	Tuning.load_all(use_saved)
	rebuild()
	_status.text = "저장값을 불러왔습니다." if use_saved else "기본값으로 되돌렸습니다."


## 차를 바꿔 타면 새 차의 수치로 다시 채운다.
func rebuild() -> void:
	for child in _list.get_children():
		child.queue_free()
	_section("드리프트", Tuning.drift)
	for surface: String in Tuning.surfaces:
		_section(Hud.SURFACE_NAMES[surface], Tuning.surfaces[surface])
	_section("차량: %s" % Tuning.spec()["name"], Tuning.car)


func _section(title: String, values: Dictionary) -> void:
	var heading := Label.new()
	heading.text = title
	heading.add_theme_color_override("font_color", Color("ffcf5c"))
	_list.add_child(heading)
	for key: String in values:
		if key not in HIDDEN:
			_slider(values, key)


func _slider(values: Dictionary, key: String) -> void:
	var value: float = values[key]
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = NAMES[key]
	label.custom_minimum_size.x = 180
	var slider := HSlider.new()
	slider.min_value = 0.0 if key in RATIOS else value * 0.25
	slider.max_value = 1.0 if key in RATIOS else value * 2.5
	slider.step = (slider.max_value - slider.min_value) / 200.0
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# 방향키가 차가 아니라 슬라이더를 움직이는 일을 막는다.
	slider.focus_mode = Control.FOCUS_NONE
	var number := Label.new()
	number.custom_minimum_size.x = 64
	number.text = _format(value)
	slider.value_changed.connect(func(v: float) -> void:
		values[key] = v
		number.text = _format(v))
	row.add_child(label)
	row.add_child(slider)
	row.add_child(number)
	_list.add_child(row)


func _format(v: float) -> String:
	return "%.0f" % v if v >= 100.0 else "%.2f" % v


func _button(parent: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
