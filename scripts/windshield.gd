class_name Windshield
extends Node3D
## 운전석 앞유리의 와이퍼와 빗방울. 빗방울은 와이퍼가 지나간 자리에서 지워졌다가 다시 맺힌다.

const PARKED := deg_to_rad(3.0)
const RAISED := deg_to_rad(104.0)
const CYCLE := 1.7
const PIVOTS: Array[float] = [-0.50, 0.03]

var paint: Material
var style := "hatch"
var raining := false

var _arms: Array[Node3D] = []
var _glass: MeshInstance3D
var _drops: ShaderMaterial
var _clock := 0.0
var _reach := 0.0
var _wetness := 0.0


func _ready() -> void:
	var look: Dictionary = CarModel.STYLES[style]
	var low: Vector3 = look["base"][0]
	var high: Vector3 = look["roof"][0]
	var up := Vector3(0, high.y - low.y, high.z - low.z)
	var tall := up.length()
	up /= tall
	var plane := Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up))  # +Z가 차 안쪽
	transform = Transform3D(plane, Vector3(0, low.y, low.z) - plane.z * 0.02)
	_reach = minf(0.50, tall * 0.80)
	var b := MeshBatch.new()
	b.finish = CarModel.TRIM[1]
	var dark: Color = CarModel.TRIM[0]
	b.box(Transform3D(Basis.IDENTITY, Vector3(_reach * 0.42, 0, 0)), Vector3(_reach * 0.84, 0.012, 0.010), dark)
	b.box(Transform3D(Basis.IDENTITY, Vector3(_reach * 0.62, 0.010, 0.008)), Vector3(_reach * 0.76, 0.007, 0.010), dark)
	for x in PIVOTS:
		var arm := MeshInstance3D.new()
		arm.mesh = b.to_mesh(null)
		arm.material_override = paint
		arm.position = Vector3(x, 0.012, -0.012)
		arm.rotation.z = PARKED
		arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(arm)
		_arms.append(arm)
	if Daylight.is_wet():
		_make_glass(low.x, high.x, tall)


func _physics_process(dt: float) -> void:
	# 비가 그치면 와이퍼는 하던 한 번을 마저 닦고 눕는다.
	if raining or fmod(_clock, CYCLE) > dt * 1.5:
		_clock += dt
	var swing := 0.5 - 0.5 * cos(TAU * _clock / CYCLE)
	for arm in _arms:
		arm.rotation.z = lerpf(PARKED, RAISED, swing)
	if _glass:
		_wetness = move_toward(_wetness, float(raining), dt * 0.8)
		_drops.set_shader_parameter("clock", _clock)
		_drops.set_shader_parameter("wetness", _wetness)


func _make_glass(bottom: float, top: float, tall: float) -> void:
	_drops = ShaderMaterial.new()
	_drops.shader = Shader.new()
	_drops.shader.code = "shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float clock;
uniform float wetness;
uniform float cycle;
uniform float reach;
uniform vec2 pivots;
uniform vec2 swing;
global uniform vec3 mood;
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float wiped(vec2 p, float pivot) {  // 와이퍼가 지나간 뒤 흐른 시간. 닿지 않는 곳은 아주 큰 값
	vec2 d = p - vec2(pivot, 0.012);
	float t = (atan(d.y, d.x) - swing.x) / (swing.y - swing.x);
	if (length(d) > reach || t < 0.0 || t > 1.0) return 100.0;
	float at = acos(1.0 - 2.0 * t) / 6.28318;
	float now = fract(clock / cycle);
	return min(fract(now - at), fract(now - 1.0 + at)) * cycle;
}
vec2 drops(vec2 p, float size, float seed, float since) {  // (덮인 정도, 위아래 위치)
	vec2 cell = floor(p / size);
	float a = hash(cell + seed);
	float b = hash(cell + seed + 31.0);
	float life = mix(2.0, 5.0, b);
	float age = fract(TIME / life + a) * life;
	vec2 at = (p / size - cell - 0.5) - (vec2(b, hash(cell + seed + 77.0)) - 0.5) * 0.45;
	float r = mix(0.10, 0.27, a) * smoothstep(0.0, 0.12, age);
	float inside = smoothstep(r, r * 0.72, length(at * vec2(1.0, 0.86)));
	return vec2(inside * step(age, since) * step(0.5, b), at.y / max(r, 0.01));
}
void fragment() {
	float since = min(wiped(UV, pivots.x), wiped(UV, pivots.y));
	vec2 a = drops(UV, 0.034, 1.0, since);
	vec2 b = drops(UV + 0.013, 0.019, 9.0, since);
	vec2 c = a.x > b.x ? a : b;
	ALBEDO = mix(vec3(0.95, 0.98, 1.0), vec3(0.28, 0.33, 0.38), smoothstep(-0.7, 0.8, c.y)) * max(mood, vec3(0.30, 0.33, 0.40));
	ALPHA = c.x * wetness * 0.45;
	FOG = vec4(0.0);
}"
	_drops.set_shader_parameter("cycle", CYCLE)
	_drops.set_shader_parameter("reach", _reach)
	_drops.set_shader_parameter("pivots", Vector2(PIVOTS[0], PIVOTS[1]))
	_drops.set_shader_parameter("swing", Vector2(PARKED, RAISED))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var corners := [Vector2(-bottom, 0), Vector2(bottom, 0), Vector2(top, tall), Vector2(-top, tall)]
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	for k: int in [0, 1, 2, 0, 2, 3]:
		verts.append(Vector3(corners[k].x, corners[k].y, 0))
		uvs.append(corners[k])  # 유리 위의 실제 길이(m)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_glass = MeshInstance3D.new()
	_glass.mesh = mesh
	_glass.material_override = _drops
	_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glass)
