class_name CarModel
extends RefCounted
## 직접 디자인한 가상의 차 다섯 가지. 앞은 -Z, 원점은 Vehicle의 원점과 같다.
## 실제 차의 이름, 엠블럼, 고유한 외형은 쓰지 않는다.
## 모양은 차종마다 한 번만 만들어 돌려 쓰고, 색은 재질(paint_job)이 정한다.

enum Detail { FULL, FAR }

const WHEEL_Y := -0.177
const GROUND_Y := -0.507
const AXLES: Array[float] = [-1.25, 1.25]
const ARCH := 0.385
const CORNER := 0.05
## 이보다 먼 상대 차량은 간단한 모양으로 그린다.
const FAR_FROM := 38.0

## [색, (광택, 도색 자리)]. 광택: 0 무광, 1 도장(흙먼지가 묻음), 2 유리, 3 금속, 4 휠, 5 실내, 6 거울. 자리: 0 색 그대로, 1 차체 색, 2 포인트 색, 3 스스로 빛남.
const MAIN := [Color.WHITE, Vector2(1, 1)]
const ACCENT := [Color.WHITE, Vector2(1, 2)]
const GLASS := [Color("141d28"), Vector2(2, 0)]
const TRIM := [Color("1c1e22"), Vector2(0, 0)]
const SEAM := [Color("0c0d10"), Vector2(0, 0)]
const RUBBER := [Color("202022"), Vector2(0, 0)]
const STEEL := [Color("a3a7ab"), Vector2(3, 0)]
const CHROME := [Color("d5dae0"), Vector2(3, 0)]
const MIRROR := [Color.WHITE, Vector2(6, 0)]
const GOLD := [Color("e2b45c"), Vector2(4, 0)]
const LAMP := [Color("fff3cf"), Vector2(2, 3)]
const TAIL := [Color("d3141f"), Vector2(2, 3)]
const AMBER := [Color("ff9a1f"), Vector2(2, 3)]
const PLATE := [Color("f0efe8"), Vector2(1, 0)]
const FLAP := [Color("b32a20"), Vector2(0, 0)]

## 숫자 획. 가로 0~1, 세로 0~1.
const DIGITS := {
	"0": [[0, 0, 1, 0, 1, 1, 0, 1, 0, 0]], "1": [[0.2, 0.75, 0.6, 1, 0.6, 0]], "2": [[0, 1, 1, 1, 1, 0.55, 0, 0, 1, 0]],
	"3": [[0, 1, 1, 1, 0.45, 0.58, 1, 0.5, 1, 0, 0, 0]], "4": [[0.7, 0, 0.7, 1, 0, 0.32, 1, 0.32]], "5": [[1, 1, 0, 1, 0, 0.55, 1, 0.55, 1, 0, 0, 0]],
	"6": [[1, 1, 0, 1, 0, 0, 1, 0, 1, 0.5, 0, 0.5]], "7": [[0, 1, 1, 1, 0.35, 0]],
	"8": [[0, 0, 1, 0, 1, 1, 0, 1, 0, 0], [0, 0.5, 1, 0.5]],
}

## body: [z, 아래 반폭, 위 반폭, 아래 높이, 위 높이], base와 roof: 유리창 아래와 위의 네 점.
const STYLES := {
	"hatch": {
		"number": "7", "doors": 2,
		"body": [
			[-1.98, 0.66, 0.60, -0.16, 0.06], [-1.84, 0.78, 0.73, -0.25, 0.17], [-1.25, 0.83, 0.78, -0.25, 0.27],
			[-0.72, 0.83, 0.79, -0.25, 0.34], [0.90, 0.84, 0.79, -0.25, 0.38], [1.58, 0.84, 0.77, -0.25, 0.40],
			[1.88, 0.80, 0.72, -0.20, 0.38], [1.96, 0.74, 0.68, -0.10, 0.30]],
		"base": [Vector3(0.70, 0.35, -0.80), Vector3(0.74, 0.37, 0.10), Vector3(0.74, 0.38, 0.85), Vector3(0.68, 0.40, 1.62)],
		"roof": [Vector3(0.55, 0.78, -0.12), Vector3(0.58, 0.82, 0.20), Vector3(0.58, 0.82, 0.85), Vector3(0.54, 0.78, 1.18)],
		"wing": Vector2(0.93, 1.34), "pods": 4, "scoop": true, "stripe": "slash", "lamp_y": 0.03, "tail_y": 0.18},
	"sedan": {
		"number": "12", "doors": 4,
		"body": [
			[-1.98, 0.68, 0.62, -0.18, 0.02], [-1.84, 0.80, 0.75, -0.27, 0.13], [-1.25, 0.85, 0.79, -0.27, 0.23],
			[-0.72, 0.85, 0.80, -0.27, 0.30], [0.80, 0.86, 0.80, -0.27, 0.36], [1.40, 0.86, 0.79, -0.27, 0.41],
			[1.88, 0.82, 0.76, -0.22, 0.43], [1.96, 0.76, 0.71, -0.12, 0.36]],
		"base": [Vector3(0.71, 0.31, -0.72), Vector3(0.75, 0.33, 0.06), Vector3(0.75, 0.36, 0.72), Vector3(0.68, 0.40, 1.36)],
		"roof": [Vector3(0.53, 0.73, -0.02), Vector3(0.56, 0.77, 0.22), Vector3(0.56, 0.77, 0.62), Vector3(0.52, 0.73, 0.86)],
		"wing": Vector2(0.72, 1.80), "pods": 2, "scoop": true, "stripe": "band", "lamp_y": 0.0, "tail_y": 0.22},
	"coupe": {
		"number": "3", "doors": 2,
		"body": [
			[-1.98, 0.66, 0.60, -0.18, -0.02], [-1.84, 0.79, 0.72, -0.27, 0.10], [-1.25, 0.86, 0.77, -0.27, 0.23],
			[-0.62, 0.84, 0.77, -0.27, 0.28], [0.80, 0.85, 0.78, -0.27, 0.33], [1.40, 0.88, 0.79, -0.27, 0.38],
			[1.86, 0.84, 0.75, -0.22, 0.38], [1.96, 0.77, 0.70, -0.12, 0.30]],
		"base": [Vector3(0.70, 0.27, -0.58), Vector3(0.73, 0.30, 0.20), Vector3(0.73, 0.33, 0.80), Vector3(0.62, 0.38, 1.74)],
		"roof": [Vector3(0.50, 0.66, 0.10), Vector3(0.53, 0.70, 0.34), Vector3(0.53, 0.70, 0.62), Vector3(0.48, 0.66, 0.84)],
		"wing": Vector2(0.62, 1.84), "louver": true, "pods": 2, "scoop": false, "stripe": "center", "lamp_y": -0.02, "tail_y": 0.17},
	"compact": {
		"number": "24", "doors": 4,
		"body": [
			[-1.96, 0.70, 0.67, -0.18, 0.18], [-1.86, 0.75, 0.72, -0.25, 0.25], [-1.25, 0.78, 0.74, -0.25, 0.29],
			[-0.85, 0.78, 0.75, -0.25, 0.32], [0.90, 0.78, 0.75, -0.25, 0.34], [1.58, 0.78, 0.74, -0.25, 0.34],
			[1.86, 0.76, 0.72, -0.22, 0.32], [1.94, 0.72, 0.69, -0.14, 0.28]],
		"base": [Vector3(0.69, 0.32, -0.86), Vector3(0.71, 0.33, 0.02), Vector3(0.71, 0.33, 0.86), Vector3(0.67, 0.34, 1.80)],
		"roof": [Vector3(0.58, 0.87, -0.34), Vector3(0.61, 0.91, 0.04), Vector3(0.61, 0.91, 0.86), Vector3(0.57, 0.87, 1.30)],
		"pods": 2, "scoop": false, "rack": true, "stripe": "two_tone", "round": true, "lamp_y": 0.06, "tail_y": 0.14},
	"suv": {
		"number": "18", "doors": 4,
		"body": [
			[-1.97, 0.72, 0.68, -0.10, 0.22], [-1.86, 0.80, 0.76, -0.17, 0.32], [-1.25, 0.84, 0.79, -0.17, 0.38],
			[-0.80, 0.84, 0.80, -0.17, 0.42], [0.90, 0.84, 0.80, -0.17, 0.44], [1.58, 0.84, 0.79, -0.17, 0.44],
			[1.84, 0.82, 0.78, -0.14, 0.42], [1.92, 0.78, 0.74, -0.08, 0.38]],
		"base": [Vector3(0.73, 0.42, -0.84), Vector3(0.76, 0.43, 0.02), Vector3(0.76, 0.43, 0.86), Vector3(0.73, 0.43, 1.84)],
		"roof": [Vector3(0.62, 1.02, -0.32), Vector3(0.65, 1.06, 0.04), Vector3(0.65, 1.06, 0.86), Vector3(0.62, 1.03, 1.62)],
		"pods": 4, "scoop": false, "rack": true, "spare": true, "stripe": "band", "round": true, "lamp_y": 0.12, "tail_y": 0.2},
}

