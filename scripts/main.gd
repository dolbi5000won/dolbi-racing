extends Node3D
## 메뉴와 경기를 오간다. 고른 도전(Session)에 맞는 코스, 차, 화면, 소리를 조립한다.
## 개발용 인자(-- 뒤)는 README 참고. --map을 주면 메뉴를 건너뛴다.

const GROUND_SURFACES := ["dirt", "asphalt", "gravel", "salt", "mud"]
const RESULT_DELAY := 1.4

var _args := {}
var _session: Session
var _world: Node3D
var _garage: Garage
var _opening: Opening
var _car: Vehicle
var _camera: ChaseCamera
var _blur: MotionBlur
var _surround: Surround
var _timer: LapTimer
var _race: Race
var _ghost: Ghost
var _scenery: CourseScenery
var _race_hud: CanvasLayer  # RaceHud 또는 DriveHud. 둘 다 restart()가 있다.
var _visual: CarVisual
var _menu := Menu.new()
var _music := Music.new()
var _spawn := Transform3D.IDENTITY
## 고른 시점. 드라이브와 경기를 따로 기억한다.
var _views := {true: ChaseCamera.View.COCKPIT, false: ChaseCamera.View.CHASE}
var _flipped_time := 0.0
var _tuning: TuningPanel


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=")
		_args[parts[0]] = parts[1] if parts.size() > 1 else ""
	SaveData.enabled = SaveData.enabled and not _args.has("autopilot") and not _args.has("tour")
	SaveData.load_all()
	if SaveData.enabled:
		RunLog.write("launch")
	Tuning.load_all()
	PlayerInput.register_actions()
	if _args.has("autopilot"):
		SaveData.settings["fullscreen"] = _args.has("fullscreen")
		SaveData.settings["rich"] = not _args.has("plain")
	if not get_window().size_changed.is_connected(Menu.limit_render_size):
		get_window().size_changed.connect(Menu.limit_render_size)
	Menu.apply_settings()
	Input.joy_connection_changed.connect(_on_pad_changed)
	_tuning = TuningPanel.new()
	add_child(_tuning)
	_tuning.visible = _args.has("tuning")
	add_child(_music)
	add_child(_menu)
	_menu.chosen.connect(start_session)
	_menu.car_previewed.connect(func(id: String) -> void:
		if _garage:
			_garage.show_car(id))
	_menu.resumed.connect(_resume)
	_menu.restart_asked.connect(func() -> void:
		_resume()
		_restart())
	_menu.next_asked.connect(func() -> void:
		_session.advance()
		_load_world.call_deferred())
	_menu.quit_asked.connect(func() -> void: open_menu.call_deferred())
	if _args.has("map"):
		_start_from_args()
	else:
		open_menu()  # 시작 화면 뒤에 미리 세워 두면 키를 누르자마자 나온다
		_opening = Opening.new()
		add_child(_opening)
	var capture := Capture.new()
	capture.game = self
	add_child(capture)
	if _args.has("tour"):
		capture.tour(_args["tour"])
	elif _args.has("shot"):
		capture.take_shots(_args["shot"], str(_args.get("at", "3")).split(","))


func _start_from_args() -> void:
	var s := Session.new()
	s.course = Session.find(_args["map"])
	s.car = _args.get("car", "chadol")
	s.manual = _args.has("manual")
	s.sky = _args.get("sky", "day")
	s.start_place = int(_args.get("place", str(Session.LAST_PLACE)))
	if s.course >= Session.COURSES.size():
		s.mode = Session.Mode.PRACTICE
	elif _args.has("solo"):
		s.mode = Session.Mode.TIME_ATTACK
	elif _args.has("drive"):
		s.mode = Session.Mode.DRIVE
	if _args.has("view"):
		_views[s.mode == Session.Mode.DRIVE] = ["chase", "bumper", "cockpit"].find(_args["view"])
	start_session(s)


func open_menu() -> void:
	_clear()
	Daylight.choose("day")
	_music.play_menu()
	_garage = Garage.new()
	add_child(_garage)
	_menu.show_title()


func start_session(session: Session) -> void:
	_session = session
	_load_world.call_deferred()


func _clear() -> void:
	if is_instance_valid(_race):
		_race.give_up("quit")
	get_tree().paused = false
	_menu.close()
	if is_instance_valid(_opening):  # 메뉴로 넘어갈 때는 스스로 사라진다
		_opening.free()
	for old: Node3D in [_world, _garage]:
		if is_instance_valid(old):
			old.free()
	_world = null
	_garage = null
	_race = null
	_timer = null
	_ghost = null
	_scenery = null
	_car = null


