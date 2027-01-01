class_name SurfaceArt
extends RefCounted
## 노면, 땅, 건물, 물, 먼 나무의 재질. 그림은 모두 tools/bake_textures.gd로 직접 만든 것이라 권리 문제가 없다.

## 먼 나무 그림(trees.png)의 가로 칸 순서.
const TREES: Array[String] = ["maple", "pine", "spruce", "birch", "snowfir"]

## 땅과 건물, 나무 셰이더에 함께 넣는 안개. 값은 Daylight가 정한다.
const HAZE_VALUES := "global uniform vec3 haze_low;
global uniform vec3 haze_high;
global uniform float haze;
global uniform vec3 sun_way;
global uniform vec3 sun_haze;
"
const HAZE := "	float lift = clamp(-(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).y, 0.0, 1.0);
	FOG = vec4(mix(haze_low, haze_high, 1.0 - pow(1.0 - lift, 4.5)), 1.0 - exp(-length(VERTEX) * haze));
	FOG.rgb += sun_haze * pow(max(dot(-(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, sun_way), 0.0), 6.0);
"

## 노면의 요철. 노면 그림의 밝기를 높이로 보고 만든 노멀맵(bumps)을, 꼭짓점에 접선이 없어도 쓸 수 있게 화면 미분으로 세운다.
## 멀리서는 자글거리지 않게 없앤다.
const BUMP := "uniform sampler2D bumps : hint_normal, repeat_enable, filter_linear_mipmap;
vec3 bumpy(vec3 n, vec3 at, vec2 uv, float deep) {
	float close = smoothstep(45.0, 12.0, length(at)) * deep;
	if (close <= 0.0) return n;
	vec3 px = dFdx(at), py = dFdy(at);
	vec2 ux = dFdx(uv), uy = dFdy(uv);
	vec3 a = cross(py, n), b = cross(n, px);
	vec3 t = a * ux.x + b * uy.x, s = a * ux.y + b * uy.y;
	float size = inversesqrt(max(max(dot(t, t), dot(s, s)), 1e-12));
	vec2 tilt = (texture(bumps, uv).xy * 2.0 - 1.0) * close;
	return normalize(n + (t * tilt.x + s * tilt.y) * size);
}
"

static var _textures: Dictionary[String, Texture2D] = {}
static var _materials: Dictionary[String, Material] = {}
static var _far_quad: Mesh


static func texture(id: String) -> Texture2D:
	if not _textures.has(id):
		var image := (load("res://assets/textures/%s.png" % id) as Texture2D).get_image()
		image.generate_mipmaps()
		_textures[id] = ImageTexture.create_from_image(image)
	return _textures[id]


## 그림의 밝기를 높이로 본 노멀맵.
static func bumps(id: String) -> Texture2D:
	var key := id + "_bumps"
	if not _textures.has(key):
		var image := texture(id).get_image()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
		image.bump_map_to_normal_map(5.0)
		image.generate_mipmaps(true)
		_textures[key] = ImageTexture.create_from_image(image)
	return _textures[key]


## 도로용 재질. u는 도로를 가로지르고 v는 길이 방향으로 12m마다 반복한다.
static func road(surface: String) -> Material:
	if surface in ["snow", "ice"]:
		return SnowArt.road(surface)
	if Daylight.is_wet():
		return _wet_road(surface)
	var id := "road_" + surface
	if not _materials.has(id):
		var m := ShaderMaterial.new()
		m.shader = _shader("road", "render_mode cull_disabled;
uniform sampler2D pattern : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float sheen;
" + BUMP + "void fragment() {
	ALBEDO = texture(pattern, UV).rgb;
	NORMAL = bumpy(NORMAL, VERTEX, UV, 1.0);
	ROUGHNESS = 0.62;
	SPECULAR = sheen;
}")
		m.set_shader_parameter("pattern", texture(id))
		m.set_shader_parameter("bumps", bumps(id))
		m.set_shader_parameter("sheen", {"asphalt": 0.35, "salt": 0.40}.get(surface, 0.08))
		_materials[id] = m
	return _materials[id]


## 비에 젖은 도로. 물이 고인 자리에 하늘과 전조등이 비친다.
static func _wet_road(surface: String) -> Material:
	var id := "wet_" + surface
	if not _materials.has(id):
		var m := ShaderMaterial.new()
		m.shader = _shader("wet_road", "render_mode cull_disabled;
uniform sampler2D pattern : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 above : source_color;
uniform float pools;
" + Surround.CODE + BUMP + "varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float low = texture(grain, world.xz * 0.045).g * 0.7 + texture(grain, world.zx * 0.16).r * 0.3;
	float pool = smoothstep(0.62 - pools, 0.74 - pools, low);
	NORMAL = bumpy(NORMAL, VERTEX, UV, 1.0 - pool);
	vec2 drop = texture(grain, world.xz * 0.9 + vec2(TIME * 0.7, -TIME * 0.5)).rb - 0.5;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(drop.x, 0.0, drop.y, 0.0)).xyz * mix(0.10, 0.05, pool));
	float glance = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = texture(pattern, UV).rgb * mix(0.62, 0.42, pool);
	vec3 mirror = above;
	if (near_on > 0.5) {  // 차 둘레에서는 찍어 둔 풍경이, 멀리서는 하늘빛이 비친다
		vec3 way = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		way.y = abs(way.y);
		mirror = mix(surround(world, way), above, smoothstep(12.0, 45.0, length(VERTEX)));
	}
	EMISSION = mirror * glance * mix(0.22, 0.75, pool);
	ROUGHNESS = mix(0.55, 0.16, pool);
	SPECULAR = 0.6;
}")
		m.set_shader_parameter("pattern", texture("road_" + surface))
		m.set_shader_parameter("bumps", bumps("road_" + surface))
		m.set_shader_parameter("grain", texture("grain"))
		m.set_shader_parameter("pools", {"asphalt": 0.06, "mud": 0.14, "salt": 0.10}.get(surface, 0.0))
		_materials[id] = m
	Surround.feed(_materials[id])
	(_materials[id] as ShaderMaterial).set_shader_parameter("above", Color(str(Daylight.look("")["horizon"])))
	return _materials[id]