static var _meshes := {}
static var _shader: Shader


## 차체 둘레의 모양. 정해 둔 단면 사이를 부드럽게 잇는다.
class Hull:
	var keys: Array = []
	var _cache := {}

	func _init(body: Array) -> void:
		for s: Array in body:
			keys.append([s[0], s[1], maxf(s[1], s[2]) + 0.03, s[2], s[3], s[4]])

	## [아래 반폭, 가운데 반폭, 위 반폭, 아래 높이, 위 높이]
	func at(z: float) -> Array:
		var id := roundi(z * 2000.0)
		if _cache.has(id):
			return _cache[id]
		z = clampf(z, keys[0][0], keys[-1][0])
		var i := 0
		while i < keys.size() - 2 and z > keys[i + 1][0]:
			i += 1
		var span: float = keys[i + 1][0] - keys[i][0]
		var t := (z - float(keys[i][0])) / span
		var result: Array = []
		for c in range(1, 6):
			var p0: float = keys[i][c]
			var p1: float = keys[i + 1][c]
			var m0 := _slope(i, c) * span
			var m1 := _slope(i + 1, c) * span
			var t2 := t * t
			var t3 := t2 * t
			result.append((2 * t3 - 3 * t2 + 1) * p0 + (t3 - 2 * t2 + t) * m0 + (3 * t2 - 2 * t3) * p1 + (t3 - t2) * m1)
		_cache[id] = result
		return result

	func _slope(i: int, c: int) -> float:
		if i == 0 or i == keys.size() - 1:
			return 0.0
		var before := (float(keys[i][c]) - float(keys[i - 1][c])) / (float(keys[i][0]) - float(keys[i - 1][0]))
		var after := (float(keys[i + 1][c]) - float(keys[i][c])) / (float(keys[i + 1][0]) - float(keys[i][0]))
		if before * after <= 0.0:
			return 0.0
		return 2.0 * before * after / (before + after)  # 볼록하게 넘치지 않는 기울기

	## 옆면의 반폭. 바퀴 둘레는 살짝 부푼다.
	func width(z: float, y: float) -> float:
		var k := at(z)
		var t := clampf((y - k[3]) / (k[4] - k[3]), 0.0, 1.0)
		var w: float
		if t < 0.55:
			w = lerpf(k[0], k[1], sin(t / 0.55 * PI / 2.0))
		else:
			w = lerpf(k[1], k[2], 1.0 - cos((t - 0.55) / 0.45 * PI / 2.0))
		for axle in AXLES:
			w += 0.05 * (1.0 - smoothstep(0.42, 0.68, Vector2(z - axle, y - WHEEL_Y).length()))
		return w

	func side(z: float, y: float, out := 0.0) -> Vector3:
		return Vector3(width(z, y) + out, y, z)

	func side_normal(z: float, y: float) -> Vector3:
		var e := 0.01
		return Vector3(1, -(width(z, y + e) - width(z, y - e)) / (2 * e), -(width(z + e, y) - width(z - e, y)) / (2 * e)).normalized()

	func top(z: float, x: float) -> float:
		var k := at(z)
		var u := x / maxf(k[2], 0.1)
		var bulge := 0.022 * (1.0 - smoothstep(0.26, 0.34, absf(x))) * smoothstep(-1.9, -1.6, z) * (1.0 - smoothstep(-0.95, -0.8, z))
		return k[4] + 0.03 * (1.0 - u * u) + bulge

	func top_normal(z: float, x: float) -> Vector3:
		var e := 0.01
		return Vector3(-(top(z, x + e) - top(z, x - e)) / (2 * e), 1, -(top(z + e, x) - top(z - e, x)) / (2 * e)).normalized()

	func arch(z: float) -> float:
		for axle in AXLES:
			var d := absf(z - axle)
			if d <= ARCH:
				return minf(WHEEL_Y + 0.02 + sqrt(ARCH * ARCH - d * d), at(z)[4] - CORNER - 0.015)
		return -INF


