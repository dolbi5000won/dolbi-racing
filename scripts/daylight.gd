class_name Daylight
extends RefCounted
## 하늘과 빛. 코스마다 낮의 색이 다르고, 고른 하늘(낮, 밤, 비, 비 오는 밤)에 따라 바뀐다.
## 셰이더 전역 값: mood는 빛을 받지 않는 재질에 곱하는 색, night는 불이 켜지는 정도, wet은 젖은 정도,
## haze_low와 haze_high는 지평선과 하늘 높은 곳에 낀 안개의 색, haze는 안개의 짙기.

const SKIES := {
	"": {"top": "1f7fe0", "horizon": "bfe6f7", "ground": "7fb9cf", "sun": "ffffff", "energy": 0.6, "angle": Vector3(-55, 35, 0)},
	"autumn": {"top": "1668cf", "horizon": "d3e9f2", "ground": "b9a27a", "sun": "fff0d6", "energy": 0.66, "angle": Vector3(-48, -40, 0)},
	"coal": {"top": "2f7fc4", "horizon": "f3dfb8", "ground": "8f9a80", "sun": "ffdca8", "energy": 0.7, "angle": Vector3(-38, 50, 0)},
	"hangang": {"top": "2a78cc", "horizon": "e2e9ec", "ground": "8fa9b5", "sun": "fff4e2", "energy": 0.62, "angle": Vector3(-46, 48, 0)},
	"jeju": {"top": "0f74dc", "horizon": "c4ecf4", "ground": "7fae8c", "sun": "fffaf0", "energy": 0.66, "angle": Vector3(-56, -30, 0)},
}
## 낮이 아닌 하늘은 코스와 상관없이 같은 색을 쓴다.
const MOODS := {
	"night": {"top": "060b1e", "horizon": "26365c", "ground": "0c1424", "sun": "a9c0f0", "energy": 0.17, "ambient": "6f86bd", "ambient_energy": 0.30, "fog": 0.0005, "mood": Vector3(0.13, 0.17, 0.30), "cloud": 0.0},
	"rain": {"top": "67737e", "horizon": "a5b0b7", "ground": "76828a", "sun": "dfe8f0", "energy": 0.16, "ambient": "cfdae4", "ambient_energy": 0.52, "fog": 0.0021, "mood": Vector3(0.66, 0.70, 0.74), "cloud": 1.0},
	"rain_night": {"top": "080b14", "horizon": "1d2638", "ground": "0a0f18", "sun": "9fb0d8", "energy": 0.12, "ambient": "7f92bd", "ambient_energy": 0.40, "fog": 0.0024, "mood": Vector3(0.11, 0.14, 0.21), "cloud": 1.0},
}
const NAMES := {"day": "맑은 낮", "night": "밤", "rain": "비 오는 날", "rain_night": "비 오는 밤"}

static var sky := "day"

static var _shader: Shader


## 세상을 만들기 전에 부른다. 도로 재질과 접지력이 이 값을 따른다.
static func choose(id: String) -> void:
	sky = id if NAMES.has(id) else "day"
	Tuning.wet = is_wet()
	RenderingServer.global_shader_parameter_set("mood", MOODS[sky]["mood"] if MOODS.has(sky) else Vector3.ONE)
	RenderingServer.global_shader_parameter_set("night", float(is_dark()))
	RenderingServer.global_shader_parameter_set("wet", float(is_wet()))


static func is_dark() -> bool:
	return sky in ["night", "rain_night"]


static func is_wet() -> bool:
	return sky in ["rain", "rain_night"]


## 빛을 받지 않는 먼지와 글자에 곱할 색.
static func tint() -> Color:
	if not MOODS.has(sky):
		return Color.WHITE
	var m: Vector3 = MOODS[sky]["mood"]
	return Color(m.x, m.y, m.z)


static func look(scenery: String) -> Dictionary:
	var base: Dictionary = SKIES.get(scenery, SKIES[""])
	return base.merged(MOODS[sky], true) if MOODS.has(sky) else base


static func build(parent: Node3D, scenery: String) -> void:
	var now := look(scenery)
	var horizon := Color(str(now["horizon"]))
	var env := Environment.new()
	var dome := ShaderMaterial.new()
	dome.shader = _sky_shader()
	dome.set_shader_parameter("top", Color(str(now["top"])))
	dome.set_shader_parameter("horizon", horizon)
	dome.set_shader_parameter("below", Color(str(now["ground"])))
	dome.set_shader_parameter("sun", sun_direction(scenery))
	dome.set_shader_parameter("clouds", SurfaceArt.texture("clouds"))
	dome.set_shader_parameter("dark", float(is_dark()))
	dome.set_shader_parameter("overcast", now.get("cloud", 0.0))
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = dome
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = horizon
	env.fog_density = now.get("fog", 0.0003)
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.0
	_set_haze(horizon, Color(str(now["top"])), env.fog_density)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(str(now.get("ambient", "dfeaf5")))
	env.ambient_light_energy = now.get("ambient_energy", 0.38)
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	parent.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = now["angle"]
	sun.light_color = Color(str(now["sun"]))
	sun.light_energy = now["energy"]
	sun.shadow_enabled = not is_wet()
	sun.directional_shadow_max_distance = 60.0
	parent.add_child(sun)


