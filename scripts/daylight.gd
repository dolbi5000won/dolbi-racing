class_name Daylight
extends RefCounted
## 하늘과 빛. 코스마다 낮의 색이 다르고, 고른 하늘(낮, 밤, 비, 비 오는 밤)에 따라 바뀐다.
## 셰이더 전역 값: mood는 빛을 받지 않는 재질에 곱하는 색, night는 불이 켜지는 정도, wet은 젖은 정도,
## sun_way와 sun_haze는 해가 있는 쪽과, 그쪽 안개에 더해지는 햇빛,
## haze_low와 haze_high는 지평선과 하늘 높은 곳에 낀 안개의 색, haze는 안개의 짙기,
## street는 차체에 밤거리가 비치는지. 0.6은 가게가 없는 밤길, 1은 가게가 늘어선 거리이고 StreetMirror가 달리는 동안 바꾼다.

const SKIES := {
	"": {"top": "1f7fe0", "horizon": "bfe6f7", "ground": "7fb9cf", "sun": "ffffff", "energy": 0.6, "angle": Vector3(-55, 35, 0)},
	"autumn": {"top": "1668cf", "horizon": "d3e9f2", "ground": "b9a27a", "sun": "fff0d6", "energy": 0.66, "angle": Vector3(-48, -40, 0)},
	"coal": {"top": "2f7fc4", "horizon": "f3dfb8", "ground": "8f9a80", "sun": "ffdca8", "energy": 0.7, "angle": Vector3(-38, 50, 0)},
	"hangang": {"top": "2a78cc", "horizon": "e2e9ec", "ground": "8fa9b5", "sun": "fff4e2", "energy": 0.62, "angle": Vector3(-46, 48, 0)},
	# 해 질 녘의 설원. 하늘은 tools/bake_snow.gd가 만든 노을 그림(HDRI)이고 둘레의 빛도 거기서 온다
	"snow": {"top": "5b6596", "horizon": "c99c98", "ground": "8c93b0", "sun": "ffae72", "energy": 1.45, "angle": Vector3(-8.6, 205, 0), "fog": 0.0019, "mood": Vector3(0.66, 0.66, 0.82), "dusk": true},
	"jeju": {"top": "0f74dc", "horizon": "c4ecf4", "ground": "7fae8c", "sun": "fffaf0", "energy": 0.66, "angle": Vector3(-56, -30, 0)},
}
## 낮이 아닌 하늘은 코스와 상관없이 같은 색을 쓴다.
const MOODS := {
	"night": {"top": "060b1e", "horizon": "26365c", "ground": "0c1424", "sun": "a9c0f0", "energy": 0.17, "ambient": "6f86bd", "ambient_energy": 0.30, "fog": 0.0005, "mood": Vector3(0.13, 0.17, 0.30), "cloud": 0.0},
	"rain": {"top": "67737e", "horizon": "a5b0b7", "ground": "76828a", "sun": "dfe8f0", "energy": 0.16, "ambient": "cfdae4", "ambient_energy": 0.52, "fog": 0.0021, "mood": Vector3(0.66, 0.70, 0.74), "cloud": 1.0},
	"rain_night": {"top": "080b14", "horizon": "1d2638", "ground": "0a0f18", "sun": "9fb0d8", "energy": 0.12, "ambient": "7f92bd", "ambient_energy": 0.40, "fog": 0.0024, "mood": Vector3(0.11, 0.14, 0.21), "cloud": 1.0},
}
## 가게와 가로등이 밝히는 거리의 밤. 거리의 빛은 StreetKit이 그리고, 달빛은 쓰지 않는다(energy 0).
const STREET_NIGHTS := {
	"neon": {"top": "17111d", "horizon": "4a3a46", "ground": "0c0a12", "energy": 0.0, "ambient": "8a7c9c", "ambient_energy": 0.30, "fog": 0.0034, "cloud": 1.0},
	"world": {"top": "100f20", "horizon": "433a50", "ground": "0c0a12", "energy": 0.0, "ambient": "8a7c9c", "ambient_energy": 0.30, "fog": 0.0017, "wet_fog": 0.0026, "cloud": 1.0},
	"hangang": {"top": "0a0d1f", "horizon": "3b3350", "ground": "0c0a12", "energy": 0.0, "ambient": "8a7c9c", "ambient_energy": 0.30, "fog": 0.0007, "wet_fog": 0.0019},
}
const NAMES := {"day": "맑은 낮", "night": "밤", "rain": "비 오는 날", "rain_night": "비 오는 밤"}

static var sky := "day"
## 지금 만든 세상이 간판 불빛으로 밝은 밤거리인지.
static var neon := false
## 지금 만든 세상이 눈길인지. 지붕에 눈이 쌓이고 바퀴가 눈을 날린다.
static var snowy := false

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


## 가게와 가로등이 밝히는 밤거리인지. 길바닥도 젖어 거리가 비친다.
static func is_street(scenery: String) -> bool:
	return is_dark() and STREET_NIGHTS.has(scenery)


## 빛을 받지 않는 먼지와 글자에 곱할 색.
static func tint() -> Color:
	if not MOODS.has(sky) and not snowy:
		return Color.WHITE
	var m: Vector3 = MOODS[sky]["mood"] if MOODS.has(sky) else SKIES["snow"]["mood"]
	return Color(m.x, m.y, m.z)


static func look(scenery: String) -> Dictionary:
	var base: Dictionary = SKIES.get(scenery, SKIES[""])
	if not MOODS.has(sky):
		return base
	var now := base.merged(MOODS[sky], true)
	if is_street(scenery):
		now.merge(STREET_NIGHTS[scenery], true)
		if is_wet():
			now["fog"] = now.get("wet_fog", now["fog"])
	return now