## 차체 색과 포인트 색을 입힌 재질. 도장 위의 투명한 막(클리어코트), 금속, 유리가 저마다 다르게 되비춘다.
## 비치는 것은 Surround가 찍은 둘레 풍경이고, 그것이 없으면(그래픽 보통, 운전석) 하늘과 가게를 흉내 낸다.
static func paint_job(main: Color, accent: Color) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = "shader_type spatial;
render_mode cull_disabled;
uniform vec3 main_color : source_color;
uniform vec3 accent_color : source_color;
global uniform vec3 mood;
global uniform float night;
global uniform float street;
global uniform float snowy;
" + Surround.CODE + "varying vec3 local;
void vertex() { local = VERTEX; }
float rnd(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
// 네온 밤거리에서 way 쪽에 비칠 것. 12m 앞에 가게와 간판이 줄지어 있다고 치면 달릴 때 차체를 훑고 지나간다.
// 가게가 없는 길에서는 가로등만 지나간다.
vec3 shops(vec3 at, vec3 way) {
	float busy = clamp(street * 2.5 - 1.5, 0.0, 1.0);
	float flat_way = max(length(way.xz), 0.08);
	vec2 hit = at.xz + way.xz / flat_way * 12.0;
	float high = at.y + way.y / flat_way * 12.0;
	vec2 cell = floor(hit / 3.1);
	vec2 q = abs(fract(hit / 3.1) - 0.5);
	float r = rnd(cell), pane = smoothstep(0.48, 0.38, max(q.x, q.y));
	vec3 hue = mix(vec3(1.0), 0.5 + 0.5 * cos(6.2831 * (r * 5.0 + vec3(0.0, 0.33, 0.67))), 0.75);
	vec3 c = mix(vec3(0.17, 0.13, 0.13), vec3(0.06, 0.05, 0.08), smoothstep(3.0, 15.0, high)) * mix(0.7, 1.0, busy);
	c += busy * vec3(1.0, 0.86, 0.68) * 0.85 * pane * step(0.25, r) * smoothstep(0.0, 0.4, high) * smoothstep(3.1, 2.8, high);
	c += busy * hue * pane * smoothstep(3.1, 3.4, high) * smoothstep(4.5, 4.1, high);
	c += busy * hue * 0.8 * pane * step(0.55, fract(r * 13.0)) * smoothstep(4.6, 5.0, high) * smoothstep(11.0, 8.0, high);
	vec2 up = (at.xz + way.xz / max(way.y, 0.12) * 7.0) / 9.0;  // 가로등
	c += vec3(1.0, 0.72, 0.42) * smoothstep(0.42, 0.0, length(fract(up) - 0.5)) * step(0.5, rnd(floor(up) + 7.0)) * smoothstep(0.12, 0.4, way.y);
	return mix(vec3(0.13, 0.10, 0.10) * mix(0.7, 1.0, busy) + busy * hue * 0.12, c, smoothstep(-0.5, 0.1, high));
}
// 뒤를 보는 거울에 비친 밤거리. 차 방향으로 곧은 길이 나 있고 양옆에 가게가 늘어서 있다고 친다. way는 차에서 본 방향이다.
vec3 behind(vec3 way, float gone) {
	float wall = (way.x > 0.0 ? 12.4 : 16.0) / max(abs(way.x), 0.001);
	float road = way.y < 0.0 ? 1.1 / -way.y : 10000.0;
	vec2 at = vec2(way.z * wall + gone, 1.1 + way.y * wall);
	float r = rnd(vec2(floor(at.x / 4.2), step(0.0, way.x))), x = abs(fract(at.x / 4.2) - 0.5);
	float fine = 1.0 - smoothstep(0.10, 0.45, abs(way.z) * wall * length(fwidth(way)) / 4.2 / max(abs(way.x), 0.02));  // 멀어서 자글거릴 곳은 고르게 뭉갠다
	vec3 hue = mix(vec3(1.0), 0.5 + 0.5 * cos(6.2831 * (r * 5.0 + vec3(0.0, 0.33, 0.67))), 0.8);
	vec3 shop = vec3(1.0, 0.84, 0.64) * 0.75 * step(x, 0.43) * step(0.25, r) * (0.75 + 0.25 * fract(r * 17.0));
	vec3 board = hue * 0.9 * step(x, 0.45) * step(0.12, fract(r * 23.0));
	vec3 above = hue * 0.9 * step(x, 0.10) * step(at.y, 6.0 + 4.0 * fract(r * 11.0)) + vec3(0.42, 0.38, 0.32) * step(0.62, fract(r * 31.0 + floor(at.y / 3.4) * 0.37)) * step(abs(x - 0.28), 0.12) * step(fract(at.y / 3.4), 0.55);
	shop = mix(vec3(0.42, 0.34, 0.27), shop, fine);
	board = mix(vec3(0.40, 0.33, 0.34), board, fine);
	above = mix(vec3(0.13, 0.11, 0.12), above, fine);
	vec3 c = vec3(0.10, 0.08, 0.08) + shop * step(at.y, 2.9) + board * step(3.1, at.y) * step(at.y, 4.0) + above * step(4.8, at.y);
	c = mix(c, vec3(0.10, 0.08, 0.12), step(12.0 + 5.0 * fract(r * 7.0) * fine, at.y));
	float busy = clamp(street * 2.5 - 1.5, 0.0, 1.0);
	c = mix(mix(vec3(0.17, 0.14, 0.20), vec3(0.05, 0.05, 0.10), smoothstep(0.0, 0.35, way.y)), c, busy);  // 가게가 없으면 하늘이 보인다
	if (road < wall) c = vec3(0.15, 0.12, 0.11) + mix(vec3(0.05, 0.04, 0.03), mix(vec3(0.6, 0.5, 0.45), hue, fine) * 0.30, busy) * smoothstep(0.25, 0.9, road / wall);
	return mix(vec3(0.20, 0.16, 0.18), c, exp(-min(wall, road) * 0.010));
}
void fragment() {
	vec3 base = COLOR.rgb;
	int slot = int(UV.y + 0.5);
	int kind = int(UV.x + 0.5);
	if (slot == 1) base *= main_color;
	if (slot == 2) base *= accent_color;
	float dust = 0.0;
	if (kind == 1) {
		float n = sin(local.z * 9.0 + sin(local.y * 13.0) * 2.0) * 0.5 + sin(local.z * 23.0 + local.x * 11.0) * 0.25;
		dust = smoothstep(0.04, -0.34, local.y + n * 0.05) * 0.6;
		base = mix(base, mix(vec3(0.36, 0.24, 0.13), vec3(0.74, 0.79, 0.87), snowy), dust);
	}
	// 도장 면의 잔물결(귤껍질 무늬)과 펄 알갱이. 멀면 화소보다 잘아지므로 없앤다.
	float close = (kind == 1) ? smoothstep(9.0, 3.0, length(VERTEX)) : 0.0;
	vec3 peel = vec3(sin(local.y * 61.0 + sin(local.z * 47.0) * 2.0), sin(local.z * 53.0 + sin(local.x * 59.0) * 2.0), sin(local.x * 67.0 + sin(local.y * 43.0) * 2.0));
	vec3 coat = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(peel, 0.0)).xyz * 0.006 * close);
	vec3 mirror = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, coat), 0.0)).xyz;
	vec3 sky = mix(vec3(0.72, 0.84, 0.92), vec3(0.10, 0.32, 0.70), smoothstep(0.0, 0.75, mirror.y));
	vec3 around = mix(vec3(0.20, 0.17, 0.12), sky, smoothstep(-0.10, 0.07, mirror.y));
	around *= mood;
	if (street > 0.5) around = shops((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, mirror);
	vec3 place = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bool real = near_on > 0.5 && kind != 0 && kind < 5;
	if (real) around = surround(place, mirror);
	float facing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float shine = (kind == 1 || kind == 4) ? mix(0.05, 0.45, facing) : (kind == 2 ? mix(0.16, 0.75, facing) : (kind == 3 ? 0.55 : 0.0));
	if (street > 0.5) shine = min(shine * 1.7 + (kind == 1 ? 0.06 : (kind == 2 ? 0.16 : 0.0)), 0.8);
	if (real) {
		facing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		shine = kind == 2 ? (slot == 3 ? 0.12 : mix(0.30, 0.92, facing)) : (kind == 1 ? mix(0.13, 0.70, facing) : 0.75);
		if (kind == 1) base *= 0.92;
	}
	shine *= 1.0 - dust;
	ALBEDO = base * (1.0 - shine * 0.6);
	if (real && kind > 2) around *= base * 1.25;  // 금속은 제 빛깔로 물들여 비춘다
	else if (kind == 3) around = (street > 0.5 ? mix(vec3(0.24, 0.20, 0.20), around, 0.12) : around) * base * 1.3;
	EMISSION = around * shine + (slot == 3 ? base * mix(0.45, kind == 2 ? 1.7 : 0.9, night) : vec3(0.0));
	ROUGHNESS = (kind == 0 || kind == 5) ? 0.95 : 0.28;
	SPECULAR = (kind == 0 || kind == 5) ? 0.1 : 0.5;
	if (kind == 1) {
		METALLIC = 0.18 * (1.0 - dust);
		ROUGHNESS = mix(0.42, 0.9, dust);
		CLEARCOAT = 1.0 - dust;
		CLEARCOAT_ROUGHNESS = 0.12;
	} else if (kind == 3 || kind == 4) {
		METALLIC = 0.85;
		ROUGHNESS = kind == 3 ? 0.22 : 0.34;
	} else if (kind == 2) {
		ROUGHNESS = 0.08;
	}
	if (kind == 5) {  // 지붕 그늘 속이라 창으로 들어온 빛을 흉내 낸다. 위와 앞을 보는 면이 밝다.
		vec3 way = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		ALBEDO = base * 0.3;  // 창틀 틈으로 샌 햇빛이 번쩍이지 않게 한다
		EMISSION += base * (0.52 + 0.30 * way.y + 0.10 * abs(way.x)) * max(mood, vec3(0.30, 0.31, 0.36));
	}
	if (kind == 6) {  // 거울에 비친 하늘, 산, 땅
		float turn = atan(mirror.x, mirror.z);
		float ridge = 0.055 + 0.025 * sin(turn * 9.0) + 0.012 * sin(turn * 23.0 + 1.0);
		vec3 view = mirror.y > ridge ? sky : mix(vec3(0.30, 0.46, 0.34), vec3(0.52, 0.66, 0.66), smoothstep(0.0, ridge, mirror.y));
		if (mirror.y < 0.0) view = mix(vec3(0.46, 0.50, 0.36), vec3(0.33, 0.33, 0.35), smoothstep(0.0, -0.09, mirror.y));
		ALBEDO = vec3(0.0);
		EMISSION = street > 0.5 ? behind(normalize(transpose(mat3(MODEL_MATRIX)) * mirror), dot(MODEL_MATRIX[3].xyz, MODEL_MATRIX[2].xyz)) : view * 0.85 * mood;
		SPECULAR = 0.0;
	}
}"
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("main_color", main)
	m.set_shader_parameter("accent_color", accent)
	Surround.feed(m)
	return m


