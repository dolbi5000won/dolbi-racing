class_name Opening
extends CanvasLayer
## 시작 화면. 밤거리를 달리는 영상 위에 제목을 띄운다. 아무 키나 누르면 비켜서, 뒤에 세워 둔 메뉴를 보인다.
## 영상은 opening/에서 뽑았다. 다시 뽑아 넣는 법은 opening/README.md에 있다.

enum Step { WARMING, SHOWN, CLOSING, LEAVING }

const MOVIE := "res://assets/video/opening.ogv"
const FADE := 0.3
## 뒤의 3D를 몇 장 그려 본 뒤에 끈다. 메뉴로 넘어갈 때 처음 그리느라 멈칫하지 않는다.
const WARM_FRAMES := 3
## 다른 창으로 가거나 소리를 키우려고 누르는 키는 시작으로 치지 않는다.
const NOT_START: Array[Key] = [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_PRINT, KEY_VOLUMEUP, KEY_VOLUMEDOWN, KEY_VOLUMEMUTE]

var movie := VideoStreamPlayer.new()
var title := Label.new()

var _prompt := Label.new()
var _cover := ColorRect.new()  # 어두워졌다 밝아지는 막
var _step := Step.WARMING
var _frames := 0
var _clock := 0.0


func _ready() -> void:
	layer = 6  # 메뉴보다 위
	var frame := AspectRatioContainer.new()
	frame.ratio = 16.0 / 9.0
	frame.stretch_mode = AspectRatioContainer.STRETCH_COVER
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(frame)
	movie.stream = load(MOVIE)
	movie.expand = true
	movie.loop = true
	frame.add_child(movie)
	_add_text(title, "돌비 랠리", 112, Menu.YELLOW, Control.PRESET_TOP_WIDE)
	title.offset_top = 30
	_add_text(_prompt, "아무 키나 누르세요", 30, Color.WHITE, Control.PRESET_BOTTOM_WIDE)
	_prompt.offset_top = -92
	_cover.color = Color.BLACK
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cover)


func _exit_tree() -> void:
	movie.stop()
	get_viewport().disable_3d = false


func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()  # 뒤의 메뉴가 받지 않게 한다
	if _step == Step.SHOWN and _is_start(event):
		_step = Step.CLOSING


func _is_start(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	if event is InputEventKey:
		return event.keycode not in NOT_START and not event.alt_pressed and not event.meta_pressed
	if event is InputEventMouseButton:
		return event.button_index <= MOUSE_BUTTON_MIDDLE  # 바퀴를 굴린 것은 빼고
	return event is InputEventJoypadButton


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)  # 한 장이 늦어도 어두워지는 과정을 건너뛰지 않는다
	match _step:
		Step.WARMING:
			_frames += 1
			if _frames > WARM_FRAMES:
				get_viewport().disable_3d = true
				movie.play()
				_step = Step.SHOWN
		Step.SHOWN:
			_clock += dt
			_fade_to(0.0, dt * 0.5)
		Step.CLOSING:
			if _fade_to(1.0, dt):
				get_viewport().disable_3d = false
				for part: CanvasItem in [movie, title, _prompt]:
					part.hide()
				movie.stop()
				_step = Step.LEAVING
		Step.LEAVING:
			if _fade_to(0.0, dt):
				queue_free()
	title.modulate.a = smoothstep(0.5, 1.4, _clock)
	_prompt.modulate.a = smoothstep(1.6, 2.4, _clock) * (0.7 + 0.3 * cos((_clock - 2.4) * 2.6))


## 막의 진하기를 옮긴다. 다 옮겼으면 true.
func _fade_to(alpha: float, dt: float) -> bool:
	_cover.color.a = move_toward(_cover.color.a, alpha, dt / FADE)
	return _cover.color.a == alpha


func _add_text(label: Label, text: String, size: int, color: Color, place: Control.LayoutPreset) -> void:
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Menu.style(label, size, color)
	label.set_anchors_preset(place)
	add_child(label)
