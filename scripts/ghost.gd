class_name Ghost
extends Node3D
## 내 최고 기록의 고스트. 달리는 동안 0.1초마다 위치와 방향을 적고, 저장된 기록이 있으면 함께 달린다.

const STEP := 0.1

var race: Race
var car: Vehicle
var recorded: Array = []
var _playing: Array = []
var _model: Node3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	play(SaveData.load_ghost(SaveData.record_id(race.course.id)))


## 기록 하나를 고스트로 세운다. 비어 있으면 고스트가 없다.
func play(data: Dictionary) -> void:
	if _model:
		_model.free()
		_model = null
	_playing = data.get("frames", [])
	if _playing.size() < 2:
		_playing = []
		return
	var spec: Dictionary = Tuning.cars.get(data.get("car", ""), Tuning.spec())
	var paint := MeshBatch.paint(true)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color(0.75, 0.92, 1.0, 0.38)
	paint.cull_mode = BaseMaterial3D.CULL_BACK
	paint.disable_fog = true
	_model = CarModel.build_static(Color(str(spec["paint"])).lightened(0.4), Color.WHITE, spec["style"], paint)
	add_child(_model)


func _physics_process(_dt: float) -> void:
	if race.phase == Race.Phase.COUNTDOWN:
		recorded = []
	elif race.phase == Race.Phase.RACING and race.elapsed >= recorded.size() * STEP:
		var p := car.global_position
		recorded.append([snappedf(p.x, 0.01), snappedf(p.y - Vehicle.SPAWN_HEIGHT, 0.01), snappedf(p.z, 0.01), snappedf(car.global_rotation.y, 0.001)])


func _process(_dt: float) -> void:
	if _model == null:
		return
	var t := race.elapsed / STEP
	_model.visible = t < _playing.size() - 1
	if _model.visible:
		_model.transform = pose(t)


func pose(t: float) -> Transform3D:
	var a: Array = _playing[clampi(int(t), 0, _playing.size() - 1)]
	var b: Array = _playing[clampi(int(t) + 1, 0, _playing.size() - 1)]
	var part := t - int(t)
	return Transform3D(Basis(Vector3.UP, lerp_angle(a[3], b[3], part)), Vector3(a[0], a[1], a[2]).lerp(Vector3(b[0], b[1], b[2]), part))