## 바퀴까지 한 덩어리인 차. 바닥이 y=0이다. paint를 주면 그 재질로만 그린다(고스트).
static func build_static(main: Color, accent: Color, style := "hatch", paint: Material = null) -> Node3D:
	var holder := Node3D.new()
	var job: Material = paint if paint else paint_job(main, accent)
	var simple := whole_mesh(style, Detail.FAR)
	if paint:
		_stand(holder, simple, job)
		return holder
	_stand(holder, whole_mesh(style, Detail.FULL), job).visibility_range_end = FAR_FROM
	_stand(holder, simple, job).visibility_range_begin = FAR_FROM
	_stand(holder, simple, job).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	if Daylight.neon and paint == null:
		holder.add_child(StreetArt.car_glow())
	elif Daylight.snowy and paint == null:
		holder.add_child(SnowArt.contact())
	return holder


static func _stand(holder: Node3D, mesh: Mesh, job: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = job
	node.layers |= StreetMirror.SEEN | StreetMirror.LAMPLIT
	node.position.y = -GROUND_Y
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(node)
	return node


static func whole_mesh(style: String, detail: int) -> ArrayMesh:
	return _cached("whole_%s_%d" % [style, detail], func(b: MeshBatch) -> void:
		_body(b, style, detail)
		for x: float in [-0.78, 0.78]:
			for z in AXLES:
				_wheel(b, Transform3D(Basis.IDENTITY, Vector3(x, WHEEL_Y, z)), signf(x), detail))


static func body_mesh(style: String) -> ArrayMesh:
	return _cached("body_" + style, _body.bind(style, Detail.FULL))


## side는 바깥쪽: -1 왼쪽, 1 오른쪽.
static func wheel_mesh(side: float) -> ArrayMesh:
	return _cached("wheel_%d" % side, _wheel.bind(Transform3D.IDENTITY, side, Detail.FULL))


static func _cached(id: String, build: Callable) -> ArrayMesh:
	if not _meshes.has(id):
		var b := MeshBatch.new()
		build.call(b)
		_meshes[id] = b.to_mesh(null)
	return _meshes[id]


static func _use(b: MeshBatch, ink: Array) -> Color:
	b.finish = ink[1]
	return ink[0]


static func _body(b: MeshBatch, style: String, detail: int) -> void:
	var look: Dictionary = STYLES[style]
	var hull := Hull.new(look["body"])
	var full := detail == Detail.FULL
	_shell(b, hull, look, full)
	_wheel_wells(b, hull, full)
	_cabin(b, look, full)
	_front(b, hull, look, full)
	_rear(b, hull, look, full)
	if look.has("wing"):
		_wing(b, look["wing"], full)
	if look.has("rack"):
		_rack(b, look, full)
	if full:
		_panel_lines(b, hull, look)
		_trimmings(b, hull, look)


static func _stations(hull: Hull, full: bool) -> Array[float]:
	var zs: Array[float] = []
	for k: Array in hull.keys:
		zs.append(k[0])
	if full:
		for z: float in [-1.965, -1.94, -1.90, 1.91, 1.94]:
			zs.append(z)
	var steps := 14 if full else 4
	for axle in AXLES:
		zs.append(axle - ARCH - 0.002)
		zs.append(axle + ARCH + 0.002)
		for i in steps + 1:
			zs.append(axle - ARCH * cos(PI * i / steps))
	zs.sort()
	var result: Array[float] = []
	var gap := 0.11 if full else 0.6
	for z in zs:
		if z < hull.keys[0][0] or z > hull.keys[-1][0]:
			continue
		if not result.is_empty():
			var last: float = result[-1]
			if z - last < 0.0015:
				continue
			var fill := int((z - last) / gap)
			for i in fill:
				result.append(lerpf(last, z, (i + 1.0) / (fill + 1.0)))
		result.append(z)
	return result


## 운전석에서 보이는 겉모습: 앞유리 앞쪽의 차체와 사이드 미러. 와이퍼는 Windshield가 맡는다.
static func front_half(b: MeshBatch, style: String, eye: Vector3) -> void:
	var look: Dictionary = STYLES[style]
	var hull := Hull.new(look["body"])
	_shell(b, hull, look, true, look["base"][0].z + 0.08)
	for i in b.verts.size():  # 그림자만 남긴 겉 차체와 겹쳐 줄무늬가 생기지 않게 살짝 띄운다
		b.verts[i].y += 0.012
	_hood_lines(b, hull)
	if look["scoop"]:
		_hood_vents(b, hull)
	_mirrors(b, look, eye)


## 옆면, 둥근 어깨, 보닛과 트렁크로 이어지는 겉판. until보다 뒤쪽은 만들지 않는다.
static func _shell(b: MeshBatch, hull: Hull, look: Dictionary, full: bool, until := INF) -> void:
	var rows: Array = [0.0, 0.14, 0.28, 0.42, 0.55, 0.70, 0.85, 1.0] if full else [0.0, 0.14, 0.42, 0.55, 1.0]
	var bends: Array = [30.0, 60.0, 90.0] if full else [90.0]
	var across: Array = [0.8, 0.6, 0.42, 0.34, 0.17, 0.0] if full else [0.42, 0.0]
	var stripe: String = look["stripe"]
	var zs: Array[float] = _stations(hull, full).filter(func(z: float) -> bool: return z <= until)
	var before: Array = []
	var before_n: Array = []
	for i in zs.size():
		var z := zs[i]
		var k := hull.at(z)
		var points: Array[Vector3] = []
		var normals: Array[Vector3] = []
		var shoulder: float = k[4] - CORNER
		var low := hull.arch(z)
		for t: float in rows:
			var y := maxf(lerpf(k[3], shoulder, t), low)
			points.append(hull.side(z, y))
			normals.append(hull.side_normal(z, y))
		var w := points[-1].x
		var side_n := normals[-1]
		var edge := w - CORNER
		var top_n := hull.top_normal(z, edge)
		for a: float in bends:
			var turn := deg_to_rad(a)
			var y := shoulder + sin(turn) * (hull.top(z, edge) - shoulder)
			points.append(Vector3(w - CORNER * (1.0 - cos(turn)), y, z))
			normals.append((side_n * cos(turn) + top_n * sin(turn)).normalized())
		for u: float in across:
			points.append(Vector3(edge * u, hull.top(z, edge * u), z))
			normals.append(hull.top_normal(z, edge * u))
		if i > 0:
			var middle := (z + zs[i - 1]) / 2.0
			for r in points.size() - 1:
				var ink := MAIN
				if r < rows.size() - 1:
					var t: float = (rows[r] + rows[r + 1]) / 2.0
					if t < 0.14:
						ink = TRIM
					elif t < 0.42 and stripe in ["two_tone", "band"]:
						ink = ACCENT
				elif r >= points.size() - (4 if full else 2) and stripe in ["slash", "center"] and middle < -0.75:
					ink = ACCENT
				elif r >= points.size() - (4 if full else 2) and stripe == "center":
					ink = ACCENT
				var color := _use(b, ink)
				for s: float in [-1.0, 1.0]:
					var m := Vector3(s, 1, 1)
					b.smooth_quad(before[r] * m, before[r + 1] * m, points[r + 1] * m, points[r] * m, before_n[r] * m, before_n[r + 1] * m, normals[r + 1] * m, normals[r] * m, color)
		if i == 0 or i == zs.size() - 1:
			var n := Vector3(0, 0, -1 if i == 0 else 1)
			var color := _use(b, MAIN)
			for r in points.size() - 1:
				var m := Vector3(-1, 1, 1)
				b.smooth_quad(points[r], points[r + 1], points[r + 1] * m, points[r] * m, n, n, n, n, color)
		before = points
		before_n = normals


static func _wheel_wells(b: MeshBatch, hull: Hull, full: bool) -> void:
	b.box(_at(0, -0.21, 0), Vector3(1.25, 0.08, 3.7), _use(b, TRIM))
	var steps := 14 if full else 6
	for axle in AXLES:
		for s: float in [-1.0, 1.0]:
			var m := Vector3(s, 1, 1)
			var inner := 0.52
			for i in steps:
				var p: Array[Vector3] = []
				var rim: Array[Vector3] = []
				for j: int in [i, i + 1]:
					var z := axle - ARCH * 0.999 * cos(PI * j / steps)
					var y := hull.arch(z)
					p.append(hull.side(z, y, -0.004))
					var d := Vector2(z - axle, y - WHEEL_Y).normalized() * 0.028
					rim.append(hull.side(z, y, 0.012))
					rim.append(hull.side(z + d.x, y + d.y, 0.004))
				var a := Vector3(inner, p[0].y, p[0].z)
				var c := Vector3(inner, p[1].y, p[1].z)
				b.quad(p[0] * m, p[1] * m, c * m, a * m, _use(b, SEAM))
				b.tri(Vector3(inner, -0.16, axle) * m, a * m, c * m, _use(b, SEAM))
				if full:  # 휠 아치 몰딩
					var color := _use(b, TRIM)
					b.quad(rim[0] * m, rim[2] * m, rim[3] * m, rim[1] * m, color)
					b.quad(p[0] * m, p[1] * m, rim[2] * m, rim[0] * m, color)


## 유리창 한 장: 차체 색 틀, 검은 고무, 살짝 볼록한 유리. a-b는 아래쪽, c-d는 위쪽.
static func _pane(b: MeshBatch, a: Vector3, bb: Vector3, c: Vector3, d: Vector3, frame: float, bulge: float, full: bool, ink: Array) -> void:
	var out := (d - a).cross(bb - a).normalized()
	var center := (a + bb + c + d) / 4.0
	if out.dot(center - Vector3(0, 0.3, 0.3)) < 0.0:
		out = -out
	var wide := ((bb - a).length() + (c - d).length()) / 2.0
	var tall := ((d - a).length() + (c - bb).length()) / 2.0
	var at := func(s: float, t: float, push: float) -> Vector3:
		return a.lerp(bb, s).lerp(d.lerp(c, s), t) + out * (push + bulge * 4.0 * s * (1.0 - s) * (0.4 + 0.6 * 4.0 * t * (1.0 - t)))
	var steps := 6 if full and bulge > 0.02 else 2
	var ring := func(m0: float, m1: float, push0: float, push1: float, paint: Array) -> void:
		var color := _use(b, paint)
		var s0 := m0 / wide
		var s1 := m1 / wide
		var t0 := m0 / tall
		var t1 := m1 / tall
		for i in steps:
			var p := i / float(steps)
			var q := (i + 1) / float(steps)
			b.quad(at.call(lerpf(s0, 1 - s0, p), t0, push0), at.call(lerpf(s0, 1 - s0, q), t0, push0), at.call(lerpf(s1, 1 - s1, q), t1, push1), at.call(lerpf(s1, 1 - s1, p), t1, push1), color)
			b.quad(at.call(lerpf(s0, 1 - s0, p), 1 - t0, push0), at.call(lerpf(s0, 1 - s0, q), 1 - t0, push0), at.call(lerpf(s1, 1 - s1, q), 1 - t1, push1), at.call(lerpf(s1, 1 - s1, p), 1 - t1, push1), color)
		for side: int in [0, 1]:
			var e0 := s0 if side == 0 else 1 - s0
			var e1 := s1 if side == 0 else 1 - s1
			b.quad(at.call(e0, t0, push0), at.call(e1, t1, push1), at.call(e1, 1 - t1, push1), at.call(e0, 1 - t0, push0), color)
	ring.call(0.0, frame, 0.0, 0.0, ink)
	var gum := 0.016 if full else 0.0
	if full:
		ring.call(frame, frame + gum, 0.0, -0.012, SEAM)
	var color := _use(b, GLASS)
	var m := frame + gum
	var push := -0.012 if full else 0.0
	var n := func(s: float, t: float) -> Vector3:
		var e := 0.02
		var v: Vector3 = (at.call(s + e, t, 0.0) - at.call(s - e, t, 0.0)).cross(at.call(s, t + e, 0.0) - at.call(s, t - e, 0.0)).normalized()
		return v if v.dot(out) > 0.0 else -v
	var rows := 3 if full else 1
	for i in steps:
		for j in rows:
			var s: Array = [lerpf(m / wide, 1 - m / wide, i / float(steps)), lerpf(m / wide, 1 - m / wide, (i + 1) / float(steps))]
			var t: Array = [lerpf(m / tall, 1 - m / tall, j / float(rows)), lerpf(m / tall, 1 - m / tall, (j + 1) / float(rows))]
			b.smooth_quad(at.call(s[0], t[0], push), at.call(s[1], t[0], push), at.call(s[1], t[1], push), at.call(s[0], t[1], push),
				n.call(s[0], t[0]), n.call(s[1], t[0]), n.call(s[1], t[1]), n.call(s[0], t[1]), color)


static func _cabin(b: MeshBatch, look: Dictionary, full: bool) -> void:
	var base: Array = look["base"]
	var roof: Array = look["roof"]
	var m := Vector3(-1, 1, 1)
	_pane(b, base[0] * m, base[0], roof[0], roof[0] * m, 0.05, 0.05, full, MAIN)
	_pane(b, base[3] * m, base[3], roof[3], roof[3] * m, 0.05, 0.03, full, MAIN)
	for i in 3:
		for side: Vector3 in [Vector3.ONE, m]:
			_pane(b, base[i] * side, base[i + 1] * side, roof[i + 1] * side, roof[i] * side, 0.036, 0.008, full, MAIN)
			# 유리창 아래가 차체와 떨어져 보이지 않게 덮는다.
			var down := Vector3(0.02 * side.x, -0.10, 0)
			b.quad(base[i] * side, base[i + 1] * side, base[i + 1] * side + down, base[i] * side + down, _use(b, MAIN))
	for i: int in [0, 3]:
		var push := Vector3(0, -0.09, -0.03 if i == 0 else 0.03)
		b.quad(base[i] * m, base[i], base[i] + push, base[i] * m + push, _use(b, TRIM if i == 0 else MAIN))
	# 가운데가 살짝 솟은 지붕
	var steps := 3 if full else 1
	var cols := 8 if full else 2
	var at := func(zt: float, u: float) -> Vector3:
		var i := mini(int(zt), 2)
		var p: Vector3 = (roof[i] as Vector3).lerp(roof[i + 1], zt - i)
		return Vector3(p.x * u, p.y + 0.035 * (1.0 - u * u * u * u), p.z)
	var n := func(zt: float, u: float) -> Vector3:
		var dz: Vector3 = at.call(minf(zt + 0.05, 3.0), u) - at.call(maxf(zt - 0.05, 0.0), u)
		var dx: Vector3 = at.call(zt, minf(u + 0.03, 1.0)) - at.call(zt, maxf(u - 0.03, -1.0))
		return dz.cross(dx).normalized()
	for i in 3 * steps:
		var z0 := i / float(steps)
		var z1 := (i + 1) / float(steps)
		for j in cols:
			var u0 := j / float(cols) * 2.0 - 1.0
			var u1 := (j + 1) / float(cols) * 2.0 - 1.0
			var middle := absf(u0 + u1) < 0.9 or not full
			var color := _use(b, ACCENT if look["stripe"] in ["center", "two_tone"] and middle or look["stripe"] == "slash" and i >= steps and i < 2 * steps else MAIN)
			b.smooth_quad(at.call(z0, u0), at.call(z0, u1), at.call(z1, u1), at.call(z1, u0), n.call(z0, u0), n.call(z0, u1), n.call(z1, u1), n.call(z1, u0), color)
	if not full:
		return
	for side: float in [-1.0, 1.0]:
		for i in 3:  # 빗물받이
			_rod(b, roof[i] * Vector3(side, 1, 1), roof[i + 1] * Vector3(side, 1, 1), 0.014, TRIM)
	_wipers(b, look)
	var top: float = roof[1].y + 0.03
	if look["scoop"]:
		b.rounded_box(_at(0, top + 0.035, 0.20), Vector3(0.40, 0.09, 0.36), 0.035, _use(b, MAIN))
		b.rounded_box(_at(0, top + 0.04, 0.03), Vector3(0.33, 0.05, 0.04), 0.01, _use(b, SEAM))
	_rod(b, Vector3(0.3, top, roof[2].z), Vector3(0.36, top + 0.42, float(roof[2].z) + 0.22), 0.006, TRIM)


static func _wipers(b: MeshBatch, look: Dictionary) -> void:
	var foot: Vector3 = look["base"][0]
	for side: float in [-1.0, 1.0]:
		_rod(b, foot * Vector3(0.75 * side - 0.12, 1, 1) + Vector3(0, 0.02, -0.02),
			foot.lerp(look["roof"][0], 0.42) * Vector3(0.45 * side - 0.35, 1, 1) + Vector3(0, 0.045, -0.055), 0.009, TRIM)


static func _hood_vents(b: MeshBatch, hull: Hull) -> void:
	for x: float in [-0.40, 0.40]:
		for k in 4:
			var z := -1.42 + k * 0.075
			b.rounded_box(Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(x, hull.top(z, 0.40) + 0.004, z)), Vector3(0.20, 0.012, 0.05), 0.005, _use(b, SEAM))


