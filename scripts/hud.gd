class_name Hud
extends CanvasLayer
## 주행 정보. 조작감을 조정할 때 필요한 값만 보여 준다.

const SURFACE_NAMES := {"asphalt": "아스팔트", "dirt": "단단한 흙", "gravel": "자갈", "salt": "소금", "mud": "진흙", "snow": "눈", "ice": "빙판"}
const STATE_NAMES := {Vehicle.State.GRIP: "접지", Vehicle.State.DRIFT: "드리프트", Vehicle.State.ALIGN: "정렬"}
const HELP := "조향 ←→ / 왼쪽 스틱   가속 ↑ / RT   제동 ↓ / LT   재출발 R / Y   시점 C / X   메뉴 Esc / Start"

var car: Vehicle
var timer: LapTimer
var _speed: Label
var _state: Label
var _laps: Label


func _ready() -> void:
	_speed = _label(Control.PRESET_BOTTOM_RIGHT, 44, HORIZONTAL_ALIGNMENT_RIGHT)
	_state = _label(Control.PRESET_BOTTOM_LEFT, 20, HORIZONTAL_ALIGNMENT_LEFT)
	_laps = _label(Control.PRESET_TOP_LEFT, 22, HORIZONTAL_ALIGNMENT_LEFT)
	var help := _label(Control.PRESET_CENTER_BOTTOM, 14, HORIZONTAL_ALIGNMENT_CENTER)
	help.text = HELP


func _process(_dt: float) -> void:
	_speed.text = "%d km/h" % roundi(car.linear_velocity.length() * 3.6)
	var under := car.wheels.map(func(w: Vehicle.Wheel) -> String:
		return SURFACE_NAMES[w.surface] if w.grounded else "공중")
	_state.text = "%s  %d°\n앞 %s | %s\n뒤 %s | %s" % [STATE_NAMES[car.state], roundi(absf(rad_to_deg(car.slip_angle))),
		under[0], under[1], under[2], under[3]]
	_laps.visible = timer != null
	if timer:
		var best := "--" if timer.best == INF else "%.2f" % timer.best
		_laps.text = "%.2f\n최고 %s" % [timer.current(), best]
		if not timer.laps.is_empty():
			_laps.text += "\n직전 %.2f" % timer.laps[-1]
		if timer.laps.size() >= 2:
			_laps.text += "\n최근 %d회 편차 %.1f%% (목표 3%%)" % [timer.laps.size(), timer.spread() * 100.0]


func _label(preset: Control.LayoutPreset, size: int, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.horizontal_alignment = align
	l.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 20)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH if preset == Control.PRESET_CENTER_BOTTOM else (
		Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_BOTTOM_RIGHT else Control.GROW_DIRECTION_END)
	l.grow_vertical = Control.GROW_DIRECTION_END if preset == Control.PRESET_TOP_LEFT else Control.GROW_DIRECTION_BEGIN
	add_child(l)
	return l