## 땅과 건물의 안개. 비와 밤에는 위로 갈수록 하늘처럼 어둡게 해서, 높은 산이 그 뒤의 하늘보다 밝게 뜨지 않게 한다.
static func _set_haze(horizon: Color, top: Color, density: float) -> void:
	var low := horizon.srgb_to_linear()
	var high := low
	if MOODS.has(sky):
		low = low * 0.9
		high = top.srgb_to_linear() * 0.8
	RenderingServer.global_shader_parameter_set("haze_low", Vector3(low.r, low.g, low.b))
	RenderingServer.global_shader_parameter_set("haze_high", Vector3(high.r, high.g, high.b))
	RenderingServer.global_shader_parameter_set("haze", density)


## 해나 달이 있는 쪽.
static func sun_direction(scenery: String) -> Vector3:
	var turn: Vector3 = SKIES.get(scenery, SKIES[""])["angle"]
	return Basis.from_euler(turn * PI / 180.0) * Vector3.BACK


## 뭉게구름이 뜬 하늘. 구름은 멈춰 있어 한 번 계산한 빛 정보를 다시 만들지 않는다.
static func _sky_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = "shader_type sky;
uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform vec3 below : source_color;
uniform vec3 sun;
uniform float dark;
uniform float overcast;
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
void sky() {
	vec3 d = EYEDIR;
	if (d.y < 0.0) {
		COLOR = mix(horizon, below, clamp(-d.y * 6.0, 0.0, 1.0));
	} else {
		float near_sun = max(dot(d, sun), 0.0);
		vec3 c = mix(horizon, top, 1.0 - pow(1.0 - d.y, 4.5));
		vec2 uv = d.xz / (d.y + 0.16) * 0.115;
		float body = textureLod(clouds, uv, 0.0).r + (textureLod(clouds, uv * 4.3, 0.0).r - 0.5) * 0.24;
		if (overcast > 0.5) {
			c *= mix(0.72, 1.18, smoothstep(0.30, 0.75, body)) * mix(1.0, 0.92, d.y);
		} else {
			if (dark > 0.5) {
				vec2 cell = d.xz / (d.y + 0.35) * 150.0;
				vec2 id = floor(cell);
				float roll = hash(id);
				vec2 at = fract(cell) - 0.5 - (vec2(hash(id + 7.0), hash(id + 19.0)) - 0.5) * 0.5;
				float star = step(0.93, roll) * smoothstep(0.16, 0.02, length(at)) * mix(0.25, 1.0, fract(roll * 57.0));
				c += vec3(0.85, 0.92, 1.0) * star * smoothstep(0.02, 0.3, d.y);
				float disc = smoothstep(0.99935, 0.99955, near_sun);
				float craters = 0.82 + 0.3 * textureLod(clouds, d.xy * 9.0, 0.0).r;
				c = mix(c, vec3(0.98, 0.96, 0.86) * craters, disc);
				c += vec3(0.35, 0.45, 0.70) * (pow(near_sun, 260.0) * 0.45 + pow(near_sun, 14.0) * 0.10) * (1.0 - disc);
			} else {
				c += vec3(1.0, 0.86, 0.62) * (pow(near_sun, 12.0) * 0.16 + smoothstep(0.9988, 0.9994, near_sun));
			}
			float lit = textureLod(clouds, uv + sun.xz * 0.018, 0.0).r;
			float cover = smoothstep(0.55, 0.63, body) * smoothstep(0.015, 0.12, d.y);
			float shade = clamp(0.62 + (body - lit) * 3.2 - (body - 0.6) * 0.7, 0.0, 1.0);
			vec3 cloud = mix(vec3(0.62, 0.70, 0.80), vec3(1.0, 0.985, 0.95), shade);
			if (dark > 0.5) cloud *= vec3(0.10, 0.13, 0.22);
			cloud = mix(horizon, cloud, smoothstep(0.02, 0.28, d.y));
			c = mix(c, cloud, cover * mix(0.92, 0.6, dark));
		}
		COLOR = c;
	}
}"
	return _shader
