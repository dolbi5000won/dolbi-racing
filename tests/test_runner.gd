extends Node3D
## 화면 없이 주행 모델을 돌려 계획서의 기준을 수치로 확인한다.
## 실행: sh tools/test.sh (묶음 이름을 주면 그 묶음만 돈다)

const LOOP := "res://config/courses/test_loop.json"
const TICKS := 120

var _failures := 0
var _world: Node3D
var _car: Vehicle


func _ready() -> void:
	SaveData.enabled = false
	Tuning.load_all(false)
	var suites: Dictionary[String, Callable] = {"basic": _suite_basic, "drift": _suite_drift, "laps": _suite_laps, "input": _suite_input, "flow": _suite_flow, "scenery": _suite_scenery,
		"cars": _suite_cars, "gearbox": _suite_gearbox, "robust": _suite_robust, "drive": _suite_drive, "sky": _suite_sky, "opening": _suite_opening, "neon": _suite_neon, "snow": _suite_snow, "world": _suite_world, "night": _suite_city_night, "gate": _suite_gate, "film": _suite_film}
	var targets := {"coast": 70.0, "autumn": 80.0, "hangang": 335.0, "jeju": 80.0, "coal": 90.0, "neon": 80.0, "snow": 86.0, "world": 494.0}
	for i in Session.COURSES.size():
		var id: String = Session.COURSES[i]["id"]
		suites["race_" + id] = _suite_race.bind(i, targets[id])
		suites["chaos_" + id] = _suite_chaos.bind(i)
		suites["drive_" + id] = _suite_drive_road.bind(i, "day")
		suites["rain_" + id] = _suite_drive_road.bind(i, "rain")
		suites["easy_" + id] = _suite_easy_drive.bind(i, "day")
		suites["easyrain_" + id] = _suite_easy_drive.bind(i, "rain")
		if id in ["hangang", "world"]:  # 길이 길어서 한 번씩 따로 돌린다
			for luck in 3:
				suites["novice_%s_%d" % [id, luck + 1]] = _suite_novice.bind(i, [luck], [0.8])
		else:
			suites["novice_" + id] = _suite_novice.bind(i, [0, 1, 2], [0.6, 0.7, 0.8])
	var wanted := OS.get_cmdline_user_args()
	for suite in suites:
		if wanted.is_empty() or suite in wanted:
			await suites[suite].call()
	print("\n%s" % ("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _suite_basic() -> void:
	_test_tire_formula()
	_test_course_geometry()
	await _test_rest()
	await _test_surface_per_wheel()
	await _test_top_speed()
	await _test_straight_stability()
	await _test_plain_cornering()
	await _test_wall()


func _suite_drift() -> void:
	for surface: String in Tuning.surfaces:
		await _test_drift(surface)
	await _test_drift_direction_change()


## 실제 게임 장면을 띄우고 키보드와 패드 신호를 넣어 본다.
func _suite_input() -> void:
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	_start(game, Session.Mode.PRACTICE, Session.find("loop"))
	await _run(0.5)
	_key(KEY_UP, true)
	await _run(2.0)
	_check("키보드: 가속", game._car.forward_speed > 10.0, "%.0f km/h" % (game._car.forward_speed * 3.6))
	_check("기록: 출발하면 시계가 감", game._timer.running and game._timer.current() > 1.5)
	_key(KEY_RIGHT, true)
	await _run(0.4)
	_check("키보드: 오른쪽 조향", game._car.steer > 0.9 and game._car.angular_velocity.y < 0.0)
	_key(KEY_RIGHT, false)
	_key(KEY_UP, false)
	_key(KEY_R, true)
	await _run(0.5)
	_key(KEY_R, false)
	_check("재출발: 출발점에 멈춰 섬", game._car.linear_velocity.length() < 0.5
		and game._car.position.distance_to(game._spawn.origin) < 1.0 and not game._timer.running)
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_TRIGGER_RIGHT
	stick.axis_value = 0.5
	Input.parse_input_event(stick)
	await _run(0.2)
	_check("패드: 트리거를 반만 당기면 반만 가속", game._car.throttle > 0.35 and game._car.throttle < 0.6, "%.2f" % game._car.throttle)
	_key(KEY_TAB, true)
	await _run(0.1)
	_check("조정 창 열기", game._tuning.visible)
	_start(game, Session.Mode.PRACTICE, Session.find("ground"))
	await _run(0.6)
	_check("연습: 노면 시험장", game._timer == null and game._car.grounded_count() == 4)
	_start(game, Session.Mode.TIME_ATTACK, 0, "nalchi", true)
	await _run(0.3)
	_key(KEY_UP, true)
	await _run(4.0)
	_key(KEY_E, true)
	await _run(0.1)
	_key(KEY_E, false)
	_check("수동 변속: E로 한 단 올림", game._car.gear == 1, "%d단" % (game._car.gear + 1))
	_key(KEY_UP, false)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await get_tree().process_frame
	await get_tree().process_frame
	var before: float = game._race.elapsed
	for i in 30:
		await get_tree().process_frame
	_check("일시 정지: 시계가 멈추고 메뉴가 뜸", get_tree().paused and game._menu.visible and game._race.elapsed == before)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _run(0.2)
	_check("일시 정지: Esc로 이어서 달림", not get_tree().paused and not game._menu.visible and game._race.elapsed > before)
	game.free()


func _start(game: Node3D, mode: Session.Mode, course: int, car := "chadol", manual := false, sky := "day") -> void:
	var session := Session.new()
	session.mode = mode
	session.course = course
	session.car = car
	session.manual = manual
	session.sky = sky
	game.start_session(session)


## 게임을 켜면 뜨는 시작 화면. 키보드, 마우스, 패드의 아무 단추로나 메뉴로 넘어간다.
func _suite_opening() -> void:
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.physical_keycode = KEY_ENTER
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	var ways := {"Enter": enter, "마우스": click, "패드": pad}
	for way: String in ways:
		var game: Node3D = load("res://scenes/main.tscn").instantiate()
		add_child(game)
		await _run(0.5)
		var opening: Opening = game._opening
		_check("시작 화면(%s): 영상 위에 제목이 뜸" % way, opening.movie.is_playing() and opening.movie.stream_position > 0.0 and opening.title.text == "돌비 랠리")
		_check("시작 화면(%s): 뒤에 가린 3D는 그리지 않음" % way, get_viewport().disable_3d)
		if way == "Enter":
			await _test_opening_ignores(opening)
		var press: InputEvent = ways[way]
		press.pressed = true
		Input.parse_input_event(press)
		await _run(0.1)
		press = press.duplicate()
		press.pressed = false
		Input.parse_input_event(press)
		await _run(1.2)
		_check("시작 화면(%s): 메뉴로 넘어감" % way, not is_instance_valid(opening) and game._menu.visible and not get_viewport().disable_3d)
		_check("시작 화면(%s): 누른 단추가 메뉴까지 고르지 않음" % way, game._menu._title.text == "돌비 랠리" and _titles(game).begins_with("챔피언십"), game._menu._title.text)
		if way == "Enter":
			game.open_menu()
			await _run(0.1)
			_check("시작 화면: 메뉴로 돌아올 때는 다시 뜨지 않음", not is_instance_valid(game._opening) and game._menu.visible)
		game.free()

	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	_start(game, Session.Mode.PRACTICE, 0)
	await _run(0.2)
	_check("시작 화면: 경기가 시작되면 사라짐", not is_instance_valid(game._opening) and game._race != null and not get_viewport().disable_3d)
	game.free()


## 다른 창으로 가거나 소리를 키우려고 누른 키, 마우스를 움직이거나 굴린 것은 시작으로 치지 않는다.
func _test_opening_ignores(opening: Opening) -> void:
	var events: Array[InputEvent] = [InputEventMouseMotion.new()]
	for code: Key in [KEY_ALT, KEY_META, KEY_SHIFT, KEY_VOLUMEUP, KEY_PRINT]:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = true
		events.append(key)
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.alt_pressed = true
	tab.pressed = true
	events.append(tab)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	events.append(wheel)
	for event in events:
		Input.parse_input_event(event)
	await _run(1.0)
	_check("시작 화면: 창을 바꾸거나 소리를 키우는 키로는 넘어가지 않음", is_instance_valid(opening) and opening.movie.is_playing())
	for event in events:
		if event is InputEventKey:
			event.pressed = false
			Input.parse_input_event(event)


## 메뉴에서 시작해 모든 코스를 거쳐 최종 결과까지. 주행은 관문을 바로 통과시켜 건너뛴다.
func _suite_flow() -> void:
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await _run(0.1)
	_check("메뉴: 첫 화면과 차고 배경", game._menu.visible and game._garage != null)
	_press(game, "챔피언십")
	_press(game, "날치")
	_press(game, "수동")
	_press(game, "맑은 낮")
	await _run(0.2)
	_check("챔피언십: 고른 차와 변속으로 1코스 출발", game._race.course.id == "coast" and Tuning.selected == "nalchi"
		and game._car.manual and game._race.position == 15)
	var places: Array[int] = [9, 7, 5, 4, 3, 3, 3, 2]
	for i in places.size():
		while game._race.phase == Race.Phase.COUNTDOWN:
			await get_tree().physics_frame
		var expected: int = 15 if i == 0 else places[i - 1]
		_check("챔피언십: %d코스를 %d위로 출발" % [i + 1, expected], game._race.rivals.player_position() == expected, "%d위" % game._race.rivals.player_position())
		game._race.position = places[i]
		for gate in game._race.gates().size():
			game._race._pass_gate()
		await _run(Session.COURSES.size() * 0.5 + 0.2)
		_check("챔피언십: %d코스 결과 화면" % (i + 1), game._menu.visible, _titles(game))
		_check("챔피언십: %d코스 구간 기록이 화면에 다 들어감" % (i + 1), _overflow(game) == "", _overflow(game))
		if i < places.size() - 1:
			_press(game, "다음 코스: " + Session.COURSES[i + 1]["name"])
			await _run(0.1)
	_press(game, "최종 결과")
	_check("챔피언십: 최종 순위와 구간 기록", game._menu._title.text == "챔피언십 최종 2위" and game._menu._info.text.contains("세계 월드투어") and SaveData.championship["place"] == 2)
	_check("챔피언십: 구간이 많은 길이 있어도 결과가 화면에 다 들어감", _overflow(game) == "", _overflow(game))
	_press(game, "메뉴로")
	await _run(0.1)
	_check("메뉴: 결과에서 첫 화면으로", game._garage != null and game._menu._title.text == "돌비 랠리")

	# 시간 초과 뒤 바로 재도전
	_start(game, Session.Mode.CHAMPIONSHIP, 0)
	await _run(2.5)
	game._race.time_left = 0.01
	await _run(1.7)
	_check("시간 초과: 결과 화면에 재도전", game._menu.visible and _titles(game).contains("다시 달리기") and not _titles(game).contains("다음 코스"), _titles(game))
	_press(game, "다시 달리기")
	await _run(0.1)
	_check("시간 초과: 3초 안에 다시 출발", game._race.phase == Race.Phase.COUNTDOWN and not game._menu.visible)

	# 고스트: 적은 대로 되살아나는지
	_start(game, Session.Mode.TIME_ATTACK, 1)
	await _run(0.2)
	_check("타임어택: 상대 차량 없이 달림", game._race.rivals.list.is_empty() and not game._race.timed)
	while game._race.phase == Race.Phase.COUNTDOWN:
		await get_tree().physics_frame
	game._car.throttle = 1.0
	_key(KEY_UP, true)
	await _run(3.05)
	_key(KEY_UP, false)
	var ghost: Ghost = game._ghost
	var here: Vector3 = game._car.global_position
	_check("고스트: 0.1초마다 기록", ghost.recorded.size() == 31, "%d개" % ghost.recorded.size())
	ghost.play({"car": "maru", "frames": ghost.recorded.duplicate()})
	var shown := ghost.pose(30.0).origin
	_check("고스트: 달린 자리를 그대로 따라감", Vector2(shown.x - here.x, shown.z - here.z).length() < 3.0, "%.2fm 차이" % shown.distance_to(here))
	SaveData.best.clear()
	_check("기록: 빨라졌을 때만 갱신", SaveData.submit_time("x", 50.0, [], "maru", []) and not SaveData.submit_time("x", 51.0, [], "maru", []) and SaveData.submit_time("x", 49.0, [], "maru", []))
	game.free()


func _press(game: Node3D, label: String) -> void:
	for b: Button in game._menu._list.get_children():
		if b.text == label:
			b.pressed.emit()
			return
	_check("메뉴 단추: " + label, false, _titles(game))


func _titles(game: Node3D) -> String:
	return ", ".join(game._menu._list.get_children().map(func(b: Button) -> String: return b.text))


func _key(code: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = pressed
	Input.parse_input_event(e)


func _suite_scenery() -> void:
	for info: Dictionary in Session.COURSES:
		var c := Course.load_file(info["path"])
		var label: String = info["name"]
		var closest := INF
		var steepest := 0.0
		for i in range(0, c.span_count(), 2):
			steepest = maxf(steepest, absf(c.points[i + 1].y - c.points[i].y) / c.spacing)
			for j in range(i + 44, c.size(), 2):
				closest = minf(closest, c.points[i].distance_to(c.points[j]))
		_check("%s: 길이 겹치지 않음" % label, closest > 40.0, "가장 가까운 곳 %.0fm" % closest)
		_check("%s: 경사가 완만함" % label, steepest < 0.1, "%.1f%%" % (steepest * 100))
		_check("%s: 결승선 뒤에 멈출 공간" % label, c.length - c.finish > 90.0, "%.0fm" % (c.length - c.finish))
		var bends := 0
		for i in c.size():
			bends += int(not is_zero_approx(c.curvature[i]) and (i == 0 or signf(c.curvature[i - 1]) != signf(c.curvature[i])))
		var notes := PaceNotes.build(c)
		_check("%s: 모든 코너를 안내" % label, notes.filter(func(n: PaceNotes.Note) -> bool: return n.side != 0).size() == bends, "코너 %d개, 안내 %d개" % [bends, notes.size()])
		_check("%s: 안내마다 두 언어의 음성이 있음" % label, notes.all(func(n: PaceNotes.Note) -> bool:
			return n.clip in RaceSound.CLIPS and ["ko", "en"].all(func(v: String) -> bool: return ResourceLoader.exists(RaceSound.VOICE_DIR % v + n.clip + ".wav"))))
		if c.id == "hangang":
			_check("%s: 처음부터 끝까지 아스팔트" % label, Array(c.surfaces).all(func(s: String) -> bool: return s == "asphalt"))
			_check("%s: 예전 2587m의 다섯 배" % label, absf(c.length - 2587.0 * 5.0) < 20.0, "%.0fm" % c.length)
		_test_landmarks(c, label)
		await get_tree().process_frame


## 자리는 매번 바뀌어도, 도로를 침범하거나 빠지는 랜드마크가 없어야 한다.
func _test_landmarks(c: Course, label: String) -> void:
	var layouts := {}
	var fewest := 99
	var most := 0
	var closest := INF
	var missing := {}
	for luck in 6:
		var root := Node3D.new()
		add_child(root)
		var s := CourseScenery.create(root, c, luck)
		layouts[str(s.placed)] = true
		fewest = mini(fewest, s.placed.size())
		most = maxi(most, s.placed.size())
		for mark: Array in s.footprints():
			var p: Vector3 = mark[0]
			var road := c.points[c.nearest(p)]
			closest = minf(closest, Vector2(p.x - road.x, p.z - road.z).length() - float(mark[1]))
		if c.id == "hangang":
			var names := s.placed.map(func(o: Array) -> String: return o[0])
			for wanted: String in ["여의도 국회의사당", "이순신 장군 동상", "동대문", "동대문디자인플라자 DDP", "강남역", "테헤란로"]:
				missing[wanted] = missing.get(wanted, false) or not wanted in names
		root.free()
	_check("%s 랜드마크: 판마다 배치가 바뀜" % label, layouts.size() == 6, "6번 중 %d가지" % layouts.size())
	_check("%s 랜드마크: 빠지는 곳이 없음" % label, fewest == most and fewest >= 6, "%d~%d곳" % [fewest, most])
	_check("%s 랜드마크: 도로를 침범하지 않음" % label, closest > c.wall_offset + 3.0, "가장자리에서 길 가운데까지 %.0fm" % closest)
	if c.id == "hangang":
		_check("%s 랜드마크: 국회의사당·이순신·동대문·DDP·강남역·테헤란로가 언제나 있음" % label, not true in missing.values(), str(missing))


## 숭례문: 달리면서도 한눈에 들어올 만큼 크되, 빈터를 넘거나 둘레 건물보다 우뚝 솟지 않는다.
func _suite_gate() -> void:
	var title: String = KoreaLandmarks.roadside()[0][0]
	var b := MeshBatch.new()
	(KoreaLandmarks.roadside()[0][1] as Callable).call(b, Transform3D.IDENTITY)
	var reach := 0.0
	var low := Vector3.INF
	var high := -Vector3.INF
	for p in b.verts:
		reach = maxf(reach, Vector2(p.x, p.z).length())
		low = low.min(p)
		high = high.max(p)
	_check("숭례문: 길가의 빈터(반지름 18m)를 넘지 않는 가장 큰 크기", reach > 17.0 and reach <= 18.0, "반지름 %.1fm, 폭 %.1fm, 높이 %.1fm" % [reach, high.x - low.x, high.y])
	var through := func(x: float, y: float) -> bool:  # 앞에서 뒤로 곧게 지나가지는지
		for i in range(0, b.verts.size(), 3):
			if Geometry3D.ray_intersects_triangle(Vector3(x, y, 40.0), Vector3.FORWARD, b.verts[i], b.verts[i + 1], b.verts[i + 2]) != null:
				return false
		return true
	_check("숭례문: 가운데 문으로 건너편이 보임", through.call(0.0, 1.7) and through.call(1.5, 1.7) and not through.call(9.0, 1.7) and not through.call(0.0, 9.0))
	for course: Dictionary in Session.COURSES:
		var c := Course.load_file(course["path"])
		var seen := {}
		var small := []
		var wide := []
		var alien := []
		var hidden := []
		for luck in 8:
			if seen.size() == (3 if c.id == "hangang" else 1):
				break
			var root := Node3D.new()
			add_child(root)
			var s := CourseScenery.create(root, c, luck)
			var i: int = s.placed.map(func(o: Array) -> String: return o[0]).find(title)
			if i >= 0 and not seen.has(s.placed[i][1]):
				var spot: float = s.placed[i][1]
				var foot: Vector3 = s.footprints()[i][0]
				var top := 0.0
				var around := {}  # 16m 칸마다 둘레 건물의 높이
				for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
					var middle := node.transform * node.get_aabb().get_center()
					if c.id == "hangang" and Vector2(middle.x - foot.x, middle.z - foot.z).length() < 1.5:
						for p in node.mesh.get_faces():
							if Vector2(p.x - foot.x, p.z - foot.z).length() > float(s.footprints()[i][1]):
								wide.append([spot, p])
								break
					for p in node.mesh.get_faces():
						p = node.transform * p
						var d := Vector2(p.x - foot.x, p.z - foot.z).length()
						if d < 8.0:
							top = maxf(top, p.y - foot.y)
						elif d > 30.0 and d < 140.0 and p.y - foot.y > 6.0:
							var key := Vector2i(floori(p.x / 16.0), floori(p.z / 16.0))
							around[key] = maxf(around.get(key, 0.0), p.y - foot.y)
				seen[spot] = "%.1fm" % top
				if top < (32.0 if c.id == "hangang" else 23.0):
					small.append(spot)
				if c.id == "hangang" and around.values().filter(func(h: float) -> bool: return h > top).size() * 4 < around.size():
					alien.append(spot)
				for key: Array in (s._plants if c.id == "hangang" else {}):
					for tree: Array in s._plants[key]:
						var trunk: Vector3 = tree[0].origin
						for back: float in [20.0, 45.0, 70.0]:
							var eye := c.place(spot - back, -1.8).origin
							var to := Vector2(foot.x - eye.x, foot.z - eye.z)
							var by := Vector2(trunk.x - eye.x, trunk.z - eye.z)
							if key[0] == "maple" and by.dot(to) > 0.0 and by.length() < to.length() and absf(by.cross(to.normalized())) < 4.0:
								hidden.append([spot, back, trunk])
			root.free()
		_check("숭례문 %s: 크게 보임" % c.id, not seen.is_empty() and small.is_empty(), str(seen))
		if c.id == "hangang":
			_check("숭례문 한강: 세 자리 모두 빈터 안에 들어감", seen.size() == 3 and wide.is_empty(), str(wide))
			_check("숭례문 한강: 둘레 건물의 4분의 1 넘게는 숭례문보다 높음", alien.is_empty(), str(alien))
			_check("숭례문 한강: 달려오면서 볼 때 문과 현판을 가리는 나무가 없음", hidden.is_empty(), str(hidden))
			_test_gate_yard(c, title)


## 밤에는 길가에 돌을 깐다. 커진 숭례문이 그 위에 통째로 서 있어야 한다.
func _test_gate_yard(c: Course, title: String) -> void:
	Daylight.choose("night")
	var spots := {}
	var bare := []
	for luck: int in [0, 1, 3]:  # 세 자리에 한 번씩 서는 판
		var root := Node3D.new()
		add_child(root)
		var s := CourseScenery.create(root, c, luck)
		for site in s._sites.filter(func(o: RefCounted) -> bool: return o.title == title):
			spots[site.distance] = true
			var under := {}
			for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
				if not node.is_in_group("street_floor") or not (node.transform * node.get_aabb()).grow(1.0).intersects(AABB(site.at.origin, Vector3.ZERO).grow(24.0)):
					continue
				var faces := node.mesh.get_faces()
				for i in range(0, faces.size(), 3):
					var a := node.transform * faces[i]
					var b := node.transform * faces[i + 1]
					var d := node.transform * faces[i + 2]
					for x: float in [-22.0, -11.0, 0.0, 11.0, 22.0]:
						for z: float in [-9.4, 0.0, 9.4]:
							var hit: Variant = Geometry3D.ray_intersects_triangle(site.at * Vector3(x, 0.9, z), Vector3.DOWN, a, b, d)  # 길 쪽은 0.6m쯤 비스듬히 올라온다
							if hit != null and hit.y >= site.at.origin.y - 0.05:
								under[Vector2(x, z)] = true
			if under.size() < 15:
				bare.append([site.distance, "%d/15" % under.size()])
		root.free()
	Daylight.choose("day")
	_check("숭례문 한강: 밤에 깐 돌바닥 위에 통째로 서 있음", spots.size() == 3 and bare.is_empty(), "%s %s" % [spots.keys(), bare])


## 갓길 바닥도 풍경이 만들므로 풍경까지 세워야 실제 게임과 같다.
func _race_world(course := 0) -> Race:
	if _world:
		_world.free()
	_world = Node3D.new()
	add_child(_world)
	var c := Course.load_file(Session.COURSES[course]["path"])
	WorldBuilder.course(_world, c)
	CourseScenery.create(_world, c, 1)
	_car = Vehicle.new()
	_world.add_child(_car)
	_car.respawn(c.start_transform())
	var rivals := Rivals.new()
	rivals.course = c
	rivals.car = _car
	_world.add_child(rivals)
	var race := Race.new()
	race.course = c
	race.car = _car
	race.rivals = rivals
	race.log_enabled = false
	_world.add_child(race)
	var pilot := Autopilot.new()
	pilot.name = "Pilot"
	pilot.course = c
	pilot.car = _car
	pilot.race = race
	_world.add_child(pilot)
	return race


## 길 끝까지 기다려 주는 틱 수. 평균 속도가 slowest(m/s)보다 느리면 끝내지 못한 것으로 본다.
func _patience(race: Race, slowest := 15.0) -> int:
	return int(race.course.length / slowest) * TICKS


func _finish_race(race: Race) -> void:
	var ticks := 0
	while race.phase <= Race.Phase.RACING and ticks < _patience(race):
		await get_tree().physics_frame
		ticks += 1


func _suite_race(course: int, target: float) -> void:
	var label: String = Session.COURSES[course]["name"]
	var race := _race_world(course)
	var moved := false
	while race.phase == Race.Phase.COUNTDOWN:
		await get_tree().physics_frame
		moved = moved or absf(_car.forward_speed) > 0.3
	_check("%s: 출발 신호 전에는 움직이지 않음" % label, not moved and race.position == 15, "%d위" % race.position)
	var hits := [0, 0]
	var slowest := INF
	var flying := 0
	_car.wall_hit.connect(func(_s: float) -> void: hits[0] += 1)
	race.rivals.bumped.connect(func(_s: float) -> void: hits[1] += 1)
	var ticks := 0
	while race.phase == Race.Phase.RACING and ticks < _patience(race):
		await get_tree().physics_frame
		ticks += 1
		flying += int(_car.grounded_count() == 0)
		if race.elapsed > 5.0:
			slowest = minf(slowest, _car.linear_velocity.length())
	var shown := race.splits.map(func(s: float) -> String: return "%.2f" % s)
	_check("%s: 완주" % label, race.phase == Race.Phase.FINISHED, "%.1f초 구간 %s, %d위, 남은 시간 %.1f, 벽 %d회" % [race.elapsed, shown, race.position, race.time_left, hits[0]])
	_check("%s: 목표 시간 %.0f초 안팎" % [label, target], absf(race.elapsed - target) < 10.0, "%.1f초" % race.elapsed)
	_check("%s: 앞차를 추월할 수 있음" % label, race.position < 12 and race.position > 1, "%d위" % race.position)
	_check("%s: 상대차와 닿아도 멈추지 않음" % label, slowest > 5.0, "접촉 %d프레임, 최저 %.0fkm/h" % [hits[1], slowest * 3.6])
	_check("%s: 노면에서 뜨지 않음" % label, flying < 12, "%d프레임" % flying)
	var crossed := _car.linear_velocity.length()
	await _run(8.0)
	var rest := race.course.length - race.rivals.player.x
	_check("%s: 결승선 뒤에서 길이 끝나기 전에 멈춤" % label, _car.linear_velocity.length() < 1.0 and rest > 5.0, "결승선 %.0fkm/h, 길 끝까지 %.0fm 남음" % [crossed * 3.6, rest])
	_world.get_node("Pilot").free()
	_car.respawn(race.course.start_transform())
	race.start()
	_car.steer_input = 0.0
	_car.throttle = 0.0
	_car.brake = 0.0
	await _run(maxf(40.0, Tuning.time_for(race.course.dev_splits[0]) + 5.0))
	_check("%s: 가만히 있으면 시간 초과" % label, race.phase == Race.Phase.TIME_UP and race.position == 15, "%.1f초" % race.elapsed)


## 다섯 차 모두 같은 코스를 완주하고, 성격이 서로 달라야 한다.
func _suite_cars() -> void:
	var times := {}
	for id: String in Tuning.cars:
		Tuning.select_car(id)
		var race := _race_world(0)
		var visual := CarVisual.new()
		visual.car = _car
		_car.add_child(visual)
		var far_mesh := CarModel.whole_mesh(Tuning.spec()["style"], CarModel.Detail.FAR)
		var far_count := far_mesh.surface_get_array_len(0) / 3
		_check("%s: 삼각형 가까이 16,000개 이하, 멀리 2,000개 이하" % Tuning.spec()["name"], visual.triangles >= 1500 and visual.triangles <= 16000 and far_count >= 500 and far_count <= 2000, "%d, %d" % [visual.triangles, far_count])
		var hits := [0]
		_car.wall_hit.connect(func(_s: float) -> void: hits[0] += 1)
		await _finish_race(race)
		times[id] = race.elapsed
		_check("%s: 해안길 완주" % Tuning.spec()["name"], race.phase == Race.Phase.FINISHED, "%.1f초, %d위, 벽 %d회" % [race.elapsed, race.position, hits[0]])
	var all: Array = times.values()
	_check("차량: 기록 차이가 6% 안", (all.max() - all.min()) / all.min() < 0.06, "%.1f~%.1f초" % [all.min(), all.max()])
	for id: String in Tuning.cars:
		Tuning.select_car(id)
		_fresh_world("dirt")
		await _reach(26.0)
		await _drive(1, 1, 0, 0.12)
		await _drive(1, 0, 0, 0.15)
		await _drive(1, 1, 0, 1.6)
		var angle := rad_to_deg(absf(_car.slip_angle))
		var drifting := _car.is_drifting()
		var tilt := rad_to_deg(_car.global_basis.y.angle_to(Vector3.UP))
		await _drive(0, 1, 0, 0.8)
		_check("%s: 드리프트에 들어가고 빠져나옴" % Tuning.spec()["name"], drifting and angle > 15 and angle < 60 and tilt < 14 and absf(_car.slip_angle) < deg_to_rad(6), "%.0f도, 기울기 %.1f도, 이후 %.1f도" % [angle, tilt, rad_to_deg(_car.slip_angle)])
	Tuning.select_car("chadol")


func _suite_gearbox() -> void:
	var sprint := func(manual: bool, change: bool) -> float:
		_fresh_world("asphalt")
		_car.manual = manual
		_car.throttle = 1.0
		var ticks := 0
		while _car.forward_speed < 38.0 and ticks < 30 * TICKS:
			await get_tree().physics_frame
			ticks += 1
			if change and _car.revs() > 0.97:
				_car.shift(1)
		return ticks / float(TICKS)
	var auto: float = await sprint.call(false, false)
	var good: float = await sprint.call(true, true)
	var stuck: float = await sprint.call(true, false)
	_check("변속: 잘 쓰면 수동이 조금 빠름", good < auto and good > auto * 0.9, "자동 %.2f초, 수동 %.2f초" % [auto, good])
	_check("변속: 1단에 두면 속도가 묶임", stuck > 29.0 and _car.forward_speed < 15.0, "%.0fkm/h" % (_car.forward_speed * 3.6))
	_fresh_world("asphalt")
	_car.manual = true
	_car.shift(1)
	_car.shift(1)
	_car.throttle = 1.0
	await _run(2.0)
	_check("변속: 고단 출발은 느림", _car.forward_speed < 12.0 and _car.forward_speed > 1.0, "%.0fkm/h" % (_car.forward_speed * 3.6))


func _add_novice(race: Race, pace: float, luck_seed: int) -> Novice:
	(_world.get_node("Pilot") as Autopilot).pace = pace
	var n := Novice.new()
	n.course = race.course
	n.car = _car
	n.race = race
	n.luck.seed = hash(luck_seed * 7919)
	_world.add_child(n)
	return n


## 마구잡이로 몰아 어떤 자세가 되어도, 길 밖으로 나가지 않고 다시 달릴 수 있어야 한다.
func _suite_chaos(course: int) -> void:
	var label: String = Session.COURSES[course]["name"]
	var ids := Tuning.cars.keys()
	var escaped := 0
	var rounds := 0
	var slowest := 0.0
	var rescues := 0
	var worst := {"벽 밖": 0.0, "기울기": 0.0, "높이": 0.0}
	var where := ""
	for run in ids.size():
		Tuning.select_car(ids[run])
		var race := _race_world(course)
		race.timed = false
		_car.manual = run % 2 == 1
		var n := _add_novice(race, 0.7, run + 1)
		n.mistake_every = 1000.0
		while race.phase == Race.Phase.COUNTDOWN:
			await get_tree().physics_frame
		for part in 5:
			# 코스 여기저기에서 시작한다.
			var spot := lerpf(race.course.start_distance, race.course.finish - 250.0, (run + part * 5) / 25.0)
			_car.respawn(race.course.place(spot, 0.0).translated(Vector3.UP * Vehicle.SPAWN_HEIGHT))
			race.rivals._index = -1
			(_world.get_node("Pilot") as Autopilot)._index = -1
			race._farthest = spot
			n.chaos = true
			for i in 14 * TICKS:
				await get_tree().physics_frame
				var at := race.course.locate(_car.global_position, race.course.nearest(_car.global_position))
				worst["벽 밖"] = maxf(worst["벽 밖"], absf(at.y) - race.course.wall_offset)
				worst["기울기"] = maxf(worst["기울기"], rad_to_deg(_car.global_basis.y.angle_to(Vector3.UP)))
				var height := _car.global_position.y - race.course.points[race.course.nearest(_car.global_position)].y - 0.5
				if absf(height) > worst["높이"]:
					worst["높이"] = absf(height)
					where = "%s %.0fm 옆 %.1f, 높이 %+.1f, %.0fkm/h" % [ids[run], at.x, at.y, height, _car.linear_velocity.length() * 3.6]
			n.chaos = false
			rounds += 1
			(_world.get_node("Pilot") as Autopilot)._index = -1  # 마구잡이로 간 곳에서 다시 길을 찾는다
			var from := race.rivals.player.x
			var ticks := 0
			while race.phase == Race.Phase.RACING and race.rivals.player.x < minf(from + 60.0, race.course.finish - 5.0) and ticks < 15 * TICKS:
				await get_tree().physics_frame
				ticks += 1
			slowest = maxf(slowest, ticks / float(TICKS))
			rescues = maxi(rescues, race._rescues)
			if ticks < 15 * TICKS:
				escaped += 1
			else:
				print("갇힘: %s %.0fm, 옆 %.1f, 방향 %.0f도, 속도 %.1f" % [ids[run], race.rivals.player.x, race.rivals.player.y, rad_to_deg(angle_difference(race.course.headings[race.rivals._index], _car.global_rotation.y)), _car.forward_speed])
			if race.phase != Race.Phase.RACING:
				break
	_check("%s 마구잡이: 언제나 다시 달릴 수 있음" % label, escaped == rounds, "%d/%d번, 60m 나아가는 데 가장 오래 %.1f초, 되돌림 최대 %d번" % [escaped, rounds, slowest, rescues])
	_check("%s 마구잡이: 벽을 넘거나 뒤집히지 않음" % label, worst["벽 밖"] < 0.5 and worst["기울기"] < 50.0 and worst["높이"] < 1.5, "%s 가장 높이 뜬 곳: %s" % [worst, where])
	Tuning.select_car("chadol")


## 느리고 실수하는 운전자도 완주할 수 있는지. 제한 시간을 정하는 근거로 쓴다.
func _suite_novice(course: int, lucks: Array, paces: Array) -> void:
	var label: String = Session.COURSES[course]["name"]
	for pace: float in paces:
		var line: Array[String] = []
		var finished := 0
		for luck: int in lucks:
			var race := _race_world(course)
			var n := _add_novice(race, pace, luck + 10)
			await _finish_race(race)
			finished += int(race.phase == Race.Phase.FINISHED)
			line.append("%s %.0f초 남은 %.0f초 %d위 벽 %d" % ["완주" if race.phase == Race.Phase.FINISHED else "초과(%.0fm)" % race.rivals.player.x, race.elapsed, race.time_left, race.position, n.walls])
		if pace < 0.8:
			print("INFO  %s 더 서툰 운전자(빠르기 %.1f): %s" % [label, pace, line])
		else:
			_check("%s 서툰 운전자(빠르기 %.1f)" % [label, pace], finished >= mini(lucks.size(), 2), str(line))


## 메뉴의 글과 단추가 1280x720 화면에 다 들어가지 않으면 필요한 크기를 돌려준다.
func _overflow(game: Node3D) -> String:
	var column: Control = game._menu._title.get_parent()
	var need := column.get_combined_minimum_size() + Vector2(column.offset_left, column.offset_top - column.offset_bottom)
	return "" if need.x <= 1280.0 and need.y <= 720.0 else "%.0f x %.0f 필요" % [need.x, need.y]


## 깨진 저장 파일, 창 전환, 패드 분리, 끼임, 시험 기록 묶기.
func _suite_robust() -> void:
	SaveData.root = "user://test_robust/"
	Playtest.folder = ProjectSettings.globalize_path(SaveData.root)
	DirAccess.make_dir_recursive_absolute(SaveData.root)
	for old in DirAccess.get_files_at(SaveData.root):
		DirAccess.remove_absolute(SaveData.root + old)
	SaveData.enabled = true
	var defaults := SaveData.settings.duplicate()
	var broken := ["", "{", "[]", "3", "{\"settings\": 3, \"best\": [1], \"championship\": \"x\"}",
		"{\"settings\": {\"volume\": \"loud\", \"voice\": \"jp\", \"car\": \"없는차\"}, \"best\": {\"coast\": {\"time\": 60.0}, \"coal\": 1}, \"championship\": {\"place\": null}}"]
	for text: String in broken:
		_write_file("save.json", text)
		_write_file("ghost_coast.json", text)
		SaveData.settings = defaults.duplicate()
		SaveData.load_all()
		SaveData.settings["fullscreen"] = false
		var game: Node3D = load("res://scenes/main.tscn").instantiate()
		add_child(game)
		_press(game, "타임어택")
		_press(game, "염전 해안길")
		_press(game, "차돌")
		_press(game, "자동")
		_press(game, "맑은 낮")
		await _run(0.2)
		_check("깨진 저장 파일에도 출발: %s" % text.left(24), game._race != null and game._race.phase == Race.Phase.COUNTDOWN and SaveData.best.is_empty())
		game.free()
	_write_file("ghost_coast.json", "{\"car\": \"chadol\", \"frames\": [[1.0], 2]}")
	_check("깨진 고스트는 무시", SaveData.load_ghost("coast").is_empty())
	SaveData.settings = defaults.duplicate()
	SaveData.settings["volume"] = 0.4
	SaveData.submit_time("coal", 90.0, [1.0, 2.0, 3.0, 4.0], "maru", [[0.0, 0.0, 0.0, 0.0], [1.0, 0.0, 0.0, 0.0]])
	SaveData.submit_championship(3, 250.0, "maru")
	SaveData.settings["volume"] = 1.0
	SaveData.best = {}
	SaveData.championship = {}
	SaveData.load_all()
	_check("저장하고 다시 읽기", SaveData.settings["volume"] == 0.4 and SaveData.best["coal"]["time"] == 90.0
		and int(SaveData.championship["place"]) == 3 and SaveData.load_ghost("coal")["frames"].size() == 2)

	# 길이 새로 바뀌면 옛 길에서 세운 기록은 견줄 수 없다. 한강 도심길은 구간이 4개에서 18개로 늘었다.
	var ghost := "{\"car\": \"maru\", \"time\": 71.5, \"step\": 0.1, \"frames\": [[0.0, 0.0, 0.0, 0.0], [1.0, 0.0, 0.0, 0.0]]}"
	_write_file("save.json", "{\"best\": {\"hangang\": {\"time\": 71.5, \"splits\": [17.0, 18.0, 18.5, 18.0], \"car\": \"maru\"}, \"hangang_rain\": {\"time\": 80.0, \"splits\": [20.0, 20.0, 20.0, 20.0], \"car\": \"maru\"}, \"jeju\": {\"time\": 85.0, \"splits\": [21.0, 21.0, 22.0, 21.0], \"car\": \"maru\"}}, \"championship\": {\"place\": 2, \"time\": 400.0, \"car\": \"maru\", \"roads\": 5}}")
	_write_file("ghost_hangang.json", ghost)
	SaveData.load_all()
	_check("길이 바뀌기 전의 기록과 고스트는 쓰지 않음", SaveData.best.keys() == ["jeju"] and SaveData.championship.is_empty() and SaveData.load_ghost("hangang").is_empty(), "%s %s" % [SaveData.best.keys(), SaveData.championship])
	var many: Array = range(18).map(func(i: int) -> float: return 18.0 + i * 0.1)
	SaveData.submit_time("hangang_rain", 341.3, many, "maru", [[0.0, 0.0, 0.0, 0.0], [1.0, 0.0, 0.0, 0.0]])
	SaveData.best = {}
	SaveData.load_all()
	_check("새 길의 기록은 구간 18개까지 저장하고 다시 읽기", SaveData.best.has("hangang_rain") and SaveData.load_ghost("hangang_rain").has("frames"), str(SaveData.best.keys()))

	_write_file("laps.csv", "time,event,seconds\n2026-01-01T00:00:00,lap,30.0\n")
	SaveData.settings["fullscreen"] = false
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	_start(game, Session.Mode.CHAMPIONSHIP, Session.find("coal"))
	await _run(2.5)
	var kept := Array(DirAccess.get_files_at(SaveData.root)).filter(func(f: String) -> bool: return f.begins_with("laps_old"))
	_check("옛 주행 기록은 이름을 바꿔 보관", kept.size() == 1)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check("다른 창으로 가면 멈춤", get_tree().paused and game._menu.visible)
	game._resume()
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = 0.9
	Input.parse_input_event(stick)
	await _run(0.1)
	Input.joy_connection_changed.emit(0, false)
	_check("달리던 패드가 빠지면 멈춤", get_tree().paused and PlayerInput.device == "pad")
	game._resume()
	stick.axis_value = 0.0
	Input.parse_input_event(stick)

	# 벽을 정면으로 보고 계속 밟는 사람
	var race: Race = game._race
	var car: Vehicle = game._car
	var c := race.course
	var facing := c.place(700.0, 5.0).translated(Vector3.UP * Vehicle.SPAWN_HEIGHT)
	facing.basis = facing.basis * Basis(Vector3.UP, PI / 2.0)
	car.respawn(facing)
	race.rivals._index = -1
	race._farthest = 700.0
	race.timed = false
	_key(KEY_RIGHT, false)
	_key(KEY_UP, true)
	await _run(12.0)
	_check("벽을 보고 밟기만 해도 다시 달림", race.rivals.player.x > 730.0, "%.0fm, 되돌림 %d번" % [race.rivals.player.x, race._rescues])
	var back := c.place(300.0, 0.0).translated(Vector3.UP * Vehicle.SPAWN_HEIGHT)
	back.basis = back.basis * Basis(Vector3.UP, PI)
	car.respawn(back)
	race.rivals._index = -1
	race._farthest = 300.0
	race._stalled = 0.0
	await _run(2.5)
	_check("거꾸로 달리면 알려 줌", race.is_wrong_way() and game._race_hud._message.text == "반대 방향!", game._race_hud._message.text)
	await _run(3.0)
	_check("계속 거꾸로 달리면 되돌림", not race.is_wrong_way() and absf(angle_difference(c.headings[race.rivals._index], car.global_rotation.y)) < 0.5)
	_key(KEY_UP, false)
	await _run(0.2)
	var rescues := race._rescues
	car.respawn(back)
	await _run(6.0)
	_check("손을 놓고 있으면 그대로 둠", race._rescues == rescues)

	game.open_menu()
	await _run(0.1)
	_press(game, "시험 의견 남기기")
	for q: Array in Playtest.QUESTIONS:
		_check("의견: " + q[1], game._menu._lead.text == q[1])
		_press(game, q[2][0])
	_check("의견: 끝나면 파일로 묶음", _titles(game) == "파일 보기, 메뉴로", _titles(game))
	var zips := Array(DirAccess.get_files_at(SaveData.root)).filter(func(f: String) -> bool: return f.ends_with(".zip"))
	var zip := ZIPReader.new()
	zip.open(SaveData.root + str(zips[0]))
	var names := zip.get_files()
	var laps := zip.read_file("laps.csv").get_string_from_utf8()
	_check("묶음에 기록·답·PC 정보가 들어 있음", ["laps.csv", "survey.json", "system.json", "save.json"].all(func(f: String) -> bool: return f in names), str(names))
	_check("기록에 시작과 그만둔 곳이 남음", laps.contains(",launch,") and laps.contains(",coal_quit,") and laps.contains(",championship,auto,"), laps.get_slice("\n", 2))
	var home := OS.get_environment("USERPROFILE")
	_check("묶음에 사용자 폴더 이름이 없음", home != "" and Playtest.scrub("a %s\\b %s/c" % [home, home.replace("\\", "/")]) == "a ~\\b ~/c")
	zip.close()
	game.free()
	SaveData.enabled = false


func _write_file(file_name: String, text: String) -> void:
	var file := FileAccess.open(SaveData.root + file_name, FileAccess.WRITE)
	file.store_string(text)


## 드라이브 모드: 메뉴, 시점, 둘러보기, 편한 운전, 다음 길.
func _suite_drive() -> void:
	SaveData.settings["manual"] = true
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await _run(0.1)
	_press(game, "드라이브")
	_press(game, "염전 해안길")
	_press(game, "소담")
	_press(game, "맑은 낮")
	await _run(0.3)
	_check("드라이브: 차를 고르면 신호 없이 바로 출발", game._race.can_drive() and not game._race.timed and game._race.rivals.list.is_empty() and Tuning.selected == "sodam")
	_check("드라이브: 자동 변속이고, 저장한 변속 설정은 그대로", not game._car.manual and SaveData.settings["manual"])
	_check("드라이브: 길에 체크포인트 문이 없음", _arches(game, "체크포인트") == 0 and _arches(game, "결승") == 1, "%d개" % _arches(game, "체크포인트"))
	var visual: CarVisual = game._visual
	_check("드라이브: 운전석에서 시작", game._camera.view == ChaseCamera.View.COCKPIT and visual._interior.visible)
	_key(KEY_UP, true)
	await _run(4.0)
	_check("드라이브: 부드럽게 가속", game._car.forward_speed > 6.0 and game._car.forward_speed < 17.0, "4초에 %.0fkm/h" % (game._car.forward_speed * 3.6))
	_key(KEY_LEFT, true)
	await _run(0.4)
	_check("운전석: 왼쪽으로 꺾으면 핸들도 왼쪽으로 돎", visual._interior.wheel_turn() > 0.1, "%.0f도" % rad_to_deg(visual._interior.wheel_turn()))
	_key(KEY_UP, false)
	await _run(0.3)
	_check("드라이브: 꺾은 채 가속을 떼도 미끄러지지 않음", not game._car.is_drifting() and absf(game._car.slip_angle) < deg_to_rad(8.0), "%.1f도" % rad_to_deg(game._car.slip_angle))
	_key(KEY_LEFT, false)
	_key(KEY_Z, true)
	await _run(1.5)
	var facing: Vector3 = game._car.global_basis.inverse() * -game._camera.global_basis.z
	_check("운전석: Z로 왼쪽을 봄", facing.x < -0.8, str(facing))
	_key(KEY_Z, false)
	var seen: Array = []
	for i in 3:
		_key(KEY_C, true)
		_key(KEY_C, false)
		await _run(0.1)
		seen.append(game._camera.view)
		_check("시점 %d: 실내는 운전석에서만 보임" % game._camera.view, visual._interior.visible == (game._camera.view == ChaseCamera.View.COCKPIT))
	_check("시점: C로 세 가지를 돌아 제자리로", seen == [ChaseCamera.View.CHASE, ChaseCamera.View.BUMPER, ChaseCamera.View.COCKPIT], str(seen))
	# 멈춰서 구경하거나 되돌아가도 억지로 돌려놓지 않는다.
	_key(KEY_DOWN, true)
	await _run(9.0)
	_key(KEY_DOWN, false)
	_check("드라이브: 후진해도 되돌리지 않음", game._race._rescues == 0 and game._car.forward_speed < -1.0, "%.0fkm/h" % (game._car.forward_speed * 3.6))
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("드라이브: 일시 정지에 다음 길로", _titles(game).contains("다음 길로"), _titles(game))
	_press(game, "다음 길로")
	await _run(0.3)
	_check("드라이브: 다음 길로 넘어감", game._race.course.id == "autumn" and not get_tree().paused and not game._menu.visible)
	_start(game, Session.Mode.TIME_ATTACK, 0)
	await _run(0.2)
	_check("시점: 드라이브와 경기를 따로 기억", game._camera.view == ChaseCamera.View.CHASE and not game._car.relaxed)
	_check("경기: 체크포인트마다 문이 있음", _arches(game, "체크포인트") == game._race.course.checkpoints.size(), "%d개" % _arches(game, "체크포인트"))
	game.free()
	SaveData.settings["manual"] = false


## 길 위에 선 문 가운데 이 글자를 단 것의 수.
func _arches(game: Node3D, text: String) -> int:
	return game._world.get_children().filter(func(n: Node) -> bool: return n is Label3D and n.text == text).size()


## 자동 운전으로 길 하나를 끝까지. 다음 길로 저절로 이어져야 한다.
func _suite_drive_road(course: int, sky: String) -> void:
	var label: String = "%s %s" % [Session.COURSES[course]["name"], Daylight.NAMES[sky]]
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	_start(game, Session.Mode.DRIVE, course, "nalchi", false, sky)
	await _run(0.2)
	for node in game._world.get_children():
		if node is PlayerInput:
			node.free()
	var pilot := Autopilot.new()
	pilot.course = game._race.course
	pilot.car = game._car
	pilot.race = game._race
	game._world.add_child(pilot)
	var car: Vehicle = game._car
	var race: Race = game._race
	var hits := [0]
	car.wall_hit.connect(func(_s: float) -> void: hits[0] += 1)
	var fastest := 0.0
	var slowest := INF
	var pull := 0.0
	var slid := 0.0
	var names := {}
	var seconds := 0.0
	while race.phase == Race.Phase.RACING and seconds < _patience(race, 8.0) / float(TICKS):
		await get_tree().physics_frame
		seconds += 1.0 / TICKS
		fastest = maxf(fastest, car.forward_speed)
		pull = maxf(pull, absf(car.angular_velocity.y * car.forward_speed))
		slid = maxf(slid, absf(car.slip_angle))
		if seconds > 6.0:
			slowest = minf(slowest, car.forward_speed)
		names[game._race_hud.sight_ahead()] = true
	_check("%s 드라이브: 끝까지 벽에 닿지 않고 달림" % label, race.phase == Race.Phase.FINISHED and hits[0] == 0, "%.0f초, 벽 %d회" % [seconds, hits[0]])
	_check("%s 드라이브: 시속 25~85km를 지킴" % label, fastest < 85.0 / 3.6 and slowest > 25.0 / 3.6, "%.0f~%.0fkm/h" % [slowest * 3.6, fastest * 3.6])
	_check("%s 드라이브: 쏠림과 미끄러짐이 작음" % label, pull < 11.0 and slid < deg_to_rad(10.0), "%.1fm/s², %.1f도" % [pull, rad_to_deg(slid)])
	_check("%s 드라이브: 지나는 명소를 모두 알려 줌" % label, names.size() >= game._scenery.stops().size(), "%s" % [names.keys()])
	await _run(DriveHud.FADE + 0.6)
	_check("%s 드라이브: 다음 길로 저절로 이어짐" % label, game._race.course.id == Session.COURSES[(course + 1) % Session.COURSES.size()]["id"] and game._race.can_drive() and game._car.linear_velocity.length() < 3.0)
	game.free()


## 반응이 늦고 가끔 엉뚱하게 꺾는 사람이 드라이브 모드의 도움을 받아 달린다.
func _suite_easy_drive(course: int, sky: String) -> void:
	var label: String = "%s %s" % [Session.COURSES[course]["name"], Daylight.NAMES[sky]]
	Daylight.choose(sky)
	Tuning.select_car("nalchi")
	var hits := [0]
	var calm := _race_world(course)
	calm.cruise = true
	calm.timed = false
	for r in calm.rivals.list:
		r.node.free()
	calm.rivals.list.clear()
	calm.rivals.count = 0
	calm.start()
	var easy := EasyDrive.new()
	easy.course = calm.course
	easy.car = _car
	_world.add_child(easy)
	var n := _add_novice(calm, 0.9, 5)
	_car.wall_hit.connect(func(_s: float) -> void: hits[0] += 1)
	var ticks := 0
	while calm.phase == Race.Phase.RACING and ticks < _patience(calm, 8.0):
		await get_tree().physics_frame
		ticks += 1
	_check("%s 드라이브: 서툴러도 벽에 거의 닿지 않고 끝까지" % label, calm.phase == Race.Phase.FINISHED and hits[0] <= 3 and calm._rescues == 0, "%.0f초, 벽 %d회, 실수 간격 %.0f초" % [ticks / float(TICKS), hits[0], n.mistake_every])
	Daylight.choose("day")
	Tuning.select_car("chadol")


## 비가 오면 미끄럽고 시간을 더 준다. 하늘마다 켜지는 것이 다르고, 맑은 날로 돌아오면 모두 원래대로다.
func _suite_sky() -> void:
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await _run(0.1)
	var grips := {}
	var times := {}
	for sky: String in Daylight.NAMES:
		_start(game, Session.Mode.TIME_ATTACK, Session.find("coal"), "chadol", false, sky)
		await _run(0.2)
		grips[sky] = Tuning.grip("asphalt")
		times[sky] = Tuning.time_for(10.0)
		var beams: int = game._car.find_children("*", "SpotLight3D", true, false).size()
		_check("%s: 전조등과 비" % Daylight.NAMES[sky], (beams == 1) == Daylight.is_dark() and (game._world.find_children("*", "MultiMeshInstance3D", true, false).any(func(n: Node) -> bool: return n.get_parent() is Weather)) == Daylight.is_wet())
	_check("비 오는 날에만 미끄럽고 제한 시간이 늘어남", grips["rain"] < grips["day"] and grips["night"] == grips["day"] and times["rain_night"] > times["day"], "접지 %.2f → %.2f" % [grips["day"], grips["rain"]])
	var weather: Weather = game._world.get_children().filter(func(n: Node) -> bool: return n is Weather)[0]
	var tunnel: Array = weather.roofs[0]
	var outside := weather.covered()
	game._car.respawn(game._race.course.place((tunnel[0] + tunnel[1]) / 2.0, 0.0).translated(Vector3.UP))
	weather._index = -1
	SaveData.best.clear()
	SaveData.submit_time(SaveData.record_id("coal"), 99.0, [], "maru", [])
	_check("빗길 기록은 맑은 날과 따로", SaveData.best.has("coal_rain") and not SaveData.best.has("coal"))
	SaveData.best.clear()
	_check("터널 안에서는 비를 피함", not outside and weather.covered())
	var heard := {}
	for id: String in Music.TITLES:
		heard[id] = ResourceLoader.exists(Music.FOLDER % id)
	_check("음악: 곡이 모두 있고 길마다 다름", heard.values().all(func(ok: bool) -> bool: return ok) and Session.COURSES.all(func(c: Dictionary) -> bool: return Music.for_road(c["id"], false) == c["id"]))
	_start(game, Session.Mode.DRIVE, 0)
	await _run(0.2)
	var first: String = game._music.now
	while game._music.now != "":
		game._music.next()
	_start(game, Session.Mode.DRIVE, 1)
	await _run(0.2)
	_check("음악: 달리며 끈 것은 다음 길에서도 그대로", first == "drive_day" and game._music.now == "")
	game.open_menu()
	await _run(0.1)
	_check("메뉴로 돌아오면 맑은 낮", Daylight.sky == "day" and not Tuning.wet and Tuning.grip("asphalt") == grips["day"] and game._music.now == "menu")
	game.free()


## 화면 처리: 하늘마다 색보정과 번짐이 걸리고, 비칠 풍경은 색보정 없이 찍으며, 그래픽 보통에서는 모두 꺼진다.
func _suite_film() -> void:
	for id: String in FilmLook.LOOKS:
		var look: Dictionary = FilmLook.LOOKS[id]
		var rising := true
		var last := -1.0
		for i in 33:
			var c := FilmLook.grade(Color(i / 32.0, i / 32.0, i / 32.0), look)
			rising = rising and c.g >= last
			last = c.g
		_check("색보정 %s: 검은색과 흰색은 그대로이고 밝기 순서가 뒤집히지 않음" % id, rising and FilmLook.grade(Color.BLACK, look).is_equal_approx(Color.BLACK) and FilmLook.grade(Color.WHITE, look).is_equal_approx(Color.WHITE))
	_check("색보정: 모든 하늘에 있음", Daylight.NAMES.keys().all(func(id: String) -> bool: return FilmLook.LOOKS.has(id)))
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await _run(0.1)
	_check("메뉴 배경: 둘레 풍경이 있음", is_instance_valid(Surround.now))
	for road: String in ["coal", "neon"]:
		_start(game, Session.Mode.CHAMPIONSHIP, Session.find(road), "chadol", false, "night")
		await _run(0.5)
		var env: Environment = game.get_world_3d().environment
		_check("%s: 색보정과 번짐이 켜짐" % road, env.adjustment_enabled and env.adjustment_color_correction != null and env.glow_enabled)
		var around: Surround = game._surround
		_check("%s: 둘레 풍경은 색보정과 내 차를 빼고 찍음" % road, around == Surround.now and around._eyes.all(func(eye: Camera3D) -> bool:
			return eye.environment and not eye.environment.adjustment_enabled and not eye.environment.glow_enabled and game._car.find_children("*", "MeshInstance3D", true, false).all(func(m: MeshInstance3D) -> bool: return not (m.layers & eye.cull_mask) or m.is_in_group("car_glow"))))
		if road == "neon":
			var mirror: StreetMirror = game._world.find_child("StreetMirror", true, false)
			_check("neon: 젖은 길 거울에는 색보정을 두 번 걸지 않음", not mirror._eye.environment.adjustment_enabled and not mirror._eye.environment.glow_enabled)
		game._car.linear_velocity = -game._car.global_basis.z * 30.0
		await _run(0.3)
		_check("%s: 달리면 움직임 번짐이 보임" % road, game._blur.visible)
		game._restart()
		_check("%s: 자리를 옮긴 직후에는 번지지 않음" % road, game._blur._fresh)
	game._views[false] = ChaseCamera.View.COCKPIT
	game._show_view()
	_check("운전석: 겉 차체가 없으니 둘레 풍경을 찍지 않음", not game._surround.working)
	FilmLook.roomy = false
	SaveData.settings["rich"] = false
	FilmLook.refresh()
	await _run(0.1)
	_check("그래픽 보통: 번짐이 꺼짐", not game._blur.visible and not game.get_world_3d().environment.glow_enabled)
	SaveData.settings["rich"] = true
	FilmLook.roomy = true
	game.open_menu()
	await _run(0.1)
	game.free()
	_check("끝나면 둘레 풍경도 사라짐", not is_instance_valid(Surround.now))


## 네온 밤거리: 언제나 밤이다. 판판한 길 양옆에 가게가 늘어서고, 젖은 길에 거리가 거꾸로 비친다.
func _suite_neon() -> void:
	var course := Session.find("neon")
	_check("네온 밤거리: 여섯째 코스", course == 5 and Session.COURSES[course]["name"] == "네온 밤거리")
	if Session.COURSES[course]["id"] != "neon":
		return
	_test_neon_skies(course)
	_test_neon_signs()
	await _test_neon_street(Course.load_file(Session.COURSES[course]["path"]))
	await _test_neon_game(course)


func _test_neon_skies(course: int) -> void:
	var session := Session.new()
	var wanted := {"day": ["night"], "night": ["night"], "rain": ["rain_night"], "rain_night": ["rain_night"], "any": ["night", "rain_night"]}
	var wrong := []
	for sky: String in wanted:
		session.course = course
		session.sky = sky
		var got := {}
		for i in 40:
			got[session.pick_sky()] = true
		if got.size() != wanted[sky].size() or not got.has_all(wanted[sky]):
			wrong.append([sky, got.keys()])
	_check("네온 밤거리: 무엇을 골라도 밤", wrong.is_empty(), str(wrong))
	session.course = 0
	session.sky = "day"
	_check("다른 길은 고른 하늘 그대로", session.pick_sky() == "day")


## 설원 호숫길: 눈과 얼음의 재질, 호수 거울, 숲 그림자, 차 밑 그늘, 전조등 빛줄기, 바퀴 자국과 눈 알갱이.
func _suite_snow() -> void:
	var course := Session.find("snow")
	_check("설원 호숫길: 일곱째 코스", course == 6)
	var session := Session.new()
	session.course = course
	var got := {}
	for sky: String in Daylight.NAMES:
		session.sky = sky
		got[sky] = session.pick_sky()
	_check("설원: 비를 골라도 맑음", got == {"day": "day", "night": "night", "rain": "day", "rain_night": "night"}, str(got))
	var c := Course.load_file(Session.COURSES[course]["path"])
	var levels := {}
	for i in c.surfaces.size():
		if c.surfaces[i] == "ice":
			levels[snappedf(c.points[i].y, 0.01)] = true
	_check("설원: 빙판은 평평함", levels.size() == 1, str(levels.keys()))
	_check("설원: 빙판이 눈길보다 미끄러움", Tuning.grip("ice") < Tuning.grip("snow") and Tuning.grip("snow") < Tuning.grip("gravel"))
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	_start(game, Session.Mode.CHAMPIONSHIP, course)
	await _run(0.3)
	_check("설원: 노을 하늘", Daylight.snowy and Daylight.sky == "day" and not Daylight.is_dark())
	var world: Node = game._world
	_check("설원: 호수 거울이 하나", world.find_children("LakeMirror", "SubViewport", true, false).size() == 1)
	var forest: Texture2D = SnowArt.ground().get_shader_parameter("forest")
	_check("설원: 눈밭과 길과 바퀴 자국이 같은 숲 그림자를 씀", forest != null and forest == SnowArt.road("snow").get_shader_parameter("forest") and forest == SnowArt.track().get_shader_parameter("forest"))
	var car: Vehicle = game._car
	_check("설원: 전조등 빛줄기가 차에 달림", car.find_children("Beam", "MeshInstance3D", true, false).size() == 1)
	var effects: CarEffects = game.find_children("*", "CarEffects", true, false)[0]
	_check("설원: 바퀴마다 눈 알갱이", effects._flakes.size() == effects._dust.size() and effects._marks.use_custom_data)
	_start(game, Session.Mode.TIME_ATTACK, 0)
	await _run(0.2)
	_check("다른 길에는 눈이 없음", not Daylight.snowy and game._world.find_child("LakeMirror", true, false) == null and game._car.find_child("Beam", true, false) == null)
	game.open_menu()
	await _run(0.1)
	_press(game, "드라이브")
	_press(game, "설원 호숫길")
	_press(game, "소담")
	_check("메뉴: 설원은 해 질 녘과 달밤만 고름", _titles(game) == "해 질 녘, 달밤", _titles(game))
	_press(game, "달밤")
	await _run(0.3)
	_check("메뉴: 달밤으로 출발", Daylight.sky == "night" and Daylight.snowy and game._race.course.id == "snow")
	game.free()
	Daylight.choose("day")


## 간판과 가게 안 그림: 지어낸 상호만 쓰고, 그림 판에서의 자리가 모두 맞아야 한다.
## 세계 월드투어: 도시마다 제 나라 글자의 간판과 명소가 2km 안에 서고, 명소는 길과 서로를 침범하지 않는다.
func _suite_world() -> void:
	var course := Session.find("world")
	_check("월드투어: 여덟째이자 마지막 코스", course == 7 and Session.COURSES.size() == 8)
	var c := Course.load_file(Session.COURSES[course]["path"])
	_check("월드투어: 도시마다 2km", c.checkpoints.size() == 9 and range(9).all(func(i: int) -> bool: return c.checkpoints[i] == 2000.0 * (i + 1)) and c.towns == ["상하이", "모스크바", "로마", "파리", "런던", "뉴욕", "LA", "도쿄", "다시 서울"], str(c.checkpoints))
	_test_neon_signs("world")
	var homes := {}
	for seed in [3, 8]:
		Daylight.choose("night")
		var root := Node3D.new()
		add_child(root)
		var s := CourseScenery.create(root, c, seed)
		var count := {}
		var bad := []
		var feet := s.footprints()
		for i in s.placed.size():
			var city := WorldScenery.city_at(s.placed[i][1])
			count[city] = count.get(city, 0) + 1
			if seed == 8 and homes.get(s.placed[i][0], city) != city:
				bad.append("%s 도시가 바뀜" % s.placed[i][0])
			homes[s.placed[i][0]] = city
		for i in feet.size():
			for p in c.points:
				if Vector2(p.x - feet[i][0].x, p.z - feet[i][0].z).length() < feet[i][1] * 0.85 + c.half_width:
					bad.append("%s 길을 막음" % s.placed[i][0])
					break
			for j in i:
				if Vector2(feet[i][0].x - feet[j][0].x, feet[i][0].z - feet[j][0].z).length() < (feet[i][1] + feet[j][1]) * 0.8:
					bad.append("%s와 %s 겹침" % [s.placed[i][0], s.placed[j][0]])
		_check("월드투어 %d: 도시마다 명소가 넷 넘게 섬" % seed, count.size() == 9 and count.values().all(func(n: int) -> bool: return n >= 4), str(count))
		_check("월드투어 %d: 명소가 제 도시에 있고 길과 서로를 피함" % seed, bad.is_empty() and feet.size() <= s.placed.size(), str(bad))
		root.free()
	Daylight.choose("day")
	await _test_neon_street(c)
	var skies: Array = Session.COURSES[course]["skies"].keys()
	_check("월드투어: 두 가지 밤만 고름", skies == ["night", "rain_night"], str(skies))


func _test_neon_signs(edition := "neon") -> void:
	var data := Tuning.read_json("res://config/%s_signs.json" % edition)
	var shops: Array = data.get("shops", [])
	_check("간판: 가게가 마흔 곳 넘고 게임 이름은 쓰지 않음", shops.size() >= 40 and not str(shops).contains("돌비"), "%d곳" % shops.size())
	var bad := []
	for sheet: String in ["signs", "rooms"]:
		var spots: Dictionary = data.get(sheet, {})
		for id: String in spots:
			var r: Array = spots[id]["rect"]
			var light: Array = spots[id]["light"]
			if r[0] < 0.0 or r[1] < 0.0 or r[2] > 1.0 or r[3] > 1.0 or r[2] <= r[0] or r[3] <= r[1] or light.size() != 3:
				bad.append(id)
		_check("간판: %s 그림과 자리" % sheet, not spots.is_empty() and ResourceLoader.exists("res://assets/textures/%s_%s.png" % [edition if sheet == "signs" else "neon", sheet]), "%d칸" % spots.size())
	for i in shops.size():
		for part: String in ["fascia", "blade"]:
			if not data["signs"].has("%s%d" % [part, i]):
				bad.append("%s%d" % [part, i])
		if not data["rooms"].has(shops[i]["room"]):
			bad.append(shops[i]["room"])
	_check("간판: 자리가 모두 판 안에 있고 빠진 가게가 없음", bad.is_empty() and not shops.is_empty(), str(bad))


func _test_neon_street(c: Course) -> void:
	_check(c.title + ": 처음부터 끝까지 판판한 아스팔트", Array(c.surfaces).all(func(s: String) -> bool: return s == "asphalt") and Array(c.points).all(func(p: Vector3) -> bool: return absf(p.y) < 0.001))
	Daylight.choose("night")
	var root := Node3D.new()
	add_child(root)
	CourseScenery.create(root, c, 3)
	var blocking := []
	var looked := 0
	var fronts := 0
	for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var faces := node.mesh.get_faces()
		if node.is_in_group("street_front"):  # 건물 앞면은 광선으로 훑을 수 있게 충돌체로 바꾼다
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(faces)
			WorldBuilder._body(root, "asphalt", shape).collision_layer = 1 << 9
			fronts += 1
		if node.is_in_group("street_floor") or node.material_override == StreetArt.halo() or node.mesh.surface_get_material(0) == StreetArt.halo():  # 불빛의 번짐은 걸리지 않는다
			continue
		for i in range(0, faces.size(), 31):
			var p := node.transform * faces[i]
			if p.y < 0.25 or p.y > 4.6:
				continue
			looked += 1
			var road := c.points[c.nearest(p)]
			if Vector2(p.x - road.x, p.z - road.z).length() < c.wall_offset - 0.3:
				blocking.append(p)
	_check(c.title + ": 차가 달리는 자리에 걸리는 것이 없음", looked > 2000 and blocking.is_empty(), "%d점, %s" % [looked, blocking.slice(0, 3)])
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var holes := []
	for s in range(4, int(c.length) - 4, 3):
		for side: float in [-1.0, 1.0]:
			for y: float in [1.2, 2.6, 4.0]:
				var up := Vector3.UP * y
				var ray := PhysicsRayQueryParameters3D.create(c.place(s, 0.0).origin + up, c.place(s, side * 60.0).origin + up, 1 << 9)
				if space.intersect_ray(ray).is_empty():
					holes.append([s, side, y])
	_check(c.title + ": 길 양옆이 건물로 빈틈없이 막힘", fronts > 0 and holes.is_empty(), "앞면 %d묶음, 빈 곳 %d: %s" % [fronts, holes.size(), holes.slice(0, 4)])
	root.free()
	Daylight.choose("day")


func _test_neon_game(course: int) -> void:
	var dry := Tuning.grip("asphalt")
	var kept: String = SaveData.settings["sky"]
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	_start(game, Session.Mode.CHAMPIONSHIP, course)
	await _run(0.3)
	_check("네온 밤거리: 맑은 낮을 골라도 밤이고, 비가 그쳐 미끄럽지 않음", Daylight.sky == "night" and Tuning.grip("asphalt") == dry)
	var mirror: SubViewport = game._world.find_child("StreetMirror", true, false)
	_check("젖은 길: 거리를 거꾸로 비추는 거울이 있음", mirror != null)
	if mirror:
		await get_tree().process_frame
		var eye := get_viewport().get_camera_3d()
		var back := mirror.get_camera_3d()
		var worst := 0.0
		for spot: Vector3 in [Vector3(-6, 5, -30), Vector3(8, 3, -14), Vector3(0, 9, -80), Vector3(3, 1, -9)]:
			var p: Vector3 = game._car.global_transform * spot
			var seen := eye.unproject_position(Vector3(p.x, -p.y, p.z)) / get_viewport().get_visible_rect().size
			var shown := back.unproject_position(p) / Vector2(mirror.size)
			worst = maxf(worst, seen.distance_to(Vector2(shown.x, 1.0 - shown.y)))
		_check("젖은 길: 비친 것이 물에 비친 자리와 맞음", worst < 0.004, "화면의 %.2f%% 어긋남" % (worst * 100.0))
		var cars: Array = [game._car] + game._race.rivals.list.map(func(r: Rivals.Rival) -> Node: return r.node)
		_check("젖은 길: 차 열다섯 대가 모두 비침", cars.size() == 15 and cars.all(func(n: Node) -> bool:
			return n.find_children("*", "MeshInstance3D", true, false).any(func(m: MeshInstance3D) -> bool: return m.layers & back.cull_mask and m.visible)))
		var floors := get_tree().get_nodes_in_group("street_floor")
		_check("젖은 길: 길바닥은 거울에 그리지 않음", not floors.is_empty() and floors.all(func(n: MeshInstance3D) -> bool: return n.layers & back.cull_mask == 0))
	_start(game, Session.Mode.DRIVE, course, "sodam", false, "rain")
	await _run(0.3)
	_check("네온 밤거리: 비를 고르면 비 오는 밤", Daylight.sky == "rain_night" and Tuning.wet)
	_start(game, Session.Mode.TIME_ATTACK, 0)
	await _run(0.2)
	_check("다른 길에는 거울이 없고 낮으로 돌아옴", Daylight.sky == "day" and game._world.find_child("StreetMirror", true, false) == null)
	game.open_menu()
	await _run(0.1)
	_press(game, "드라이브")
	_press(game, "네온 밤거리")
	_press(game, "소담")
	_check("메뉴: 밤거리는 두 가지 밤만 고름", _titles(game) == "비 갠 밤, 비 오는 밤", _titles(game))
	_press(game, "비 오는 밤")
	await _run(0.3)
	_check("메뉴: 고른 밤으로 출발하고, 다른 길에서 쓰던 하늘은 그대로 둠", Daylight.sky == "rain_night" and game._race.course.id == "neon" and SaveData.settings["sky"] == kept)
	game.free()
	Daylight.choose("day")


func _suite_laps() -> void:
	await _test_laps()


## 한강 도심길의 밤: 길과 벽, 명소 자리는 낮과 같고, 시내에는 가게와 간판이 켜져 젖은 길에 비친다.
func _suite_city_night() -> void:
	var course := Session.find("hangang")
	var c := Course.load_file(Session.COURSES[course]["path"])
	var lit := {}
	for sky: String in Daylight.NAMES:
		Daylight.choose(sky)
		for scenery: String in ["", "coast", "autumn", "jeju", "coal", "hangang", "neon", "world"]:
			if Daylight.look(scenery)["energy"] <= 0.0:
				lit[scenery + " " + sky] = true
	_check("네온 조명: 한강 도심길과 네온 밤거리와 월드투어의 밤에만", lit.size() == 6 and lit.has_all(["world night", "world rain_night"]) and lit.has_all(["hangang night", "hangang rain_night", "neon night", "neon rain_night"]), str(lit.keys()))
	var places := {}
	var bodies := {}
	var floors := {}
	var screens: Array[MeshInstance3D] = []  # 낮에 빌딩에 걸린 전광판
	for sky: String in ["day", "rain", "night", "rain_night"]:
		Daylight.choose(sky)
		var root := Node3D.new()
		add_child(root)
		WorldBuilder.course(root, c)
		Daylight.build(root, c.scenery)
		var s := CourseScenery.create(root, c, 3)
		places[sky] = str([s.placed, s.stops(), s.roofs])
		bodies[sky] = _solid_ground(root)
		floors[sky] = [root.find_child("StreetMirror", true, false) != null, get_tree().get_nodes_in_group("street_floor").size(), get_tree().get_nodes_in_group("street_front").size()]
		if sky == "day":
			for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
				if node.mesh is QuadMesh and node.mesh.size.x > 10.0:
					node.get_parent().remove_child(node)
					screens.append(node)
		if sky == "night":
			await _test_night_street(root, c, screens)
		root.free()
	for node in screens:
		node.free()
	_check("한강의 밤: 명소와 터널 자리는 낮과 같음", places["night"] == places["day"] and places["rain_night"] == places["day"])
	_check("한강의 밤: 길과 벽의 충돌은 낮과 똑같음", bodies["night"] == bodies["day"] and bodies["rain_night"] == bodies["day"])
	_check("한강의 밤: 밤에만 젖은 길과 가게가 있음", floors["day"] == [false, 0, 0] and floors["rain"] == [false, 0, 0]
		and ["night", "rain_night"].all(func(sky: String) -> bool: return floors[sky][0] and floors[sky][1] > 0 and floors[sky][2] > 0), str(floors))
	Daylight.choose("day")
	await _test_night_mirror(course, c)
	Daylight.choose("day")


## 차가 부딪히는 것을 모두 더한 값.
func _solid_ground(root: Node3D) -> int:
	var parts := []
	for body: StaticBody3D in root.find_children("*", "StaticBody3D", true, false):
		for n: CollisionShape3D in body.get_children():
			var shape := n.shape as ConcavePolygonShape3D
			parts.append(hash([body.transform, body.collision_layer, body.get_meta("surface", ""), shape.get_faces() if shape else n.shape.get_rid().get_id()]))
	parts.sort()
	return hash(parts)


func _test_night_street(root: Node3D, c: Course, screens: Array[MeshInstance3D]) -> void:
	var blocking := []
	var under := []
	var looked := 0
	for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var faces := node.mesh.get_faces()
		for group: Array in [["street_front", 1 << 9], ["street_floor", 1 << 10]]:  # 광선으로 훑을 수 있게 충돌체로 바꾼다
			if node.is_in_group(group[0]):
				var shape := ConcavePolygonShape3D.new()
				shape.backface_collision = true
				shape.set_faces(faces)
				WorldBuilder._body(root, "asphalt", shape).collision_layer = group[1]
		if not faces.is_empty() and node.mesh.surface_get_material(0) == StreetArt.sign_board():
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(faces)
			WorldBuilder._body(root, "asphalt", shape).collision_layer = 1 << 11
		if node.is_in_group("street_floor"):
			continue
		if node.layers & StreetMirror.SEEN:
			for i in range(0, faces.size(), 5):
				var p := node.transform * faces[i]
				if p.y < -1.0:
					var road := c.points[c.nearest(p)]
					if Vector2(p.x - road.x, p.z - road.z).length() < c.wall_offset:
						under.append(p)
		for i in range(0, faces.size(), 31):
			var p := node.transform * faces[i]
			if p.y < 0.25 or p.y > 10.0:
				continue
			var road := c.points[c.nearest(p)]
			if Vector2(p.x - road.x, p.z - road.z).length() > 40.0 or p.y - road.y < 0.25 or p.y - road.y > 4.6:
				continue
			looked += 1
			if Vector2(p.x - road.x, p.z - road.z).length() < c.wall_offset - 0.3:
				blocking.append(p)
	_check("한강의 밤: 차가 달리는 자리에 걸리는 것이 없음", looked > 2000 and blocking.is_empty(), "%d점, %s" % [looked, blocking.slice(0, 3)])
	_check("한강의 밤: 길 밑의 교각은 거울을 가리지 않음", under.is_empty(), "%d점, %s" % [under.size(), under.slice(0, 3)])
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var hits := func(from: Vector3, to: Vector3, layer: int) -> Dictionary: return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, layer))
	var gaps := []
	var worst := 0.0
	for s in range(3, int(c.length) - 3, 5):
		for u: float in [-8.8, -5.0, 0.0, 5.0, 8.8]:
			var p := c.place(s, u).origin
			var hit: Dictionary = hits.call(p + Vector3.UP * 2.0, p + Vector3.DOWN, 1 << 10)
			if hit.is_empty():
				gaps.append([s, u])
			else:
				worst = maxf(worst, absf(hit["position"].y - p.y))
	_check("한강의 밤: 길바닥에 빈틈이 없고 달리는 높이와 같음", gaps.is_empty() and worst < 0.03, "빈 곳 %d: %s, 높이 차이 %.3fm" % [gaps.size(), gaps.slice(0, 4), worst])
	var thin := []
	for row: Array in [[890, 1360, -1], [1745, 2220, -1], [4490, 6380, -1], [4490, 6380, 1], [6410, 8100, -1], [6410, 8100, 1], [9500, 11220, -1], [9500, 11220, 1]]:
		var closed := 0
		var total := 0
		for s in range(row[0], row[1], 5):
			var up := Vector3.UP * 2.6
			total += 1
			closed += int(not hits.call(c.place(s, 0.0).origin + up, c.place(s, row[2] * 30.0).origin + up, 1 << 9).is_empty())
		if closed < total * 0.66:
			thin.append([row, "%d%%" % (closed * 100 / total)])
	_check("한강의 밤: 시내 구간의 양옆은 가게로 이어짐", thin.is_empty(), str(thin))
	var hidden := range(140, 4200, 10).filter(func(s: int) -> bool: return not hits.call(c.place(s, 0.0).origin + Vector3.UP * 2.6, c.place(s, 60.0).origin + Vector3.UP * 2.6, 1 << 9).is_empty())
	_check("한강의 밤: 강변에서는 강이 가려지지 않음", hidden.is_empty(), str(hidden.slice(0, 4)))
	var shaded := []
	for screen in screens:
		var by := c.nearest(screen.position) * c.spacing
		for back: float in [45.0, 60.0, 80.0]:
			var eye := c.place(by - back, -1.8).origin + Vector3.UP * 2.4
			var blocked := 0
			for k in 35:
				var spot := screen.transform * Vector3((k % 7 - 3) / 7.0 * screen.mesh.size.x, (k / 7 - 2) / 5.0 * screen.mesh.size.y, 0)
				blocked += int(not hits.call(eye, spot, 1 << 9).is_empty())
			if blocked > 9:
				shaded.append(["%.0fm" % by, back, "%d%%" % (blocked * 100 / 35)])
	_check("한강의 밤: 빌딩에 걸린 전광판이 가게에 가려지지 않음", screens.size() == 4 and shaded.is_empty(), "%d개, %s" % [screens.size(), shaded])
	var boards := 0
	var covered := []
	for label: Label3D in root.find_children("*", "Label3D", true, false):
		var on := c.locate(label.position, c.nearest(label.position))
		if absf(on.y + c.wall_offset + 3.2) > 0.3 or label.text.is_empty():  # 오른쪽 길가의 길 안내판만
			continue
		boards += 1
		for back: float in [20.0, 30.0, 45.0]:
			var eye := c.place(on.x - back, -1.8).origin + Vector3.UP * 2.0
			var blocked := 0
			for k in 75:
				var spot := label.transform * Vector3((k % 25 - 12) * 0.2, (k / 25 - 1) * 0.8, 0)
				blocked += int(not hits.call(eye, spot, 1 << 9 | 1 << 11).is_empty())
			if blocked > 7:  # 가는 기둥 하나는 괜찮다
				covered.append([label.text, back, "%d%%" % (blocked * 100 / 75)])
	_check("한강의 밤: 길 안내판의 글자가 가려지지 않음", boards > 8 and covered.is_empty(), "%d곳, %s" % [boards, covered])


## 오르막과 내리막에서도 비친 것이 길에 닿은 자리와 맞아야 한다.
func _test_night_mirror(course: int, c: Course) -> void:
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	_start(game, Session.Mode.PRACTICE, course, "chadol", false, "night")
	await _run(0.3)
	var mirror: SubViewport = game._world.find_child("StreetMirror", true, false)
	_check("한강의 밤: 거리를 거꾸로 비추는 거울이 있음", mirror != null)
	if mirror:
		var worst := 0.0
		var where := 0.0
		var lifted := 0.0
		var busy := {}
		for s: float in [400.0, 2470.0, 2900.0, 4120.0, 6100.0, 8105.0, 8460.0, 8820.0, 10300.0, 12000.0]:
			game._car.respawn(c.place(s, -1.8).translated(Vector3.UP * 0.62))
			game._camera.snap()
			await _run(0.1)
			await get_tree().process_frame
			busy[s] = mirror.get("busy")
			for glow: MeshInstance3D in game._car.find_children("*", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return n.is_in_group("car_glow")):
				for x: float in [-2.5, 2.5]:
					for z: float in [-6.0, 6.0]:
						var p := glow.global_transform * Vector3(x, 0, z)
						var on := c.locate(p, c.nearest(p))
						lifted = maxf(lifted, absf(p.y - c.place(on.x, on.y).origin.y))
			var eye := get_viewport().get_camera_3d()
			var back := mirror.get_camera_3d()
			for spot: Vector2 in [Vector2(6, -5), Vector2(9, 4), Vector2(12, 0), Vector2(16, -8)]:
				var foot := c.place(s + spot.x, spot.y)
				for tall: float in [0.0, 1.2]:
					var p := foot.origin + foot.basis.y * tall
					var seen := eye.unproject_position(foot.origin - foot.basis.y * tall) / get_viewport().get_visible_rect().size
					var shown := back.unproject_position(p) / Vector2(mirror.size)
					var off := seen.distance_to(Vector2(shown.x, 1.0 - shown.y))
					if off > worst:
						worst = off
						where = s
		_check("한강의 밤: 오르막에서도 비친 것이 자리에 맞음", worst < 0.02, "%.0fm에서 화면의 %.2f%% 어긋남" % [where, worst * 100.0])
		_check("한강의 밤: 차 밑의 그늘과 불빛이 오르막에서도 길에 붙음", not get_tree().get_nodes_in_group("car_glow").is_empty() and lifted < 0.15, "%.2fm 뜸" % lifted)
		_check("한강의 밤: 차체에는 시내에서만 가게가 비침", busy.values().all(func(v: Variant) -> bool: return v is float) and [2470.0, 2900.0, 8460.0, 12000.0].all(func(s: float) -> bool: return busy[s] < 0.1) and [6100.0, 10300.0].all(func(s: float) -> bool: return busy[s] > 0.9), str(busy))
		var floors := get_tree().get_nodes_in_group("street_floor")
		_check("한강의 밤: 길바닥은 거울에 그리지 않음", not floors.is_empty() and floors.all(func(n: MeshInstance3D) -> bool: return n.layers & mirror.get_camera_3d().cull_mask == 0))
	game.free()


func _check(label: String, ok: bool, detail := "") -> void:
	if not ok:
		_failures += 1
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", label, detail])


func _fresh_world(surface := "dirt") -> void:
	if _world:
		_world.free()
	_world = Node3D.new()
	add_child(_world)
	WorldBuilder.ground(_world, surface, 6000.0)
	_car = Vehicle.new()
	_world.add_child(_car)
	_car.respawn(Transform3D(Basis.IDENTITY, Vector3.UP * Vehicle.SPAWN_HEIGHT))


func _run(seconds: float) -> void:
	for i in roundi(seconds * TICKS):
		await get_tree().physics_frame


func _drive(steer: float, throttle: float, brake: float, seconds: float) -> void:
	_car.steer_input = steer
	_car.throttle = throttle
	_car.brake = brake
	await _run(seconds)


func _reach(speed: float, limit_seconds := 12.0) -> bool:
	_car.steer_input = 0.0
	_car.throttle = 1.0
	_car.brake = 0.0
	for i in roundi(limit_seconds * TICKS):
		await get_tree().physics_frame
		if _car.forward_speed >= speed:
			return true
	return false


func _test_tire_formula() -> void:
	_check("타이어: 한계 안에서는 비례", is_equal_approx(Tire.lateral_force(0.8, 1000, 0.05, 0.1), -400.0))
	_check("타이어: 한계를 넘으면 일정", is_equal_approx(Tire.lateral_force(0.8, 1000, -0.9, 0.1), 800.0))


func _test_course_geometry() -> void:
	var c := Course.load_file(LOOP)
	_check("코스: 시작과 끝이 이어짐", c.closing_error < 0.05, "%.3fm, 길이 %.0fm" % [c.closing_error, c.length])


func _test_rest() -> void:
	_fresh_world()
	await _run(2.0)
	var y := _car.position.y
	await _run(1.0)
	_check("정지: 네 바퀴가 닿고 흔들리지 않음", _car.grounded_count() == 4 and absf(_car.position.y - y) < 0.002
		and _car.linear_velocity.length() < 0.02, "높이 %.3f" % y)


func _test_surface_per_wheel() -> void:
	_fresh_world("mud")
	WorldBuilder.patch(_world, "asphalt", Vector3(10, 0, 0), Vector2(20, 100))
	await _run(1.0)
	var seen := _car.wheels.map(func(w: Vehicle.Wheel) -> String: return w.surface)
	_check("노면: 바퀴마다 따로 판정", seen == ["mud", "asphalt", "mud", "asphalt"], str(seen))


func _test_top_speed() -> void:
	var top := {}
	for surface: String in ["asphalt", "mud"]:
		_fresh_world(surface)
		await _reach(INF, 25.0)
		top[surface] = _car.forward_speed
	var ratio: float = top["mud"] / top["asphalt"]
	_check("최고 속도: 진흙이 아스팔트의 0.85배 근처", absf(ratio - 0.85) < 0.05,
		"%.0f / %.0f km/h = %.2f" % [top["mud"] * 3.6, top["asphalt"] * 3.6, ratio])


func _test_straight_stability() -> void:
	_fresh_world("gravel")
	await _reach(35.0)
	await _drive(0, 1, 0, 3.0)
	_check("직진: 손을 놓으면 똑바로 감", absf(_car.position.x) < 0.5, "옆으로 %.2fm" % _car.position.x)


func _test_plain_cornering() -> void:
	_fresh_world("asphalt")
	await _reach(25.0)
	await _drive(0.3, 0.6, 0, 1.5)
	_check("일반 코너: 드리프트 없이 돎", not _car.is_drifting() and _car.angular_velocity.y < -0.15
		and absf(_car.slip_angle) < deg_to_rad(10), "회전 %.2f rad/s, 미끄럼 %.1f도" % [_car.angular_velocity.y, rad_to_deg(_car.slip_angle)])


func _test_drift(surface: String) -> void:
	for method: String in ["가속 떼기", "브레이크"]:
		_fresh_world(surface)
		await _reach(27.0)
		await _drive(1, 1, 0, 0.12)
		await _drive(1, 0, 1.0 if method == "브레이크" else 0.0, 0.15)
		_car.brake = 0.0
		_car.throttle = 1.0
		var started := _car.is_drifting()
		var waited := 0
		while absf(_car.slip_angle) < deg_to_rad(15) and waited < 240:
			await get_tree().physics_frame
			waited += 1
		_check("%s 드리프트 진입: %s" % [surface, method], started and waited < 72, "15도까지 %.2f초" % (waited / float(TICKS)))
	await _run(1.2)
	var power_angle := rad_to_deg(absf(_car.slip_angle))
	var entry_speed := _car.linear_velocity.length()
	var tilt := rad_to_deg(_car.global_basis.y.angle_to(Vector3.UP))
	_check("%s 드리프트 유지" % surface, _car.is_drifting() and power_angle > 18 and power_angle < 55 and tilt < 12,
		"%.0f도, %.0fkm/h, 기울기 %.1f도, 반경 %.0fm" % [power_angle, entry_speed * 3.6, tilt, entry_speed / maxf(absf(_car.angular_velocity.y), 0.01)])
	# 가속을 줄이면 각도도 줄어야 한다.
	await _drive(1, 0.3, 0, 0.7)
	var coast_angle := rad_to_deg(absf(_car.slip_angle))
	_check("%s 가속량으로 각도 조절" % surface, coast_angle < power_angle - 4, "%.0f도 -> %.0f도" % [power_angle, coast_angle])
	await _drive(1, 1, 0, 0.6)
	var before := absf(_car.slip_angle)
	_car.steer_input = 0.0
	var ticks := 0
	while absf(_car.slip_angle) > before * 0.15 and ticks < 240:
		await get_tree().physics_frame
		ticks += 1
	var t := ticks / float(TICKS)
	await _run(0.4)
	_check("%s 드리프트 탈출 0.3초 안팎" % surface, t > 0.15 and t < 0.45 and absf(_car.slip_angle) < deg_to_rad(5),
		"%.2f초, 이후 %.1f도" % [t, rad_to_deg(_car.slip_angle)])


func _test_drift_direction_change() -> void:
	_fresh_world("dirt")
	await _reach(27.0)
	await _drive(1, 1, 0, 0.12)
	await _drive(1, 0, 0, 0.15)
	await _drive(1, 1, 0, 0.8)
	var first := _car.slip_angle
	await _drive(-1, 1, 0, 0.9)
	_check("S자: 반대로 꺾으면 드리프트가 뒤집힘", first < -0.2 and _car.slip_angle > 0.2 and _car.is_drifting(),
		"%.0f도 -> %.0f도" % [rad_to_deg(first), rad_to_deg(_car.slip_angle)])


func _test_wall() -> void:
	for degrees: float in [10.0, 30.0, 60.0, 89.0, 90.0]:
		_fresh_world("dirt")
		var body := StaticBody3D.new()
		body.collision_layer = Vehicle.LAYER_WALL
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(4000, 10, 1)
		col.shape = box
		body.add_child(col)
		body.rotation_degrees.y = 90.0 - degrees
		body.position = Vector3(0, 0, -90)
		_world.add_child(body)
		var hit := [0.0]
		_car.wall_hit.connect(func(_s: float) -> void: hit[0] = maxf(hit[0], 1.0))
		await _reach(25.0)
		var before := _car.linear_velocity.length()
		var i := 0
		while hit[0] == 0.0 and i < 600:
			await get_tree().physics_frame
			before = maxf(before, _car.linear_velocity.length())
			i += 1
		_car.throttle = 0.0
		var kept := _car.linear_velocity.length()
		var ground := _car.global_position.y
		var highest := 0.0
		for k in TICKS / 2:
			await get_tree().physics_frame
			highest = maxf(highest, _car.global_position.y - ground)
		var after := _car.linear_velocity.length()
		_check("벽 %d도 충돌: 멈추지 않고 속도만 잃음" % degrees, hit[0] > 0 and kept < before
			and kept > before * Tuning.car["wall_keep_head_on"] * 0.95 and after > Vehicle.WALL_MIN_SPEED,
			"%.0f -> %.0f km/h, 0.5초 뒤 %.0f" % [before * 3.6, kept * 3.6, after * 3.6])
		_check("벽 %d도 충돌: 위로 튀지 않음" % degrees, highest < 0.2, "%.2fm" % highest)


func _test_laps() -> void:
	_fresh_world("mud")
	var c := Course.load_file(LOOP)
	WorldBuilder.course(_world, c)
	_car.respawn(c.start_transform())
	var timer := LapTimer.new()
	timer.course = c
	timer.car = _car
	timer.log_enabled = false
	_world.add_child(timer)
	var pilot := Autopilot.new()
	pilot.course = c
	pilot.car = _car
	_world.add_child(pilot)
	var hits := [0]
	_car.wall_hit.connect(func(_s: float) -> void: hits[0] += 1)
	var drift_ticks := 0
	var total := 0
	while timer.laps.size() < 10 and total < 600 * TICKS:
		await get_tree().physics_frame
		total += 1
		drift_ticks += int(_car.is_drifting())
	var shown := timer.laps.map(func(s: float) -> String: return "%.2f" % s)
	_check("코스: 자동 운전으로 10바퀴 완주", timer.laps.size() == 10, "%s 벽 %d회, 드리프트 %d%%" % [shown, hits[0], 100 * drift_ticks / total])
	if timer.laps.size() == 10:
		_check("코스: 한 바퀴 30초 안팎", timer.best > 24.0 and timer.best < 36.0, "%.2f초" % timer.best)
		_check("코스: 10회 편차 3% 이내", timer.spread() < 0.03, "%.2f%%" % (timer.spread() * 100))
	# 실패 후 3초 안에 재출발
	pilot.process_mode = Node.PROCESS_MODE_DISABLED
	_car.respawn(c.start_transform())
	timer.restart()
	_car.steer_input = 0.0
	_car.brake = 0.0
	_car.throttle = 1.0
	var ticks := 0
	while _car.forward_speed < 5.0 and ticks < 360:
		await get_tree().physics_frame
		ticks += 1
	_check("재출발: 3초 안에 다시 달림", ticks < 360, "%.2f초" % (ticks / float(TICKS)))