static func _front(b: MeshBatch, hull: Hull, look: Dictionary, full: bool) -> void:
	var lamp: float = look["lamp_y"]
	_bumper(b, hull, -1.0, ACCENT, full)
	if not full:
		b.box(_at(0, lamp - 0.03, -1.985), Vector3(0.62, 0.10, 0.04), _use(b, TRIM))
		for x: float in [-0.5, 0.5]:
			b.box(_at(x, lamp, -1.98), Vector3(0.24, 0.14, 0.06), _use(b, LAMP))
		for x: float in [-0.26, 0.26]:
			b.box(_at(x, lamp + 0.15, -2.0), Vector3(0.2, 0.18, 0.1), _use(b, LAMP))
		return
	# 그릴
	b.rounded_box(_at(0, lamp - 0.02, -1.975), Vector3(0.70, 0.14, 0.05), 0.02, _use(b, SEAM))
	for k in 4:
		b.box(_at(0, lamp - 0.065 + k * 0.03, -2.0), Vector3(0.64, 0.008, 0.012), _use(b, STEEL))
	b.rounded_box(_at(0, lamp + 0.055, -1.995), Vector3(0.72, 0.014, 0.03), 0.006, _use(b, CHROME))
	for x: float in [-1.0, 1.0]:
		if look.has("round"):
			var at := Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0.51 * x, lamp, -1.965))
			b.lathe(at, [Vector2(0.0, 0.135), Vector2(0.045, 0.13), Vector2(0.05, 0.112)], 20, _use(b, CHROME))
			b.lathe(at, [Vector2(0.03, 0.114), Vector2(0.05, 0.08), Vector2(0.06, 0.04), Vector2(0.063, 0.0)], 20, _use(b, LAMP))
		else:
			b.rounded_box(_at(0.51 * x, lamp, -1.965), Vector3(0.29, 0.155, 0.07), 0.025, _use(b, TRIM))
			b.rounded_box(_at(0.485 * x, lamp, -1.985), Vector3(0.19, 0.115, 0.06), 0.025, _use(b, LAMP))
			b.rounded_box(_at(0.61 * x, lamp, -1.98), Vector3(0.05, 0.115, 0.055), 0.015, _use(b, AMBER))
		# 견인 고리와 보닛 핀
		b.lathe(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0.36 * x, -0.27, -2.03)), [Vector2(-0.01, 0.028), Vector2(-0.01, 0.045), Vector2(0.01, 0.045), Vector2(0.01, 0.028)], 10, _use(b, FLAP))
		b.lathe(Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.42 * x, hull.top(-1.68, 0.42), -1.68)), [Vector2(0.0, 0.022), Vector2(0.008, 0.02), Vector2(0.01, 0.0)], 10, _use(b, CHROME))
	if look["scoop"]:
		_hood_vents(b, hull)
	var pods: int = look["pods"]
	var bar := lamp + 0.09
	_rod(b, Vector3(-0.15 * pods, bar, -2.0), Vector3(0.15 * pods, bar, -2.0), 0.014, TRIM)
	for i in pods:
		var x := (i - (pods - 1) / 2.0) * 0.27
		var at := Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(x, lamp + 0.165, -2.02))
		b.lathe(at, [Vector2(-0.09, 0.0), Vector2(-0.075, 0.055), Vector2(-0.02, 0.105), Vector2(0.03, 0.112), Vector2(0.034, 0.096)], 18, _use(b, TRIM))
		b.lathe(at, [Vector2(0.022, 0.098), Vector2(0.034, 0.05), Vector2(0.038, 0.0)], 18, _use(b, LAMP))
	b.rounded_box(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, -0.30, -1.86)), Vector3(0.95, 0.02, 0.34), 0.008, _use(b, STEEL))
	_licence(b, Transform3D(Basis(Vector3.UP, PI), Vector3(0, -0.17, -2.062)))


