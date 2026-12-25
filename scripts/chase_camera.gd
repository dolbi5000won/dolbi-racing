class_name ChaseCamera
extends Camera3D
## 차 뒤 시점과 범퍼 시점. 드리프트 때는 차체보다 진행 방향을 살짝 늦게 따라간다.

var car: Vehicle
var bumper := false
var _yaw := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	far = 1500.0
	snap()


func snap() -> void:
	_yaw = car.global_rotation.y


func _process(dt: float) -> void:
	var xf := car.get_global_transform_interpolated()
	var speed := car.linear_velocity.length()
	fov = lerpf(fov, lerpf(62.0, 78.0, clampf(speed / 46.0, 0.0, 1.0)), 1.0 - exp(-4.0 * dt))
	if bumper:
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
