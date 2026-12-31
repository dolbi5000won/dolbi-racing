class_name MotionBlur
extends MeshInstance3D
## 카메라가 움직인 만큼 화면을 번지게 한다. 화소마다 깊이로 자리를 되짚어, 가까운 길가는 길게, 먼 산은 거의 그대로 둔다.
## 내 차(운전석에서는 실내)와 가까운 상대 차는 카메라와 함께 달리므로 또렷하게 남긴다.
## 비치는 것(비, 먼지, 간판 빛무리)보다 먼저 그려, 그것들은 번진 그림 위에 제대로 얹힌다.

## 셔터가 열린 시간(초). 프레임이 바뀌어도 번지는 길이는 같다.
const SHUTTER := 1.0 / 110.0
const LAYER := 1 << 12
## 한 장 사이에 이보다 멀리 옮겨 갔으면 달린 것이 아니라 자리를 옮긴 것이다.
const JUMP := 6.0
const RIVALS := 3

var car: Vehicle
var rivals: Rivals
var paint := ShaderMaterial.new()

var _last := Transform3D.IDENTITY
var _fresh := true

static var _shader: Shader


func _init() -> void:
	name = "MotionBlur"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 90  # 카메라가 움직인 다음
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	mesh = quad
	layers = LAYER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
	paint.shader = _code()
	paint.render_priority = Material.RENDER_PRIORITY_MIN
	material_override = paint


## 번짐을 뺄 때(자리를 옮겼을 때) 부른다.
func forget() -> void:
	_fresh = true


func _process(dt: float) -> void:
	var camera: Camera3D = get_parent()
	var now := camera.global_transform
	visible = FilmLook.roomy and not _fresh and dt > 0.0 and now.origin.distance_to(_last.origin) < JUMP
	if visible:
		paint.set_shader_parameter("back", Projection(_last.affine_inverse() * now))
		paint.set_shader_parameter("share", clampf(SHUTTER / dt, 0.0, 2.0))
		paint.set_shader_parameter("to_car", Projection(car.get_global_transform_interpolated().affine_inverse() * now))
		paint.set_shader_parameter("hold", _car_on_screen(camera))
		var others: Array[Projection] = []
		if rivals:
			var near := rivals.list.map(func(r: Rivals.Rival) -> Node3D: return r.node).filter(func(n: Node3D) -> bool:
				return n.global_position.distance_squared_to(now.origin) < 900.0)
			for n: Node3D in near.slice(0, RIVALS):
				others.append(Projection(n.get_global_transform_interpolated().affine_inverse() * now))
		paint.set_shader_parameter("others", others.size())
		while others.size() < RIVALS:
			others.append(Projection.IDENTITY)
		paint.set_shader_parameter("to_other", others)
	_last = now
	_fresh = false


## 내 차가 들어가는 화면 네모. 이 바깥에서는 번진 자취가 차에 닿는지 살피지 않는다.
func _car_on_screen(camera: Camera3D) -> Vector4:
	var screen := camera.get_viewport().get_visible_rect().size
	var at := car.get_global_transform_interpolated()
	var low := Vector2.INF
	var high := -Vector2.INF
	for i in 8:
		var corner := at * Vector3(1.15 if i & 1 else -1.15, 1.6 if i & 2 else -0.5, 2.35 if i & 4 else -2.35)
		if camera.is_position_behind(corner):  # 운전석이나 범퍼에 앉아 있다
			return Vector4(-1, -1, 2, 2)
		var p := camera.unproject_position(corner) / screen
		low = low.min(p)
		high = high.max(p)
	return Vector4(low.x - 0.04, low.y - 0.06, high.x + 0.04, high.y + 0.06)


static func _code() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = "shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform mat4 back;
uniform mat4 to_car;
uniform mat4 to_other[3];
uniform int others = 0;
uniform float share = 0.0;
uniform vec4 hold;  // 내 차가 차지하는 화면 자리(왼쪽 위, 오른쪽 아래)
const int TAPS = 6;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
vec3 spot(vec2 uv, mat4 inv) {
	vec4 v = inv * vec4(vec3(uv, texture(depth, uv).r) * 2.0 - 1.0, 1.0);
	return v.xyz / v.w;
}
bool mine(vec3 v) {
	vec3 p = (to_car * vec4(v, 1.0)).xyz;
	return abs(p.x) < 1.15 && abs(p.z) < 2.35 && p.y > -0.47 && p.y < 1.6;
}
void fragment() {
	vec3 here = spot(SCREEN_UV, INV_PROJECTION_MATRIX);
	if (mine(here)) discard;
	for (int i = 0; i < others; i++) {
		vec3 p = (to_other[i] * vec4(here, 1.0)).xyz;
		if (abs(p.x) < 1.15 && abs(p.z) < 2.35 && p.y > 0.04 && p.y < 1.9) discard;
	}
	vec4 was = PROJECTION_MATRIX * vec4((back * vec4(here, 1.0)).xyz, 1.0);
	if (was.w < 0.05) discard;
	vec2 trail = (SCREEN_UV - (was.xy / was.w * 0.5 + 0.5)) * share;
	float far = length(trail * VIEWPORT_SIZE);
	if (far < 1.0) discard;
	trail *= min(1.0, 0.07 * VIEWPORT_SIZE.x / far);  // 아무리 빨라도 화면의 7%까지만
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
	bool beside = all(greaterThan(SCREEN_UV, hold.xy)) && all(lessThan(SCREEN_UV, hold.zw));
	vec3 sum = texture(screen, SCREEN_UV).rgb;
	float total = 1.0;
	for (int i = 0; i < TAPS; i++) {
		vec2 at = SCREEN_UV + trail * ((float(i) + 0.5 + jitter * 0.9) / float(TAPS) - 0.5);
		if (at.x < 0.0 || at.x > 1.0 || at.y < 0.0 || at.y > 1.0) continue;
		if (beside && mine(spot(at, INV_PROJECTION_MATRIX))) continue;  // 차의 빛깔이 길로 묻어 나오지 않게 한다
		sum += texture(screen, at).rgb;
		total += 1.0;
	}
	ALBEDO = sum / total;
}"
	return _shader
