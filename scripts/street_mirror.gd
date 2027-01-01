class_name StreetMirror
extends SubViewport
## 젖은 길에 비칠 거리를 작게 찍는 거울. 카메라 앞의 길바닥을 평면으로 보고(StreetKit.floor_at), 카메라를 그 밑으로 뒤집어 놓고 찍는다.
## 찍힌 그림은 위아래만 뒤집으면 길바닥에 비친 자리와 맞는다(StreetArt.ground). 카메라 둘레의 가로등 빛도 여기서 옮긴다.

## 거울에 비치는 것과, 카메라를 따라다니는 가로등 빛을 받는 것의 층. 차(CarModel, CarVisual)는 언제나 둘 다에 든다.
const SEEN := 1 << 10
const LAMPLIT := 1 << 11

const TALL := 360

## 위아래로 길게 번진 그림. 젖은 알갱이 위에 비친 모습이다.
var smeared: Texture2D
## 이 거울을 함께 쓰는 물. 길바닥 평면을 알려 준다.
var waters: Array[ShaderMaterial] = []
## 카메라 둘레에 가게가 얼마나 있는지. 셰이더 전역 값 street로 옮겨 차체에 비칠 것을 고른다.
var busy := 1.0

var _home: Node3D
var _street: StreetKit
var _eye := Camera3D.new()
var _glows: Array[OmniLight3D] = []


## 번진 그림을 만드는 화면이 거울을 품는다. 안쪽 화면을 먼저 그리므로 한 장 안에서 거울, 번진 그림, 길 차례로 그려진다.
static func create(parent: Node3D, street: StreetKit) -> StreetMirror:
	var smear := SubViewport.new()
	smear.size = Vector2i(320, 128)
	smear.disable_3d = true
	smear.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var mirror := StreetMirror.new()
	mirror._home = parent
	mirror._street = street
	mirror.smeared = smear.get_texture()
	smear.add_child(mirror)
	var sheet := ColorRect.new()
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.material = StreetArt.smear(mirror.get_texture())
	smear.add_child(sheet)
	parent.add_child(smear)
	return mirror


func _init() -> void:
	name = "StreetMirror"
	size = Vector2i(640, TALL)
	msaa_3d = Viewport.MSAA_DISABLED
	positional_shadow_atlas_size = 0
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	process_priority = 100  # 카메라가 움직인 다음에 따라간다


func _ready() -> void:
	_eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_eye.cull_mask = SEEN
	_eye.near = 0.2
	_eye.far = _street.horizon
	_eye.environment = FilmLook.plain(_home.get_world_3d().environment)
	add_child(_eye)
	_eye.make_current()
	for n in 7:  # StreetKit.lights_near가 주는 만큼
		var glow := OmniLight3D.new()
		glow.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		glow.light_specular = 1.2
		glow.omni_range = 17.0
		glow.omni_attenuation = 1.2
		glow.light_cull_mask = LAMPLIT
		_home.add_child(glow)
		_glows.append(glow)


## floor에 비친 카메라의 자리. 오른쪽과 앞은 그대로 비추고 위만 거꾸로 두면 좌우가 뒤집히지 않은 카메라가 된다.
static func flipped(at: Transform3D, floor: Plane) -> Transform3D:
	var flip := func(v: Vector3) -> Vector3: return v - floor.normal * (2.0 * v.dot(floor.normal))
	return Transform3D(Basis(flip.call(at.basis.x), -flip.call(at.basis.y), flip.call(at.basis.z)), at.origin - floor.normal * (2.0 * floor.distance_to(at.origin)))


func _process(_dt: float) -> void:
	var view := _home.get_viewport()
	var eye := view.get_camera_3d()
	if eye == null:
		return
	var shape := view.get_visible_rect().size
	var wide := maxi(roundi(TALL * shape.x / maxf(shape.y, 1.0)), 2)
	if size.x != wide:
		size = Vector2i(wide, TALL)
	var at := eye.global_transform
	var floor := _street.floor_at(at)
	_eye.global_transform = flipped(at, floor)
	for m in waters:
		m.set_shader_parameter("floor_plane", Vector4(floor.normal.x, floor.normal.y, floor.normal.z, floor.d))
	_eye.keep_aspect = eye.keep_aspect
	_eye.fov = eye.fov
	busy = _street.busy_at(at.origin)
	RenderingServer.global_shader_parameter_set("street", lerpf(0.6, 1.0, busy))
	var lights := _street.lights_near(at.origin - at.basis.z * 7.0)
	for n in _glows.size():
		_glows[n].global_position = lights[n][0]
		_glows[n].light_color = lights[n][1]
		_glows[n].light_energy = lights[n][2]
