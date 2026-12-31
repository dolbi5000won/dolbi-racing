class_name Menu
extends CanvasLayer
## 첫 화면, 코스와 차량 선택, 설정, 일시 정지, 결과. 키보드 방향키와 패드로만 다룬다.

signal chosen(session: Session)
signal car_previewed(id: String)
signal resumed
signal restart_asked
signal next_asked
signal quit_asked

const YELLOW := Color("ffd83d")
const INK := Color("14202b")
const VOICES := {"ko": "한국어", "en": "English"}

var _shade := TextureRect.new()
var _title := Label.new()
var _lead := Label.new()  # 질문처럼 목록 위에 오는 글
var _list := VBoxContainer.new()
var _info := Label.new()
var _hint := Label.new()
var _back := Callable()
var _session: Session


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	var fade := Gradient.new()
	fade.set_color(0, Color(0.04, 0.10, 0.16, 0.88))
	fade.set_color(1, Color(0.04, 0.10, 0.16, 0.0))
	var fill := GradientTexture2D.new()
	fill.gradient = fade
	fill.fill_from = Vector2(0.3, 0)
	fill.fill_to = Vector2(1, 0.12)
	_shade.texture = fill
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade.anchor_right = 0.62
	_shade.anchor_bottom = 1.0
	add_child(_shade)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 64
	column.offset_top = 44
	column.offset_bottom = -20
	column.add_theme_constant_override("separation", 16)
	add_child(column)
	style(_title, 54, YELLOW)
	style(_lead, 27, Color.WHITE)
	style(_info, 21, Color("dfe9ee"))
	style(_hint, 15, Color("a9bcc6"))
	_list.add_theme_constant_override("separation", 2)
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for part: Control in [_title, _lead, _list, _info, _hint]:
		column.add_child(part)
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		return
	get_viewport().set_input_as_handled()
	if _back.is_valid():
		_back.call()


func close() -> void:
	hide()
	for child in _list.get_children():
		child.queue_free()


func show_title() -> void:
	_session = null
	var record := ""
	if not SaveData.championship.is_empty():
		record = "챔피언십 최고  %d위   %s" % [SaveData.championship["place"], Session.clock(SaveData.championship["time"])]
	_open("돌비 랠리", [
		["챔피언십", _pick_mode.bind(Session.Mode.CHAMPIONSHIP), "여섯 코스를 이어 달린다. 15위로 출발해 앞차를 추월한다."],
		["타임어택", _pick_mode.bind(Session.Mode.TIME_ATTACK), "혼자 달려 내 최고 기록의 고스트를 이긴다."],
		["연습", _pick_mode.bind(Session.Mode.PRACTICE), "제한 시간 없이 코스와 시험장을 달린다."],
		["드라이브", _pick_mode.bind(Session.Mode.DRIVE), "운전석에 앉아 제한 시간 없이 편하게 달린다.\n굽은 길에서는 알아서 속도를 줄이고, 길이 끝나면 다음 길로 이어진다."],
		["설정", show_settings.bind(show_title), "음성, 음량, 음악, 진동, 전체 화면, 그래픽"],
		["시험 의견 남기기", _ask.bind(0, {}), "질문 8개에 답하면 주행 기록과 함께 파일 하나로 묶어 준다.\n인터넷으로 자동 전송하지 않는다."],
		["끝내기", func() -> void: get_tree().quit(), ""],
	], Callable(), record)


func _pick_mode(mode: Session.Mode) -> void:
	_session = Session.new()
	_session.mode = mode
	_session.car = SaveData.settings["car"]
	_session.manual = SaveData.settings["manual"]
	_session.sky = SaveData.settings["sky"]
	if mode == Session.Mode.CHAMPIONSHIP:
		_show_cars()
	else:
		_show_courses()


func _ask(index: int, answers: Dictionary) -> void:
	if index >= Playtest.QUESTIONS.size():
		_finish_survey(answers)
		return
	var q: Array = Playtest.QUESTIONS[index]
	var entries: Array = []
	for i in q[2].size():
		entries.append([q[2][i], func() -> void:
			answers[q[0]] = i
			_ask(index + 1, answers), ""])
	_open("의견  %d / %d" % [index + 1, Playtest.QUESTIONS.size()], entries,
		show_title if index == 0 else _ask.bind(index - 1, answers), "", 0, q[1])


