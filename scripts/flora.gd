class_name Flora
extends RefCounted
## 나무, 갈대, 관중의 입체 모양. 높이 1을 기준으로 만들고 심을 때 키운다.
## 도로에서 먼 나무는 이 모양을 미리 찍어 둔 그림(tools/bake_textures.gd)으로 대신한다.

const VARIANTS := 2
const PEOPLE := 8

## finish: x는 바람에 흔들리는 정도, y는 0 그대로, 1 잎(가장자리가 들쭉날쭉), 2 사람(제자리에서 뛴다).
const BARK := Vector2(0.02, 0)
const LEAF := Vector2(0.03, 1)

static var _meshes := {}
static var _coarse := false  # 만드는 중인 모양이 먼 곳에 쓸 간단한 것인지
static var _material: ShaderMaterial


## coarse는 멀리 있는 나무와 그림자에 쓰는 간단한 모양이다.
static func mesh(kind: String, variant: int, coarse := false) -> ArrayMesh:
	var id := "%s_%d_%s" % [kind, variant, coarse]
	if not _meshes.has(id):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%s_%d" % [kind, variant])
		_coarse = coarse
		var b := MeshBatch.new()
		match kind:
			"maple": _maple(b, rng)
			"pine": _pine(b, rng)
			"spruce": _spruce(b, rng)
			"birch": _birch(b, rng)
			"snowfir": _snowfir(b, rng)
			"reed": _reed(b, rng)
			"grass": _grass(b, rng)
			"person": _person(b, variant)
		_meshes[id] = b.to_mesh(material())
	return _meshes[id]


static func material() -> ShaderMaterial:
	if _material:
		return _material
	var shader := Shader.new()
	shader.code = "shader_type spatial;