static func _rear(b: MeshBatch, hull: Hull, look: Dictionary, full: bool) -> void:
	var tail: float = look["tail_y"]
	var back: float = hull.keys[-1][0]
	_bumper(b, hull, 1.0, TRIM, full)
	if not full:
		for x: float in [-0.52, 0.52]:
			b.box(_at(x, tail, back), Vector3(0.34, 0.13, 0.05), _use(b, TAIL))
		b.box(_at(0, tail - 0.14, back + 0.01), Vector3(0.44, 0.11, 0.03), _use(b, PLATE))
		return
	b.rounded_box(_at(0, tail, back + 0.002), Vector3(1.42, 0.165, 0.03), 0.012, _use(b, TRIM))
	for x: float in [-1.0, 1.0]:
		b.rounded_box(_at(0.565 * x, tail, back + 0.015), Vector3(0.24, 0.13, 0.04), 0.014, _use(b, TAIL))
		b.rounded_box(_at(0.395 * x, tail + 0.034, back + 0.015), Vector3(0.085, 0.06, 0.04), 0.012, _use(b, AMBER))
		b.rounded_box(_at(0.395 * x, tail - 0.034, back + 0.015), Vector3(0.085, 0.06, 0.04), 0.012, _use(b, PLATE))
		for k in 2:  # 등 안의 가로 골
			b.box(_at(0.565 * x, tail - 0.022 + 0.044 * k, back + 0.036), Vector3(0.22, 0.006, 0.004), _use(b, SEAM))
	b.rounded_box(_at(0, tail + 0.055, back + 0.02), Vector3(0.24, 0.022, 0.04), 0.008, _use(b, CHROME))
	_licence(b, _at(0, tail - 0.02, back + 0.028))
	for x: float in [0.40, 0.50]:
		b.lathe(Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(x, -0.29, back - 0.02)), [Vector2(-0.2, 0.034), Vector2(0.09, 0.036), Vector2(0.09, 0.028), Vector2(-0.02, 0.026), Vector2(-0.02, 0.0)], 12, _use(b, STEEL))
	if look.has("spare"):
		_wheel(b, Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(0, 0.36, back + 0.14)), 1.0, Detail.FULL)