func _finish_survey(answers: Dictionary) -> void:
	Playtest.save_answers(answers)
	var path := Playtest.pack()
	var entries: Array = [["메뉴로", show_title, ""]]
	if path != "":
		entries.push_front(["파일 보기", func() -> void: OS.shell_show_in_file_manager(path), ""])
	_open("고맙습니다", entries, show_title, "바탕 화면에 만든 파일을 개발자에게 보내 주세요.\n" + path.get_file() if path != "" else "파일을 만들지 못했습니다. 개발자에게 알려 주세요.")


func _show_courses() -> void:
	var places := Session.COURSES + (Session.GROUNDS if _session.mode == Session.Mode.PRACTICE else [])
	var entries: Array = []
	for i in places.size():
		var note: String = places[i]["note"]
		if _session.mode != Session.Mode.DRIVE:
			for kind: Array in [["", "\n최고 기록  "], ["_rain", "\n빗길 최고 기록  "]]:
				var record: Dictionary = SaveData.best.get(places[i]["id"] + kind[0], {})
				if not record.is_empty():
					note += kind[1] + Session.clock(record["time"])
		entries.append([places[i]["name"], func() -> void:
			_session.course = i
			_show_cars(), note])
	_open(Session.MODE_NAMES[_session.mode], entries, show_title)


func _show_cars() -> void:
	var entries: Array = []
	for id: String in Tuning.cars:
		var spec: Dictionary = Tuning.cars[id]
		var stats: Array = spec["stats"]
		var note := "%s\n%s\n\n최고 속도  %s\n가속  %s\n안정감  %s" % [spec["kind"], spec["note"], _bar(stats[0]), _bar(stats[1]), _bar(stats[2])]
		entries.append([spec["name"], func() -> void:
			_session.car = id
			if _session.mode == Session.Mode.DRIVE:
				_go_drive()
			else:
				_show_gearbox(), note, func() -> void: car_previewed.emit(id)])
	var back := show_title if _session.mode == Session.Mode.CHAMPIONSHIP else _show_courses
	_open("차량", entries, back, "", Tuning.cars.keys().find(_session.car))


## 드라이브는 언제나 자동 변속이다. 저장해 둔 변속 설정은 바꾸지 않는다.
func _go_drive() -> void:
	_session.manual = false
	SaveData.settings["car"] = _session.car
	_show_skies(_show_cars)


## 출발 전에 시간과 날씨를 고른다. 고른 것은 다음에도 먼저 골라져 있다.
func _show_skies(back: Callable) -> void:
	var notes := {
		"day": "해가 뜬 맑은 날.", "night": "전조등과 가로등을 켜고 달린다.",
		"rain": "길이 젖어 더 미끄럽다. 제한 시간을 조금 더 준다.", "rain_night": "젖은 길에 불빛이 비친다. 길도 미끄럽다.",
		"any": "길마다 무작위로 바뀐다."}
	var names := Daylight.NAMES.merged({"any": "길마다 다르게"})
	var only_night: bool = _session.place().has("skies")
	if only_night:
		names = {"night": "비 갠 밤", "rain_night": "비 오는 밤"}
		notes = {"night": "비가 막 그쳤다. 젖은 길에 간판 불빛이 비치지만 미끄럽지는 않다.", "rain_night": "빗속을 달린다. 길이 더 미끄럽고, 제한 시간을 조금 더 준다."}
		_session.sky = _session.pick_sky()
	var entries: Array = []
	for id: String in names:
		entries.append([names[id], func() -> void:
			_session.sky = id
			if not only_night:  # 밤뿐인 길에서 고른 것은 다른 길의 하늘까지 바꾸지 않는다
				SaveData.settings["sky"] = id
				SaveData.save()
			chosen.emit(_session), notes[id]])
	_open("시간과 날씨", entries, back, "", names.keys().find(_session.sky))


func _show_gearbox() -> void:
	var go := func(manual: bool) -> void:
		_session.manual = manual
		SaveData.settings["car"] = _session.car
		SaveData.settings["manual"] = manual
		_show_skies(_show_gearbox)
	_open("변속", [
		["자동", go.bind(false), "변속은 맡기고 조향과 드리프트에 집중한다."],
		["수동", go.bind(true), "알맞은 단을 쓰면 자동보다 조금 빠르다.\n올림 E · RB     내림 Q · LB"],
	], _show_cars, "", int(_session.manual))