static func build(parent: Node3D, scenery: String) -> void:
	var now := look(scenery)
	var horizon := Color(str(now["horizon"]))
	var dusk: bool = now.has("dusk") and not MOODS.has(sky)
	snowy = scenery == "snow"
	RenderingServer.global_shader_parameter_set("snowy", float(snowy))
	var env := Environment.new()
	var dome := ShaderMaterial.new()
	dome.shader = _sky_shader()
	dome.set_shader_parameter("top", Color(str(now["top"])))
	dome.set_shader_parameter("horizon", horizon)
	dome.set_shader_parameter("below", Color(str(now["ground"])))
	dome.set_shader_parameter("sun", sun_direction(scenery))
	dome.set_shader_parameter("clouds", SurfaceArt.texture("clouds"))
	dome.set_shader_parameter("dark", float(is_dark()))
	dome.set_shader_parameter("sun_color", Color(str(now.get("sun", "ffffff"))))
	dome.set_shader_parameter("overcast", now.get("cloud", 0.0))
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = SnowArt.sky() if dusk else dome
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = horizon
	env.fog_density = now.get("fog", 0.0003)
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.0  # 엔진의 것은 한 점에 몰려 번쩍인다. 대신 sun_haze를 쓴다
	_set_sun(scenery, now)
	_set_haze(horizon, Color(str(now["top"])), env.fog_density)
	neon = now["energy"] <= 0.0
	RenderingServer.global_shader_parameter_set("street", float(neon))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(str(now.get("ambient", "dfeaf5")))
	env.ambient_light_energy = now.get("ambient_energy", 0.38)
	if dusk:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = 1.0
		env.ambient_light_energy = 0.80
		RenderingServer.global_shader_parameter_set("mood", now["mood"])
	FilmLook.apply(env, "street" if neon else ("dusk" if dusk else sky))
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	parent.add_child(world_env)
	if now["energy"] <= 0.0:
		return
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = now["angle"]
	sun.light_color = Color(str(now["sun"]))
	sun.light_energy = now["energy"]
	sun.shadow_enabled = not is_wet()
	sun.directional_shadow_max_distance = 60.0
	if snowy:  # 낮은 해는 그림자가 길다. 가장자리도 부드럽게 푼다
		sun.directional_shadow_max_distance = 75.0
		sun.shadow_blur = 5.0
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if snowy else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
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


## 해를 등진 안개보다 해 쪽 안개가 밝다(미 산란). 해가 가려지거나 진 하늘에서는 뺀다.
static func _set_sun(scenery: String, now: Dictionary) -> void:
	var glow: Color = Color(str(now.get("sun", "ffffff"))).srgb_to_linear() * {"day": 0.30, "night": 0.012}.get(sky, 0.0)
	if is_street(scenery):
		glow = Color.BLACK
	RenderingServer.global_shader_parameter_set("sun_way", sun_direction(scenery))
	RenderingServer.global_shader_parameter_set("sun_haze", Vector3(glow.r, glow.g, glow.b))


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
uniform vec3 sun_color : source_color;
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
		if (dark < 0.5 && overcast < 0.5) {
			// 한 번 산란하는 대기를 어림한다. thick은 그쪽으로 지나는 공기의 두께로, 지평선 쪽이 두껍다.
			float thick = 1.0 / (d.y + 0.09);
			vec3 left = exp(-vec3(0.036, 0.080, 0.190) * thick * 0.55);  // 파란빛이 먼저 흩어져 사라진다
			float rayleigh = 0.75 * (1.0 + near_sun * near_sun);
			float mie = 0.0304 / pow(1.5776 - 1.52 * near_sun, 1.5);  // 헤니에이-그린스타인, g = 0.76
			c *= mix(1.0, rayleigh * 1.10, 0.55);
			c = mix(c, mix(vec3(1.0), sun_color * left / left.r, 0.5), clamp(mie * (1.0 - exp(-0.35 * thick)) * 0.42, 0.0, 0.85));  // 햇빛 쪽으로 물들인다. 더하면 파란 하늘이 먼저 넘쳐 청록 띠가 생긴다
			c = mix(c, c * mix(vec3(1.0), left / left.g, 0.12), smoothstep(0.25, 0.0, d.y));
		}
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
				c += vec3(1.0, 0.86, 0.62) * (smoothstep(0.9988, 0.9994, near_sun));
			}
			vec3 clear_sky = c;
			float lit = textureLod(clouds, uv + sun.xz * 0.018, 0.0).r;
			float cover = smoothstep(0.55, 0.63, body) * smoothstep(0.015, 0.12, d.y);
			float shade = clamp(0.62 + (body - lit) * 3.2 - (body - 0.6) * 0.7, 0.0, 1.0);
			vec3 cloud = mix(vec3(0.62, 0.70, 0.80), vec3(1.0, 0.985, 0.95), shade);
			if (dark > 0.5) cloud *= vec3(0.10, 0.13, 0.22);
			cloud = mix(clear_sky, cloud, smoothstep(0.02, 0.28, d.y));  // 먼 구름은 공기에 묻힌다
			if (dark < 0.5) cloud += sun_color * pow(near_sun, 8.0) * 0.22 * (1.0 - body);  // 해 앞 구름의 엷은 가장자리가 빛난다
			c = mix(c, cloud, cover * mix(0.92, 0.6, dark));
		}
		COLOR = c;
	}
}"
	return _shader
