class_name LapTimer
extends Node
## 한 바퀴 기록과 최근 10회 편차(조작감 합격 기준 3%)를 잰다.

signal lap_finished(seconds: float)

const HISTORY := 10
const LOG_PATH := "user://laps.csv"

var course: Course
var car: Vehicle
var log_enabled := true
var index := 0
var laps: Array[float] = []
var best := INF
var running := false

var _standing_start := false
var _ticks := 0
var _next_gate := 1


func _physics_process(_dt: float) -> void:
	var previous := index
	index = course.nearest(car.global_position, index)
	if running:
		_ticks += 1
	var n := course.size()
	# 4등분한 관문을 순서대로 지나야 한 바퀴로 인정한다.
	if _next_gate < 4 and running and index >= n * _next_gate / 4 and index < n * (_next_gate + 1) / 4:
		_next_gate += 1
	var crossed := previous > n * 3 / 4 and index < n / 4
	if not running and car.forward_speed > 0.5 and index < n / 4:
		_start(true)
	elif crossed and _next_gate == 4:
		_finish()
		_start(false)


func current() -> float:
	return _ticks / float(Engine.physics_ticks_per_second)


## (최고 - 최저) / 평균. 기록이 2개 미만이면 0.
func spread() -> float:
	if laps.size() < 2:
		return 0.0
	var mean: float = laps.reduce(func(a: float, b: float) -> float: return a + b) / laps.size()
	return (laps.max() - laps.min()) / mean


func restart() -> void:
	if running:
		_log("restart", current())
	running = false
	_ticks = 0
	_next_gate = 1
	index = course.nearest(car.global_position)


func _start(standing: bool) -> void:
	running = true
	_standing_start = standing
	_ticks = 0
	_next_gate = 1


func _finish() -> void:
	var seconds := current()
	# 정지 출발한 바퀴는 가속하느라 느리므로 편차 계산에서 뺀다.
	if not _standing_start:
		laps.append(seconds)
		if laps.size() > HISTORY:
			laps.pop_front()
	best = minf(best, seconds)
	_log("standing_lap" if _standing_start else "lap", seconds)
	lap_finished.emit(seconds)


func _log(event: String, seconds: float) -> void:
	if not log_enabled:
		return
	var exists := FileAccess.file_exists(LOG_PATH)
	var file := FileAccess.open(LOG_PATH, FileAccess.READ_WRITE if exists else FileAccess.WRITE)
	if file == null:
		return
	if not exists:
		file.store_line("time,event,seconds")
	file.seek_end()
	file.store_line("%s,%s,%.3f" % [Time.get_datetime_string_from_system(), event, seconds])
