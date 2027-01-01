class_name SnowArt
extends RefCounted
## 설원 호숫길의 재질: 눈밭과 눈더미, 다져진 눈길, 언 호수, 바퀴 자국, 차 밑 그늘, 전조등 빛줄기, 노을 하늘.
## 무늬와 하늘은 tools/bake_snow.gd가 만든다.

## 얼음판의 층. 호수 거울(LakeMirror)은 이 층을 빼고 찍는다.
const ICE := 1 << 14
## 얼음 그림 한 장의 크기(m).
const ICE_SPAN := 15.0

## 숲 그림자. 해와 나무가 움직이지 않으므로 세상을 만들 때 위에서 본 그림(ForestShade) 한 장에 그려 두고 읽는다.
## 나무에서 멀어질수록 번지고, 그림자맵이 닿지 않는 먼 길에도 그대로 있다. 가까운 나무의 그림자맵과는 겹쳐 어두워지지 않게 더 어두운 쪽만 쓴다.
const FOREST := "uniform sampler2D forest : repeat_disable, filter_linear_mipmap, hint_default_white;
uniform vec4 forest_area = vec4(0.0, 0.0, 0.001, 0.001);
varying vec3 world;
varying float shade;
"

## 눈이 받는 빛. 눈 속으로 들어간 빛은 흩어져 나오는데, 붉은빛은 금세 줄고 푸른빛이 깊이 간다.
## 그래서 그늘과 만나는 자리가 푸르게 번지고(wrap), 해를 등진 얇은 눈더미는 속에서부터 빛난다(through).
const LIT := "varying float thin;
varying vec3 spark;
void light() {
	float open = LIGHT_IS_DIRECTIONAL ? min(mix(ATTENUATION, 1.0, thin * 0.75), shade) : ATTENUATION;
	float facing = dot(NORMAL, LIGHT);
	vec3 wrap = vec3(0.10, 0.17, 0.27);
	vec3 soft = clamp((vec3(facing) + wrap) / (1.0 + wrap), 0.0, 1.0);
	float past = clamp(dot(VIEW, -normalize(LIGHT + NORMAL * 0.45)), 0.0, 1.0);
	float through = thin * (0.20 * clamp(1.0 - facing, 0.0, 1.0) + 2.4 * pow(past, 3.0));
	vec3 deep = exp(-vec3(0.35, 1.05, 1.75) * (1.0 - thin * 0.75));  // 두꺼운 곳을 지나온 빛일수록 붉다
	DIFFUSE_LIGHT += (soft + through * deep) * open * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += (pow(max(dot(NORMAL, h), 0.0), mix(90.0, 6.0, ROUGHNESS)) * (1.0 - ROUGHNESS) * 0.8 + pow(max(dot(spark, h), 0.0), 500.0) * 2.2) * open * LIGHT_COLOR / PI;
}
"

## 노을 하늘에서 그쪽의 빛을 읽는다.
const DUSK := "uniform sampler2D dusk : repeat_enable, filter_linear_mipmap, hint_default_black;
global uniform vec3 sun_way;
vec3 dusk_at(vec3 d, float blur) {
	float turn = atan(d.x, d.z) - atan(sun_way.x, sun_way.z);
	return textureLod(dusk, vec2(0.5 + turn / 6.2831853, 1.0 - sqrt(clamp(d.y, 0.0002, 1.0))), blur).rgb;
}
"

static var _materials: Dictionary[String, ShaderMaterial] = {}
static var _sky: Texture2D


static func dusk_picture() -> Texture2D:
	if _sky == null:
		_sky = load("res://assets/textures/sky_dusk.res")
	return _sky


static func _make(id: String, code: String) -> ShaderMaterial:
	if not _materials.has(id):
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = "shader_type spatial;\n" + code
		_materials[id] = m
	return _materials[id]


## 숲 그림자 그림을 눈과 길의 재질에 이어 준다.
static func share_forest(picture: Texture2D, area: Rect2) -> void:
	for m: ShaderMaterial in [ground(), road("snow"), track()]:
		m.set_shader_parameter("forest", picture)
		m.set_shader_parameter("forest_area", Vector4(area.position.x, area.position.y, 1.0 / area.size.x, 1.0 / area.size.y))