## 땅과 산비탈. 정점 색에 풀 무늬를 입히고, 가파른 곳은 rock 색의 바위로 바꾼다.
static func ground(rock: Color, scale := 0.13) -> Material:
	var m := ShaderMaterial.new()
	m.shader = _shader("ground", "render_mode cull_disabled;
" + HAZE_VALUES + "uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 rock : source_color;
uniform float scale;
global uniform float wet;
varying vec3 world;
varying vec3 slope;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; slope = abs(NORMAL); }
void fragment() {
	vec3 near = texture(grain, world.xz * scale).rgb;
	vec3 wide = texture(grain, world.zx * scale * 0.11).rgb;
	vec3 grass = COLOR.rgb * mix(0.55, 1.38, near.b) * mix(0.72, 1.28, wide.g);
	float band = texture(grain, vec2((world.x + world.z) * scale * 0.18, world.y * scale * 0.9)).r;
	vec3 stone = rock * mix(0.55, 1.35, band) * mix(0.75, 1.2, wide.r);
	float steep = smoothstep(0.80, 0.66, slope.y + (near.g - 0.5) * 0.22);
	ALBEDO = mix(grass, stone, steep) * (1.0 - 0.25 * wet);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
" + HAZE + "}")
	m.set_shader_parameter("grain", texture("grain"))
	m.set_shader_parameter("rock", rock)
	m.set_shader_parameter("scale", scale)
	return m


