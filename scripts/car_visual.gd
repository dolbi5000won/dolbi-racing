class_name CarVisual
extends Node3D
## 회색 상자 차. 주행 결과를 받아 보여 주기만 한다.

var car: Vehicle
var _wheels: Array[Node3D] = []
var _spin := 0.0


func _ready() -> void:
	_box(Vector3(1.7, 0.5, 3.9), Vector3(0, 0.2, 0), Color("9aa0a8"))
	_box(Vector3(1.4, 0.45, 1.8), Vector3(0, 0.65, 0.3), Color("6b7078"))
	# 앞뒤를 구별할 수 있게 뒤쪽에만 빨간 표시를 둔다.
	_box(Vector3(1.5, 0.12, 0.05), Vector3(0, 0.3, 1.96), Color("c8362c"))
	for w in car.wheels:
		var pivot := Node3D.new()
		var mesh := MeshInstance3D.new()
		var tire := CylinderMesh.new()
		tire.top_radius = Vehicle.WHEEL_RADIUS
		tire.bottom_radius = Vehicle.WHEEL_RADIUS
		tire.height = 0.24
		tire.radial_segments = 10
		tire.material = _paint(Color("202226"))
		mesh.mesh = tire
		mesh.rotation.z = PI / 2.0
		pivot.add_child(mesh)
		add_child(pivot)
		_wheels.append(pivot)


func _physics_process(dt: float) -> void:
	_spin = wrapf(_spin - car.forward_speed / Vehicle.WHEEL_RADIUS * dt, -PI, PI)
	for i in _wheels.size():
		var w := car.wheels[i]
		var yaw := -car.front_angle if w.is_front else 0.0
		_wheels[i].position = w.hardpoint + Vector3.DOWN * w.length
		_wheels[i].basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _spin)


func _box(size: Vector3, at: Vector3, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	box.material = _paint(color)
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.position = at
	add_child(mesh)


func _paint(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m
