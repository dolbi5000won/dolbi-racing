extends Node3D
## 염전 해안길 경기와, 조작감을 다듬는 시험 코스·노면 시험장을 띄운다.
## 개발용 인자(-- 뒤): --map=coast|loop|ground --autopilot --tuning --shot=파일.png --at=초,초 --tour=폴더 --seed=숫자 --fps=숫자

const COURSES := {"coast": "res://config/courses/salt_coast.json", "loop": "res://config/courses/test_loop.json"}
const MAPS := ["coast", "loop", "ground"]
const MAX_RENDER_HEIGHT := 1080.0
const GROUND_SURFACES := ["dirt", "asphalt", "gravel", "salt", "mud"]

var _map := "coast"
var _args := {}
var _world: Node3D
var _car: Vehicle
var _camera: ChaseCamera
var _timer: LapTimer
var _race: Race
var _scenery: CoastScenery
var _race_hud: RaceHud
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
	get_window().size_changed.connect(_limit_render_size)
	_limit_render_size()
	_add_sky()
	_tuning = TuningPanel.new()
	add_child(_tuning)
	_tuning.visible = _args.has("tuning")
	_load_map()
	if _args.has("tour"):
		_tour(_args["tour"])
	elif _args.has("shot"):
		_take_shots(_args["shot"], str(_args.get("at", "3")).split(","))


func _load_map() -> void:
	if _world:
		_world.free()
	_world = Node3D.new()
	add_child(_world)
	_car = Vehicle.new()
	var visual := CarVisual.new()
	visual.car = _car
	_car.add_child(visual)
	_timer = null
	var course: Course = null
	if COURSES.has(_map):
		course = Course.load_file(COURSES[_map])
		WorldBuilder.course(_world, course)
		_spawn = course.start_transform()
	if course and course.scenery == "coast":
		var luck := int(_args["seed"]) if _args.has("seed") else randi()
		_scenery = CoastScenery.build(_world, course, luck)
	else:
		WorldBuilder.ground(_world)
	if course == null:
		for i in GROUND_SURFACES.size():
			WorldBuilder.patch(_world, GROUND_SURFACES[i], Vector3((i - 2) * 50.0, 0, -150), Vector2(50, 340))
		_spawn = Transform3D(Basis.IDENTITY, Vector3(-50, Vehicle.SPAWN_HEIGHT, 0))
	_world.add_child(_car)
	_car.respawn(_spawn)
	_race = null
	if course and not course.closed:
		_add_race(course)
	elif course:
		_timer = LapTimer.new()
		_timer.course = course
		_timer.car = _car
		_timer.log_enabled = not _args.has("autopilot")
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
	_world.add_child(rivals)
	_race = Race.new()
	_race.course = course
	_race.car = _car
	_race.rivals = rivals
	_race.log_enabled = not _args.has("autopilot")
	_world.add_child(_race)
	var sound := RaceSound.new()
	sound.race = _race
	_world.add_child(sound)
	_race_hud = RaceHud.new()
	_race_hud.race = _race
	_race_hud.car = _car
	_race_hud.sound = sound
	_world.add_child(_race_hud)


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
		_map = MAPS[(MAPS.find(_map) + 1) % MAPS.size()]
		_load_map.call_deferred()


func _restart() -> void:
	_flipped_time = 0.0
	_car.respawn(_spawn)
	_camera.snap()
	if _timer:
		_timer.restart()
	if _race:
		_race.start()
		_race_hud.restart()


## 4K 화면에서도 내장 그래픽으로 60fps가 나오도록 3D만 최대 1080줄로 그린다. 글자는 원래 해상도다.
func _limit_render_size() -> void:
	get_viewport().scaling_3d_scale = minf(1.0, MAX_RENDER_HEIGHT / maxf(get_window().size.y, 1.0))


func _add_sky() -> void:
	var env := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("1f7fe0")
	sky.sky_horizon_color = Color("bfe6f7")
	sky.sky_curve = 0.12
	sky.ground_horizon_color = Color("bfe6f7")
	sky.ground_bottom_color = Color("7fb9cf")
	sky.sun_angle_max = 6.0
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = Color("bfe6f7")
	env.fog_density = 0.0003
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dfeaf5")
	env.ambient_light_energy = 0.38
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 0.6
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)


## 정해진 시각마다 화면을 저장하고, 그동안의 프레임 시간을 요약한다.
func _take_shots(path: String, times: PackedStringArray) -> void:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var clock := 0.0
	var frames: Array[float] = []
	var slow: Array[String] = []
	var gpu: Array[float] = []
	Engine.max_fps = int(_args.get("fps", "0"))
	for n in times.size():
		while clock < float(times[n]):
			await get_tree().process_frame
			var dt := get_process_delta_time()
			clock += dt
			if clock > 1.5:
				frames.append(dt * 1000.0)
				if dt > 0.025:
					slow.append("%.1f초(%d위) %.0fms" % [clock, _race.position if _race else 0, dt * 1000.0])
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [path.trim_suffix(".png"), times[n]])
		await get_tree().process_frame
		await get_tree().process_frame
	if _scenery:
		print("랜드마크: ", _scenery.placed)
	print("25ms를 넘은 프레임: ", slow)
	frames.sort()
	gpu.sort()
	print("화면 %s | 중앙값 %.1fms, 느린 1%% %.1fms, GPU 중앙값 %.1f 느린 1%% %.1fms, 그리기 %d" % [
		DisplayServer.window_get_size(),
		frames[frames.size() / 2], frames[int(frames.size() * 0.99)], gpu[gpu.size() / 2], gpu[int(gpu.size() * 0.99)],
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()


## 랜드마크마다 조금 앞에서 화면을 저장한다. 모양을 고칠 때 쓴다.
func _tour(folder: String) -> void:
	var stops := _scenery.placed.filter(func(p: Array) -> bool: return p[0] != "한라산")
	stops.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	for i in stops.size():
		var far: float = 210.0 if "타워" in stops[i][0] else (0.0 if "한강" in stops[i][0] else 80.0)
		while _race.rivals.player.x < stops[i][1] - far and _race.phase != Race.Phase.FINISHED:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/tour_%d.png" % [folder, i])
		print(i, " ", stops[i])
	get_tree().quit()