func show_settings(back: Callable, focus := 0) -> void:
	var s := SaveData.settings
	var change := func(index: int, key: String, value: Variant) -> void:
		s[key] = value
		SaveData.save()
		apply_settings()
		show_settings(back, index)
	var volume: float = s["volume"]
	var music: float = s["music"]
	var louder := func(value: float) -> float: return 0.0 if value > 0.95 else snappedf(value + 0.2, 0.2)
	_open("설정", [
		["코드라이버  %s" % VOICES[s["voice"]], func() -> void: change.call(0, "voice", "en" if s["voice"] == "ko" else "ko"), "다음 경기부터 바뀐다. 지금 음성은 녹음 전의 임시 음성이다."],
		["음량  %d%%" % roundi(volume * 100), func() -> void: change.call(1, "volume", louder.call(volume)), "누를 때마다 20%씩 커진다."],
		["배경 음악  %s" % ("끔" if music < 0.05 else "%d%%" % roundi(music * 100)), func() -> void: change.call(2, "music", louder.call(music)), "누를 때마다 20%씩 커진다. 달리는 중에는 M · 십자 키 위로 곡을 바꾼다."],
		["패드 진동  %s" % ("켬" if s["vibration"] else "끔"), func() -> void: change.call(3, "vibration", not s["vibration"]), "노면에 따라 진동이 달라진다."],
		["전체 화면  %s" % ("켬" if s["fullscreen"] else "끔"), func() -> void: change.call(4, "fullscreen", not s["fullscreen"]), ""],
		["그래픽  %s" % ("높음" if s["rich"] else "보통"), func() -> void: change.call(5, "rich", not s["rich"]), "화면이 끊기면 보통으로 바꾼다. 빛 번짐과 움직임 번짐도 꺼진다. 나무 그림자는 다음 경기부터 바뀐다."],
		["돌아가기", back, ""],
	], back, "", focus)