## 건물과 소품. 단색 면에 때와 알갱이를 입혀 플라스틱처럼 보이지 않게 한다.
## 면의 uv.x(MeshBatch.finish): 1은 밤에 드문드문 불이 켜지는 창문, 2는 밤에 조명을 비추는 명소,
## 3은 창틀과 층을 그려 넣는 유리 외벽, 4는 창문을 그려 넣는 아파트 벽, 5는 하늘이 비치는 매끈한 금속판.
static func solid() -> Material:
	if not _materials.has("solid"):
		var m := ShaderMaterial.new()
		m.shader = _shader("solid", "render_mode cull_disabled;
" + HAZE_VALUES + "uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
global uniform float night;
global uniform float wet;
varying vec3 at;
varying vec3 facing;
varying float kind;
varying float across;
global uniform float snowy;
void vertex() { at = VERTEX; facing = abs(NORMAL); kind = UV.x; across = dot(VERTEX.xz, vec2(-NORMAL.z, NORMAL.x)); }
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
// 되풀이되는 띠. 멀어서 띠가 화소보다 가늘어지면 고르게 섞어 어른거리지 않게 한다.
float band(float x, float width, float w) {
	float a = x - w * 0.5;
	float b = x + w * 0.5;
	return (floor(b) * width + min(fract(b), width) - floor(a) * width - min(fract(a), width)) / w;
}
void fragment() {
	vec2 uv = facing.y > max(facing.x, facing.z) ? at.xz : (facing.x > facing.z ? at.zy : at.xy);
	vec3 small = texture(grain, uv * 0.31).rgb;
	float wide = texture(grain, uv * vec2(0.052, 0.027)).g;
	ALBEDO = COLOR.rgb * mix(0.74, 1.20, small.r) * mix(0.78, 1.20, wide) * (1.0 - 0.18 * wet);
	if (kind > 4.5) {
		float high = clamp((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).y * 0.5 + 0.5, 0.0, 1.0);
		vec3 sky = mix(vec3(0.42, 0.43, 0.44), mix(vec3(0.93, 0.95, 0.96), vec3(0.50, 0.66, 0.84), smoothstep(0.60, 1.0, high)), smoothstep(0.34, 0.56, high));
		float glance = 0.34 + 0.50 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
		ALBEDO = mix(COLOR.rgb * mix(0.94, 1.05, wide), sky, glance) * (1.0 - 0.10 * wet);
		if (night > 0.5) EMISSION = COLOR.rgb * vec3(0.72, 0.86, 1.0) * mix(0.62, 0.20, clamp(at.y / 24.0, 0.0, 1.0));
	} else if (kind > 3.5) {
		vec2 cell = vec2(across / 3.6, at.y / 2.9);
		vec2 w = max(fwidth(cell), vec2(0.001));
		float pane = band(cell.x, 0.80, w.x) * band(cell.y, 0.50, w.y);
		float roll = hash(floor(cell));
		float clear = 1.0 - clamp(max(w.x, w.y) * 1.5, 0.0, 1.0);
		ALBEDO = mix(ALBEDO, vec3(0.27, 0.35, 0.42) * mix(1.0, 0.7 + 0.6 * roll, clear), pane);
		if (night > 0.5) {
			float lit = mix(0.42, step(0.46, roll) * mix(0.5, 1.0, fract(roll * 7.0)), clear);
			EMISSION = mix(vec3(1.0, 0.74, 0.40), vec3(0.86, 0.92, 1.0), step(0.80, fract(roll * 17.0))) * lit * pane * 0.9;
		}
	} else if (kind > 2.5) {
		vec2 cell = vec2(across / 1.6, at.y / 3.6);
		vec2 w = max(fwidth(cell), vec2(0.001));
		float frame = max(band(cell.x, 0.07, w.x) * 0.55, band(cell.y, 0.20, w.y));
		float clear = 1.0 - clamp(max(w.x, w.y) * 1.5, 0.0, 1.0);
		vec2 room = floor(vec2(across / 3.2, at.y / 3.6));
		float roll = hash(room);
		vec3 up = reflect(-VIEW, NORMAL);
		float high = clamp((INV_VIEW_MATRIX * vec4(up, 0.0)).y, 0.0, 1.0);
		float glance = 0.30 + 0.70 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		vec3 glass = COLOR.rgb * mix(1.0, 0.72 + 0.56 * roll, clear);
		glass = mix(glass, mix(vec3(0.84, 0.90, 0.94), vec3(0.36, 0.56, 0.80), high) * mix(0.9, 1.1, wide), glance * 0.62);
		ALBEDO = mix(glass, mix(COLOR.rgb, vec3(0.82), 0.45), frame);
		if (night > 0.5) {
			float lit = mix(0.40, step(0.50, roll) * mix(0.55, 1.0, fract(roll * 7.0)), clear);
			EMISSION = mix(vec3(1.0, 0.80, 0.50), vec3(0.78, 0.90, 1.0), step(0.6, fract(roll * 17.0))) * lit * (1.0 - frame) * 0.75;
		}
	} else if (night > 0.5 && kind > 0.5) {
		if (kind < 1.5) {
			vec2 room = floor(vec2(at.x + at.z, at.y) / vec2(2.3, 2.9));
			float roll = hash(room);
			EMISSION = mix(vec3(1.0, 0.72, 0.36), vec3(0.80, 0.90, 1.0), step(0.86, fract(roll * 17.0))) * step(0.42, roll) * mix(0.45, 1.0, fract(roll * 7.0));
		} else {
			EMISSION = COLOR.rgb * vec3(1.0, 0.80, 0.52) * mix(0.60, 0.95, small.g);
		}
	}
	if (snowy > 0.5) {  // 위를 보는 면에 눈이 쌓인다
		float cap = smoothstep(0.45, 0.62, facing.y + (small.g - 0.5) * 0.25);
		ALBEDO = mix(ALBEDO, vec3(0.80, 0.85, 0.93) * mix(0.92, 1.05, small.r), cap);
		EMISSION *= 1.0 - cap;
	}
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
" + HAZE + "}")
		m.set_shader_parameter("grain", texture("grain"))
		_materials["solid"] = m
	return _materials["solid"]


## 건물에 붙은 전광판. 색 물결이 천천히 흐르고 몇 초마다 그림이 바뀐다.
static func screen(seed_value: float) -> Material:
	var m := ShaderMaterial.new()
	m.shader = _shader("screen", "render_mode unshaded, cull_disabled, shadows_disabled;
uniform float seed;
void fragment() {
	float clock = TIME * 0.21 + seed;
	float scene = floor(clock);
	float part = fract(clock);
	vec3 a = 0.52 + 0.42 * cos(6.283 * (vec3(0.00, 0.33, 0.67) + scene * 0.37 + seed));
	vec3 b = 0.52 + 0.42 * cos(6.283 * (vec3(0.12, 0.42, 0.80) + scene * 0.61 + seed));
	float wave = UV.y + 0.17 * sin(UV.x * 5.0 + TIME * 1.3 + scene) + 0.09 * sin(UV.x * 11.0 - TIME * 0.9);
	vec3 c = mix(a, b, smoothstep(0.30, 0.70, wave));
	float ring = length((UV - vec2(0.15 + 0.7 * part, 0.45)) * vec2(1.5, 1.0));
	c = mix(c, vec3(1.0), 0.22 * smoothstep(0.23, 0.20, ring) * smoothstep(0.13, 0.16, ring));
	ALBEDO = c * smoothstep(0.0, 0.05, part);
}")
	m.set_shader_parameter("seed", seed_value)
	return m


## 바다와 강. 잔물결에 하늘과 해가 비친다.
static func water(deep: Color, shallow: Color, sun: Vector3) -> Material:
	var m := ShaderMaterial.new()
	m.shader = _shader("water", "render_mode unshaded, shadows_disabled, cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color;
uniform vec3 shallow : source_color;
uniform vec3 sun;
global uniform vec3 mood;
global uniform float wet;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 away = world - CAMERA_POSITION_WORLD;
	float far = length(away);
	vec2 p = world.xz * 0.035;
	vec2 a = texture(grain, p + vec2(TIME * 0.011, TIME * 0.006)).gr;
	vec2 b = texture(grain, p.yx * 1.9 - vec2(TIME * 0.014, 0.0)).gr;
	vec2 tilt = (a + b - 1.0) * mix(0.55, 0.10, clamp(far / 700.0, 0.0, 1.0));
	vec3 n = normalize(vec3(tilt.x, 1.0, tilt.y));
	vec3 view = away / far;
	vec3 r = reflect(view, n);
	float glance = pow(1.0 - clamp(dot(-view, n), 0.0, 1.0), 3.0);
	vec3 sky = mix(vec3(0.62, 0.80, 0.90), vec3(0.08, 0.30, 0.70), clamp(r.y * 1.6, 0.0, 1.0));
	vec3 body = mix(shallow, deep, clamp(far / 420.0 + a.x * 0.4 - 0.2, 0.0, 1.0));
	float glint = pow(max(dot(r, sun), 0.0), 220.0);
	float crest = smoothstep(0.64, 0.74, a.x * 0.5 + b.x * 0.5) * (1.0 - clamp(far / 320.0, 0.0, 1.0));
	ALBEDO = mix(body, sky, clamp(glance * 0.85 + 0.06, 0.0, 0.8)) + vec3(1.0, 0.93, 0.78) * glint * 0.8 * (1.0 - wet) + vec3(0.30) * crest;
	ALBEDO *= mix(mood, vec3(1.0), glint * 0.35 * (1.0 - wet));
	ALBEDO = mix(ALBEDO, dot(ALBEDO, vec3(0.3, 0.6, 0.1)) * vec3(0.80, 0.92, 1.0), 0.75 * wet);  // 흐린 날의 잿빛 물
}")
	m.set_shader_parameter("grain", texture("grain"))
	m.set_shader_parameter("deep", deep)
	m.set_shader_parameter("shallow", shallow)
	m.set_shader_parameter("sun", sun)
	return m


## 먼 나무 하나를 그리는 사각형. 칸 번호(가로, 세로, 좌우 뒤집기)는 인스턴스마다 준다.
static func far_tree_quad() -> Mesh:
	if _far_quad:
		return _far_quad
	var m := ShaderMaterial.new()
	m.shader = _shader("far_tree", "render_mode unshaded, cull_disabled, shadows_disabled, world_vertex_coords;
" + HAZE_VALUES + "uniform sampler2D trees : filter_linear_mipmap;
uniform vec2 cells;
global uniform vec3 mood;
varying vec2 at;
void vertex() {
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	VERTEX = MODEL_MATRIX[3].xyz + (right * (UV.x - 0.5) + vec3(0.0, 1.0 - UV.y, 0.0)) * size;
	float u = INSTANCE_CUSTOM.z > 0.5 ? 1.0 - UV.x : UV.x;
	at = (INSTANCE_CUSTOM.xy + mix(vec2(0.01), vec2(0.99), vec2(u, UV.y))) / cells;
}
void fragment() {
	vec4 c = texture(trees, at);
	if (c.a < 0.35) discard;
	ALBEDO = c.rgb * COLOR.rgb * mood;
" + HAZE + "}")
	m.set_shader_parameter("trees", texture("trees"))
	m.set_shader_parameter("cells", Vector2(TREES.size(), Flora.VARIANTS))
	var quad := QuadMesh.new()
	quad.center_offset = Vector3(0, 0.5, 0)
	quad.material = m
	_far_quad = quad
	return quad


static func _shader(id: String, code: String) -> Shader:
	var key := "shader_" + id
	if not _materials.has(key):
		var holder := ShaderMaterial.new()
		holder.shader = Shader.new()
		holder.shader.code = "shader_type spatial;\n" + code
		_materials[key] = holder
	return (_materials[key] as ShaderMaterial).shader
