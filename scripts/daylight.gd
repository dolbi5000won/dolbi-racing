class_name Daylight
extends RefCounted
## 코스마다 다른 하늘과 햇빛. 하늘은 모두 밝고 채도가 높다.

const SKIES := {
	"": {"top": "1f7fe0", "horizon": "bfe6f7", "ground": "7fb9cf", "sun": "ffffff", "energy": 0.6, "angle": Vector3(-55, 35, 0)},
	"autumn": {"top": "1668cf", "horizon": "d3e9f2", "ground": "b9a27a", "sun": "fff0d6", "energy": 0.66, "angle": Vector3(-48, -40, 0)},
	"coal": {"top": "2f7fc4", "horizon": "f3dfb8", "ground": "8f9a80", "sun": "ffdca8", "energy": 0.7, "angle": Vector3(-38, 50, 0)},
}

static var _shader: Shader


static func build(parent: Node3D, scenery: String) -> void:
	var look: Dictionary = SKIES.get(scenery, SKIES[""])
	var horizon := Color(str(look["horizon"]))
	var env := Environment.new()
	var sky := ShaderMaterial.new()
	sky.shader = _sky_shader()
	sky.set_shader_parameter("top", Color(str(look["top"])))
	sky.set_shader_parameter("horizon", horizon)
	sky.set_shader_parameter("below", Color(str(look["ground"])))
	sky.set_shader_parameter("sun", sun_direction(scenery))
	sky.set_shader_parameter("clouds", SurfaceArt.texture("clouds"))
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = horizon
	env.fog_density = 0.0003
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dfeaf5")
	env.ambient_light_energy = 0.38
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	parent.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = look["angle"]
	sun.light_color = Color(str(look["sun"]))
	sun.light_energy = look["energy"]
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	parent.add_child(sun)


## 해가 있는 쪽.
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
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
void sky() {
	vec3 d = EYEDIR;
	if (d.y < 0.0) {
		COLOR = mix(horizon, below, clamp(-d.y * 6.0, 0.0, 1.0));
	} else {
		float near_sun = max(dot(d, sun), 0.0);
		vec3 c = mix(horizon, top, 1.0 - pow(1.0 - d.y, 4.5));
		c += vec3(1.0, 0.86, 0.62) * (pow(near_sun, 12.0) * 0.16 + smoothstep(0.9988, 0.9994, near_sun));
		vec2 uv = d.xz / (d.y + 0.16) * 0.115;
		float body = textureLod(clouds, uv, 0.0).r + (textureLod(clouds, uv * 4.3, 0.0).r - 0.5) * 0.24;
		float lit = textureLod(clouds, uv + sun.xz * 0.018, 0.0).r;
		float cover = smoothstep(0.55, 0.63, body) * smoothstep(0.015, 0.12, d.y);
		float shade = clamp(0.62 + (body - lit) * 3.2 - (body - 0.6) * 0.7, 0.0, 1.0);
		vec3 cloud = mix(vec3(0.62, 0.70, 0.80), vec3(1.0, 0.985, 0.95), shade);
		cloud = mix(horizon, cloud, smoothstep(0.02, 0.28, d.y));
		COLOR = mix(c, cloud, cover * 0.92);
	}
}"
	return _shader
