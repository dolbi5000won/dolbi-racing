extends Node3D
## 조작감 프로토타입. 시험 코스와 노면 시험장을 오가며 달린다.
## 개발용 인자(-- 뒤): --map=ground --autopilot --tuning --shot=파일.png --at=초

const LOOP := "res://config/courses/test_loop.json"
const GROUND_SURFACES := ["dirt", "asphalt", "gravel", "salt", "mud"]

var _map := "loop"
var _args := {}
var _world: Node3D
var _car: Vehicle
var _camera: ChaseCamera
var _timer: LapTimer
var _spawn := Transform3D.IDENTITY
var _bumper := false
var _flipped_time := 0.0
var _tuning: TuningPanel


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=")
		_args[parts[0]] = parts[1] if parts.size() > 1 else ""
	_map = _args.get("map", _map)
	Tuning.load_all()
	PlayerInput.register_actions()
	_add_sky()
	_tuning = TuningPanel.new()
	add_child(_tuning)
	_tuning.visible = _args.has("tuning")
	_load_map()
	if _args.has("shot"):
		_take_shot(_args["shot"], float(_args.get("at", "3")))


func _load_map() -> void:
	if _world:
		_world.free()
	_world = Node3D.new()
	add_child(_world)
	WorldBuilder.ground(_world)
	_car = Vehicle.new()
	var visual := CarVisual.new()
	visual.car = _car
	_car.add_child(visual)
	_timer = null
	var course: Course = null
	if _map == "loop":
		course = Course.load_file(LOOP)
		WorldBuilder.course(_world, course)
		_spawn = course.start_transform()
	else:
		for i in GROUND_SURFACES.size():
			WorldBuilder.patch(_world, GROUND_SURFACES[i], Vector3((i - 2) * 50.0, 0, -150), Vector2(50, 340))
		_spawn = Transform3D(Basis.IDENTITY, Vector3(-50, Vehicle.SPAWN_HEIGHT, 0))
	_world.add_child(_car)
	_car.respawn(_spawn)
	if course:
		_timer = LapTimer.new()
		_timer.course = course
		_timer.car = _car
		_timer.log_enabled = not _args.has("autopilot")
		_world.add_child(_timer)
	if course and _args.has("autopilot"):
		var pilot := Autopilot.new()
		pilot.course = course
		pilot.car = _car
		_world.add_child(pilot)
	else:
		var input := PlayerInput.new()
		input.car = _car
		_world.add_child(input)
	_camera = ChaseCamera.new()
	_camera.car = _car
	_camera.bumper = _bumper
	_world.add_child(_camera)
	_camera.make_current()
	var audio := CarAudio.new()
	audio.car = _car
	_world.add_child(audio)
	var hud := Hud.new()
	hud.car = _car
	hud.timer = _timer
	_world.add_child(hud)


func _physics_process(dt: float) -> void:
	_flipped_time = _flipped_time + dt if _car.global_basis.y.y < 0.3 else 0.0
	if _flipped_time > 1.5 or _car.global_position.y < -5.0:
		_restart()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		_restart()
	elif event.is_action_pressed("camera"):
		_bumper = not _bumper
		_camera.bumper = _bumper
	elif event.is_action_pressed("tuning"):
		_tuning.visible = not _tuning.visible
	elif event.is_action_pressed("next_map"):
		_map = "ground" if _map == "loop" else "loop"
		_load_map.call_deferred()


func _restart() -> void:
	_flipped_time = 0.0
	_car.respawn(_spawn)
	_camera.snap()
	if _timer:
		_timer.restart()


func _add_sky() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("7fc4f2")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dfeaf5")
	env.ambient_light_energy = 0.4
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 0.65
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)


func _take_shot(path: String, seconds: float) -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	await get_tree().create_timer(seconds).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	var vp := get_viewport().get_viewport_rid()
	print("fps %d | 스크립트 %.2fms 물리 %.2fms 렌더CPU %.2fms GPU %.2fms | 그리기 %d" % [
		Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		RenderingServer.viewport_get_measured_render_time_cpu(vp),
		RenderingServer.viewport_get_measured_render_time_gpu(vp),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()
