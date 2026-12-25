class_name CarVisual
extends Node3D
## 플레이어 차. 주행 결과를 받아 바퀴와 차체 기울임을 보여 주기만 한다.

var car: Vehicle
var triangles := 0
var _body: MeshInstance3D
var _wheels: Array[Node3D] = []
var _spin := 0.0
var _last_speed := 0.0
var _lean := Vector2.ZERO
var _paint: ShaderMaterial
var _interior: CarInterior

## 차 위로 비가 떨어지는지. 와이퍼가 움직인다.
var raining := false:
	set(value):
		raining = value
		if _interior:
			_interior.glass.raining = value

## 운전석에 앉았는지. 겉 차체는 그림자만 남기고 실내를 보여 준다.
var inside := false:
	set(value):
		inside = value
		if inside and _interior == null:
			_interior = CarInterior.new()
			_interior.car = car
			_interior.style = Tuning.spec()["style"]
			_interior.paint = _paint
			_interior.glass.raining = raining
			add_child(_interior)
		if _interior:
			_interior.visible = inside
		_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if inside else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _ready() -> void:
	var spec := Tuning.spec()
	_paint = CarModel.paint_job(Color(str(spec["paint"])), Color(str(spec["accent"])))
	_body = _part(CarModel.body_mesh(spec["style"]), _paint)
	for x: float in [-1.0, 1.0, -1.0, 1.0]:
		_wheels.append(_part(CarModel.wheel_mesh(x), _paint))


func _part(mesh: ArrayMesh, paint: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	add_child(node)
	triangles += mesh.surface_get_array_len(0) / 3
	return node


func _physics_process(dt: float) -> void:
	_spin = wrapf(_spin - car.forward_speed / Vehicle.WHEEL_RADIUS * dt, -PI, PI)
	for i in _wheels.size():
		var w := car.wheels[i]
		var yaw := -car.front_angle if w.is_front else 0.0
		_wheels[i].position = w.hardpoint + Vector3.DOWN * w.length
		_wheels[i].basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _spin)
	# 물리 차체는 거의 기울지 않으므로 눈에 보이는 차체만 과장해 기울인다.
	var push := clampf((car.forward_speed - _last_speed) / dt, -14.0, 14.0)
	_last_speed = car.forward_speed
	var side := clampf(car.angular_velocity.y * car.forward_speed, -16.0, 16.0)
	_lean = _lean.lerp(Vector2(push * 0.0035, side * 0.0045), 1.0 - exp(-7.0 * dt))
	_body.rotation = Vector3(_lean.x, 0, -_lean.y)
