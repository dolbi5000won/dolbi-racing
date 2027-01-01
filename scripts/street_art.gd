class_name StreetArt
extends RefCounted
## 네온 밤거리의 재질: 외벽, 창문, 가게 안, 간판, 전광판, 빛무리, 젖은 길, 울타리.
## 거리의 빛은 StreetKit이 미리 셈해 꼭짓점 빛깔(StreetBatch)에 담아 두므로, 길바닥 말고는 전등을 켜지 않고 그린다.

## 외벽의 종류(extra.x).
enum Wall { PLAIN, BRICK, TILE, PANEL, PLASTER, RIB, FAR, STRIPE }
## 바닥의 종류(extra.y).
enum Floor { ROAD, PAVING, KERB }

## 이 렌더러는 셰이더가 내놓은 값을 화면 밝기로 그대로 쓴다. 그래서 빛은 선형으로 셈하고, 마지막에 이 곡선을 거쳐 내놓는다.
## 곡선은 오프닝 영상(opening/film.js)과 같아서, 아주 밝은 네온도 제 빛깔을 지키며 하얘진다. undevelop은 거꾸로 어림한 것이다.
const FILM := "vec3 develop(vec3 c) {
	c = mat3(vec3(0.842479, 0.042328, 0.042376), vec3(0.078434, 0.878469, 0.078434), vec3(0.079224, 0.079166, 0.879143)) * (c * 1.6);
	c = clamp((log2(max(c, vec3(0.0000001))) + 12.47393) / 16.5, 0.0, 1.0);
	vec3 a = c * c, b = a * a;
	c = 15.5 * b * a - 40.14 * b * c + 31.96 * b - 6.868 * a * c + 0.4298 * a + 0.1191 * c - 0.00232;
	c = pow(max(c, vec3(0.0)), vec3(1.16));
	c = mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, 1.32);
	return clamp(mat3(vec3(1.196879, -0.052897, -0.052972), vec3(-0.098021, 1.151903, -0.098043), vec3(-0.099030, -0.098961, 1.151074)) * c, 0.0, 1.0);
}
vec3 undevelop(vec3 c) { return 0.122 * pow(c, vec3(1.10)) / pow(vec3(1.08) - c, vec3(1.70)); }
// 그림의 색을 빛의 세기로 바꾼다.
vec3 ink(vec3 c) { return pow(c, vec3(2.2)); }
"
const HEAD := FILM + "global uniform vec3 haze_low;
global uniform vec3 haze_high;
global uniform float haze;
varying vec3 light;
varying flat vec4 extra;
varying vec3 world;
varying flat vec3 face;
float rnd(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
// x에서 a부터 b까지의 띠를 화소 크기 w로 뭉갠 값. 멀어져도 자글거리지 않는다.
float band(float x, float a, float b, float w) { return clamp((min(x + w * 0.5, b) - max(x - w * 0.5, a)) / w, 0.0, 1.0); }
// 되풀이되는 띠. period마다 on만큼 켜진다.
float bands(float x, float period, float on, float w) {
	float a = x - w * 0.5, b = x + w * 0.5;
	return ((floor(b / period) * on + min(mod(b, period), on)) - (floor(a / period) * on + min(mod(a, period), on))) / w;
}
"
## StreetBatch가 담은 값을 꺼낸다. 8.0은 StreetBatch.BRIGHT다.
const UNPACK := "	light = COLOR.rgb * COLOR.rgb * 8.0;
	extra = CUSTOM0;
	world = VERTEX;
	face = NORMAL;
"
const AIR := "	float lift = clamp(-(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).y, 0.0, 1.0);
	FOG = vec4(pow(mix(haze_low, haze_high, smoothstep(0.0, 0.35, lift)) * 0.6, vec3(0.4545)), 1.0 - exp(-length(VERTEX) * haze));
"
const PLAIN_VERTEX := "void vertex() {
" + UNPACK + "}
"

static var _books: Dictionary[String, Dictionary] = {}
## 쓸 간판 그림 묶음: neon은 네온 밤거리와 한강, world는 도시마다 글자가 다른 월드투어. 풍경을 만들기 전에 정한다.
static var edition := "neon"
static var _trees: Dictionary[int, ArrayMesh] = {}


## 간판과 가게 안 그림의 자리와 빛깔(config/neon_signs.json, world_signs.json). tools/bake_signs.mjs가 만든다.
static func book() -> Dictionary:
	if not _books.has(edition):
		_books[edition] = Tuning.read_json("res://config/%s_signs.json" % edition)
	return _books[edition]


static func spot(sheet: String, id: String) -> Vector4:
	var r: Array = book()[sheet][id]["rect"]
	return Vector4(r[0], r[1], r[2], r[3])


## 그림이 내는 빛의 평균 색(선형).
static func mean(sheet: String, id: String) -> Color:
	var c: Array = book()[sheet][id]["light"]
	return Color(c[0], c[1], c[2])