render_mode cull_disabled;
" + SurfaceArt.HAZE_VALUES + "uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 at;
varying vec3 facing;
void vertex() {
	float phase = MODEL_MATRIX[3].x * 0.7 + MODEL_MATRIX[3].z * 0.43;
	at = VERTEX;
	facing = abs(NORMAL);
	if (UV.y > 1.5) {
		VERTEX.y += UV.x * max(sin(TIME * (6.0 + sin(phase) * 1.5) + phase * 5.0), 0.0);
	} else {
		VERTEX.x += sin(TIME * 1.7 + phase) * UV.x * VERTEX.y * VERTEX.y;
	}
}
void fragment() {
	vec3 c = COLOR.rgb;
	if (UV.y > 0.5 && UV.y < 1.5) {
		vec2 uv = facing.y > max(facing.x, facing.z) ? at.xz : (facing.x > facing.z ? at.zy : at.xy);
		float leaf = texture(grain, uv * 3.1).b;
		if (leaf < 0.62 - abs(dot(NORMAL, VIEW)) * 1.3) discard;
		c *= mix(0.45, 1.45, leaf);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
" + SurfaceArt.HAZE + "}"
	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter("grain", SurfaceArt.texture("grain"))
	return _material


## 잎 뭉치 하나. 아래와 안쪽은 어둡게 칠해 그늘진 것처럼 보이게 한다.
static func _puff(b: MeshBatch, center: Vector3, size: Vector3, color: Color, rng: RandomNumberGenerator, heart: Vector3, sides := 9, rings := 5) -> void:
	b.finish = LEAF
	if _coarse:
		sides = 6
		rings = 3
	var grid: Array = []
	for j in rings + 1:
		var row: Array = []
		var lat := PI * j / rings - PI / 2.0
		for i in sides:
			var lon := TAU * (i + 0.5 * (j % 2)) / sides
			var d := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
			var bump := 1.0 if j in [0, rings] else rng.randf_range(0.80, 1.16)
			var p := center + d * size * bump
			var n := (d / size).normalized().lerp((p - heart).normalized(), 0.35).normalized()
			var shade := clampf(0.72 + 0.34 * d.y, 0.42, 1.06) * rng.randf_range(0.92, 1.05)
			row.append([p, n, Color(color.r * shade, color.g * shade, color.b * shade)])
		row.append(row[0])
		grid.append(row)
	for j in rings:
		for i in sides:
			_blend(b, grid[j][i], grid[j][i + 1], grid[j + 1][i + 1])
			_blend(b, grid[j][i], grid[j + 1][i + 1], grid[j + 1][i])


## 꼭짓점마다 색이 다른 삼각형.
static func _blend(b: MeshBatch, p: Array, q: Array, r: Array) -> void:
	var first := b.verts.size()
	b.smooth_tri(p[0], q[0], r[0], p[1], q[1], r[1], p[2])
	if b.verts.size() == first:
		return
	var swapped: bool = b.verts[first + 1] != q[0]
	b.colors[first + 1] = r[2] if swapped else q[2]
	b.colors[first + 2] = q[2] if swapped else r[2]


## 굽은 줄기나 가지. radius는 점마다의 굵기.
static func _limb(b: MeshBatch, path: Array, radius: Array, sides: int, color: Color) -> void:
	if _coarse:
		sides = 3
	for k in path.size() - 1:
		var p: Vector3 = path[k]
		var q: Vector3 = path[k + 1]
		var y := (q - p).normalized()
		var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		var z := x.cross(y)
		for i in sides:
			var u := x * cos(TAU * i / sides) + z * sin(TAU * i / sides)
			var v := x * cos(TAU * (i + 1) / sides) + z * sin(TAU * (i + 1) / sides)
			b.smooth_quad(p + u * radius[k], p + v * radius[k], q + v * radius[k + 1], q + u * radius[k + 1], u, v, v, u, color)


## 활엽수. 잎은 밝은 회색이라 심을 때 준 색으로 물든다.
static func _maple(b: MeshBatch, rng: RandomNumberGenerator) -> void:
	b.finish = BARK
	var bark := Color("6b5546")
	_limb(b, [Vector3(0, -0.05, 0), Vector3(0.012, 0.16, 0), Vector3(-0.008, 0.42, 0.01)], [0.042, 0.028, 0.016], 6, bark)
	var heart := Vector3(0, 0.56, 0)
	for i in 5:
		var a := TAU * i / 5.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0, sin(a))
		var at := out * rng.randf_range(0.17, 0.23) + Vector3.UP * rng.randf_range(0.42, 0.56)
		if i < 3:
			b.finish = BARK
			_limb(b, [Vector3(0, 0.22, 0), at], [0.016, 0.008], 4, bark)
		_puff(b, at, Vector3.ONE * rng.randf_range(0.17, 0.21) * Vector3(1.1, 0.88, 1.1), Color("e4e4e4"), rng, heart)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		_puff(b, Vector3(cos(a) * 0.11, 0.70 + 0.03 * i, sin(a) * 0.11), Vector3(0.20, 0.17, 0.20), Color("f4f4f4"), rng, heart)
	_puff(b, Vector3(0.01, 0.85, 0), Vector3(0.15, 0.13, 0.15), Color.WHITE, rng, heart)