## 앞뒤를 감싸는 범퍼. dir이 -1이면 앞.
static func _bumper(b: MeshBatch, hull: Hull, dir: float, ink: Array, full: bool) -> void:
	var tip := absf(hull.keys[0 if dir < 0 else -1][0])
	var path: Array[Vector2] = []  # (x, z)
	for z: float in [1.665, 1.76, 1.84] if full else [1.665, 1.84]:
		path.append(Vector2(hull.width(z * dir, -0.13) + 0.012, z * dir))
	var half := hull.width((tip - 0.02) * dir, -0.10)
	path.append(Vector2(half - 0.02, (tip - 0.02) * dir))
	path.append(Vector2(half - 0.12, (tip + 0.045) * dir))
	path.append(Vector2(half * 0.45, (tip + 0.065) * dir))
	path.append(Vector2(0, (tip + 0.07) * dir))
	for i in range(path.size() - 2, -1, -1):
		path.append(Vector2(-path[i].x, path[i].y))
	var section := [Vector2(-0.05, -0.29), Vector2(0.0, -0.275), Vector2(0.012, -0.24), Vector2(0.012, -0.12), Vector2(0.0, -0.09), Vector2(-0.06, -0.075)]
	var color := _use(b, ink)
	var grid: Array = []
	var outs: Array[Vector3] = []
	for i in path.size():
		var along := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var out := Vector3(along.y, 0, -along.x)
		if out.dot(Vector3(path[i].x, 0, path[i].y)) < 0.0:
			out = -out
		outs.append(out)
		grid.append(section.map(func(s: Vector2) -> Vector3: return Vector3(path[i].x, s.y, path[i].y) + out * s.x))
	for i in path.size() - 1:
		for k in section.size() - 1:
			var cut: Vector2 = section[k + 1] - section[k]
			var n0 := (outs[i] * cut.y - Vector3.UP * cut.x).normalized()
			var n1 := (outs[i + 1] * cut.y - Vector3.UP * cut.x).normalized()
			b.smooth_quad(grid[i][k], grid[i][k + 1], grid[i + 1][k + 1], grid[i + 1][k], n0, n0, n1, n1, color)
	if full:  # 가운데 고무 띠
		color = _use(b, SEAM if ink == ACCENT else STEEL)
		for i in path.size() - 1:
			var p := Vector3(path[i].x, 0, path[i].y) + outs[i] * 0.017
			var q := Vector3(path[i + 1].x, 0, path[i + 1].y) + outs[i + 1] * 0.017
			b.quad(p + Vector3.UP * -0.20, q + Vector3.UP * -0.20, q + Vector3.UP * -0.17, p + Vector3.UP * -0.17, color)


static func _licence(b: MeshBatch, at: Transform3D) -> void:
	b.rounded_box(at, Vector3(0.42, 0.10, 0.014), 0.005, _use(b, PLATE))
	for i in 7:
		if i != 3:
			b.box(at.translated_local(Vector3(-0.162 + i * 0.054, 0, 0.008)), Vector3(0.030, 0.052 - 0.012 * (i % 2), 0.003), _use(b, SEAM))


## 비행기 날개 단면의 뒷날개.
static func _wing(b: MeshBatch, at: Vector2, full: bool) -> void:
	var half := 0.64
	var foil := [Vector2(-0.16, 0.0), Vector2(-0.10, 0.028), Vector2(0.0, 0.034), Vector2(0.15, 0.03), Vector2(0.15, 0.02), Vector2(0.0, 0.004), Vector2(-0.10, -0.012), Vector2(-0.16, 0.0)]
	var color := _use(b, ACCENT)
	for i in foil.size() - 1:
		var p: Vector2 = foil[i]
		var q: Vector2 = foil[i + 1]
		b.quad(Vector3(-half, at.x + p.y, at.y + p.x), Vector3(half, at.x + p.y, at.y + p.x), Vector3(half, at.x + q.y, at.y + q.x), Vector3(-half, at.x + q.y, at.y + q.x), color)
	for x: float in [-1.0, 1.0]:
		if full:
			b.rounded_box(_at(half * x, at.x - 0.01, at.y), Vector3(0.022, 0.13, 0.36), 0.009, _use(b, MAIN))
		b.box(Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0.44 * x, at.x - 0.10, at.y - 0.05)), Vector3(0.03, 0.22, 0.13), _use(b, TRIM))


static func _rack(b: MeshBatch, look: Dictionary, full: bool) -> void:
	var top: float = look["roof"][1].y + 0.03
	var wide: float = look["roof"][1].x - 0.06
	for x: float in [-wide, wide]:
		_rod(b, Vector3(x, top + 0.07, -0.05), Vector3(x, top + 0.07, 1.10), 0.017, TRIM)
		for z: float in [0.0, 0.52, 1.04]:
			_rod(b, Vector3(x, top - 0.02, z), Vector3(x, top + 0.07, z), 0.014, TRIM)
	for k in 6 if full else 3:
		var z := lerpf(-0.02, 1.07, k / (5.0 if full else 2.0))
		_rod(b, Vector3(-wide, top + 0.07, z), Vector3(wide, top + 0.07, z), 0.012, TRIM)
	if full:  # 짐칸에 묶은 삽과 상자
		b.rounded_box(_at(-0.2, top + 0.13, 0.75), Vector3(0.42, 0.13, 0.34), 0.02, _use(b, FLAP))
		_rod(b, Vector3(0.32, top + 0.10, 0.1), Vector3(0.32, top + 0.10, 0.95), 0.014, GOLD)


## 문, 보닛, 트렁크의 이음선과 손잡이, 번호판, 옆면 무늬.
static func _panel_lines(b: MeshBatch, hull: Hull, look: Dictionary) -> void:
	var low := -0.17
	var edges: Array = [[-0.66, 0.40]] if look["doors"] == 2 else [[-0.66, 0.16], [0.18, 0.80]]
	for d: Array in edges:
		var z0: float = d[0]
		var z1: float = d[1]
		var high: float = minf(hull.at(z0)[4], hull.at(z1)[4]) - 0.02
		_line(b, hull, [Vector2(z0, high), Vector2(z0, low), Vector2(z1, low), Vector2(z1, high)], 0.0045, SEAM)
		for s: float in [-1.0, 1.0]:
			var p := hull.side(z1 - 0.10, high - 0.09, 0.012) * Vector3(s, 1, 1)
			b.rounded_box(Transform3D(Basis.IDENTITY, p), Vector3(0.026, 0.028, 0.13), 0.01, _use(b, TRIM))
	_line(b, hull, [Vector2(-1.80, 0.0), Vector2(-0.70, hull.at(-0.7)[4] - 0.13)] if look["stripe"] == "none" else [Vector2(-0.80, hull.at(-0.8)[4] - 0.06), Vector2(-0.80, -0.17)], 0.004, SEAM)
	_hood_lines(b, hull)
	_top_line(b, hull, Vector2(-0.62, 1.60), Vector2(0.62, 1.60))
	# 옆면 무늬
	match look["stripe"]:
		"slash":
			for k in 3:
				_line(b, hull, [Vector2(0.46 + k * 0.10, -0.12), Vector2(0.60 + k * 0.10, 0.27)], 0.026, ACCENT)
			_line(b, hull, [Vector2(-0.84, 0.10), Vector2(-0.55, 0.10)], 0.02, ACCENT)
		"band":
			for k in 2:
				_line(b, hull, [Vector2(-0.82, 0.12 + k * 0.045), Vector2(0.82, 0.12 + k * 0.045)], 0.012, ACCENT)
		"center":
			_line(b, hull, [Vector2(-0.82, -0.10), Vector2(0.82, -0.10)], 0.035, ACCENT)
	# 참가 번호
	var y0 := -0.09
	var y1 := 0.21
	for s: float in [-1.0, 1.0]:
		var color := _use(b, PLATE)
		for i in 6:
			for j in 4:
				var p: Array = []
				for c: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
					p.append(hull.side(lerpf(-0.50, 0.02, c.x / 6.0), lerpf(y0, y1, c.y / 4.0), 0.004) * Vector3(s, 1, 1))
				b.quad(p[0], p[1], p[2], p[3], color)
		var text: String = look["number"]
		var span := text.length() * 0.17 - 0.05
		for i in text.length():
			# 오른쪽 옆면에서는 z가 줄어드는 쪽이 글자의 오른쪽이다.
			var start := -0.24 + s * (span / 2.0 - i * 0.17)
			for stroke: Array in DIGITS[text[i]]:
				var line: Array = []
				for k in range(0, stroke.size(), 2):
					line.append(Vector2(start - s * float(stroke[k]) * 0.12, lerpf(y0 + 0.045, y1 - 0.045, stroke[k + 1])))
				_line(b, hull, line, 0.014, SEAM, [s], 0.007)