## 건물 외벽. uv는 벽 위의 미터.
static func wall() -> Material:
	return _keep("wall", "render_mode unshaded, shadows_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
" + HEAD + PLAIN_VERTEX + "void fragment() {
	vec2 w = max(fwidth(UV), vec2(0.0001));
	float kind = extra.x;
	vec3 stain = texture(grain, UV * vec2(0.13, 0.021) + extra.y * 0.137).rgb;
	vec3 c = light;
	if (kind > 0.5) c *= 0.55 + 0.75 * stain.g + 0.20 * (texture(grain, UV * 0.45 + extra.y * 0.31).r - 0.5);
	if (kind > 6.5) {
		c *= mix(1.0, 0.16, bands(UV.x, 0.64, 0.32, w.x));
	} else if (kind > 5.5) {
		vec2 id = floor(UV / vec2(3.1, 3.3));
		vec2 q = UV - id * vec2(3.1, 3.3);
		float pane = band(q.x, 0.45, 2.65, w.x) * band(q.y, 1.0, 2.5, w.y);
		float r = rnd(id + extra.y * 7.3);
		vec3 hue = mix(vec3(1.0, 0.68, 0.36), vec3(0.70, 0.86, 1.0), step(0.62, fract(r * 57.0)));
		float soft = smoothstep(0.8, 2.6, max(w.x, w.y));
		c = mix(c, vec3(0.004), pane * (1.0 - soft)) + mix(hue * step(0.70, r) * (0.10 + 0.50 * fract(r * 91.0)) * pane, vec3(0.016, 0.012, 0.011), soft);
	} else if (kind > 4.5) {
		float rib = fract(UV.y / 0.09);
		c *= mix(0.45 + 0.55 * smoothstep(0.0, 0.35, rib), 0.85, smoothstep(0.02, 0.09, w.y));
	} else if (kind > 2.5 && kind < 3.5) {
		c *= 1.0 - 0.6 * max(bands(UV.x, 1.2, 0.025, w.x), bands(UV.y, 0.7, 0.025, w.y));
	} else if (kind > 1.5 && kind < 2.5) {
		c *= 1.0 - 0.45 * max(bands(UV.x, 0.3, 0.014, w.x), bands(UV.y, 0.15, 0.014, w.y));
	} else if (kind > 0.5 && kind < 1.5) {
		float row = floor(UV.y / 0.085);
		float shift = mod(row, 2.0) * 0.115;
		float joint = max(bands(UV.y, 0.085, 0.013, w.y), bands(UV.x + shift, 0.23, 0.013, w.x) * (1.0 - smoothstep(0.02, 0.1, w.y)));
		float each = rnd(vec2(floor((UV.x + shift) / 0.23), row) + extra.y);
		c *= mix(0.70 + 0.6 * each, 1.0, smoothstep(0.04, 0.2, max(w.x, w.y))) * (1.0 - 0.5 * joint);
	}
	ALBEDO = develop(c);
" + AIR + "}", {"grain": SurfaceArt.texture("grain")})


## 위층 창문. 창 너머에 깊이가 있는 방이 보인다. extra는 [너비, 높이, 씨앗, 유리 벽인지], 빛깔은 방에 켜 둔 불이다.
static func window() -> Material:
	return _keep("window", "render_mode unshaded, shadows_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
" + HEAD + PLAIN_VERTEX + "void fragment() {
	vec3 ray = normalize(world - CAMERA_POSITION_WORLD);
	float size = extra.x, tall = extra.y, seed = extra.z;
	vec3 d = vec3(dot(ray, vec3(face.z, 0.0, -face.x)), ray.y, max(-dot(ray, face), 0.02));
	float w = max(fwidth(UV.x), fwidth(UV.y));
	float r1 = rnd(vec2(seed * 91.7, 3.1)), r2 = rnd(vec2(seed * 47.3, 9.2)), r3 = rnd(vec2(seed * 13.9, 5.7));
	// 창 너머 방의 벽, 천장, 바닥 가운데 먼저 닿는 곳을 찾는다.
	float deep = mix(2.6, 4.6, r1);
	vec3 low = vec3(-0.5 - r2, -1.0, 0.0), high = vec3(size + 0.5 + r3, tall + 0.42, deep);
	vec3 at = vec3(UV, 0.0);
	vec3 reach = (mix(low, high, step(vec3(0.0), d)) - at) / d;
	reach = mix(vec3(1000.0), reach, step(vec3(0.0001), reach));
	float hit = min(min(reach.x, reach.y), reach.z);
	vec3 q = at + d * hit;
	vec3 paint = mix(vec3(0.62, 0.55, 0.46), vec3(0.50, 0.56, 0.60), r2);
	vec3 room = paint * mix(0.75, 0.45, q.z / deep);
	if (hit == reach.z) {
		float thing = rnd(floor(vec2(q.x * 1.1 + seed * 20.0, q.y * 1.3)) + seed * 30.0);
		room = paint * (0.42 + 0.35 * smoothstep(-1.0, 2.0, q.y)) * mix(1.0, 0.25 + 0.6 * fract(thing * 17.0), step(0.52, thing) * step(q.y, 1.3));
	} else if (hit == reach.y) {
		room = d.y > 0.0 ? vec3(0.24) + vec3(3.4) * band(mod(q.x + 0.4, 1.6), 0.5, 0.78, 0.06) * band(mod(q.z, 1.8), 0.35, 1.45, 0.06) : paint * 0.32;
	}
	room *= mix(1.0, 0.72, clamp(q.z / deep, 0.0, 1.0));
	// 블라인드와 커튼
	float drop = tall * (1.0 - smoothstep(0.35, 0.9, r3) * 0.9);
	room = mix(room, vec3(0.42, 0.40, 0.36) * (0.74 + 0.26 * mix(sin(UV.y * 70.0) * 0.5 + 0.5, 0.5, smoothstep(0.02, 0.08, w))), 0.86 * step(drop, UV.y));
	room = mix(room, vec3(0.46, 0.40, 0.33) * (0.8 + 0.2 * sin(UV.x * 26.0)), 0.8 * step(0.72, r1) * step(size * 0.5 * r2 + 0.2, abs(UV.x - size * 0.5)));
	room = mix(room, vec3(0.36, 0.34, 0.31), smoothstep(0.12, 0.6, w));
	vec3 c = room * light * 1.25;
	// 유리에 비친 길 건너편의 불빛
	float glance = 0.045 + 0.955 * pow(1.0 - clamp(d.z, 0.0, 1.0), 5.0);
	vec3 back = reflect(ray, face);
	float spark = texture(grain, vec2(dot(world.xz + back.xz * 7.0, vec2(0.021)), (world.y + back.y * 7.0) * 0.05)).g;
	c = mix(c, vec3(0.34, 0.21, 0.22) * smoothstep(0.35, 0.80, spark) + haze_low, max(glance, 0.09)) + vec3(0.002, 0.002, 0.003);
	float rim = min(min(UV.x, size - UV.x), min(UV.y, tall - UV.y));
	rim = min(rim, abs(UV.x - size * 0.5) + 0.02);
	c = mix(vec3(0.010, 0.010, 0.012), c, smoothstep(0.05 - w, 0.05 + w, rim));
	ALBEDO = develop(c);
" + AIR + "}", {"grain": SurfaceArt.texture("grain")})


## 1층 가게 안. 유리 너머로 깊이가 있는 가게가 보인다. extra는 [너비, 높이, 씨앗, 가게 종류].
static func room() -> Material:
	if _has("room"):
		return SurfaceArt._materials["street_room"]
	var kinds := room_kinds()
	var backs := PackedVector4Array()
	var fronts := PackedVector4Array()
	for id: String in kinds:
		backs.append(spot("rooms", id))
		fronts.append(spot("rooms", kinds[id]))
	return _keep("room", "render_mode unshaded, shadows_disabled;
uniform sampler2D rooms : source_color, repeat_disable, filter_linear_mipmap;
uniform vec4 back_at[%d];
uniform vec4 front_at[%d];
varying flat vec4 inside;
varying flat vec4 before;
" % [backs.size(), fronts.size()] + HEAD + "void vertex() {
" + UNPACK + "	inside = back_at[int(CUSTOM0.w + 0.5)];
	before = front_at[int(CUSTOM0.w + 0.5)];
}
// 그림에서 p(아래가 0) 자리의 색. 옆으로는 거울처럼 되풀이한다.
vec4 look(sampler2D sheet, vec4 r, vec2 p, float blur) {
	p.x = 1.0 - abs(1.0 - mod(p.x, 2.0));
	p = clamp(p, 0.004, 0.996);
	vec4 c = textureGrad(sheet, vec2(mix(r.x, r.z, p.x), mix(r.w, r.y, p.y)), vec2(blur, 0.0), vec2(0.0, blur));
	return vec4(ink(c.rgb), c.a);
}
void fragment() {
	vec3 ray = normalize(world - CAMERA_POSITION_WORLD);
	float size = extra.x, tall = extra.y, seed = extra.z;
	vec3 d = vec3(dot(ray, vec3(face.z, 0.0, -face.x)), ray.y, max(-dot(ray, face), 0.02));
	float w = max(fwidth(UV.x), fwidth(UV.y));
	float deep = 2.7 + 1.8 * fract(seed * 7.0);
	vec3 low = vec3(-0.1, 0.0, 0.0), high = vec3(size + 0.1, tall + 0.05, deep);
	vec3 at = vec3(UV, 0.0);
	vec3 reach = (mix(low, high, step(vec3(0.0), d)) - at) / d;
	reach = mix(vec3(1000.0), reach, step(vec3(0.0001), reach));
	float hit = min(min(reach.x, reach.y), reach.z);
	vec3 q = at + d * hit;
	float wide = tall * 2.0;
	float shift = seed * 0.6;
	float blur = w / wide * 0.33;
	float lamp = 0.75 + 0.45 * smoothstep(0.0, tall, q.y);
	vec3 c;
	if (hit == reach.z) c = look(rooms, inside, vec2(q.x / wide + shift, q.y / tall), blur).rgb * lamp;
	else if (hit == reach.y && d.y > 0.0) {
		float tube = band(mod(q.x + seed, 1.7), 0.6, 0.9, 0.05) * band(mod(q.z, 1.5), 0.2, 1.3, 0.05);
		c = look(rooms, inside, vec2(0.5, 0.97), 0.02).rgb * 0.9 + vec3(1.0, 0.94, 0.84) * 2.6 * tube;
	} else if (hit == reach.y) c = look(rooms, inside, vec2(q.x / wide + shift, 0.04 + 0.1 * (1.0 - q.z / deep)), 0.01).rgb * vec3(0.55, 0.50, 0.46);
	else c = look(rooms, inside, vec2((q.x > 1.0 ? size : 0.0) / wide + shift + q.z * 0.16, q.y / tall), blur * 1.5).rgb * lamp * 0.72;
	// 유리 가까이에 선 손님과 탁자
	float near = 0.9 + 0.7 * fract(seed * 13.0);
	vec3 card = at + d * (near / d.z);
	if (near / d.z < hit && card.y > 0.0 && card.y < tall * 0.8) {
		vec4 s = look(rooms, before, vec2(card.x / wide + seed, card.y / (tall * 0.8)), blur);
		c = mix(c, s.rgb * 0.62, s.a);
	}
	c *= light * mix(1.12, 0.9, clamp(q.z / deep, 0.0, 1.0));
	float glance = 0.04 + 0.96 * pow(1.0 - clamp(d.z, 0.0, 1.0), 5.0);
	c = mix(c, vec3(0.16, 0.10, 0.11) + haze_low, glance);
	// 문틀과 유리 사이의 기둥
	float each = size / max(floor(size / 1.5 + 0.5), 1.0);
	float post = abs(mod(UV.x + each * 0.5, each) - each * 0.5);
	float rim = min(min(post, abs(UV.y - 2.32)), min(UV.y, tall - UV.y));
	c = mix(vec3(0.012, 0.011, 0.011), c, smoothstep(0.030 - w, 0.030 + w, rim));
	ALBEDO = develop(c);
" + AIR + "}", {"rooms": SurfaceArt.texture("neon_rooms"), "back_at": backs, "front_at": fronts})


## 가게 종류마다 유리 가까이에 세울 그림. 차례가 곧 room 재질의 번호다.
static func room_kinds() -> Dictionary:
	var kinds := {}
	for shop: Dictionary in book()["shops"]:
		kinds[shop["room"]] = shop["front"]
	return kinds


## 불이 켜진 간판. extra는 그림의 가장자리로, 넘치는 자리는 가장자리 색으로 채운다. 빛깔의 a가 1보다 작으면 이따금 깜빡인다.
static func sign_board() -> Material:
	return _keep("sign_" + edition, "render_mode unshaded, shadows_disabled;
uniform sampler2D signs : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
varying flat float steady;
" + HEAD + "void vertex() {
" + UNPACK + "	steady = COLOR.a;
}
void fragment() {
	vec2 at = clamp(UV, extra.xy + 0.0004, extra.zw - 0.0004);
	vec3 c = ink(textureGrad(signs, at, dFdx(UV), dFdy(UV)).rgb) * light;
	float beat = rnd(vec2(floor(TIME * 13.0), steady * 91.0));
	c *= mix(1.0, 0.35, step(steady, 0.99) * step(0.80, beat) * step(0.55, fract(TIME * 0.11 + steady * 7.0)));
	ALBEDO = develop(c);
" + AIR + "}", {"signs": SurfaceArt.texture(edition + "_signs")})


## 건물에 단 큰 전광판. 몇 초마다 다음 광고로 넘어간다. extra는 [너비, 높이, 씨앗, 첫 광고].
static func screen() -> Material:
	var id := "screen_" + edition
	if _has(id):
		return SurfaceArt._materials["street_" + id]
	var spots := PackedVector4Array()
	for name: String in book()["screens"]:
		spots.append(spot("screens", name))
	var turns := spots.size() if edition == "neon" else 3  # 월드투어에서는 그 도시의 광고 세 장만 돌아간다
	return _keep(id, "render_mode unshaded, shadows_disabled;
uniform sampler2D ads : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec4 ad_at[%d];
" % spots.size() + HEAD + PLAIN_VERTEX + "vec3 ad(float n, vec2 p, vec2 dx, vec2 dy) {
	vec4 r = ad_at[int(extra.w + 0.5) + int(mod(n, %d.0))];
	return ink(textureGrad(ads, mix(r.xy, r.zw, clamp(p, 0.003, 0.997)), dx * (r.zw - r.xy), dy * (r.zw - r.xy)).rgb);
}
void fragment() {
	vec2 p = vec2(UV.x / extra.x, 1.0 - UV.y / extra.y);
	vec2 dx = dFdx(p), dy = dFdy(p);
	float clock = TIME / 5.0 + extra.z;
	float n = floor(clock);
	float turn = smoothstep(0.90, 1.0, fract(clock));
	vec3 c = p.x > 1.0 - turn ? ad(n + 1.0, p + vec2(turn - 1.0, 0.0), dx, dy) : ad(n, p + vec2(turn, 0.0), dx, dy);
	// 가까이에서는 알알이 박힌 등이 보인다.
	vec2 w = max(fwidth(UV), vec2(0.0001));
	float dots = bands(UV.x, 0.05, 0.036, w.x) * bands(UV.y, 0.05, 0.036, w.y) / (0.72 * 0.72);
	float rim = min(min(UV.x, extra.x - UV.x), min(UV.y, extra.y - UV.y));
	c = (c + 0.004) * light * mix(dots, 1.0, smoothstep(0.02, 0.05, max(w.x, w.y))) * step(0.12, rim);
	ALBEDO = develop(c);
" % turns + AIR + "}", {"ads": SurfaceArt.texture(edition + "_screens"), "ad_at": spots})


## 간판 둘레의 벽과 공기에 번진 빛. uv는 가운데에서 잰 미터, extra는 [간판의 반 너비, 반 높이, 번지는 거리].
static func halo() -> Material:
	return _keep("halo", "render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, cull_disabled;
" + HEAD + PLAIN_VERTEX + "void fragment() {
	float far = length(max(abs(UV) - extra.xy, vec2(0.0))) / extra.z;
	float soft = max(1.0 - far, 0.0);
	ALBEDO = develop(light * soft * soft / (1.0 + 26.0 * far * far));  // 가운데가 또렷하고 꼬리가 긴 번짐
	ALPHA = max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b));  // 밝은 곳에 겹쳐도 하얗게 타지 않는다
	FOG = vec4(vec3(0.0), 1.0 - exp(-length(VERTEX) * haze * 1.4));
}", {})


## 스스로 빛나는 등과 네온관.
static func bulb() -> Material:
	return _keep("bulb", "render_mode unshaded, shadows_disabled;
" + HEAD + PLAIN_VERTEX + "void fragment() {
	if (extra.x > 0.5 && length(UV - 0.5) > 0.5) discard;  // 둥근 등
	ALBEDO = develop(light);
" + AIR + "}", {})


## 차 밑의 그늘과, 젖은 길에 번진 뒷등과 앞등. 길바닥에 맞춰 놓으면, 멀리서도 길에 묻히지 않게 조금 띄워 그린다.
static func car_glow() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(5.0, 12.0)
	node.mesh = sheet
	node.add_to_group("car_glow")
	node.material_override = _keep("car_glow", "render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled;
varying vec2 at;
void vertex() {
	at = (UV - 0.5) * vec2(5.0, 12.0);
	VERTEX.y += 0.02 + 0.0006 * distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec2 out_of = max(abs(at) - vec2(0.62, 1.70), vec2(0.0));
	ALPHA = 0.82 * (1.0 - smoothstep(0.0, 0.55, length(out_of)));
	vec2 tail = vec2(abs(at.x) - 0.55, at.y - 2.7), nose = vec2(abs(at.x) - 0.5, at.y + 3.4);
	ALBEDO = vec3(0.50, 0.035, 0.03) * exp(-tail.x * tail.x * 5.0 - tail.y * tail.y * 1.3) * step(1.7, at.y)
		+ vec3(0.26, 0.23, 0.18) * exp(-nose.x * nose.x * 2.4 - nose.y * nose.y * 0.55) * step(at.y, -1.7);
}", {})
	return node


## 멀리서 빛나는 남산과 서울타워. 안개에 묻히지 않는다.
static func beacon() -> Material:
	return _keep("beacon", "render_mode unshaded, shadows_disabled, cull_disabled;
global uniform vec3 haze_low;
global uniform vec3 haze_high;
void fragment() {
	float high = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y;
	float lit = smoothstep(146.0, 150.0, high);
	vec3 hill = pow(mix(haze_low, haze_high, smoothstep(0.0, 0.35, -(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).y)) * 0.24, vec3(0.4545));
	vec3 tower = mix(vec3(0.05, 0.42, 0.62), vec3(0.25, 0.85, 0.95), dot(COLOR.rgb, vec3(0.33))) * mix(0.55, 1.05, smoothstep(150.0, 205.0, high));
	ALBEDO = mix(hill, tower, lit);
	FOG = vec4(0.0);
}", {})


## 밤의 건물과 소품(MeshBatch). 거리의 불빛은 아래층에만 닿고, 창문은 방마다 켜지고 꺼진다. 먼 창문은 고르게 섞여 자글거리지 않는다.
## 면의 uv.x: 0 맨 벽, 1 층마다 한 줄인 유리창, 2 조명을 비추는 명소와 다리, 3 유리 외벽, 4 아파트 벽, 5 매끈한 금속판, 6 스스로 빛나는 안내판,
## 7 푸른 조명을 비추는 탑, 8 금빛 유리 외벽.
## 9 제 빛깔대로 조명을 비추는 세계의 명소, 11 스스로 빛나는 것. 이 둘은 uv.y가 밝기다.
static func mass() -> Material:
	return _keep("mass", "render_mode unshaded, shadows_disabled, cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
" + HEAD + "varying vec3 curve;
varying float across;
varying flat float row;
varying flat float who;
void vertex() {
	light = ink(COLOR.rgb);
	extra = vec4(UV, 0.0, 0.0);
	world = VERTEX;
	face = NORMAL;
	curve = NORMAL;
	across = dot(VERTEX.xz, vec2(-NORMAL.z, NORMAL.x));
	row = VERTEX.y;
	who = dot(COLOR.rgb, vec3(17.0, 31.0, 53.0)) + floor(NORMAL.x * 4.0) + floor(NORMAL.z * 4.0) * 3.0;
}
// 방 하나의 불빛. 어두운 방이 많고 밝은 방은 드물다. on은 켜진 방의 비율, cool은 흰 등의 비율.
vec3 room_light(vec2 id, float on, float cool) {
	float r = rnd(id);
	float t = fract(r * 57.3);
	vec3 hue = t < cool ? vec3(0.76, 0.89, 1.0) : (t < cool + 0.32 ? vec3(1.0, 0.88, 0.70) : vec3(1.0, 0.64, 0.32));
	return hue * (0.09 + 0.62 * pow(fract(r * 91.7), 2.4)) * step(1.0 - on, fract(r * 13.1));
}
void fragment() {
	float kind = extra.x;
	vec3 n = normalize(curve);
	vec2 at = abs(n.y) > 0.7 ? world.xz : vec2(across, world.y);
	float stain = mix(texture(grain, at * vec2(0.17, 0.052)).g, texture(grain, at * 0.33).r, 0.45);
	float low = exp(-max(world.y + 0.6, 0.0) * 0.085);
	vec3 street = vec3(0.020, 0.018, 0.029) + vec3(0.135, 0.092, 0.060) * low * (1.0 - 0.7 * max(n.y, 0.0));
	vec3 c = light * street * mix(0.78, 1.18, stain);
	vec3 ray = normalize(world - CAMERA_POSITION_WORLD);
	float glance = 0.05 + 0.95 * pow(1.0 - abs(dot(ray, n)), 5.0);
	vec3 dark_glass = vec3(0.005, 0.006, 0.010) + haze_low * 0.5 * glance + vec3(0.05, 0.03, 0.02) * low;
	if (kind > 10.5) {
		c = light * extra.y;
	} else if (kind > 8.5) {
		// 조명은 아래의 앞쪽에서 비춘다. 면의 방향에 따라 밝기가 갈려 밤에도 덩어리가 읽힌다.
		if (dot(n, ray) > 0.0) n = -n;
		float lamp = 0.5 + 0.5 * dot(vec3(abs(n.x), n.y, abs(n.z)), normalize(vec3(0.82, -0.42, 0.50)));
		float fill = 0.5 + 0.5 * dot(n, normalize(vec3(-0.70, 0.10, 0.50)));
		c = light * (vec3(1.0, 0.80, 0.54) * pow(lamp, 2.6) * 0.85 * mix(1.25, 0.72, smoothstep(0.0, 70.0, world.y)) + vec3(0.26, 0.34, 0.62) * fill * 0.16 + 0.015) * mix(0.72, 1.12, stain) * extra.y;
	} else if (kind > 7.5 || (kind > 2.5 && kind < 3.5)) {
		vec2 cell = vec2(across / 1.6, world.y / 3.6);
		vec2 w = max(fwidth(cell), vec2(0.0005));
		float frame = max(bands(cell.x, 1.0, 0.07, w.x) * 0.75, bands(cell.y, 1.0, 0.20, w.y));
		float storey = floor(cell.y - 0.1);  // 창틀 가운데에서 층을 나눠야 이웃 층의 불빛이 새지 않는다
		float busy = rnd(vec2(storey, floor(who)));
		float on = busy > 0.78 ? 0.92 : (busy > 0.42 ? 0.34 : 0.07);
		vec3 lit = room_light(vec2(floor(across / 6.4 + busy * 5.0), storey + floor(who) * 7.0), on, 0.42) * mix(0.75, 1.2, fract(cell.y));
		lit = mix(lit, vec3(0.085, 0.080, 0.070), smoothstep(0.25, 0.75, max(w.x * 0.25, w.y)));
		c = mix(dark_glass + lit, c * 0.8, frame);
		if (kind > 7.5) c = c * 0.6 + light * vec3(1.0, 0.66, 0.30) * mix(0.62, 0.20, smoothstep(0.0, 95.0, world.y)) * (1.0 - 0.55 * frame);
	} else if (kind > 6.5) {
		c = light * vec3(0.40, 0.72, 1.0) * mix(0.85, 1.08, stain) * mix(1.0, 0.45, smoothstep(-0.3, 0.9, n.y));
	} else if (kind > 5.5) {
		c = light * 0.85;
	} else if (kind > 4.5) {
		float up = clamp(world.y / 24.0, 0.0, 1.0);
		vec3 wash = mix(vec3(0.34, 0.37, 0.46), vec3(0.045, 0.050, 0.090), sqrt(up));
		c = mix(vec3(0.54), light, 0.4) * wash * (0.85 + 0.25 * stain) + haze_low * 0.4 * glance;
	} else if (kind > 3.5) {
		vec2 cell = vec2(across / 3.6, world.y / 2.9);
		vec2 w = max(fwidth(cell), vec2(0.0005));
		float pane = bands(cell.x, 1.0, 0.80, w.x) * bands(cell.y, 1.0, 0.50, w.y);
		vec2 id = floor(cell + vec2(0.10, 0.25));
		vec3 lit = room_light(id + who, 0.52, 0.20);
		float hall = step(6.5, mod(id.x + floor(who), 8.0));  // 계단실은 층마다 같은 등이 켜져 있다
		lit = mix(lit, vec3(0.10, 0.095, 0.08), hall);
		lit = mix(lit, vec3(0.125, 0.098, 0.070), smoothstep(0.25, 0.75, max(w.x, w.y)));
		c = mix(c, dark_glass + lit, pane);
	} else if (kind > 1.5) {
		c = light * vec3(1.0, 0.74, 0.44) * mix(0.84, 1.06, stain) * (0.62 + 0.38 * smoothstep(-0.9, 0.3, n.y)) * mix(0.90, 0.50, smoothstep(8.0, 70.0, world.y));
	} else if (kind > 0.5) {
		float w = max(fwidth(across), 0.0005);
		float storey = floor(row * 3.0);
		float busy = rnd(vec2(storey, floor(who)));
		float on = busy > 0.80 ? 0.90 : (busy > 0.35 ? 0.42 : 0.10);
		vec3 lit = room_light(vec2(floor(across / 4.2 + busy * 5.0), storey), on, 0.38);
		lit = mix(lit, vec3(0.105, 0.092, 0.072), smoothstep(1.2, 4.0, w));
		c = (dark_glass + lit) * (1.0 - 0.8 * bands(across, 1.4, 0.09, w));
	}
	ALBEDO = develop(c);
" + AIR + "}", {"grain": SurfaceArt.texture("grain")})


## 밤의 땅. 꼭짓점 빛깔에 거리의 빛을 받은 땅의 색이 담겨 있다(StreetBatch.pack).
static func turf() -> Material:
	return _keep("turf", "render_mode unshaded, shadows_disabled, cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
" + HEAD + "void vertex() {
	light = COLOR.rgb * COLOR.rgb * 8.0;
	world = VERTEX;
}
void fragment() {
	float near = texture(grain, world.xz * 0.13).b;
	float wide = texture(grain, world.zx * 0.0143).g;
	ALBEDO = develop(light * mix(0.45, 1.55, near) * mix(0.7, 1.3, wide));
" + AIR + "}", {"grain": SurfaceArt.texture("grain")})


## 밤의 강. 강 건너의 불빛이 잔물결에 길게 번진다. 길에 비친 그림(StreetMirror)을 함께 쓰려고, 비친 자리를 길바닥 평면에 뒤집어 찾는다.
static func river(mirror: StreetMirror, moon: Vector3) -> Material:
	var m := _keep("river", "render_mode unshaded, shadows_disabled;
uniform sampler2D mirror : repeat_disable, filter_linear;
uniform sampler2D smeared : repeat_disable, filter_linear;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec4 floor_plane;
uniform vec3 moon;
uniform float rain;
" + HEAD + "void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 away = world - CAMERA_POSITION_WORLD;
	float far = length(away);
	vec3 view = away / far;
	vec2 p = world.xz * 0.035;
	vec2 a = texture(grain, p + vec2(TIME * 0.011, TIME * 0.006)).gr;
	vec2 b = texture(grain, p.yx * 1.9 - vec2(TIME * 0.014, 0.0)).gr;
	vec2 tilt = (a + b - 1.0) * mix(0.16, 0.035, clamp(far / 500.0, 0.0, 1.0)) * (1.0 + rain);
	vec3 n = normalize(vec3(tilt.x, 1.0, tilt.y));
	vec3 r = reflect(view, n);
	r.y = abs(r.y);
	vec3 hit = world + r * 260.0;
	hit -= 2.0 * (dot(hit, floor_plane.xyz) - floor_plane.w) * floor_plane.xyz;
	vec4 clip = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(hit, 1.0));
	vec2 seen = clip.xy / clip.w * 0.5 + 0.5;
	seen = clamp(vec2(seen.x, 1.0 - seen.y), vec2(0.002), vec2(0.998));
	vec3 soft = texture(smeared, seen).rgb;
	soft *= soft * 4.0;
	vec3 back = mix(soft, undevelop(texture(mirror, seen).rgb), 0.45);
	float glance = 0.02 + 0.98 * pow(1.0 - clamp(dot(-view, n), 0.0, 1.0), 5.0);
	vec3 c = mix(vec3(0.0022, 0.0040, 0.0065), back, glance);
	c += vec3(0.80, 0.86, 1.0) * pow(max(dot(r, moon), 0.0), 420.0) * 0.9 * (1.0 - rain);
	ALBEDO = develop(c);
" + AIR + "}", {"grain": SurfaceArt.texture("grain")})
	m.set_shader_parameter("mirror", mirror.get_texture())
	m.set_shader_parameter("smeared", mirror.smeared)
	m.set_shader_parameter("moon", moon)
	m.set_shader_parameter("rain", float(Daylight.is_wet()))
	return m


## 보도와 차도 사이의 쇠 울타리. uv는 미터.
static func fence() -> Material:
	return _keep("fence", "render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;
" + HEAD + PLAIN_VERTEX + "void fragment() {
	vec2 w = max(fwidth(UV), vec2(0.0001));
	float bars = bands(UV.x, 0.14, 0.026, w.x) * band(UV.y, 0.12, 0.84, w.y);
	float rails = max(band(UV.y, 0.82, 0.90, w.y), band(UV.y, 0.10, 0.15, w.y));
	float posts = bands(UV.x + 0.03, 2.0, 0.07, w.x) * band(UV.y, 0.0, 0.95, w.y);
	ALPHA = clamp(max(max(bars, rails), posts), 0.0, 1.0);
	ALBEDO = develop(light);
" + AIR + "}", {})


## 거울에 찍힌 거리를 위아래로 길게 번지게 한다. 밝은 곳은 눌러 담기 전으로 되살려 섞고, 제곱근으로 담는다.
static func smear(mirror: Texture2D) -> Material:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type canvas_item;
" + FILM + "uniform sampler2D mirror : repeat_disable, filter_linear;
void fragment() {
	vec3 sum = vec3(0.0);
	float total = 0.0;
	for (int i = -12; i <= 12; i++) {
		float far = float(i) / 12.0;
		float weight = exp(-far * far * 3.2);
		vec2 at = UV + vec2(0.0016 * float((i & 1) * 2 - 1), far * 0.150);
		sum += undevelop(texture(mirror, clamp(at, vec2(0.002), vec2(0.998))).rgb) * weight;
		total += weight;
	}
	COLOR = vec4(sqrt(sum / total / 4.0), 1.0);
}"
	m.set_shader_parameter("mirror", mirror)
	return m


## 젖은 길과 보도. uv는 [가운데에서 왼쪽으로 잰 거리, 길을 따라간 거리], extra는 [가까운 건널목의 거리, 바닥 종류].
## lanes로 노면 표시를 바꾼다: dash 차선(흰 점선), rim 가장자리 선, block 점자 블록의 자리(가운데에서 잰 거리)와,
## 두 줄 중앙선과 노란 가장자리 대신 점선 한 줄과 흰 가장자리를 긋는 country.
## 비친 거리는 StreetMirror에서 가져온다. 젖은 알갱이 위에서는 위아래로 길게 번지고, 물이 고인 자리에서는 또렷하다.
static func ground(mirror: StreetMirror, lanes := {}) -> Material:
	var m := _keep("ground", "render_mode shadows_disabled, ambient_light_disabled;
uniform sampler2D mirror : repeat_disable, filter_linear;
uniform sampler2D smeared : repeat_disable, filter_linear;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float rain;
uniform float dash;
uniform float rim;
uniform float block;
uniform float country;
" + HEAD + PLAIN_VERTEX + "void fragment() {
	vec2 w = max(fwidth(UV), vec2(0.0001));
	vec3 fine = texture(grain, world.xz * 0.71).rgb;
	vec3 rough = texture(grain, world.zx * 0.093).rgb;
	float low = texture(grain, world.xz * 0.021, 1.5).g * 0.66 + texture(grain, world.zx * 0.093, 3.5).r * 0.34;
	float pool = smoothstep(0.53, 0.60, low + 0.05 * rain);
	float walk = step(0.5, extra.y);
	vec3 base = vec3(0.070, 0.066, 0.066) * mix(0.72, 1.28, fine.r) * mix(0.8, 1.2, rough.g);
	if (walk > 0.5) {
		float joint = max(bands(UV.x, 0.3, 0.012, w.x), bands(UV.y, 0.3, 0.012, w.y));
		base = mix(vec3(0.125, 0.112, 0.105), vec3(0.150, 0.090, 0.072), step(0.5, rnd(floor(UV / 1.2)))) * mix(0.75, 1.2, fine.g) * (1.0 - 0.45 * joint);
		base = mix(base, vec3(0.26, 0.17, 0.03) * mix(0.8, 1.1, fine.g), band(abs(UV.x), block - 0.15, block + 0.15, w.x));  // 점자 블록
		if (extra.y > 1.5) base = vec3(0.17, 0.165, 0.16) * mix(0.7, 1.2, fine.r) * (1.0 - 0.5 * bands(UV.y, 1.0, 0.02, w.y));
		pool *= 0.4;
	} else {
		float side = abs(UV.x);
		float along = UV.y - extra.x;
		float clear = step(6.0, abs(along));
		float white = band(side, dash - 0.07, dash + 0.07, w.x) * bands(UV.y, 8.0, 3.0, w.y) * clear;
		white = max(white, bands(UV.x + 7.2, 0.9, 0.46, w.x) * band(abs(along), -1.0, 2.0, w.y) * step(side, rim + 0.02));
		white = max(white, band(along * sign(UV.x), 3.6, 4.0, w.y) * band(side, 0.3, rim - 0.08, w.x));
		float edge = band(side, rim - 0.06, rim + 0.06, w.x);
		float middle = mix(band(side, 0.09, 0.20, w.x), band(side, -1.0, 0.08, w.x) * bands(UV.y, 12.0, 6.0, w.y), country) * clear;
		white = max(white, edge * country);
		float yellow = max(middle, edge * (1.0 - country));
		float worn = 0.62 + 0.38 * smoothstep(0.30, 0.55, fine.b * 0.6 + rough.b * 0.4);
		base = mix(base, vec3(0.46, 0.46, 0.44), clamp(white, 0.0, 1.0) * worn);
		base = mix(base, vec3(0.46, 0.27, 0.030), clamp(yellow, 0.0, 1.0) * worn);
	}
	base *= mix(1.0, 0.75, pool);

	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world);
	float glance = 0.035 + 0.965 * pow(1.0 - clamp(to_eye.y, 0.0, 1.0), 5.0);
	float far = length(VERTEX);
	// 물결과 알갱이 때문에 흔들린 자리. 멀면 잔 알갱이가 뭉개진다.
	vec2 shake = (texture(grain, world.xz * 0.31).rb - 0.5) * exp(-far * 0.05);
	if (rain > 0.5) shake += (texture(grain, world.xz * 0.9 + vec2(TIME * 0.7, -TIME * 0.5)).rb - 0.5) * 0.8 * exp(-far * 0.03);
	vec2 at = clamp(vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + shake * mix(vec2(0.010, 0.030), vec2(0.004, 0.012), pool), vec2(0.002), vec2(0.998));
	vec3 soft = texture(smeared, at).rgb;
	soft *= soft * 4.0;
	vec3 clear_water = undevelop(texture(mirror, at).rgb);
	float blunt = 0.10 + 0.90 * pow(1.0 - clamp(to_eye.y, 0.0, 1.0), 4.0);  // 거친 알갱이는 가까이에서도 조금씩 되비춘다
	vec3 wet = mix(soft * blunt * mix(0.95, 0.55, walk) * mix(0.86, 1.14, fine.r), mix(soft * 0.7, clear_water * 0.8, 0.7) * glance, pool);
	ALBEDO = pow(base, vec3(0.4545)) * 0.8;  // 전조등이 비추는 자리
	EMISSION = develop(base * light * (1.0 - glance) + wet);
	ROUGHNESS = 0.6;
	SPECULAR = 0.25;
" + AIR + "}", {"grain": SurfaceArt.texture("grain")})
	m.set_shader_parameter("mirror", mirror.get_texture())
	m.set_shader_parameter("smeared", mirror.smeared)
	m.set_shader_parameter("rain", float(Daylight.is_wet()))
	var spots: Dictionary = {"dash": 3.5, "rim": 7.08, "block": 9.5, "country": 0.0}.merged(lanes, true)
	for name: String in spots:
		m.set_shader_parameter(name, spots[name])
	return m


## 밤의 가로수. 잎 다발 그림(neon_leaves.png)을 붙인 조각을 둥글게 모은 것이라 잎 사이로 뒤가 비친다.
## 가로등과 가게 불빛은 아래와 길 쪽에서 오므로 나무 밑이 밝고 꼭대기는 어둡다. 밝기는 꼭짓점 색에 담는다.
static func tree() -> Material:
	return _keep("tree", "render_mode unshaded, shadows_disabled, cull_disabled;
" + FILM + "global uniform vec3 haze_low;
global uniform vec3 haze_high;
global uniform float haze;
uniform sampler2D leaves : repeat_disable, filter_linear_mipmap;
void vertex() {
	float phase = MODEL_MATRIX[3].x * 0.7 + MODEL_MATRIX[3].z * 0.43;
	VERTEX.x += sin(TIME * 1.7 + phase + VERTEX.y * 5.0) * 0.012 * VERTEX.y * VERTEX.y;
}
void fragment() {
	vec3 c = COLOR.rgb;
	if (UV.x < 1.5) {
		vec4 leaf = texture(leaves, UV);
		float blur = max(log2(length(fwidth(UV) * vec2(512.0, 128.0))), 0.0);
		if (leaf.a * (1.0 + blur * 0.35) < 0.5) discard;  // 멀어도 잎이 성겨지지 않는다
		c *= leaf.r * leaf.r * 1.3;
	}
	ALBEDO = develop(c);
" + AIR + "}", {"leaves": SurfaceArt.texture("neon_leaves")})


## 높이 1인 가로수의 모양. 빛깔은 심을 때 준 색을 곱한다.
static func tree_mesh(variant: int) -> ArrayMesh:
	if _trees.has(variant):
		return _trees[variant]
	var rng := RandomNumberGenerator.new()
	rng.seed = 311 + variant
	var b := MeshBatch.new()
	b.finish = Vector2(2, 0)
	var bark := Color(0.055, 0.036, 0.026)
	b.cone(Vector3.ZERO, 0.026, 0.44, 6, bark, 0.62)
	for i in 5:
		var a := TAU * i / 5.0 + rng.randf()
		var tip := Vector3(cos(a) * 0.20, 0.66 + 0.08 * rng.randf(), sin(a) * 0.20)
		var root := Vector3(0, 0.36, 0)
		var wide := Vector3(-sin(a), 0, cos(a)) * 0.010
		b.quad(root - wide, root + wide, tip + wide * 0.4, tip - wide * 0.4, bark)
	for i in 150:
		var d := Vector3(rng.randfn(), rng.randfn() * 0.9, rng.randfn()).normalized()
		var deep := 1.0 - 0.55 * rng.randf() * rng.randf()
		var lump := 1.0 + 0.16 * sin(d.x * 5.0 + variant * 2.0) * cos(d.z * 4.0 + variant)
		var at := Vector3(0, 0.65, 0) + d * Vector3(0.30, 0.31, 0.30) * deep * lump
		var facing := (d + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.45).normalized()
		var side := facing.cross(Vector3(rng.randfn(), rng.randfn(), rng.randfn())).normalized()
		var up := side.cross(facing)
		var size := rng.randf_range(0.085, 0.125)
		var glow := lerpf(1.25, 0.16, smoothstep(0.36, 0.92, at.y)) * lerpf(0.35, 1.0, smoothstep(0.45, 1.0, deep)) * rng.randf_range(0.75, 1.2)
		var cell := rng.randi() % 4 * 0.25
		var first := b.verts.size()
		b.quad(at - side * size - up * size, at + side * size - up * size, at + side * size + up * size, at - side * size + up * size, Color(glow, glow * rng.randf_range(0.82, 1.0), glow))
		var uv := [Vector2(cell, 1), Vector2(cell + 0.25, 1), Vector2(cell + 0.25, 0), Vector2(cell, 1), Vector2(cell + 0.25, 0), Vector2(cell, 0)]
		for k in 6:
			b.uvs[first + k] = uv[k]
	_trees[variant] = b.to_mesh(tree())
	return _trees[variant]


static func _has(id: String) -> bool:
	return SurfaceArt._materials.has("street_" + id)


static func _keep(id: String, code: String, values: Dictionary) -> ShaderMaterial:
	var key := "street_" + id
	if not SurfaceArt._materials.has(key):
		var m := ShaderMaterial.new()
		m.shader = SurfaceArt._shader(key, code)
		for name: String in values:
			m.set_shader_parameter(name, values[name])
		SurfaceArt._materials[key] = m
	return SurfaceArt._materials[key]
