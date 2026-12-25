extends Node3D
## 화면 없이 주행 모델을 돌려 계획서의 기준을 수치로 확인한다.
## 실행: sh tools/test.sh (묶음 이름을 주면 그 묶음만 돈다)

const COAST := "res://config/courses/salt_coast.json"
const LOOP := "res://config/courses/test_loop.json"
const TICKS := 120

var _failures := 0
var _world: Node3D
var _car: Vehicle


func _ready() -> void:
	Tuning.load_all(false)
	var suites: Dictionary[String, Callable] = {"basic": _suite_basic, "drift": _suite_drift, "laps": _suite_laps, "input": _suite_input, "coast": _suite_coast, "race": _suite_race}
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
	game._race.log_enabled = false
	_key(KEY_M, true)
	_key(KEY_M, false)
	await _run(0.5)
	game._timer.log_enabled = false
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
	_key(KEY_M, true)
	await _run(0.5)
	_check("조정 창 열기와 맵 전환", game._tuning.visible and game._map == "ground" and game._timer == null
		and game._car.grounded_count() == 4)


func _key(code: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = pressed
	Input.parse_input_event(e)


func _suite_coast() -> void:
	var c := Course.load_file(COAST)
	var closest := INF
	var steepest := 0.0
	for i in c.span_count():
		steepest = maxf(steepest, absf(c.points[i + 1].y - c.points[i].y) / c.spacing)
		for j in range(i + 50, c.size()):
			closest = minf(closest, c.points[i].distance_to(c.points[j]))
	_check("해안길: 길이 겹치지 않음", closest > 45.0, "가장 가까운 곳 %.0fm" % closest)
	_check("해안길: 경사가 완만함", steepest < 0.1, "%.1f%%" % (steepest * 100))
	_check("해안길: 결승선 뒤에 멈출 공간", c.length - c.finish > 90.0, "%.0fm" % (c.length - c.finish))
	var notes := PaceNotes.build(c)
	_test_landmarks(c)
	_check("코드라이버: 모든 코너를 안내", notes.filter(func(n: PaceNotes.Note) -> bool: return n.side != 0).size() == 11, "%d개" % notes.size())
	_check("코드라이버: 안내마다 음성 파일이 있음", notes.all(func(n: PaceNotes.Note) -> bool:
		return n.clip in RaceSound.CLIPS and ResourceLoader.exists(RaceSound.VOICE_DIR + n.clip + ".wav")))
	_fresh_world("mud")
	var visual := CarVisual.new()
	visual.car = _car
	_car.add_child(visual)
	_check("차량: 삼각형 1,500~3,000개", visual.triangles >= 1500 and visual.triangles <= 3000, str(visual.triangles))
	await _run(0.1)


## 자리는 매번 바뀌어도, 도로를 침범하거나 빠지는 랜드마크가 없어야 한다.
func _test_landmarks(c: Course) -> void:
	var layouts := {}
	var fewest := 99
	var closest := INF
	for luck in 12:
		var root := Node3D.new()
		add_child(root)
		var s := CoastScenery.new()
		s._parent = root
		s._course = c
		s._luck.seed = luck
		s._measure_ground()
		s._choose_spots()
		s._famous_places()
		s._river_scene()
		layouts[str(s.placed)] = true
		fewest = mini(fewest, s.placed.size())
		for spot in s._spots:
			var p := c.place(spot, CoastScenery.LANDMARK_OFFSET).origin
			closest = minf(closest, p.distance_to(c.points[c.nearest(p)]))
		root.free()
	_check("랜드마크: 판마다 배치가 바뀜", layouts.size() >= 11, "12번 중 %d가지" % layouts.size())
	_check("랜드마크: 언제나 11곳이 모두 나옴", fewest == 11, "가장 적을 때 %d곳" % fewest)
	_check("랜드마크: 도로를 침범하지 않음", closest > 30.0, "%.0fm" % closest)


func _race_world() -> Race:
	if _world:
		_world.free()
	_world = Node3D.new()
	add_child(_world)
	var c := Course.load_file(COAST)
	WorldBuilder.course(_world, c)
	CoastScenery.build(_world, c, 1)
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
	return race


func _suite_race() -> void:
	var race := _race_world()
	var pilot := Autopilot.new()
	pilot.course = race.course
	pilot.car = _car
	pilot.race = race
	_world.add_child(pilot)
	var moved := false
	while race.phase == Race.Phase.COUNTDOWN:
		await get_tree().physics_frame
		moved = moved or absf(_car.forward_speed) > 0.3
	_check("경기: 출발 신호 전에는 움직이지 않음", not moved and race.position == 15, "%d위" % race.position)
	var hits := [0, 0]
	var slowest := INF
	_car.wall_hit.connect(func(_s: float) -> void: hits[0] += 1)
	race.rivals.bumped.connect(func(_s: float) -> void: hits[1] += 1)
	var ticks := 0
	while race.phase == Race.Phase.RACING and ticks < 150 * TICKS:
		await get_tree().physics_frame
		ticks += 1
		if race.elapsed > 5.0:
			slowest = minf(slowest, _car.linear_velocity.length())
	var shown := race.splits.map(func(s: float) -> String: return "%.2f" % s)
	_check("경기: 완주", race.phase == Race.Phase.FINISHED, "%.1f초 구간 %s, %d위, 남은 시간 %.1f, 벽 %d회" % [race.elapsed, shown, race.position, race.time_left, hits[0]])
	_check("경기: 목표 시간 70초 안팎", race.elapsed > 62.0 and race.elapsed < 80.0)
	_check("경기: 앞차를 추월할 수 있음", race.position < 12 and race.position > 1, "%d위" % race.position)
	_check("경기: 상대차와 닿아도 멈추지 않음", slowest > 5.0, "접촉 %d프레임, 최저 %.0fkm/h" % [hits[1], slowest * 3.6])
	await _run(5.0)
	_check("경기: 결승선 뒤에서 멈춤", _car.linear_velocity.length() < 3.0)
	pilot.free()
	_car.respawn(race.course.start_transform())
	race.start()
	_car.steer_input = 0.0
	_car.throttle = 0.0
	_car.brake = 0.0
	await _run(40.0)
	_check("경기: 가만히 있으면 시간 초과", race.phase == Race.Phase.TIME_UP and race.position == 15, "%.1f초" % race.elapsed)


func _suite_laps() -> void:
	await _test_laps()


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
	for degrees: float in [10.0, 30.0, 60.0, 90.0]:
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
		await _run(0.5)
		var after := _car.linear_velocity.length()
		_check("벽 %d도 충돌: 멈추지 않고 속도만 잃음" % degrees, hit[0] > 0 and after > before * 0.3 and after < before,
			"%.0f -> %.0f km/h" % [before * 3.6, after * 3.6])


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
