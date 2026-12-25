class_name Race
extends Node
## 한 코스의 진행: 출발 신호, 제한 시간, 체크포인트, 순위, 완주와 시간 초과.

signal counted(number: int)
signal checkpoint_passed(index: int, bonus: float)
signal ended(finished: bool)
## 끼이거나 길을 잃은 차를 길 가운데로 되돌렸을 때.
signal rescued

enum Phase { COUNTDOWN, RACING, FINISHED, TIME_UP }

const COUNT_STEP := 0.7
## 페달을 밟는데도 이 시간 동안 이만큼 나아가지 못하면 되돌린다.
const RESCUE_SECONDS := 4.0
const RESCUE_METERS := 5.0

var course: Course
var car: Vehicle
var rivals: Rivals
var log_enabled := true
## 타임어택과 연습은 제한 시간이 없다.
var timed := true
## 드라이브: 출발 신호와 체크포인트 없이 바로 달리고, 길 끝에서만 알린다.
var cruise := false
var mode_name := ""

var phase := Phase.COUNTDOWN
var time_left := 0.0
var elapsed := 0.0
var splits: Array[float] = []
var position := Rivals.COUNT + 1

var _count_time := 0.0
var _last_number := 0
var _split_start := 0.0
var _farthest := 0.0
var _stalled := 0.0
var _walls := 0
var _drift_time := 0.0
var _rescues := 0


func _ready() -> void:
	car.wall_hit.connect(func(_s: float) -> void: _walls += 1)
	start()


func start() -> void:
	give_up("restart")
	phase = Phase.COUNTDOWN
	elapsed = 0.0
	_split_start = 0.0
	splits.clear()
	time_left = course.dev_splits[0] * Tuning.time_margin
	_farthest = course.start_distance
	_stalled = 0.0
	_walls = 0
	_drift_time = 0.0
	_rescues = 0
	_count_time = 3.0 * COUNT_STEP
	_last_number = 4
	rivals.reset()
	position = rivals.player_position()
	if cruise:
		phase = Phase.RACING


## 달리던 중에 그만둘 때(다시 출발, 메뉴로) 어디까지 갔는지 남긴다.
func give_up(event: String) -> void:
	if phase == Phase.RACING:
		_log(event)


func can_drive() -> bool:
	return phase == Phase.RACING or (cruise and phase == Phase.FINISHED)


func gates() -> Array[float]:
	if cruise:
		return [course.finish]
	return course.checkpoints + ([course.finish] as Array[float])


func _physics_process(dt: float) -> void:
	match phase:
		Phase.COUNTDOWN:
			_count_time -= dt
			var number := maxi(ceili(_count_time / COUNT_STEP), 0)
			if number != _last_number:
				_last_number = number
				counted.emit(number)
			if _count_time <= 0.0:
				phase = Phase.RACING
				rivals.running = true
		Phase.RACING:
			elapsed += dt
			if timed:
				time_left -= dt
			position = rivals.player_position()
			if rivals.player.x >= gates()[splits.size()]:
				_pass_gate()
			elif timed and time_left <= 0.0:
				time_left = 0.0
				_end(Phase.TIME_UP)
			_drift_time += dt * float(car.is_drifting())
			_watch_progress(dt)


## 벽 사이에 끼이거나 거꾸로 달리면 길 가운데에 앞을 보게 놓는다. 시간은 계속 흐른다.
func _watch_progress(dt: float) -> void:
	if phase != Phase.RACING:
		return
	# 드라이브에서는 되돌아가거나 옆길로 새도 되므로, 정말 움직이지 못할 때만 돕는다.
	var moving := cruise and car.linear_velocity.length() > 1.5
	if moving or rivals.player.x > _farthest + RESCUE_METERS:
		_farthest = rivals.player.x
		_stalled = 0.0
	elif car.throttle > 0.3 or car.brake > 0.3:
		_stalled += dt
	if _stalled < RESCUE_SECONDS:
		return
	_stalled = 0.0
	_farthest = rivals.player.x
	_rescues += 1
	car.respawn(course.place(rivals.player.x, 0.0).translated(Vector3.UP * Vehicle.SPAWN_HEIGHT))
	rescued.emit()


## 거꾸로 달리고 있는지.
func is_wrong_way() -> bool:
	return phase == Phase.RACING and car.forward_speed > 3.0 \
		and absf(angle_difference(course.headings[course.index_at(rivals.player.x)], car.global_rotation.y)) > deg_to_rad(110.0)


func _pass_gate() -> void:
	splits.append(elapsed - _split_start)
	_split_start = elapsed
	if splits.size() >= gates().size():
		_end(Phase.FINISHED)
		return
	var bonus := course.dev_splits[splits.size()] * Tuning.time_margin
	time_left += bonus
	checkpoint_passed.emit(splits.size() - 1, bonus if timed else 0.0)


func _end(result: Phase) -> void:
	phase = result
	_log("finish" if result == Phase.FINISHED else "time_up")
	ended.emit(result == Phase.FINISHED)


func _log(event: String) -> void:
	if log_enabled:
		RunLog.write("%s_%s" % [course.id, event], elapsed, splits, {
			"mode": mode_name, "gearbox": "manual" if car.manual else "auto", "device": PlayerInput.device, "place": position,
			"meters": roundi(rivals.player.x - course.start_distance), "walls": _walls, "drift_seconds": "%.1f" % _drift_time,
			"rescues": _rescues, "fps": roundi(Engine.get_frames_per_second())})