## 눈밭과 눈더미. 정점 색은 눈의 빛깔(움푹한 곳은 어둡게), uv.x는 빛이 지나갈 만큼 얇은 정도다.
## 큰 굴곡은 풍경이 잡음으로 쌓고, 여기서는 바람이 쓸고 간 결을 두 크기로 겹친다. 가파른 곳은 바위가 드러난다.
static func ground() -> ShaderMaterial:
	var m := _make("ground", "render_mode cull_disabled;
" + SurfaceArt.HAZE_VALUES + FOREST + "uniform sampler2D drift : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 rock : source_color;
uniform float lake_level = -1000.0;
varying vec3 up;
" + LIT.get_slice("void light", 0) + "float dice(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; up = NORMAL; }
void fragment() {
	// 거울 카메라는 얼음 밑에서 올려다본다. 물 밑의 땅이 가리지 않게 한다.
	if ((CAMERA_VISIBLE_LAYERS & uint(" + str(ICE) + ")) == uint(0) && world.y < lake_level) discard;
	float far = length(VERTEX);
	vec3 wide = texture(drift, world.xz * 0.021).rgb;
	vec3 close = texture(drift, world.zx * vec2(0.13, 0.13) + wide.b * 0.12).rgb;
	vec3 patch_ = texture(grain, world.xz * 0.011).rgb;
	vec3 n = normalize(up);
	if (n.y < 0.0) n = -n;
	vec2 tilt = (wide.xy * 2.0 - 1.0) * mix(0.25, 0.60, patch_.r) * smoothstep(420.0, 60.0, far) + (close.yx * 2.0 - 1.0) * mix(0.10, 0.42, patch_.g) * smoothstep(90.0, 10.0, far);
	vec3 fine = normalize(n + vec3(tilt.x, 0.0, tilt.y) * 0.55);
	float steep = smoothstep(0.72, 0.58, n.y + (patch_.g - 0.5) * 0.35 + (wide.b - 0.5) * 0.18);
	float band = texture(grain, vec2((world.x + world.z) * 0.022, world.y * 0.10)).r;
	vec3 snow = COLOR.rgb * mix(0.93, 1.03, close.b) * mix(vec3(0.95, 0.97, 1.0), vec3(1.0), patch_.g);
	steep *= 1.0 - UV2.x;  // 길가의 눈더미는 가팔라도 눈뿐이다
	ALBEDO = mix(snow, rock * mix(0.5, 1.3, band), steep);
	NORMAL = normalize((VIEW_MATRIX * vec4(fine, 0.0)).xyz);
	thin = UV.x * (1.0 - steep);
	shade = texture(forest, (world.xz - forest_area.xy) * forest_area.zw).r;
	// 반짝이는 눈 알갱이. 알갱이마다 제멋대로 기울어 있어 움직이면 깜빡인다.
	vec2 cell = floor(world.xz * 26.0);
	vec3 loose = vec3(dice(cell), 0.75, dice(cell + 17.0)) * 2.0 - 1.0;
	spark = step(0.80, dice(cell + 5.0)) * smoothstep(16.0, 5.0, far) * (1.0 - steep) * normalize((VIEW_MATRIX * vec4(normalize(loose), 0.0)).xyz);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
" + SurfaceArt.HAZE + "}
void light" + LIT.get_slice("void light", 1))
	m.set_shader_parameter("drift", SurfaceArt.texture("snow_drift"))
	m.set_shader_parameter("grain", SurfaceArt.texture("grain"))
	m.set_shader_parameter("rock", Color("5b5a66"))
	return m


## 길바닥. 눈길은 바퀴가 눌러 다진 자국을, 빙판은 호수와 같은 얼음을 쓴다.
static func road(surface: String) -> ShaderMaterial:
	return ice() if surface == "ice" else _snow_road()


static func _snow_road() -> ShaderMaterial:
	var m := _make("road", "render_mode cull_disabled;
" + FOREST + LIT.get_slice("void light", 0) + _TRACKED + "uniform sampler2D pattern : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec4 c = texture(pattern, UV);
	vec3 relief = texture(slopes, UV).rgb;
	ALBEDO = c.rgb;
	NORMAL = pressed(NORMAL, VERTEX, UV, relief.xy * 2.0 - 1.0, smoothstep(70.0, 14.0, length(VERTEX)));
	ROUGHNESS = relief.b;
	SPECULAR = 0.4;
	thin = 0.0;
	spark = vec3(0.0);
	shade = texture(forest, (world.xz - forest_area.xy) * forest_area.zw).r;
}
void light" + LIT.get_slice("void light", 1))
	m.set_shader_parameter("pattern", SurfaceArt.texture("road_snow"))
	m.set_shader_parameter("slopes", SurfaceArt.texture("road_snow_n"))
	return m


## 눌린 자국의 기울기(노멀맵)로 법선을 눕힌다. 꼭짓점에 접선이 없어 화면 미분에서 가로와 세로 방향을 구한다.
const _TRACKED := "uniform sampler2D slopes : repeat_enable, filter_linear_mipmap_anisotropic;
vec3 pressed(vec3 n, vec3 at, vec2 uv, vec2 slope, float deep) {
	vec3 px = dFdx(at), py = dFdy(at);
	vec2 ux = dFdx(uv), uy = dFdy(uv);
	vec3 a = cross(py, n), b = cross(n, px);
	vec3 t = a * ux.x + b * uy.x, s = a * ux.y + b * uy.y;
	float size = inversesqrt(max(max(dot(t, t), dot(s, s)), 1e-12));
	return normalize(n + (t * slope.x + s * slope.y) * size * deep);
}
"


## 얼음. 매끈한 얼음은 풍경을 또렷이 비추고(거친 정도 0.05), 서리가 앉은 곳은 흐리게, 눈과 고무가 묻은 바퀴 자국은 비추지 않는다.
## 호수판에는 uv가 0으로 들어와 바퀴 자국이 없다. 거울이 없을 때는 노을 하늘을 비춘다.
static func ice() -> ShaderMaterial:
	var m := _make("ice", "render_mode cull_disabled;
" + SurfaceArt.HAZE_VALUES.replace("global uniform vec3 sun_way;\n", "") + DUSK + "uniform sampler2D ice : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D tracks : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mirror : source_color, repeat_disable, filter_linear;
uniform float mirror_on = 0.0;
uniform vec4 floor_plane = vec4(0.0, 1.0, 0.0, 0.0);
uniform vec3 above : source_color = vec3(0.1);
uniform float dusk_on = 1.0;
uniform vec2 ends = vec2(0.0, 1000.0);  // 빙판이 시작하고 끝나는 uv.y
varying vec3 world;
varying float across;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; across = NORMAL.y; }
void fragment() {
	float far = length(VERTEX);
	vec3 eye = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;  // 눈 쪽
	vec2 at = world.xz / " + str(ICE_SPAN) + ";
	vec4 top = texture(ice, at);
	// 금은 얼음 속으로 벽처럼 내려간다. 깊이마다 비껴 읽어 두께가 보이게 한다.
	vec2 slant = eye.xz / max(eye.y, 0.12) * -0.011;
	float crack = top.r;
	for (int i = 1; i < 9; i++) crack = max(crack, texture(ice, at + slant * float(i) * 0.22).r * (1.0 - float(i) * 0.10));
	vec4 under = texture(ice, at * 0.61 + slant * 3.0 + 0.37);
	float wide = texture(grain, world.xz * 0.006).g;
	float frost = clamp(top.g * smoothstep(0.34, 0.62, wide) * 1.2 + smoothstep(0.66, 0.80, wide) * 0.6, 0.0, 1.0);
	float rubber = 0.0;
	if (UV.y > 0.0) {  // 길: 바퀴에 긁힌 줄과 바람에 밀린 눈
		float press = texture(tracks, UV).a;
		float edge = smoothstep(0.32, 0.50, abs(UV.x - 0.5) + (top.a - 0.5) * 0.4);
		rubber = smoothstep(0.45, 0.9, press) * smoothstep(0.42, 0.56, top.a + wide * 0.2);
		frost = clamp(max(frost * 0.7, max(edge * 0.9, press * 0.42)), 0.0, 1.0);
		float inland = max(ends.x - UV.y, UV.y - ends.y) * 12.0;  // 물가에서는 눈길과 들쭉날쭉하게 만난다
		float bank = smoothstep(-9.0, -1.0, inland + (top.a - 0.5) * 9.0 + (texture(tracks, UV * vec2(3.0, 1.0)).b - 0.85) * 12.0);
		frost = max(frost, bank);
		rubber *= 1.0 - bank;
	}
	vec3 body = mix(vec3(0.030, 0.120, 0.165), vec3(0.13, 0.33, 0.41), under.b);
	body = mix(body, vec3(0.62, 0.80, 0.88), crack * 0.85);
	body = mix(body, vec3(0.78, 0.84, 0.92), frost * 0.85);
	body = mix(body, vec3(0.022, 0.022, 0.026), rubber * 0.80);
	float rough = mix(mix(0.05, 0.62, frost), 0.92, rubber * 0.8);
	rough = max(rough, crack * 0.4);
	vec2 wave = vec2(texture(ice, at * 0.7 + vec2(0.004, 0.0)).a - texture(ice, at * 0.7).a, texture(ice, at * 0.7 + vec2(0.0, 0.004)).a - texture(ice, at * 0.7).a);
	vec3 n = normalize(vec3(-wave.x, 1.0, -wave.y) + vec3(0.0));
	float glance = 0.03 + 0.97 * pow(1.0 - clamp(eye.y, 0.0, 1.0), 4.0);
	// 비친 풍경. 거칠수록 위아래로 길게 번진다.
	vec3 way = reflect(-eye, normalize(mix(vec3(0.0, 1.0, 0.0), n, 0.25)));
	vec3 seen = mix(above, vec3(1.0) - exp(-dusk_at(normalize(vec3(way.x, abs(way.y), way.z)), rough * 6.0) * 1.15), dusk_on);
	if (mirror_on > 0.5) {
		vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
		uv += vec2(wave.x, wave.y) * 0.05 * smoothstep(0.0, 8.0, far);
		vec3 sum = vec3(0.0);
		float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
		for (int i = 0; i < 6; i++) {
			float k = (float(i) + jitter) / 5.0 - 0.5;
			sum += texture(mirror, clamp(uv + vec2(k * 0.012 * fract(float(i) * 0.618 + jitter), k * 0.16) * rough, vec2(0.002), vec2(0.998))).rgb;
		}
		seen = mix(sum / 6.0, seen, smoothstep(0.55, 0.9, rough));
	}
	float clear = glance * (1.0 - smoothstep(0.15, 0.95, rough) * 0.92);
	ALBEDO = body * (1.0 - clear);
	EMISSION = seen * clear;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = max(rough, 0.12);
	SPECULAR = 0.5 * (1.0 - rubber);  // 고무는 해가 비쳐도 번들거리지 않는다
" + SurfaceArt.HAZE + "}")
	m.set_shader_parameter("ice", SurfaceArt.texture("ice"))
	m.set_shader_parameter("grain", SurfaceArt.texture("grain"))
	m.set_shader_parameter("tracks", SurfaceArt.texture("road_snow"))
	m.set_shader_parameter("dusk", dusk_picture())
	m.set_shader_parameter("dusk_on", float(not Daylight.is_dark()))
	m.set_shader_parameter("above", Color(str(Daylight.look("snow")["horizon"])))
	return m


## 달리며 새로 눌리는 바퀴 자국. 가운데는 트레드 무늬로 파이고 양옆으로 눈이 밀려 올라온다.
## 인스턴스마다 (자국이 시작된 거리, 얼음인지, 미끄러진 정도)를 받아 무늬가 끊기지 않고 이어진다.
static func track() -> ShaderMaterial:
	return _make("track", "render_mode cull_disabled, depth_draw_never;
" + FOREST + LIT.get_slice("void light", 0) + "varying vec4 told;
varying vec3 right;
varying vec3 ahead;
varying float long_;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	told = INSTANCE_CUSTOM;
	right = normalize(MODEL_MATRIX[0].xyz);
	long_ = length(MODEL_MATRIX[2].xyz);
	ahead = MODEL_MATRIX[2].xyz / max(long_, 0.0001);
}
// 바닥에서 잰 높이(m). u는 바퀴 너비의 절반을 1로 둔 자리다.
float relief(float u, float s, float clear) {
	float side = abs(u);
	float floor_part = smoothstep(1.05, 0.88, side);
	float tread = smoothstep(-0.3, 0.3, sin(6.2831853 * (s * 9.5 + side * 0.5 * sign(u)))) * smoothstep(0.05, 0.14, abs(side - 0.36));
	return floor_part * (-0.030 - 0.018 * tread * clear) + 0.016 * exp(-pow((side - 1.32) / 0.25, 2.0));
}
void fragment() {
	float u = (UV.x - 0.5) * 3.6, s = told.x + UV.y * long_;
	float clear = (1.0 - smoothstep(0.02, 0.07, fwidth(s))) * (1.0 - told.z * 0.8);  // 미끄러지면 무늬가 뭉개진다
	float h = relief(u, s, clear);
	vec2 slope = vec2(h - relief(u + 0.05, s, clear), h - relief(u, s + 0.006, clear)) / vec2(0.05 * 0.115, 0.006);
	slope = clamp(slope, vec2(-1.4), vec2(1.4)) * smoothstep(50.0, 12.0, length(VERTEX));
	vec3 n = normalize(vec3(0.0, 1.0, 0.0) + right * slope.x + ahead * slope.y);
	float inside = smoothstep(1.10, 0.90, abs(u));
	float icy = told.y;
	ALBEDO = mix(mix(vec3(0.84, 0.88, 0.95), vec3(0.60, 0.68, 0.80) * (1.0 + h * 4.0), inside), mix(vec3(0.70, 0.76, 0.82), vec3(0.05), 0.35), icy);
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(n, vec3(0.0, 1.0, 0.0), icy), 0.0)).xyz);
	ROUGHNESS = mix(0.50, 0.92, icy);
	SPECULAR = 0.4;
	thin = 0.0;
	spark = vec3(0.0);
	shade = texture(forest, (world.xz - forest_area.xy) * forest_area.zw).r;
	ALPHA = COLOR.a * mix(smoothstep(1.78, 1.25, abs(u)), inside * 0.55, icy);
}
void light" + LIT.get_slice("void light", 1))