## 옆면을 따라 그은 선. 점은 (z, y).
static func _line(b: MeshBatch, hull: Hull, points: Array, half: float, ink: Array, sides: Array = [-1.0, 1.0], out := 0.003) -> void:
	var color := _use(b, ink)
	for i in points.size() - 1:
		var p: Vector2 = points[i]
		var q: Vector2 = points[i + 1]
		var along := (q - p).normalized() * half
		var over := Vector2(-along.y, along.x)
		p -= along
		q += along
		var parts := maxi(ceili((q - p).length() / 0.09), 1)
		for k in parts:
			var from := p.lerp(q, k / float(parts))
			var to := p.lerp(q, (k + 1) / float(parts))
			for s: float in sides:
				var m := Vector3(s, 1, 1)
				b.quad(hull.side(from.x - over.x, from.y - over.y, out) * m, hull.side(from.x + over.x, from.y + over.y, out) * m,
					hull.side(to.x + over.x, to.y + over.y, out) * m, hull.side(to.x - over.x, to.y - over.y, out) * m, color)


static func _hood_lines(b: MeshBatch, hull: Hull) -> void:
	_top_line(b, hull, Vector2(-0.62, -0.90), Vector2(0.62, -0.90))
	for x: float in [-0.62, 0.62]:
		_top_line(b, hull, Vector2(x, -0.90), Vector2(x, -1.86))


static func _top_line(b: MeshBatch, hull: Hull, from: Vector2, to: Vector2) -> void:
	var color := _use(b, SEAM)
	var over := (to - from).orthogonal().normalized() * 0.004
	for k in 14:
		var p: Array = []
		for c: Vector2 in [from.lerp(to, k / 14.0) - over, from.lerp(to, k / 14.0) + over, from.lerp(to, (k + 1) / 14.0) + over, from.lerp(to, (k + 1) / 14.0) - over]:
			p.append(Vector3(c.x, hull.top(c.y, c.x) + 0.003, c.y))
		b.quad(p[0], p[1], p[2], p[3], color)


## 눈에서 볼 때 뒤쪽 지평선이 비치는 거울의 방향.
static func mirror_basis(at: Vector3, eye: Vector3) -> Basis:
	return Basis.looking_at(-((eye - at).normalized() + Vector3(0, 0.02, 1.0).normalized()))


## eye를 주면 거울을 운전자의 눈에 맞춰 돌린다.
static func _mirrors(b: MeshBatch, look: Dictionary, eye := Vector3.ZERO) -> void:
	var foot: Vector3 = look["base"][0]
	for x: float in [-1.0, 1.0]:
		var arm := Vector3((foot.x + 0.02) * x, foot.y + 0.07, foot.z + 0.20)
		_rod(b, arm, arm + Vector3(0.12 * x, 0.03, 0), 0.014, TRIM)
		var case := Transform3D(Basis(Vector3.UP, 0.12 * x), arm + Vector3(0.17 * x, 0.05, 0))
		if eye != Vector3.ZERO:
			case.basis = mirror_basis(case.origin, eye)
		b.rounded_box(case, Vector3(0.17, 0.11, 0.09), 0.03, _use(b, MAIN))
		b.box(case.translated_local(Vector3(0, 0, 0.046)), Vector3(0.135, 0.08, 0.004), _use(b, CHROME if eye == Vector3.ZERO else MIRROR))


static func _trimmings(b: MeshBatch, hull: Hull, look: Dictionary) -> void:
	_mirrors(b, look)
	for x: float in [-1.0, 1.0]:
		# 흙받이
		for z: float in [-0.83, 1.68]:
			b.box(Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0.79 * x, -0.33, z)), Vector3(0.25, 0.25, 0.012), _use(b, FLAP))
		b.rounded_box(_at((hull.width(0, -0.22) - 0.01) * x, -0.235, 0.0), Vector3(0.06, 0.06, 1.60), 0.02, _use(b, TRIM))
	if look.has("louver"):  # 뒷유리를 덮는 가로 살
		var from: Vector3 = look["roof"][3]
		var to: Vector3 = look["base"][3]
		for k in 7:
			var p := from.lerp(to, (k + 0.6) / 7.6)
			b.rounded_box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, p.y + 0.045, p.z)), Vector3(p.x * 1.8, 0.014, 0.10), 0.006, _use(b, TRIM))


static func _wheel(b: MeshBatch, at: Transform3D, side: float, detail: int) -> void:
	# 도는 모양은 축의 +x가 바깥쪽이라고 보고 만든다.
	at = at * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3.ZERO)
	var r := Vehicle.WHEEL_RADIUS
	if detail == Detail.FAR:
		b.lathe(at, [Vector2(-0.12, 0.0), Vector2(-0.12, r), Vector2(0.12, r), Vector2(0.12, r * 0.66)], 12, _use(b, RUBBER))
		b.lathe(at, [Vector2(0.11, r * 0.66), Vector2(0.09, 0.0)], 10, _use(b, GOLD), Color("6b5120"))
		return
	b.lathe(at, [Vector2(-0.10, 0.10), Vector2(-0.112, 0.225), Vector2(-0.122, 0.27), Vector2(-0.112, 0.312), Vector2(-0.088, r)], 22, _use(b, RUBBER))
	b.lathe(at, [Vector2(0.088, r), Vector2(0.112, 0.312), Vector2(0.122, 0.27), Vector2(0.112, 0.225)], 22, _use(b, RUBBER))
	b.lathe(at, [Vector2(-0.088, r), Vector2(-0.03, r), Vector2(-0.02, r - 0.012), Vector2(0.02, r - 0.012), Vector2(0.03, r), Vector2(0.088, r)], 44, _use(b, RUBBER), Color("39383a"))
	b.lathe(at, [Vector2(0.112, 0.228), Vector2(0.118, 0.218), Vector2(0.105, 0.205), Vector2(0.03, 0.195)], 24, _use(b, GOLD))
	b.lathe(at, [Vector2(0.02, 0.2), Vector2(0.02, 0.0)], 16, _use(b, SEAM))
	b.lathe(at, [Vector2(0.02, 0.15), Vector2(0.035, 0.15), Vector2(0.035, 0.07)], 20, _use(b, STEEL))
	var color := _use(b, GOLD)
	for i in 10:
		var turn := at * Transform3D(Basis(Vector3.RIGHT, TAU * i / 10.0 + (0.10 if i % 2 else -0.10)), Vector3.ZERO)
		var p := [Vector3(0.095, 0.03, -0.020), Vector3(0.095, 0.03, 0.020), Vector3(0.085, 0.207, 0.013), Vector3(0.085, 0.207, -0.013)]
		var back := Vector3(-0.035, 0, 0)
		b.quad(turn * p[0], turn * p[1], turn * p[2], turn * p[3], color)
		b.quad(turn * p[1], turn * p[2], turn * (p[2] + back), turn * (p[1] + back), color.darkened(0.2))
		b.quad(turn * p[0], turn * p[3], turn * (p[3] + back), turn * (p[0] + back), color.darkened(0.2))
	b.lathe(at, [Vector2(0.06, 0.062), Vector2(0.102, 0.056), Vector2(0.106, 0.03)], 14, _use(b, GOLD))
	b.lathe(at, [Vector2(0.10, 0.03), Vector2(0.118, 0.026), Vector2(0.121, 0.0)], 12, _use(b, STEEL))
	for i in 5:
		var a := TAU * i / 5.0
		b.lathe(at.translated_local(Vector3(0.104, cos(a) * 0.043, sin(a) * 0.043)), [Vector2(0.0, 0.009), Vector2(0.012, 0.008), Vector2(0.012, 0.0)], 6, _use(b, CHROME))


static func _rod(b: MeshBatch, from: Vector3, to: Vector3, radius: float, ink: Array) -> void:
	var x := (to - from).normalized()
	var y := x.cross(Vector3.UP if absf(x.y) < 0.9 else Vector3.RIGHT).normalized()
	b.lathe(Transform3D(Basis(x, y, x.cross(y)), from), [Vector2(0, 0), Vector2(0, radius), Vector2((to - from).length(), radius), Vector2((to - from).length(), 0)], 6, _use(b, ink))


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