static func apply_settings() -> void:
	AudioServer.set_bus_volume_linear(0, SaveData.settings["volume"])
	Music.apply_volume()
	if DisplayServer.get_name() == "headless":
		return
	limit_render_size()
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if SaveData.settings["fullscreen"] != full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if SaveData.settings["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED)


## 4K 화면에서도 내장 그래픽으로 60fps가 나오도록 3D만 정해진 줄 수로 그린다. 글자는 원래 해상도다.
static func limit_render_size() -> void:
	var window := (Engine.get_main_loop() as SceneTree).root
	var rich: bool = SaveData.settings["rich"]
	# 4K는 확대에도 시간이 들어, 계단 현상 제거(약 4ms)까지 켜면 내장 그래픽이 60fps를 넘지 못한다.
	# 30Hz 화면은 한 장에 33ms를 쓸 수 있어 켜 둔다.
	var room := window.size.y <= 1440 or absf(DisplayServer.screen_get_refresh_rate() - 30.0) < 5.0
	window.msaa_3d = Viewport.MSAA_2X if rich and room else Viewport.MSAA_DISABLED
	window.scaling_3d_scale = minf(1.0, (1080.0 if rich else 810.0) / maxf(window.size.y, 1.0))
	FilmLook.roomy = rich and room
	FilmLook.refresh()


func show_pause(driving := false) -> void:
	var entries: Array = [
		["계속 달리기", resumed.emit, ""],
		["다시 출발", restart_asked.emit, "R · Y를 눌러도 된다."],
		["설정", show_settings.bind(show_pause.bind(driving)), ""],
		["메뉴로", quit_asked.emit, "" if driving else "지금 경기는 저장되지 않는다."],
	]
	if driving:
		entries.insert(1, ["다음 길로", next_asked.emit, "다른 길에서 이어 달린다."])
	_open("일시 정지", entries, resumed.emit)


## 한 코스를 마쳤을 때. note에는 새 기록 같은 한 줄 소식을 넣는다.
func show_result(session: Session, race: Race, note: String) -> void:
	var finished := race.phase == Race.Phase.FINISHED
	var lines: Array[String] = []
	if note != "":
		lines.append(note + "\n")
	var rows := race.splits.size() if race.splits.size() <= 6 else ceili(race.splits.size() / 2.0)
	for row in rows:  # 구간이 많은 길은 두 줄로 나란히 적는다
		var cells: Array[String] = []
		for i in range(row, race.splits.size(), rows):
			cells.append("구간 %d    %.2f초" % [i + 1, race.splits[i]])
		lines.append("        ".join(cells))
	if finished:
		lines.append("합계    %s" % Session.clock(race.elapsed))
	var title := "시간 초과"
	if finished:
		title = "%d위로 완주" % race.position if session.has_rivals() else "완주"
	var entries: Array = []
	if finished and session.has_next():
		var next: String = Session.COURSES[session.course + 1]["name"]
		entries.append(["다음 코스: " + next, next_asked.emit, ""])
	elif finished and session.is_complete():
		entries.append(["최종 결과", _show_final.bind(session), ""])
	entries.append(["다시 달리기", restart_asked.emit, ""])
	entries.append(["메뉴로", quit_asked.emit, ""])
	_open(title, entries, Callable(), "\n".join(lines))


func _show_final(session: Session) -> void:
	var last: Dictionary = session.results[-1]
	var better := SaveData.submit_championship(last["place"], session.total_time(), session.car)
	var lines: Array[String] = []
	if better:
		lines.append("최고 성적!")
	for r in session.results:
		var head := "%s    %d위    %s" % [r["name"], r["place"], Session.clock(r["time"])]
		var splits: Array = r["splits"].map(func(t: float) -> String: return "%.2f" % t)
		if splits.size() <= 6:
			lines.append(head + "      구간  " + "  ".join(splits))
			continue
		lines.append(head)
		for i in range(0, splits.size(), 9):
			lines.append(("      구간  " if i == 0 else "                ") + "  ".join(splits.slice(i, i + 9)))
	lines.append("\n합계  %s     재출발 %d번     차량 %s" % [Session.clock(session.total_time()), session.retries, Tuning.cars[session.car]["name"]])
	_open("챔피언십 최종 %d위" % last["place"], [["메뉴로", quit_asked.emit, ""]], quit_asked.emit, "\n".join(lines))


## entries: [글자, 눌렀을 때, 설명, (선택) 골랐을 때]
func _open(title: String, entries: Array, back: Callable, info := "", focus := 0, lead := "") -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_back = back
	_title.text = title
	_lead.text = lead
	_lead.visible = lead != ""
	_info.text = info
	_hint.text = "방향키 · 스틱  고르기     Enter · A  결정" + ("     Esc · B  뒤로" if back.is_valid() else "")
	show()
	var buttons: Array[Button] = []
	for entry: Array in entries:
		var b := Button.new()
		b.text = entry[0]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.focus_mode = Control.FOCUS_ALL
		style(b, 32, Color.WHITE)
		for state in ["font_focus_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(state, YELLOW)
		for state in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		b.pressed.connect(entry[1])
		b.mouse_entered.connect(b.grab_focus)
		b.focus_entered.connect(func() -> void:
			if entry[2] != "":
				_info.text = entry[2] + ("\n\n" + info if info != "" else "")
			if entry.size() > 3:
				(entry[3] as Callable).call())
		_list.add_child(b)
		buttons.append(b)
	for i in buttons.size():  # 끝에서 처음으로 이어진다
		buttons[i].focus_neighbor_top = buttons[i - 1].get_path()
		buttons[i].focus_neighbor_bottom = buttons[(i + 1) % buttons.size()].get_path()
	buttons[clampi(focus, 0, buttons.size() - 1)].grab_focus()


## 메뉴와 시작 화면이 함께 쓰는 글자 모양.
static func style(c: Control, size: int, color: Color) -> void:
	c.add_theme_font_override("font", RaceHud.font())
	c.add_theme_font_size_override("font_size", size)
	c.add_theme_color_override("font_color", color)
	c.add_theme_color_override("font_outline_color", INK)
	c.add_theme_constant_override("outline_size", maxi(size / 5, 5))


static func _bar(value: float) -> String:
	return "■".repeat(int(value)) + "□".repeat(5 - int(value))
