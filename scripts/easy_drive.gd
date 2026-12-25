class_name EasyDrive
extends Node
## 드라이브 모드의 편한 운전. 운전자의 입력을 부드럽게 다듬고, 굽은 길 앞에서 속도를 줄여 준다.
## 밟고 꺾는 일은 운전자가 하고, 여기서는 지나친 만큼만 덜어 낸다.

const TOP_SPEED := 80.0 / 3.6
const CORNER_PULL := 4.5  # 굽은 길에서 몸이 쏠리는 정도의 한계(m/s²)
const LOOSE_PULL := 5.5  # 미끄러운 노면에서는 접지력에 이만큼 곱한 값이 한계다
const STEER_PULL := 10.0
const SLOWING := 2.5
const THROTTLE := 0.45
const BRAKE := 0.5
const HELP_BRAKE := 0.4
const HELP_FROM := 6.0
const LOOK_AHEAD := 0.9
const WHEEL_SPEED := 2.6
const PEDAL_SPEED := 1.5

var course: Course
var car: Vehicle
var _limits := PackedFloat32Array()
var _index := -1
var _steer := 0.0
var _throttle := 0.0


func _init() -> void:
	process_physics_priority = -5  # 입력(-10) 다음, 차(0) 앞


func _ready() -> void:
	car.relaxed = true
	_limits.resize(course.size())
	for i in course.size():
		var pull := minf(CORNER_PULL, LOOSE_PULL * float(Tuning.surfaces[course.surfaces[i]]["grip"]))
		_limits[i] = minf(TOP_SPEED, sqrt(pull / maxf(absf(course.curvature[i]), 0.0001)))
	# 어느 방향으로 달려도 코너 앞에서 미리 줄어들게 한다.
	for i in range(course.size() - 2, -1, -1):
		_limits[i] = minf(_limits[i], sqrt(_limits[i + 1] ** 2 + 2.0 * SLOWING * course.spacing))
	for i in range(1, course.size()):
		_limits[i] = minf(_limits[i], sqrt(_limits[i - 1] ** 2 + 2.0 * SLOWING * course.spacing))


func _physics_process(dt: float) -> void:
	_index = course.nearest(car.global_position, _index)
	var speed := car.forward_speed
	var limit := _limits[_index]
	_throttle = move_toward(_throttle, car.throttle * THROTTLE, PEDAL_SPEED * dt)
	car.throttle = _throttle * clampf((limit - speed) * 0.5, 0.0, 1.0)
	car.brake *= BRAKE
	if speed > limit + 0.6:
		car.brake = maxf(car.brake, clampf((speed - limit) * 0.12, 0.0, HELP_BRAKE))
	_steer = move_toward(_steer, clampf(car.steer_input, -1.0, 1.0), WHEEL_SPEED * dt)
	car.steer_input = clampf(_steer + lane_help(), -1.0, 1.0) * steer_share(speed)


## 곧 길 밖으로 나갈 것 같으면 길 쪽으로 살짝 꺾어 준다. +가 오른쪽.
## 천천히 갈 때와 길을 가로지르거나 되돌아갈 때는 끼어들지 않는다.
func lane_help() -> float:
	if car.forward_speed < HELP_FROM or (-car.global_basis.z).dot(Course.direction(course.headings[_index])) < 0.5:
		return 0.0
	var soon := car.global_position + car.linear_velocity * LOOK_AHEAD
	var side := course.locate(soon, course.nearest(soon, _index)).y
	return signf(side) * clampf((absf(side) - course.half_width + 1.0) * 0.6, 0.0, 1.5)


## 핸들을 끝까지 꺾어도 쏠림이 한계를 넘지 않게 하는 비율.
func steer_share(speed: float) -> float:
	var wanted := atan(2.0 * Vehicle.HALF_BASE * STEER_PULL / maxf(speed * speed, 1.0))
	return minf(wanted / car.steer_limit(absf(speed)), 1.0)