## 붉은 줄기가 휘고 잎이 층층이 퍼진 소나무.
static func _pine(b: MeshBatch, rng: RandomNumberGenerator) -> void:
	b.finish = BARK
	var bark := Color("8a5038")
	var lean := rng.randf_range(0.05, 0.10)
	var path := [Vector3(0, -0.05, 0), Vector3(lean, 0.22, 0.01), Vector3(lean * 0.3, 0.48, 0.02), Vector3(-lean * 0.4, 0.72, 0), Vector3(0, 0.90, 0)]
	_limb(b, path, [0.036, 0.028, 0.022, 0.014, 0.006], 6, bark)
	var layers := [[0.52, 0.27, 0.075], [0.60, -0.25, 0.075], [0.70, 0.17, 0.07], [0.78, -0.15, 0.065], [0.90, 0.0, 0.075]]
	for i in layers.size():
		var l: Array = layers[i]
		var turn := Basis(Vector3.UP, rng.randf_range(-0.9, 0.9))
		var at := turn * Vector3(l[1], l[0], 0)
		b.finish = BARK
		_limb(b, [Vector3(0, float(l[0]) - 0.10, 0), at], [0.014, 0.006], 4, bark)
		var green := Color("3f7d4a") if i % 2 else Color("357043")
		var wide := lerpf(0.23, 0.17, i / 4.0)
		_puff(b, at, Vector3(wide, l[2], wide * 0.95), green, rng, at + Vector3.DOWN * 0.15, 10, 4)
		_puff(b, at + turn * Vector3(-0.09 * signf(float(l[1]) + 0.01), 0.045, 0.06), Vector3(wide * 0.7, float(l[2]) * 0.8, wide * 0.7), green.lightened(0.07), rng, at + Vector3.DOWN * 0.15, 8, 4)


## 가지가 아래로 처진 전나무.
static func _spruce(b: MeshBatch, rng: RandomNumberGenerator) -> void:
	b.finish = BARK
	_limb(b, [Vector3(0, -0.05, 0), Vector3(0, 0.3, 0)], [0.022, 0.016], 6, Color("5a4030"))
	b.finish = LEAF
	var layers := 5 if _coarse else 7
	var sides := 7 if _coarse else 11
	for k in layers:
		var t := k / float(layers - 1)
		var y0 := lerpf(0.12, 0.84, t)
		var r := lerpf(0.235, 0.05, pow(t, 0.9))
		var tall := lerpf(0.24, 0.16, t)
		var tip := [Vector3(0, y0 + tall, 0), Vector3.UP, Color("4a8562").darkened(0.1 * (1.0 - t))]
		var rim: Array = []
		var under: Array = []
		for i in sides:
			var a := TAU * (i + 0.5 * (k % 2)) / sides
			var reach := r * (rng.randf_range(0.98, 1.16) if i % 2 else rng.randf_range(0.70, 0.84))
			var d := Vector3(cos(a), 0, sin(a))
			var y := y0 - (0.030 if i % 2 else 0.0)
			rim.append([d * reach + Vector3.UP * y, (d + Vector3.UP * 0.55).normalized(), Color("3f7857").darkened(0.12 * (1.0 - t)).lightened(0.05 * (i % 2))])
			under.append([d * reach * 0.25 + Vector3.UP * (y0 + 0.035), Vector3.DOWN, Color("1d3a2b")])
		for i in sides:
			var j := (i + 1) % sides
			_blend(b, tip, rim[i], rim[j])
			_blend(b, rim[i], rim[j], under[i])
			_blend(b, rim[j], under[j], under[i])


