class_name Weather
extends Node3D
## 플레이어 둘레의 날씨: 빗줄기와 빗소리, 밤과 노을 진 설원의 전조등. 터널 안에서는 비가 그친다.

const BOX := Vector3(30, 16, 30)
const DROPS := 1500
const FALL := Vector3(1.6, -19.0, 0.8)
const LOUD := -15.0

var car: Vehicle
var course: Course
var visual: CarVisual
## 비를 피하는 구간 [시작, 끝]의 목록.
var roofs: Array = []

var _rain: MultiMeshInstance3D
var _paint: ShaderMaterial
var _sound: AudioStreamPlayer
var _fallen := Vector3.ZERO
var _last_eye := Vector3.INF
var _index := -1


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if Daylight.is_dark() or Daylight.snowy:
		_headlights()
	if Daylight.is_wet():
		_make_rain()
		_sound = AudioStreamPlayer.new()
		_sound.stream = _rain_noise()
		_sound.volume_db = LOUD
		add_child(_sound)
		_sound.play()
	set_process(Daylight.is_wet())


func _headlights() -> void:
	var beam := SpotLight3D.new()
	# 실제 등보다 높이 달아야 먼 노면까지 밝다. 차 앞에 있어 차체는 비추지 않는다.
	beam.position = Vector3(0, 1.5, -2.3)
	beam.rotation_degrees.x = -5.0
	beam.light_color = Color("fff3dc")
	beam.light_energy = 11.0 if Daylight.is_wet() else 6.0  # 젖은 길은 빛을 덜 돌려준다
	if Daylight.snowy:  # 눈은 빛을 많이 돌려준다. 노을이 남은 때에는 길 앞만 은은하게 밝힌다
		beam.light_energy = 2.3 if Daylight.is_dark() else 1.5
	beam.light_specular = 0.6
	beam.spot_range = 95.0
	beam.spot_angle = 36.0
	beam.spot_angle_attenuation = 0.7
	beam.spot_attenuation = 0.9
	car.add_child(beam)
	if Daylight.snowy:
		var mist := SnowArt.beam()
		(mist.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("power", 1.0 if Daylight.is_dark() else 0.22)
		car.add_child(mist)


## 지붕 밑인지.
func covered() -> bool:
	if course == null:
		return false
	_index = course.nearest(car.global_position, _index)
	var s := _index * course.spacing
	return roofs.any(func(r: Array) -> bool: return s > r[0] and s < r[1])


func _process(dt: float) -> void:
	var dry := covered()
	var inside := visual.inside
	_rain.visible = not dry
	visual.raining = not dry
	var goal := db_to_linear(LOUD - (4.0 if inside else 0.0)) * (0.12 if dry else 1.0)
	_sound.volume_linear = move_toward(_sound.volume_linear, goal, dt * 0.5)
	_sound.pitch_scale = 0.72 if inside else 1.0
	var eye := get_viewport().get_camera_3d().global_position
	var speed := (eye - _last_eye) / maxf(dt, 0.001) if _last_eye != Vector3.INF else Vector3.ZERO
	_last_eye = eye
	_fallen = (_fallen + FALL * dt).posmodv(BOX)
	_paint.set_shader_parameter("eye", eye)
	_paint.set_shader_parameter("fallen", _fallen)
	_paint.set_shader_parameter("drift", FALL - speed.limit_length(60.0) * 0.7)
	_paint.set_shader_parameter("shelter", car.get_global_transform_interpolated().origin)


## 빗줄기는 카메라를 둘러싼 상자 안에서 되풀이된다. 자리는 모두 셰이더가 계산해 입자를 따로 움직이지 않는다.
func _make_rain() -> void:
	_paint = ShaderMaterial.new()
	_paint.shader = Shader.new()
	_paint.shader.code = "shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
uniform vec3 eye;
uniform vec3 fallen;
uniform vec3 drift = vec3(0.0, -1.0, 0.0);
uniform vec3 shelter;
uniform vec3 box;
global uniform vec3 mood;
global uniform float street;
varying float fade;
void vertex() {
	vec3 p = mod(INSTANCE_CUSTOM.xyz * box + fallen - eye, box) - box * 0.5 + eye;
	vec3 way = normalize(drift);
	vec3 to = p - eye;
	float far = length(to);
	vec3 side = normalize(cross(way, to) + vec3(0.0001));
	float tall = clamp(length(drift) * 0.024, 0.35, 1.1);
	float open = step(2.5, length(p.xz - shelter.xz)) * step(1.2, far);
	VERTEX = p + (way * (UV.y - 0.5) * tall + side * (UV.x - 0.5) * (0.010 + far * 0.0011)) * open;
	fade = (1.0 - smoothstep(8.0, 15.0, far)) * open;
}
void fragment() {
	ALBEDO = mix(vec3(0.86, 0.92, 0.98) * max(mood * 1.15, vec3(0.32, 0.35, 0.42)), vec3(0.92, 0.80, 0.78), street);  // 밤거리에서는 가게 불빛을 받는다
	ALPHA = fade * mix(0.34, 0.42, street) * sin(UV.x * 3.1416) * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.6, UV.y);
	FOG = vec4(0.0);
}"
	_paint.set_shader_parameter("box", BOX)
	var quad := QuadMesh.new()
	quad.material = _paint
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = quad
	many.instance_count = DROPS
	var luck := RandomNumberGenerator.new()
	luck.seed = 3
	for i in DROPS:
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_custom_data(i, Color(luck.randf(), luck.randf(), luck.randf()))
	_rain = MultiMeshInstance3D.new()
	_rain.multimesh = many
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 1000, 10000))
	add_child(_rain)


## 쏴 하는 빗소리에 굵은 빗방울 소리를 섞는다.
func _rain_noise() -> AudioStreamWAV:
	var luck := RandomNumberGenerator.new()
	luck.seed = 11
	var n := CarAudio.RATE * 3
	var samples := PackedFloat32Array()
	samples.resize(n)
	var low := 0.0
	var tap := 0.0
	var tone := 0.0
	for i in n:
		var hiss := luck.randf_range(-1, 1)
		low = lerpf(hiss, low, 0.55)
		if luck.randf() < 0.0022:
			tap = luck.randf_range(0.3, 1.0)
			tone = luck.randf_range(0.25, 0.7)
		tap *= 0.985
		samples[i] = low * 0.42 + sin(i * tone) * tap * 0.22
	var fade := 2000
	for i in fade:
		samples[i] = lerpf(samples[n - fade + i], samples[i], float(i) / fade)
	samples.resize(n - fade)
	return CarAudio.wave(samples, true)
