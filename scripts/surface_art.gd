class_name SurfaceArt
extends RefCounted
## 노면, 땅, 건물, 물, 먼 나무의 재질. 그림은 모두 tools/bake_textures.gd로 직접 만든 것이라 권리 문제가 없다.

## 먼 나무 그림(trees.png)의 가로 칸 순서.
const TREES: Array[String] = ["maple", "pine", "spruce", "birch"]

static var _textures: Dictionary[String, Texture2D] = {}
static var _materials: Dictionary[String, Material] = {}
static var _far_quad: Mesh


static func texture(id: String) -> Texture2D:
	if not _textures.has(id):
		var image := (load("res://assets/textures/%s.png" % id) as Texture2D).get_image()
		image.generate_mipmaps()
		_textures[id] = ImageTexture.create_from_image(image)
	return _textures[id]


## 도로용 재질. u는 도로를 가로지르고 v는 길이 방향으로 12m마다 반복한다.
static func road(surface: String) -> Material:
	var id := "road_" + surface
	if not _materials.has(id):
		var m := StandardMaterial3D.new()
		m.albedo_texture = texture(id)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = 1.0
		m.metallic_specular = 0.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials[id] = m
	return _materials[id]


## 땅과 산비탈. 정점 색에 풀 무늬를 입히고, 가파른 곳은 rock 색의 바위로 바꾼다.
static func ground(rock: Color, scale := 0.13) -> Material:
	var m := ShaderMaterial.new()
	m.shader = _shader("ground", "render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 rock : source_color;
uniform float scale;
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
	ALBEDO = mix(grass, stone, steep);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}")
	m.set_shader_parameter("grain", texture("grain"))
	m.set_shader_parameter("rock", rock)
	m.set_shader_parameter("scale", scale)
	return m


## 건물과 소품. 단색 면에 때와 알갱이를 입혀 플라스틱처럼 보이지 않게 한다.
static func solid() -> Material:
	if not _materials.has("solid"):
		var m := ShaderMaterial.new()
		m.shader = _shader("solid", "render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 at;
varying vec3 facing;
void vertex() { at = VERTEX; facing = abs(NORMAL); }
void fragment() {
	vec2 uv = facing.y > max(facing.x, facing.z) ? at.xz : (facing.x > facing.z ? at.zy : at.xy);
	vec3 small = texture(grain, uv * 0.31).rgb;
	float wide = texture(grain, uv * vec2(0.052, 0.027)).g;
	ALBEDO = COLOR.rgb * mix(0.74, 1.20, small.r) * mix(0.78, 1.20, wide);
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
}")
		m.set_shader_parameter("grain", texture("grain"))
		_materials["solid"] = m
	return _materials["solid"]


## 바다와 강. 잔물결에 하늘과 해가 비친다.
static func water(deep: Color, shallow: Color, sun: Vector3) -> Material:
	var m := ShaderMaterial.new()
	m.shader = _shader("water", "render_mode unshaded, shadows_disabled, cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color;
uniform vec3 shallow : source_color;
uniform vec3 sun;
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
	ALBEDO = mix(body, sky, clamp(glance * 0.85 + 0.06, 0.0, 0.8)) + vec3(1.0, 0.93, 0.78) * glint * 0.8 + vec3(0.30) * crest;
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
uniform sampler2D trees : filter_linear_mipmap;
uniform vec2 cells;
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
	ALBEDO = c.rgb * COLOR.rgb;
}")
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
