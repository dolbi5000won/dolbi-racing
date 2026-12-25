class_name CarModel
extends RefCounted
## 직접 디자인한 가상의 해치백 랠리카. 앞은 -Z, 원점은 Vehicle의 원점과 같다.

const WHEEL_Y := -0.177
const GROUND_Y := -0.507
const GLASS := Color("1d2a38")
const BLACK := Color("1b1d21")

## [z, 아래 반폭, 위 반폭, 아래 높이, 위 높이]
const BODY := [
	[-1.98, 0.66, 0.60, -0.16, 0.06], [-1.84, 0.78, 0.73, -0.25, 0.17], [-1.25, 0.83, 0.78, -0.25, 0.27],
	[-0.72, 0.83, 0.79, -0.25, 0.34], [0.90, 0.84, 0.79, -0.25, 0.38], [1.58, 0.84, 0.77, -0.25, 0.40],
	[1.88, 0.80, 0.72, -0.20, 0.38], [1.96, 0.74, 0.68, -0.10, 0.30],
]

static var _material: Material


static func material() -> Material:
	if _material == null:
		var m := MeshBatch.paint()
		m.roughness = 0.4
		_material = m
	return _material


## 바퀴까지 한 덩어리인 상대 차량. 바닥이 y=0이다.
static func build_static(main: Color, accent: Color) -> Node3D:
	var b := MeshBatch.new()
	body(b, main, accent)
	for x: float in [-0.78, 0.78]:
		for z: float in [-1.25, 1.25]:
			wheel(b, Transform3D(Basis.IDENTITY, Vector3(x, WHEEL_Y, z)))
	var holder := Node3D.new()
	b.commit(holder, material(), true).position.y = -GROUND_Y
	return holder


static func body(b: MeshBatch, main: Color, accent: Color) -> void:
	var rings: Array = []
	for s: Array in BODY:
		var z: float = s[0]
		var mid: float = maxf(s[1], s[2]) + 0.03
		var y_mid := lerpf(s[3], s[4], 0.55)
		var half := [Vector3(s[1], s[3], z), Vector3(mid, y_mid, z), Vector3(s[2], s[4] - 0.05, z), Vector3(s[2] - 0.12, s[4], z)]
		var ring: Array[Vector3] = []
		for p: Vector3 in half:
			ring.append(Vector3(-p.x, p.y, p.z))
		ring.append(Vector3(0, s[4] + 0.03, z))
		half.reverse()
		ring.append_array(half)
		rings.append(ring)
	for i in rings.size() - 1:
		for k in 8:
			var color := main
			if k == 0 or k == 7:
				color = accent
			elif (k == 3 or k == 4) and i < 3:
				color = accent if i > 0 else main
			b.quad(rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k], color)
	for end: int in [0, rings.size() - 1]:
		for k in range(1, 8):
			b.tri(rings[end][0], rings[end][k], rings[end][k + 1], main.darkened(0.1))
	_cabin(b, main, accent)
	_details(b, main, accent)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.25, 1.25]:
			_arch(b, x, z, main)


static func _cabin(b: MeshBatch, main: Color, accent: Color) -> void:
	var base := [Vector3(0.70, 0.35, -0.80), Vector3(0.74, 0.37, 0.10), Vector3(0.74, 0.38, 0.85), Vector3(0.68, 0.40, 1.62)]
	var roof := [Vector3(0.55, 0.78, -0.12), Vector3(0.58, 0.82, 0.20), Vector3(0.58, 0.82, 0.85), Vector3(0.54, 0.78, 1.18)]
	var m := Vector3(-1, 1, 1)
	b.quad(base[0] * m, base[0], roof[0], roof[0] * m, GLASS)
	b.quad(base[3], base[3] * m, roof[3] * m, roof[3], GLASS)
	for i in 3:
		b.quad(roof[i] * m, roof[i], roof[i + 1], roof[i + 1] * m, accent if i == 1 else main)
		for side: Vector3 in [Vector3.ONE, m]:
			var color := GLASS if i < 2 else GLASS.lightened(0.05)
			b.quad(base[i] * side, base[i + 1] * side, roof[i + 1] * side, roof[i] * side, color)
	# 기둥
	for side: float in [-1.0, 1.0]:
		var flip := Vector3(side, 1, 1)
		for i in 4:
			var width := Vector3(0, 0, 0.05)
			var out := Vector3(0.015, 0, 0)
			b.quad((base[i] - width + out) * flip, (base[i] + width + out) * flip, (roof[i] + width + out) * flip, (roof[i] - width + out) * flip, main)
	b.box(_at(0, 0.87, 0.18), Vector3(0.42, 0.10, 0.34), main.darkened(0.15))
	b.box(_at(0, 0.87, 0.0), Vector3(0.36, 0.06, 0.03), BLACK)