func _load_world() -> void:
	_clear()
	Daylight.choose(_session.pick_sky())
	Tuning.select_car(_session.car)
	_tuning.rebuild()
	_world = Node3D.new()
	add_child(_world)
	_surround = Surround.new()  # 차와 빗길의 재질이 이것을 찾아 쓰므로 가장 먼저 둔다
	_world.add_child(_surround)
	_car = Vehicle.new()
	_car.manual = _session.manual
	_visual = CarVisual.new()
	_visual.car = _car
	_car.add_child(_visual)
	var course: Course = null
	if _session.place()["path"] != "":
		course = Course.load_file(_session.place()["path"])
		WorldBuilder.course(_world, course)
		_spawn = course.start_transform()
	Daylight.build(_world, course.scenery if course else "")
	if course and course.scenery != "":
		_scenery = CourseScenery.create(_world, course, int(_args["seed"]) if _args.has("seed") else randi(), not _is_drive())
	else:
		WorldBuilder.ground(_world)
	if course == null:
		for i in GROUND_SURFACES.size():
			WorldBuilder.patch(_world, GROUND_SURFACES[i], Vector3((i - 2) * 50.0, 0, -150), Vector2(50, 340))
		_spawn = Transform3D(Basis.IDENTITY, Vector3(-50, Vehicle.SPAWN_HEIGHT, 0))
	_surround.target = _car
	_world.add_child(_car)
	_car.respawn(_spawn)
	_camera = ChaseCamera.new()
	_camera.car = _car
	_camera.eye = CarInterior.eye(Tuning.spec()["style"])
	_world.add_child(_camera)
	_camera.make_current()
	_blur = MotionBlur.new()
	_blur.car = _car
	_camera.add_child(_blur)
	_show_view()
	var weather := Weather.new()
	weather.car = _car
	weather.course = course
	weather.visual = _visual
	weather.roofs = _scenery.roofs if _scenery else []
	_world.add_child(weather)
	_music.play_road(course.id if course else "", _is_drive())
	if course and not course.closed:
		_add_race(course)
	elif course:
		_timer = LapTimer.new()
		_timer.course = course
		_timer.car = _car
		_timer.log_enabled = SaveData.enabled
		_world.add_child(_timer)
	if course and _args.has("autopilot"):
		var pilot := Autopilot.new()
		pilot.course = course
		pilot.car = _car
		pilot.race = _race
		_world.add_child(pilot)
	else:
		var input := PlayerInput.new()
		input.car = _car
		input.race = _race
		_world.add_child(input)
	if _is_drive():
		var easy := EasyDrive.new()
		easy.course = course
		easy.car = _car
		_world.add_child(easy)
	var audio := CarAudio.new()
	audio.car = _car
	audio.calm = _is_drive()
	_world.add_child(audio)
	var effects := CarEffects.new()
	effects.car = _car
	_world.add_child(effects)
	if _race == null:
		var hud := Hud.new()
		hud.car = _car
		hud.timer = _timer
		_world.add_child(hud)


func _is_drive() -> bool:
	return _session.mode == Session.Mode.DRIVE


func _show_view() -> void:
	_camera.view = _views[_is_drive()]
	_blur.forget()
	_visual.inside = _camera.view == ChaseCamera.View.COCKPIT
	_surround.working = not _visual.inside


func _add_race(course: Course) -> void:
	var rivals := Rivals.new()
	rivals.course = course
	rivals.car = _car
	rivals.count = Rivals.COUNT if _session.has_rivals() else 0
	rivals.start_place = _session.start_place
	_world.add_child(rivals)
	_blur.rivals = rivals
	_race = Race.new()
	_race.course = course
	_race.car = _car
	_race.rivals = rivals
	_race.timed = _session.has_rivals()
	_race.mode_name = ["championship", "time_attack", "practice", "drive"][_session.mode]
	_race.cruise = _is_drive()
	_race.log_enabled = SaveData.enabled and not _is_drive()  # 완주율을 셀 때 섞이지 않게 한다
	_world.add_child(_race)
	_race.ended.connect(_on_race_ended.bind(_race))
	_race.rescued.connect(func() -> void:
		_camera.snap()
		_blur.forget())
	if _session.mode == Session.Mode.TIME_ATTACK:
		_ghost = Ghost.new()
		_ghost.race = _race
		_ghost.car = _car
		_world.add_child(_ghost)
	var sound := RaceSound.new()
	sound.race = _race
	_world.add_child(sound)
	_race_hud = _drive_hud() if _is_drive() else _make_race_hud(sound)
	_world.add_child(_race_hud)


