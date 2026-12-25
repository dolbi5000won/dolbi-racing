class_name CarVisual
extends Node3D
## 플레이어 차. 주행 결과를 받아 바퀴와 차체 기울임을 보여 주기만 한다.

var car: Vehicle
var triangles := 0
var _body: Node3D
var _wheels: Array[Node3D] = []
var _spin := 0.0
var _last_speed := 0.0
var _lean := Vector2.ZERO


func _ready() -> void:
	var b := MeshBatch.new()
	var spec := Tuning.spec()
	CarModel.body(b, Color(str(spec["paint"])), Color(str(spec["accent"])), spec["style"])
	triangles = b.triangle_count()
	_body = b.commit(self, CarModel.material(), true)
	for i in 4:
		var w := MeshBatch.new()
		CarModel.wheel(w, Transform3D.IDENTITY)
		triangles += w.triangle_count()
		_wheels.append(w.commit(self, CarModel.material(), true))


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
