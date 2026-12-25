class_name ChaseCamera
extends Camera3D
## 차 뒤, 범퍼, 운전석 시점. 드리프트 때는 차체보다 진행 방향을 살짝 늦게 따라간다.

enum View { CHASE, BUMPER, COCKPIT }

const LOOK_SIDE := deg_to_rad(95.0)
const LOOK_UP := deg_to_rad(28.0)

var car: Vehicle
var eye := Vector3.ZERO
var view := View.CHASE:
	set(value):
		view = value
		if view == View.COCKPIT:  # 시야각이 천천히 바뀌며 실내가 늘어나 보이지 않게 한다
			fov = COCKPIT_FOV
var _yaw := 0.0
var _look := Vector2.ZERO
var _bump := 0.0

const COCKPIT_FOV := 60.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	far = 2600.0
	snap()


func snap() -> void:
	_yaw = car.global_rotation.y
	_look = Vector2.ZERO


func _process(dt: float) -> void:
	var xf := car.get_global_transform_interpolated()
	if view == View.COCKPIT:
		_sit(xf, dt)
		return
	var speed := car.linear_velocity.length()
	fov = lerpf(fov, lerpf(62.0, 78.0, clampf(speed / 46.0, 0.0, 1.0)), 1.0 - exp(-4.0 * dt))
	if view == View.BUMPER:
		global_transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.45, -1.9))
		return
	var nose := -xf.basis.z
	var look := nose
	if car.forward_speed > 4.0:
		look = nose.lerp(car.linear_velocity.normalized(), 0.6)
	_yaw = lerp_angle(_yaw, atan2(-look.x, -look.z), 1.0 - exp(-7.0 * dt))
	var turn := Basis(Vector3.UP, _yaw)
	var target := xf.origin + Vector3.UP * 0.9
	global_position = target + turn * Vector3(0, 1.5, 5.6)
	look_at(target + turn * Vector3(0, 0, -4.0))


## 운전석. 굽은 길 안쪽으로 시선이 살짝 가고, 거친 노면에서는 머리가 조금 흔들린다.
func _sit(xf: Transform3D, dt: float) -> void:
	var goal := Vector2(Input.get_axis("look_right", "look_left") * LOOK_SIDE, Input.get_axis("look_down", "look_up") * LOOK_UP)
	goal.x -= clampf(car.front_angle * 0.8, -0.2, 0.2)
	_look = _look.lerp(goal, 1.0 - exp(-5.0 * dt))
	var speed := car.linear_velocity.length()
	_bump = fmod(_bump + dt * speed * 1.3, TAU * 10.0)
	var shake := car.surface_average("rumble") * clampf(speed / 25.0, 0.0, 1.0) * 0.006
	var nod := Vector3(0, sin(_bump) + 0.6 * sin(_bump * 2.3), 0) * shake
	# 옆을 볼 때는 고개를 조금 내밀어 창밖이 넓게 보인다.
	var lean := Vector3(sin(-_look.x) * 0.06, 0, 0)
	global_transform = xf * Transform3D(Basis(Vector3.UP, _look.x) * Basis(Vector3.RIGHT, _look.y - 0.06), eye + nod + lean)
