class_name LakeMirror
extends SubViewport
## 언 호수에 비칠 풍경. 카메라를 얼음 밑으로 뒤집어 놓고 작게 한 번 더 찍는다. 호수가 가까울 때만 찍는다.

const TALL := 400
## 호수에서 이만큼 떨어지면 쉰다(m).
const NEAR := 230.0

var _home: Node3D
var _level := 0.0
var _middle := Vector2.ZERO
var _reach := 0.0
var _eye := Camera3D.new()


## at은 호수 가운데, reach는 가운데에서 물가까지의 거리.
static func create(parent: Node3D, at: Vector3, reach: float) -> LakeMirror:
	var mirror := LakeMirror.new()
	mirror._home = parent
	mirror._level = at.y
	mirror._middle = Vector2(at.x, at.z)
	mirror._reach = reach
	parent.add_child(mirror)
	return mirror


func _init() -> void:
	name = "LakeMirror"
	size = Vector2i(710, TALL)
	msaa_3d = Viewport.MSAA_DISABLED
	positional_shadow_atlas_size = 0
	mesh_lod_threshold = 4.0
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	process_priority = 100  # 카메라가 움직인 다음에 따라간다


func _ready() -> void:
	_eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_eye.cull_mask = 1 | StreetMirror.SEEN
	_eye.near = 0.2
	_eye.far = 1800.0
	_eye.environment = FilmLook.plain(_home.get_world_3d().environment)
	add_child(_eye)
	_eye.make_current()
	SnowArt.ice().set_shader_parameter("mirror", get_texture())


func _process(_dt: float) -> void:
	var view := _home.get_viewport()
	var eye := view.get_camera_3d()
	var on: bool = eye != null and SaveData.settings["rich"] and Vector2(eye.global_position.x, eye.global_position.z).distance_to(_middle) < _reach + NEAR
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	SnowArt.ice().set_shader_parameter("mirror_on", float(on))
	if not on:
		return
	var shape := view.get_visible_rect().size
	var wide := maxi(roundi(TALL * shape.x / maxf(shape.y, 1.0)), 2)
	if size.x != wide:
		size = Vector2i(wide, TALL)
	_eye.global_transform = StreetMirror.flipped(eye.global_transform, Plane(Vector3.UP, _level))
	_eye.keep_aspect = eye.keep_aspect
	_eye.fov = eye.fov


func _exit_tree() -> void:
	SnowArt.ice().set_shader_parameter("mirror_on", 0.0)