## 차 밑과 바퀴 둘레의 그늘. 하늘빛이 닿지 못하는 정도를 차체 네모와 네 바퀴까지의 거리로 어림한다.
## 자리는 차 밑 길바닥에 놓고, 앞은 -Z다.
static func contact() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(3.6, 5.8)
	plane.material = _make("contact", "render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
varying vec3 at;
void vertex() { at = VERTEX; VERTEX.y += 0.028; }
void fragment() {
	vec2 p = abs(at.xz);
	float under = exp(-pow(length(max(p - vec2(0.62, 1.62), 0.0)) / 0.42, 2.0)) * 0.72;
	vec2 w = (p - vec2(0.74, 1.25)) / vec2(0.17, 0.30);  // 바퀴가 닿은 자리
	float touch = exp(-dot(w, w)) * 0.85;
	ALBEDO = vec3(0.020, 0.028, 0.060);
	ALPHA = (1.0 - (1.0 - under) * (1.0 - touch)) * smoothstep(1.8, 1.2, p.x) * smoothstep(2.9, 2.3, p.y);
	FOG = vec4(0.0);
}")
	node.mesh = plane
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.name = "Contact"
	return node


## 안개를 가르는 전조등. 차 앞의 상자 안에서 시선을 따라 여덟 번 재어, 두 등에서 퍼지는 빛 속의 안개를 더한다.
## 안개는 바람에 흘러가고, 앞을 가로막는 것이 있으면(깊이) 거기서 그친다.
static func beam() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(17.0, 6.2, 36.0)
	box.material = _make("beam", "render_mode unshaded, blend_add, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D grain : repeat_enable, filter_linear;
uniform vec3 glow : source_color = vec3(1.0, 0.90, 0.72);
uniform float power = 1.0;
const vec3 LOW = vec3(-8.5, -0.55, -38.0);
const vec3 HIGH = vec3(8.5, 5.65, -2.0);
varying vec3 at;
void vertex() { VERTEX += (LOW + HIGH) * 0.5; at = VERTEX; }
float cone(vec3 p, float side) {
	vec3 v = p - vec3(side * 0.60, 0.05, -1.75);
	float gone = max(-v.z, 0.01);
	vec2 off = vec2(v.x - side * gone * 0.03, v.y + gone * 0.012) / (0.10 + gone * vec2(0.20, 0.105));
	return exp(-dot(off, off) * 1.6) / (1.0 + gone * 0.16 + gone * gone * 0.006);
}
void fragment() {
	mat4 to_car = inverse(MODEL_MATRIX) * INV_VIEW_MATRIX;
	vec3 eye = (to_car * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 way = at - eye;
	float whole = length(way);
	way /= whole;
	vec3 a = (LOW - eye) / way, b = (HIGH - eye) / way;
	vec3 first = min(a, b), last = max(a, b);
	float from = max(max(first.x, first.y), max(first.z, 0.0)), to = min(min(last.x, last.y), last.z);
	vec4 wall = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, textureLod(depth, SCREEN_UV, 0.0).r) * 2.0 - 1.0, 1.0);
	to = min(to, length(wall.xyz / wall.w));
	if (to <= from) discard;
	float pace = (to - from) / 8.0;
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float sum = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 p = eye + way * (from + (float(i) + jitter) * pace);
		vec3 q = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
		float mist = textureLod(grain, vec2(q.x + q.y * 0.6, q.z - q.y * 0.4) * 0.028 + TIME * vec2(0.013, 0.006), 0.0).g;
		mist = smoothstep(0.28, 0.72, mist) * 1.5 + 0.25;
		sum += (cone(p, -1.0) + cone(p, 1.0)) * mist * exp(-max(p.y, 0.0) * 0.35);
	}
	float seen = 1.0 - exp(-sum * pace * 0.30 * power);
	ALBEDO = glow * seen + (jitter - 0.5) / 255.0;
}")
	(box.material as ShaderMaterial).set_shader_parameter("grain", SurfaceArt.texture("grain"))
	node.mesh = box
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.layers = MotionBlur.LAYER  # 비치는 그림(거울, 둘레 풍경)에는 찍히지 않게 한다
	node.custom_aabb = AABB(Vector3(-8.5, -0.55, -38.0), Vector3(17.0, 6.2, 36.0))
	node.name = "Beam"
	return node


