class_name RaceHud
extends CanvasLayer
## 경기 화면. 달리는 동안에는 남은 시간, 순위, 속도, 다음 코너 화살표만 보인다.

const YELLOW := Color("ffd83d")
const RED := Color("ff5340")
const LEVEL_COLORS := [Color.WHITE, Color("7be08a"), Color("ffd83d"), Color("ff9a3d"), Color("ff5340")]
const CALL_SECONDS := 2.2

static var _font: FontVariation

var race: Race
var car: Vehicle
var sound: RaceSound

var _time: Label
var _time_title: Label
var _position: Label
var _speed: Label
var _message: Label
var _gear: Label
var _ended := false
var _arrow: Control
var _notes: Array[PaceNotes.Note] = []
var _next := 0
var _note: PaceNotes.Note
var _message_time := 0.0


## 메뉴와 함께 쓰는 굵고 기울어진 글꼴.
static func font() -> Font:
	if _font == null:
		# 획이 겹친 글꼴을 억지로 굵게 하면 글자 안에 선이 생기므로, 처음부터 굵은 글꼴을 쓴다.
		var bold := SystemFont.new()
		bold.font_names = ["Malgun Gothic", "Noto Sans KR", "sans-serif"]
		bold.font_weight = 700
		_font = FontVariation.new()
		_font.base_font = bold
		_font.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
	return _font


func _ready() -> void:
	_time_title = _label(Control.PRESET_CENTER_TOP, 20, 14)
	_time_title.text = "남은 시간" if race.timed else "기록"
	_time = _label(Control.PRESET_CENTER_TOP, 68, 32)
	_position = _label(Control.PRESET_TOP_LEFT, 58, 18)
	_speed = _label(Control.PRESET_BOTTOM_RIGHT, 58, 18)
	_message = _label(Control.PRESET_CENTER, 64, 0)
	_gear = _label(Control.PRESET_BOTTOM_RIGHT, 40, 92)
	_gear.visible = car.manual
	_position.visible = race.rivals.count > 0
	_arrow = Control.new()
	_arrow.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_arrow.position = Vector2(0, 205)
	_arrow.draw.connect(_draw_arrow)
	add_child(_arrow)
	_notes = PaceNotes.build(race.course)
	race.counted.connect(_on_counted)
	race.checkpoint_passed.connect(_on_checkpoint)
	race.ended.connect(_on_ended)
	race.rescued.connect(func() -> void: _say("길로 되돌림", Color.WHITE, 1.4))
	restart()


func restart() -> void:
	_next = 0
	_note = null
	_ended = false
	_message.text = ""


func _process(dt: float) -> void:
	_time.text = "%d" % ceili(race.time_left) if race.timed else Session.clock(race.elapsed)
	_time.visible = not _ended
	_time_title.visible = _time.visible
	var low := race.timed and race.time_left < 6.0 and race.phase == Race.Phase.RACING
	_time.modulate = RED if low and fmod(race.time_left, 0.5) > 0.25 else (YELLOW if not low else Color.WHITE)
	_position.text = "%d위 / %d" % [race.position, Rivals.COUNT + 1]
	_speed.text = "%d km/h" % roundi(car.linear_velocity.length() * 3.6)
	_gear.text = "%d단" % (car.gear + 1)
	_gear.modulate = RED if car.revs() > 0.97 else Color.WHITE
	_message_time -= dt
	if _message_time <= 0.0:
		_message.text = "반대 방향!" if race.is_wrong_way() else ""
		_message.modulate = RED
	_update_note()


func _update_note() -> void:
	var here := race.rivals.player.x
	var ahead := maxf(car.linear_velocity.length(), 14.0) * CALL_SECONDS
	while _next < _notes.size() and _notes[_next].start - here < ahead:
		var n := _notes[_next]
		_next += 1
		if n.end < here or n.start > race.course.finish:
			continue
		if race.can_drive():
			sound.say(n.clip, n.side != 0)
		if n.side != 0:
			_note = n
			_arrow.queue_redraw()
	if _note and (here > lerpf(_note.start, _note.end, 0.5) or not race.can_drive()):
		_note = null
	_arrow.visible = _note != null


## 코너가 급할수록 더 많이 꺾인 화살표.
func _draw_arrow() -> void:
	if _note == null:
		return
	var bend: float = [0.0, 40.0, 70.0, 100.0, 170.0][_note.sharpness]
	var points := PackedVector2Array([Vector2(0, 60), Vector2(0, 15)])
	var angle := 0.0
	var p := Vector2(0, 15)
	for i in 10:
		angle += deg_to_rad(bend) / 10.0
		p += Vector2(-sin(angle) * _note.side, -cos(angle)) * 7.5
		points.append(p)
	var way := Vector2(-sin(angle) * _note.side, -cos(angle))
	var tip := p + way * 26.0
	var wing := way.orthogonal() * 24.0
	var color: Color = LEVEL_COLORS[_note.sharpness]
	for pass_index in 2:
		var c := Color(0, 0, 0, 0.8) if pass_index == 0 else color
		var grow := 5.0 if pass_index == 0 else 0.0
		_arrow.draw_polyline(points, c, 17.0 + grow * 2.0)
		_arrow.draw_colored_polygon(PackedVector2Array([
			tip + way * grow * 2.0, p + wing * (1.0 + grow / 14.0) - way * grow, p - wing * (1.0 + grow / 14.0) - way * grow]), c)


func _on_counted(number: int) -> void:
	_say("출발!" if number == 0 else str(number), YELLOW if number == 0 else Color.WHITE, 0.9)


## 경기에서는 더해진 시간을, 혼자 달릴 때는 최고 기록과의 차이를 보여 준다.
func _on_checkpoint(index: int, bonus: float) -> void:
	var town := "" if race.course.towns.is_empty() else str(race.course.towns[index]) + "  "  # 막 들어선 도시
	if race.timed:
		_say("%s+%.1f초" % [town, bonus], YELLOW, 2.2 if town else 1.6)
		return
	var best: Dictionary = SaveData.best.get(SaveData.record_id(race.course.id), {})
	if best.is_empty():
		_say(town + Session.clock(race.elapsed), YELLOW, 1.6)
		return
	var target := 0.0
	for i in index + 1:
		target += float(best["splits"][i])
	var gap := race.elapsed - target
	_say("%s%+.2f초" % [town, gap], LEVEL_COLORS[1] if gap < 0.0 else RED, 1.6)


func _on_ended(finished: bool) -> void:
	_ended = true
	_say("완주!" if finished else "시간 초과", YELLOW if finished else RED, 1.4)


func _say(text: String, color: Color, seconds: float) -> void:
	_message.text = text
	_message.modulate = color
	_message_time = seconds


func _label(preset: Control.LayoutPreset, size: int, top: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", maxi(size / 5, 7))
	l.add_theme_color_override("font_outline_color", Color("14202b"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_preset(preset)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	match preset:
		Control.PRESET_TOP_LEFT:
			l.grow_horizontal = Control.GROW_DIRECTION_END
			l.position = Vector2(28, top)
		Control.PRESET_BOTTOM_RIGHT:
			l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			l.grow_vertical = Control.GROW_DIRECTION_BEGIN
			l.position = Vector2(-28, -top)
		Control.PRESET_CENTER:
			l.grow_vertical = Control.GROW_DIRECTION_BOTH
			l.position = Vector2(0, -40)
		_:
			l.position.y = top
	add_child(l)
	return l
