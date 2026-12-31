class_name Surround
extends Node3D
## 차체와 빗길에 비칠 둘레 풍경. 차 자리에서 앞뒤와 양옆 네 쪽을 작게 찍는다. 한 장면에 한 쪽씩만 새로 찍어 시간을 아낀다.
## 찍은 자리(전역 값 near_0~near_3)를 함께 넘겨, 셰이더가 그 뒤로 달려온 만큼 비친 자리를 옮긴다. 그래서 네 장면마다 찍어도 툭툭 끊기지 않는다.

const SIZE := 128
const REACH := 160.0
## 찍을 때 빼야 하는 내 차만의 층. 겉 차체는 1번 층 대신 여기에 든다.
const SELF := 1 << 13
const SIDES: Array[Vector3] = [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]

## 셰이더에 넣는 조각. surround(자리, 방향)은 그 자리에서 그쪽을 볼 때 비치는 빛깔을 준다.
const CODE := "global uniform vec3 near_0;
global uniform vec3 near_1;
global uniform vec3 near_2;
global uniform vec3 near_3;
global uniform float near_on;
uniform sampler2D side_0 : repeat_disable, filter_linear;
uniform sampler2D side_1 : repeat_disable, filter_linear;
uniform sampler2D side_2 : repeat_disable, filter_linear;
uniform sampler2D side_3 : repeat_disable, filter_linear;
vec2 side_uv(float x, float y, float depth) { return clamp(vec2(0.5 + 0.5 * x / depth, 0.5 - 0.5 * y / depth), vec2(0.01), vec2(0.99)); }
vec3 surround(vec3 at, vec3 way) {
	// 비치는 것은 12m 앞의 벽이나 발밑의 땅에 있다고 친다.
	vec3 hit = at + way * min(12.0, 1.0 / max(-way.y, 0.05));
	vec3 c;
	if (abs(way.z) > abs(way.x)) {
		if (way.z < 0.0) { vec3 d = hit - near_0; c = texture(side_0, side_uv(d.x, d.y, max(-d.z, 0.2))).rgb; }
		else { vec3 d = hit - near_1; c = texture(side_1, side_uv(-d.x, d.y, max(d.z, 0.2))).rgb; }
	} else {
		if (way.x < 0.0) { vec3 d = hit - near_2; c = texture(side_2, side_uv(-d.z, d.y, max(-d.x, 0.2))).rgb; }
		else { vec3 d = hit - near_3; c = texture(side_3, side_uv(d.z, d.y, max(d.x, 0.2))).rgb; }
	}
	float up = smoothstep(0.62, 0.92, way.y);  // 머리 위는 네 쪽 그림의 위 끝을 고르게 섞는다
	if (up > 0.0) {
		vec2 top = vec2(0.5, 0.03);
		c = mix(c, (texture(side_0, top).rgb + texture(side_1, top).rgb + texture(side_2, top).rgb + texture(side_3, top).rgb) * 0.25, up);
	}
	return c;
}
"

static var now: Surround

## 따라다닐 것.
var target: Node3D
## 비칠 일이 없으면 찍지 않는다.
var working := true

var _views: Array[SubViewport] = []
var _eyes: Array[Camera3D] = []
var _turn := 0


func _init() -> void:
	name = "Surround"
	process_priority = 95
	now = self
	RenderingServer.global_shader_parameter_set("near_on", 0.0)
	for side in SIDES:
		var view := SubViewport.new()
		view.size = Vector2i(SIZE, SIZE)
		view.msaa_3d = Viewport.MSAA_DISABLED
		view.positional_shadow_atlas_size = 0
		view.mesh_lod_threshold = 8.0
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var eye := Camera3D.new()
		eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		eye.fov = 90.0
		eye.near = 0.3
		eye.far = REACH
		eye.cull_mask = 1
		eye.basis = Basis.looking_at(side)
		view.add_child(eye)
		add_child(view)
		_views.append(view)
		_eyes.append(eye)


func _ready() -> void:
	for eye in _eyes:
		eye.make_current()


## 비칠 그림을 재질에 이어 준다.
static func feed(m: ShaderMaterial) -> void:
	if is_instance_valid(now):
		for i in SIDES.size():
			m.set_shader_parameter("side_%d" % i, now._views[i].get_texture())


func _process(_dt: float) -> void:
	if not is_instance_valid(target):
		return
	var on := working and FilmLook.roomy
	if not on:
		_turn = 0
		RenderingServer.global_shader_parameter_set("near_on", 0.0)
		return
	if _eyes[0].environment == null:
		var plain := FilmLook.plain(get_world_3d().environment)
		for eye in _eyes:
			eye.environment = plain
	var at := (target.get_global_transform_interpolated() if target.is_physics_interpolated_and_enabled() else target.global_transform).origin + Vector3.UP * 0.45
	# 처음에는 네 쪽을 한꺼번에 찍는다.
	for i: int in range(4) if _turn == 0 else [_turn % 4]:
		_eyes[i].global_position = at
		_views[i].render_target_update_mode = SubViewport.UPDATE_ONCE
		RenderingServer.global_shader_parameter_set("near_%d" % i, at)
	RenderingServer.global_shader_parameter_set("near_on", 1.0)
	_turn += 1


func _exit_tree() -> void:
	if now == self:
		now = null
	RenderingServer.global_shader_parameter_set("near_on", 0.0)
