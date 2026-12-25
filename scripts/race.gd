class_name Race
extends Node
## 한 코스의 진행: 출발 신호, 제한 시간, 체크포인트, 순위, 완주와 시간 초과.

signal counted(number: int)
signal checkpoint_passed(index: int, bonus: float)
signal ended(finished: bool)

enum Phase { COUNTDOWN, RACING, FINISHED, TIME_UP }

const TIME_MARGIN := 1.25
const COUNT_STEP := 0.7

var course: Course
var car: Vehicle
var rivals: Rivals
var log_enabled := true
## 타임어택과 연습은 제한 시간이 없다.
var timed := true

var phase := Phase.COUNTDOWN
var time_left := 0.0
var elapsed := 0.0
var splits: Array[float] = []
var position := Rivals.COUNT + 1

var _count_time := 0.0
var _last_number := 0
var _split_start := 0.0


func _ready() -> void:
	start()


func start() -> void:
	if phase == Phase.RACING:
		_log("restart")
	phase = Phase.COUNTDOWN
	elapsed = 0.0
	_split_start = 0.0
	splits.clear()
	time_left = course.dev_splits[0] * TIME_MARGIN
	_count_time = 3.0 * COUNT_STEP
	_last_number = 4
	rivals.reset()
	position = rivals.player_position()


func can_drive() -> bool:
	return phase == Phase.RACING


func gates() -> Array[float]:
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


func _pass_gate() -> void:
	splits.append(elapsed - _split_start)
	_split_start = elapsed
	if splits.size() > course.checkpoints.size():
		_end(Phase.FINISHED)
		return
	var bonus := course.dev_splits[splits.size()] * TIME_MARGIN
	time_left += bonus
	checkpoint_passed.emit(splits.size() - 1, bonus if timed else 0.0)


func _end(result: Phase) -> void:
	phase = result
	_log("finish" if result == Phase.FINISHED else "time_up")
	ended.emit(result == Phase.FINISHED)


func _log(event: String) -> void:
	if log_enabled:
		RunLog.write("%s_%s" % [course.id, event], elapsed, splits)