## 가지마다 눈을 인 전나무. 가지 끝은 처지고, 눈은 위쪽에 두껍게 얹힌다.
static func _snowfir(b: MeshBatch, rng: RandomNumberGenerator) -> void:
	b.finish = BARK
	_limb(b, [Vector3(0, -0.05, 0), Vector3(0, 0.3, 0)], [0.020, 0.014], 6, Color("4b3a30"))
	b.finish = LEAF
	var layers := 6 if _coarse else 9
	var sides := 7 if _coarse else 13
	for k in layers:
		var t := k / float(layers - 1)
		var y0 := lerpf(0.10, 0.86, t)
		var r := lerpf(0.215, 0.035, pow(t, 0.85))
		var tall := lerpf(0.19, 0.14, t)
		var tip := [Vector3(0, y0 + tall, 0), Vector3.UP, Color("eef3fb")]
		var middle: Array = []
		var rim: Array = []
		var under: Array = []
		for i in sides:
			var a := TAU * (i + 0.5 * (k % 2) + rng.randf_range(-0.2, 0.2)) / sides
			var long := i % 2 == 0
			var reach := r * (rng.randf_range(1.0, 1.20) if long else rng.randf_range(0.62, 0.80))
			var d := Vector3(cos(a), 0, sin(a))
			var snowy := rng.randf_range(0.55, 1.0)
			middle.append([d * reach * 0.58 + Vector3.UP * (y0 + tall * 0.34), (d * 0.6 + Vector3.UP).normalized(), Color("2f5a48").lerp(Color("e9f0fa"), snowy)])
			rim.append([d * reach + Vector3.UP * (y0 - (0.038 if long else 0.008)), (d + Vector3.UP * 0.5).normalized(), Color("27503f").lerp(Color("dbe6f5"), snowy * (0.75 if long else 0.25))])
			under.append([d * reach * 0.25 + Vector3.UP * (y0 + 0.03), Vector3.DOWN, Color("14281f")])
		for i in sides:
			var j := (i + 1) % sides
			_blend(b, tip, middle[i], middle[j])
			_blend(b, middle[i], rim[i], rim[j])
			_blend(b, middle[i], rim[j], middle[j])
			_blend(b, rim[i], rim[j], under[i])
			_blend(b, rim[j], under[j], under[i])


## 흰 줄기 세 개가 모여 선 자작나무.
static func _birch(b: MeshBatch, rng: RandomNumberGenerator) -> void:
	for k in 3:
		var a := TAU * k / 3.0
		var foot := Vector3(cos(a), 0, sin(a)) * 0.035
		var tip := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.08, 0.13) + Vector3.UP * rng.randf_range(0.82, 0.95)
		b.finish = BARK
		var parts := 2.0 if _coarse else 7.0
		for i in 2 if _coarse else 7:
			var p := foot.lerp(tip, i / parts)
			var q := foot.lerp(tip, (i + 0.86) / parts)
			var r := foot.lerp(tip, (i + 1) / parts)
			var w := lerpf(0.014, 0.005, i / parts)
			_limb(b, [p, q], [w, w * 0.95], 5, Color("e9e7df"))
			_limb(b, [q, r], [w * 0.97, w * 0.95], 5, Color("4a4944"))
		for i in 4:
			var at := foot.lerp(tip, 0.48 + 0.16 * i) + Vector3(rng.randf_range(-0.07, 0.07), 0, rng.randf_range(-0.07, 0.07))
			_puff(b, at, Vector3(0.105, 0.09, 0.105) * lerpf(1.1, 0.7, i / 3.0), Color("eeeeee"), rng, Vector3(0, 0.6, 0), 7, 4)


static func _reed(b: MeshBatch, rng: RandomNumberGenerator) -> void:
	b.finish = Vector2(0.10, 0)
	for i in 22:
		var a := rng.randf_range(0, TAU)
		var foot := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.34)
		var tall := rng.randf_range(0.62, 1.0)
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.04, 0.24) + Vector3(0.08, 0, 0)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.011
		var middle := foot + lean * 0.35 + Vector3.UP * tall * 0.6
		var tip := foot + lean + Vector3.UP * tall
		var tone := Color("a89a55").lerp(Color("d2bd76"), rng.randf())
		b.smooth_quad(foot - side, foot + side, middle + side, middle - side, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, tone)
		b.smooth_tri(middle - side, middle + side, tip, Vector3.UP, Vector3.UP, Vector3.UP, tone.lightened(0.1))
		if i % 2 == 0:  # 이삭
			var bend := (tip - middle).normalized() * 0.17 + Vector3(0.04, -0.02, 0)
			b.smooth_quad(tip - bend * 0.3, tip + side * 2.4 + bend * 0.35, tip + bend, tip - side * 2.4 + bend * 0.35, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Color("efe2bd"))