func _make_race_hud(sound: RaceSound) -> RaceHud:
	var hud := RaceHud.new()
	hud.race = _race
	hud.car = _car
	hud.sound = sound
	return hud


func _drive_hud() -> DriveHud:
	var hud := DriveHud.new()
	hud.race = _race
	hud.car = _car
	hud.camera = _camera
	hud.sights = _scenery.stops()
	return hud


## 드라이브에서 길 끝에 닿으면 화면이 어두워진 뒤 다음 길로 이어진다.
func _next_road(race: Race) -> void:
	(_race_hud as DriveHud).leave()
	await get_tree().create_timer(DriveHud.FADE + 0.1, false).timeout
	if is_instance_valid(race) and race == _race and race.phase == Race.Phase.FINISHED:
		_session.advance()
		_load_world.call_deferred()


func _on_race_ended(finished: bool, race: Race) -> void:
	if _is_drive():
		_next_road(race)
		return
	var note := ""
	if finished and _session.mode == Session.Mode.TIME_ATTACK:
		var record := SaveData.record_id(race.course.id)
		var before: Dictionary = SaveData.best.get(record, {})
		if SaveData.submit_time(record, race.elapsed, race.splits, _session.car, _ghost.recorded):
			note = "새 최고 기록!" if before.is_empty() else "새 최고 기록!  %+.2f초" % (race.elapsed - float(before["time"]))
		else:
			note = "최고 기록  %s" % Session.clock(before["time"])
	elif finished and _session.mode == Session.Mode.CHAMPIONSHIP:
		_session.finish(race)
	await get_tree().create_timer(RESULT_DELAY, false).timeout
	# 기다리는 동안 다시 출발했거나 메뉴로 나갔으면 결과를 띄우지 않는다.
	if is_instance_valid(race) and race == _race and race.phase in [Race.Phase.FINISHED, Race.Phase.TIME_UP] and not _menu.visible:
		_menu.show_result(_session, race, note)


func _physics_process(dt: float) -> void:
	if _car == null:
		return
	if _race:
		_race_hud.visible = not _menu.visible
	_flipped_time = _flipped_time + dt if _car.global_basis.y.y < 0.3 else 0.0
	if _flipped_time > 1.5 or _car.global_position.y < -5.0:
		_restart()


func _unhandled_input(event: InputEvent) -> void:
	if _car == null:
		return
	if event.is_action_pressed("restart"):
		_restart()
	elif event.is_action_pressed("pause"):
		_pause()
	elif event.is_action_pressed("music"):
		_music.next()
	elif event.is_action_pressed("camera"):
		_views[_is_drive()] = (_views[_is_drive()] + 1) % ChaseCamera.View.size()
		_show_view()
	elif event.is_action_pressed("tuning") and (OS.has_feature("editor") or _args.has("tuning")):
		_tuning.visible = not _tuning.visible


func _pause() -> void:
	if _car == null or _menu.visible or _args.has("autopilot"):
		return
	get_tree().paused = true
	if _race:
		_race_hud.hide()
	_menu.show_pause(_is_drive())


## 다른 창으로 넘어가면 멈춘다. 끝낼 때는 정상 종료를 적어, 갑자기 꺼진 경우와 구별한다.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_pause()
	elif what == NOTIFICATION_EXIT_TREE:
		if is_instance_valid(_race):
			_race.give_up("quit")
		if SaveData.enabled:
			RunLog.write("exit")


func _on_pad_changed(_pad: int, connected: bool) -> void:
	if not connected and PlayerInput.device == "pad":
		_pause()


func _resume() -> void:
	_menu.close()
	get_tree().paused = false


func _restart() -> void:
	_menu.close()
	_flipped_time = 0.0
	_car.respawn(_spawn)
	_camera.snap()
	_blur.forget()
	if _timer:
		_timer.restart()
	if _race:
		_session.retries += 1
		if _ghost:
			_ghost.play(SaveData.load_ghost(SaveData.record_id(_race.course.id)))
		_race.start()
		_race_hud.restart()
