class_name DriveHud
extends CanvasLayer
## 드라이브 화면. 길 이름, 가까워지는 명소의 이름, 잠깐 보이는 조작 안내뿐이다.
## 길이 바뀔 때 화면을 어둡게 했다가 밝힌다.

const FADE := 0.9
const TITLE_SECONDS := 4.5
const HELP_SECONDS := 10.0
const SEEN_FROM := 150.0
const TOWER_SEEN_FROM := 300.0

var race: Race
var car: Vehicle
var camera: ChaseCamera
## [이름, 거리]의 목록. 가까운 차례로 늘어놓는다.
var sights: Array = []

var _title: Label
var _sight: Label
var _speed: Label
var _help: Label
var _shade := ColorRect.new()
var _clock := 0.0
var _leaving := false


func _ready() -> void:
	_title = _label(Control.PRESET_CENTER_TOP, 46, 70)
	_title.text = race.course.title
	_sight = _label(Control.PRESET_CENTER_TOP, 30, 40)
	_speed = _label(Control.PRESET_BOTTOM_RIGHT, 40, 22)
	_help = _label(Control.PRESET_CENTER_BOTTOM, 19, 26)
	_help.text = "가속 ↑ · RT     제동 ↓ · LT     둘러보기 Z X · 오른쪽 스틱\n시점 C · X     음악 M · 십자 키 위     메뉴 Esc · Start"
	_shade.color = Color.BLACK
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)


func restart() -> void:
	_clock = 0.0
	_leaving = false
	_shade.modulate.a = 1.0


## 길 끝에서 화면을 어둡게 한다.
func leave() -> void:
	_leaving = true


func _process(dt: float) -> void:
	_clock += dt
	_shade.modulate.a = move_toward(_shade.modulate.a, 1.0 if _leaving else 0.0, dt / FADE)
	_title.modulate.a = clampf(TITLE_SECONDS - _clock, 0.0, 1.0)
	_help.modulate.a = clampf(HELP_SECONDS - _clock, 0.0, 1.0)
	_speed.visible = camera.view != ChaseCamera.View.COCKPIT
	_speed.text = "%d km/h" % roundi(car.linear_velocity.length() * 3.6)
	var shown := sight_ahead()
	if shown != "":
		_sight.text = shown
	_sight.modulate.a = move_toward(_sight.modulate.a, 1.0 if shown != "" and _title.modulate.a <= 0.0 else 0.0, dt * 2.0)


## 곧 지나갈 명소. 없으면 빈 글자.
func sight_ahead() -> String:
	var here := race.rivals.player.x
	for s: Array in sights:
		var gap := float(s[1]) - here
		if gap > 0.0 and gap < (TOWER_SEEN_FROM if "타워" in s[0] else SEEN_FROM):
			return s[0]
	return ""


func _label(preset: Control.LayoutPreset, size: int, edge: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", RaceHud.font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", maxi(size / 5, 6))
	l.add_theme_color_override("font_outline_color", Color("14202b"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_preset(preset)
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_BOTTOM_RIGHT else Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_END if preset == Control.PRESET_CENTER_TOP else Control.GROW_DIRECTION_BEGIN
	l.position = Vector2(-28 if preset == Control.PRESET_BOTTOM_RIGHT else 0, edge if preset == Control.PRESET_CENTER_TOP else -edge)
	add_child(l)
	return l