## 길섶의 낮은 풀. 심을 때 준 색으로 물든다.
static func _grass(b: MeshBatch, rng: RandomNumberGenerator) -> void:
	b.finish = Vector2(0.12, 0)
	for i in 16:
		var a := rng.randf_range(0, TAU)
		var foot := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.7)
		var out := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.1, 0.45)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.05
		var light := rng.randf_range(0.75, 1.0)
		b.smooth_tri(foot - side, foot + side, foot + out + Vector3.UP * rng.randf_range(0.5, 1.0), Vector3.UP, Vector3.UP, Vector3.UP, Color(light, light, light))


## 관중 한 사람. 키 1에 맞춘다. variant마다 옷과 자세가 다르다.
static func _person(b: MeshBatch, variant: int) -> void:
	var shirts := ["e4483a", "2c77d1", "f3c02d", "f1efe6", "34a56b", "e8772e", "7b4fb5", "2f3a4a"]
	var pants := ["2b3446", "54585f", "3b4a66", "6b5a45"]
	var hats := ["", "f1efe6", "", "e4483a", "", "2c77d1", "f3c02d", ""]
	var skin := Color("e6b48c")
	var shirt := Color(shirts[variant % shirts.size()])
	var cheer := variant % 2 == 1
	b.finish = Vector2(0.07 if cheer else 0.015, 2)
	for x: float in [-1.0, 1.0]:
		_limb(b, [Vector3(0.052 * x, 0.02, 0), Vector3(0.045 * x, 0.25, 0.01), Vector3(0.042 * x, 0.48, 0)], [0.030, 0.036, 0.046], 5, Color(pants[variant % 4]))
		b.box(Transform3D(Basis.IDENTITY, Vector3(0.052 * x, 0.018, 0.018)), Vector3(0.055, 0.036, 0.12), Color("e8e6e0") if variant % 3 else Color("26282c"))
		var elbow := Vector3(0.165 * x, 0.84, 0.03) if cheer else Vector3(0.150 * x, 0.60, 0.0)
		var hand := Vector3(0.150 * x, 1.02, 0.04) if cheer else (Vector3(0.05 * x, 0.63, 0.12) if variant % 4 == 0 else Vector3(0.150 * x, 0.45, 0.04))
		_limb(b, [Vector3(0.095 * x, 0.775, 0), elbow], [0.034, 0.026], 5, shirt)
		_limb(b, [elbow, hand], [0.022, 0.018], 5, skin)
	_limb(b, [Vector3(0, 0.45, 0), Vector3(0, 0.62, 0), Vector3(0, 0.77, 0), Vector3(0, 0.82, 0)], [0.086, 0.088, 0.108, 0.040], 8, shirt)
	_limb(b, [Vector3(0, 0.80, 0), Vector3(0, 0.86, 0)], [0.030, 0.030], 6, skin)
	_limb(b, [Vector3(0, 0.835, 0.004), Vector3(0, 0.875, 0.008), Vector3(0, 0.945, 0.004), Vector3(0, 0.975, 0)], [0.030, 0.056, 0.058, 0.035], 8, skin)
	var hair := Color("241d1b") if hats[variant % 8] == "" else Color(hats[variant % 8])
	_limb(b, [Vector3(0, 0.915, -0.014), Vector3(0, 0.965, -0.010), Vector3(0, 1.0, -0.004)], [0.065, 0.062, 0.018], 8, hair)
	if hats[variant % 8] != "":
		b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.945, 0.075)), Vector3(0.085, 0.010, 0.07), hair)
	if variant == 3:  # 손에 든 깃발
		_limb(b, [Vector3(0.15, 1.0, 0.04), Vector3(0.19, 1.42, 0.05)], [0.006, 0.006], 4, Color("d8d8d2"))
		b.quad(Vector3(0.19, 1.42, 0.05), Vector3(0.46, 1.38, 0.09), Vector3(0.44, 1.21, 0.05), Vector3(0.17, 1.22, 0.05), Color("f1efe6"))