static func _details(b: MeshBatch, main: Color, accent: Color) -> void:
	# 범퍼, 그릴, 등화류
	b.box(_at(0, -0.17, -1.95), Vector3(1.38, 0.14, 0.16), accent)
	b.box(_at(0, 0.0, -1.985), Vector3(0.62, 0.09, 0.04), BLACK)
	b.box(_at(0, -0.2, 1.95), Vector3(1.44, 0.14, 0.12), BLACK)
	b.box(_at(0, 0.02, 1.975), Vector3(0.5, 0.12, 0.03), Color("eeeade"))
	for x: float in [-1.0, 1.0]:
		b.box(_at(0.5 * x, 0.03, -1.955), Vector3(0.24, 0.13, 0.08), Color("fff4c8"))
		b.box(_at(0.52 * x, 0.18, 1.955), Vector3(0.32, 0.13, 0.05), Color("d8202a"))
		b.box(_at(0.40 * x, 0.18, 1.965), Vector3(0.08, 0.13, 0.05), Color("ffab2e"))
		b.box(_at(0.86 * x, 0.42, -0.55), Vector3(0.16, 0.10, 0.08), main)
		b.box(_at(0.87 * x, -0.22, 0.0), Vector3(0.05, 0.10, 1.6), BLACK)
		# 흙받이
		b.box(_at(0.78 * x, -0.33, 1.70), Vector3(0.24, 0.24, 0.02), Color("c93327"))
		# 옆면 사선 줄무늬
		for k in 3:
			var z := 0.15 + k * 0.22
			var o := 0.875 * x
			b.quad(Vector3(o, -0.17, z), Vector3(o, -0.17, z + 0.12), Vector3(o * 0.965, 0.29, z + 0.42), Vector3(o * 0.965, 0.29, z + 0.30), accent)
		# 뒷날개 기둥
		b.box(_at(0.50 * x, 0.84, 1.28), Vector3(0.04, 0.16, 0.16), main)
	b.box(_at(0, 0.93, 1.34), Vector3(1.24, 0.04, 0.30), accent)
	b.box(_at(0, -0.24, 2.0), Vector3(0.12, 0.08, 0.14), Color("a6a9ad"))
	# 보조등 네 개
	for x: float in [-0.39, -0.13, 0.13, 0.39]:
		_disc(b, Vector3(x, 0.17, -2.03), Vector3(0, 0, -1), 0.10, 10, Color("fff7d6"), 0.14, BLACK)


static func _arch(b: MeshBatch, side: float, z: float, color: Color) -> void:
	var center := Vector3(0.855 * side, WHEEL_Y + 0.02, z)
	_disc(b, center, Vector3(side, 0, 0), 0.39, 16, BLACK)
	for i in 12:
		var a0 := PI * i / 12.0
		var a1 := PI * (i + 1) / 12.0
		var p0 := Vector3(0, sin(a0), cos(a0))
		var p1 := Vector3(0, sin(a1), cos(a1))
		var out := Vector3(0.07 * side, 0, 0)
		b.quad(center + p0 * 0.38 + out, center + p1 * 0.38 + out, center + p1 * 0.45 + out * 0.8, center + p0 * 0.45 + out * 0.8, color.lightened(0.06))
		b.quad(center + p0 * 0.45 + out * 0.8, center + p1 * 0.45 + out * 0.8, center + p1 * 0.49 - out, center + p0 * 0.49 - out, color)


static func wheel(b: MeshBatch, at: Transform3D) -> void:
	var r := Vehicle.WHEEL_RADIUS
	for i in 20:
		var a0 := TAU * i / 20.0
		var a1 := TAU * (i + 1) / 20.0
		var p0 := Vector3(0, cos(a0), sin(a0)) * r
		var p1 := Vector3(0, cos(a1), sin(a1)) * r
		var w := Vector3(0.12, 0, 0)
		b.quad(at * (p0 - w), at * (p1 - w), at * (p1 + w), at * (p0 + w), BLACK.lightened(0.04 * (i % 2)))
	for side: float in [-1.0, 1.0]:
		var c := at * Vector3(0.121 * side, 0, 0)
		var n := at.basis * Vector3(side, 0, 0)
		_disc(b, c, n, r, 20, BLACK)
		_disc(b, c + n * 0.004, n, r * 0.68, 16, Color("d9b45a"))
		for i in 5:
			var a := TAU * i / 5.0
			var hole := at.basis * Vector3(0, cos(a), sin(a)) * r * 0.42
			_disc(b, c + n * 0.008 + hole, n, r * 0.13, 6, Color("4a3c22"))


static func _disc(b: MeshBatch, c: Vector3, n: Vector3, r: float, sides: int, color: Color, depth := 0.0, rim := Color.BLACK) -> void:
	var u := n.cross(Vector3.UP).normalized()
	var v := n.cross(u)
	for i in sides:
		var a := TAU * i / sides
		var a2 := TAU * (i + 1) / sides
		var p := (u * cos(a) + v * sin(a)) * r
		var q := (u * cos(a2) + v * sin(a2)) * r
		b.tri(c, c + p, c + q, color)
		if depth > 0.0:
			b.quad(c + p, c + q, c + q - n * depth, c + p - n * depth, rim)


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