## 노을 하늘(HDRI). 배경에는 필름처럼 눌러 담고, 둘레에서 오는 빛을 셈하는 데에는 1이 넘는 밝기를 그대로 준다.
static func sky() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type sky;
uniform vec3 below;
" + DUSK + "void sky() {
	vec3 d = EYEDIR;
	vec3 c = dusk_at(normalize(vec3(d.x, max(d.y, 0.0), d.z) + vec3(0.0, 0.0001, 0.0)), 0.0);
	if (AT_CUBEMAP_PASS) {
		COLOR = min(mix(c, below, smoothstep(0.0, -0.05, d.y)), vec3(3.0));
	} else {
		float near = dot(d, sun_way);
		c += vec3(9.0, 5.5, 2.6) * smoothstep(0.99972, 0.99986, near);  // 해
		c = mix(c, below, smoothstep(0.0, -0.25, d.y));
		float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
		c = vec3(1.0) - exp(-c * 1.15);
		COLOR = mix(pow(c, vec3(1.0 / 2.4)) * 1.055 - 0.055, c * 12.92, vec3(lessThan(c, vec3(0.0031)))) + grain / 400.0;
	}
}"
	m.set_shader_parameter("dusk", dusk_picture())
	m.set_shader_parameter("below", Vector3(0.42, 0.40, 0.50))  # 눈밭이 되비추는 빛
	return m
