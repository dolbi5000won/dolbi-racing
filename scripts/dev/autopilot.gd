class_name Autopilot
extends Node
## 시험용 자동 운전. 중심선 앞쪽 점을 보고 달린다. 게임의 상대 차량이 아니다.

var course: Course
var car: Vehicle
var pace := 0.9
var race: Race

var _index := -1


func _init() -> void:
	process_physics_priority = -10


func _physics_process(_dt: float) -> void:
	if race and not race.can_drive():
		PlayerInput.coast_to_stop(car)
		return
	_index = course.nearest(car.global_position, _index)
	var speed := car.linear_velocity.length()
	var ahead := _index + roundi((6.0 + speed * 0.45) / course.spacing)
	var to := course.edge(ahead, 0.0) - car.global_position
	var facing := -car.global_basis.z
	if car.state != Vehicle.State.GRIP and speed > 5.0:
		facing = car.linear_velocity
	var angle := Vector2(facing.x, facing.z).angle_to(Vector2(to.x, to.z))
	car.steer_input = clampf(angle * 3.0, -1.0, 1.0)

	var limit := INF
	for j in range(0, 80):
		var i := course.wrap_index(_index + j)
		var grip := Tuning.grip(course.surfaces[i]) * Vehicle.GRAVITY
		var corner := sqrt(grip / maxf(absf(course.curvature[i]), 0.0001)) * pace
		limit = minf(limit, sqrt(corner * corner + 2.0 * 7.0 * j * course.spacing))
	car.throttle = 1.0 if speed < limit else 0.0
	car.brake = clampf((speed - limit) * 0.4, 0.0, 1.0)
	if car.manual:
		if car.revs() > 0.96:
			car.shift(1)
		elif car.gear > 0 and speed < Vehicle.GEARS[car.gear - 1] * Tuning.car["top_speed"] * 0.85:
			car.shift(-1)
