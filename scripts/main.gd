extends Node3D
## 메뉴와 경기를 오간다. 고른 도전(Session)에 맞는 코스, 차, 화면, 소리를 조립한다.
## 개발용 인자(-- 뒤)는 README 참고. --map을 주면 메뉴를 건너뛴다.

const GROUND_SURFACES := ["dirt", "asphalt", "gravel", "salt", "mud"]
const RESULT_DELAY := 1.4

var _args := {}
var _session: Session
var _world: Node3D
var _garage: Garage
var _car: Vehicle
var _camera: ChaseCamera
var _timer: LapTimer
var _race: Race
var _ghost: Ghost
var _scenery: CourseScenery
var _race_hud: RaceHud
var _menu := Menu.new()
var _spawn := Transform3D.IDENTITY
var _bumper := false
var _flipped_time := 0.0
var _tuning: TuningPanel


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=")
		_args[parts[0]] = parts[1] if parts.size() > 1 else ""
	SaveData.enabled = SaveData.enabled and not _args.has("autopilot")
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
		open_menu()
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
	s.start_place = int(_args.get("place", str(Session.LAST_PLACE)))
	if s.course >= Session.COURSES.size():
		s.mode = Session.Mode.PRACTICE
	elif _args.has("solo"):
		s.mode = Session.Mode.TIME_ATTACK
	start_session(s)


func open_menu() -> void:
	_clear()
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
	Tuning.select_car(_session.car)
	_tuning.rebuild()
	_world = Node3D.new()
	add_child(_world)
	_car = Vehicle.new()
	_car.manual = _session.manual
	var visual := CarVisual.new()
	visual.car = _car
	_car.add_child(visual)
	var course: Course = null
	if _session.place()["path"] != "":
		course = Course.load_file(_session.place()["path"])
		WorldBuilder.course(_world, course)
		_spawn = course.start_transform()
	Daylight.build(_world, course.scenery if course else "")
	if course and course.scenery != "":
		_scenery = CourseScenery.create(_world, course, int(_args["seed"]) if _args.has("seed") else randi())
	else:
		WorldBuilder.ground(_world)
	if course == null:
		for i in GROUND_SURFACES.size():
			WorldBuilder.patch(_world, GROUND_SURFACES[i], Vector3((i - 2) * 50.0, 0, -150), Vector2(50, 340))
		_spawn = Transform3D(Basis.IDENTITY, Vector3(-50, Vehicle.SPAWN_HEIGHT, 0))
	_world.add_child(_car)
	_car.respawn(_spawn)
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
	_camera = ChaseCamera.new()
	_camera.car = _car
	_camera.bumper = _bumper
	_world.add_child(_camera)
	_camera.make_current()
	var audio := CarAudio.new()
	audio.car = _car
	_world.add_child(audio)
	var effects := CarEffects.new()
	effects.car = _car
	_world.add_child(effects)
	if _race == null:
		var hud := Hud.new()
		hud.car = _car
		hud.timer = _timer
		_world.add_child(hud)


func _add_race(course: Course) -> void:
	var rivals := Rivals.new()
	rivals.course = course
	rivals.car = _car
	rivals.count = Rivals.COUNT if _session.has_rivals() else 0
	rivals.start_place = _session.start_place
	_world.add_child(rivals)
	_race = Race.new()
	_race.course = course
	_race.car = _car
	_race.rivals = rivals
	_race.timed = _session.has_rivals()
	_race.mode_name = ["championship", "time_attack", "practice"][_session.mode]
	_race.log_enabled = SaveData.enabled
	_world.add_child(_race)
	_race.ended.connect(_on_race_ended.bind(_race))
	_race.rescued.connect(func() -> void: _camera.snap())
	if _session.mode == Session.Mode.TIME_ATTACK:
		_ghost = Ghost.new()
		_ghost.race = _race
		_ghost.car = _car
		_world.add_child(_ghost)
	var sound := RaceSound.new()
	sound.race = _race
	_world.add_child(sound)
	_race_hud = RaceHud.new()
	_race_hud.race = _race
	_race_hud.car = _car
	_race_hud.sound = sound
	_world.add_child(_race_hud)


func _on_race_ended(finished: bool, race: Race) -> void:
	var note := ""
	if finished and _session.mode == Session.Mode.TIME_ATTACK:
		var before: Dictionary = SaveData.best.get(race.course.id, {})
		if SaveData.submit_time(race.course.id, race.elapsed, race.splits, _session.car, _ghost.recorded):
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
	elif event.is_action_pressed("camera"):
		_bumper = not _bumper
		_camera.bumper = _bumper
	elif event.is_action_pressed("tuning") and (OS.has_feature("editor") or _args.has("tuning")):
		_tuning.visible = not _tuning.visible


func _pause() -> void:
	if _car == null or _menu.visible or _args.has("autopilot"):
		return
	get_tree().paused = true
	if _race:
		_race_hud.hide()
	_menu.show_pause()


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
	if _timer:
		_timer.restart()
	if _race:
		_session.retries += 1
		if _ghost:
			_ghost.play(SaveData.load_ghost(_race.course.id))
		_race.start()
		_race_hud.restart()
