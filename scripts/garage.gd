class_name Garage
extends Node3D
## 메뉴 뒤 배경. 해안길에 세워 둔 차를 카메라가 천천히 돈다.

const SPOT := 150.0

var _car: Node3D
var _camera := Camera3D.new()
var _angle := 0.7


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var course := Course.load_file(Session.COURSES[0]["path"])
	var around := Surround.new()
	around.target = self
	add_child(around)
	Daylight.build(self, course.scenery)
	WorldBuilder.course(self, course)
	CourseScenery.create(self, course, randi())
	transform = course.place(SPOT, 0.0).affine_inverse()
	add_child(_camera)
	_camera.far = 2600.0
	_camera.fov = 48.0
	_camera.make_current()
	show_car(SaveData.settings["car"])


func show_car(id: String) -> void:
	if _car:
		_car.free()
	var spec: Dictionary = Tuning.cars.get(id, Tuning.spec())
	_car = CarModel.build_static(Color(str(spec["paint"])), Color(str(spec["accent"])), spec["style"])
	for part: VisualInstance3D in _car.find_children("*", "VisualInstance3D", true, false):
		part.layers = Surround.SELF
	add_child(_car)
	_car.global_transform = Transform3D(Basis(Vector3.UP, 0.5), Vector3.ZERO)


func _process(dt: float) -> void:
	_angle += dt * 0.12
	var away := Vector3(sin(_angle) * 6.6, 1.9, -cos(_angle) * 6.6)
	_camera.look_at_from_position(away, Vector3(0, 0.55, 0))
	# 차가 메뉴 글자를 피해 화면 오른쪽에 오게 한다.
	_camera.h_offset = -1.9
