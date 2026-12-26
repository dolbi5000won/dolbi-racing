class_name SeoulLandmarks
extends RefCounted
## 한강 도심길에 서는 서울의 명소. at의 원점은 바닥 가운데, +Z가 앞면이다. 상호와 상표는 쓰지 않는다.

const GRANITE := KoreaLandmarks.GRANITE
const DARK := KoreaLandmarks.DARK
const BRONZE := Color("6b7a66")
const STEEL := Color("aeb6bc")
const PALE := Color("dcd8cc")


## 동대문(흥인지문): 문루 앞을 반달 모양의 옹성이 감싼다.
static func east_gate(b: MeshBatch, at: Transform3D) -> void:
	KoreaLandmarks.palace_gate(b, at.translated_local(Vector3(0, 0, -7)), 21.0, 1)
	var steps := 18
	var radius := 13.0
	for i in steps:
		var a := lerpf(PI * 1.02, PI * 0.22, (i + 0.5) / steps)  # 왼쪽 끝에서 앞을 돌아 오른쪽 앞에서 열린다
		var wall := at * Transform3D(Basis(Vector3.UP, PI / 2.0 - a), Vector3(cos(a) * radius, 0, sin(a) * radius - 4.0))
		for row in 5:
			_box(b, wall, Vector3(0, 0.52 + row * 1.04, 0), Vector3(1.95, 1.04, 2.1 - row * 0.08), GRANITE.darkened(0.03 + 0.07 * ((row + i) % 2)))
		_box(b, wall, Vector3(0, 5.75, 0.6), Vector3(1.45, 1.1, 0.7), GRANITE.lightened(0.04))
		_box(b, wall, Vector3(0, 6.38, 0.6), Vector3(1.6, 0.18, 0.95), KoreaProps.TILE)


## 동대문디자인플라자: 은빛 판으로 덮인 물결 모양의 건물. 아래가 안으로 들어가 떠 있는 듯하다.
static func design_plaza(b: MeshBatch, at: Transform3D) -> void:
	var around := 90
	# [바깥 테두리에 견준 크기, 높이]
	var rings := [[0.80, 0.0], [0.80, 2.4], [0.88, 4.6], [0.96, 7.2], [1.0, 10.0], [0.99, 12.8], [0.94, 15.2], [0.85, 17.0], [0.70, 18.3], [0.48, 19.0], [0.24, 19.3], [0.0, 19.4]]
	var grid: Array[Vector3] = []
	for ring: Array in rings:
		for i in around:
			var u := TAU * i / around
			var wave := 1.0 + 0.17 * sin(2.0 * u + 0.7) + 0.08 * sin(3.0 * u - 0.5)
			var size: float = ring[0]
			# 앞쪽 입구는 처마 밑으로 깊이 들어간다.
			size -= 0.24 * _door(u) * clampf(1.0 - float(ring[1]) / 6.5, 0.0, 1.0)
			var tall: float = ring[1] * (1.0 + (0.34 * cos(u - 0.35) + 0.10 * sin(2.0 * u)) * float(ring[0]))
			grid.append(Vector3(cos(u) * 55.0 * wave * size, tall, sin(u) * 27.0 * wave * size))
	var normals: Array[Vector3] = []
	for j in rings.size():
		for i in around:
			var side := grid[j * around + (i + 1) % around] - grid[j * around + (i + around - 1) % around]
			var rise := grid[mini(j + 1, rings.size() - 1) * around + i] - grid[maxi(j - 1, 0) * around + i]
			var n := rise.cross(side).normalized() if j < rings.size() - 1 else Vector3.UP
			var out := grid[j * around + i] - Vector3(0, 6.0, 0)
			normals.append(at.basis * (n if n.dot(out) >= 0.0 else -n))
	for j in rings.size() - 1:
		for i in around:
			var k := j * around + i
			var l := j * around + (i + 1) % around
			var u := TAU * (i + 0.5) / around
			var panel := (i * 7 + j * 13 + (i / 3) * 5) % 9
			var tone := Color("c3c9ce").darkened(0.016 * panel)
			b.finish = Vector2(5, 0)
			if j < 2 and _door(u) > 0.35:
				tone = Color("3d5462")
				b.finish = Vector2(1, 0)
			elif j >= 7 and cos(u - 2.6) > 0.1:  # 지붕의 잔디 언덕
				tone = Color("88996a").darkened(0.015 * panel)
				b.finish = Vector2.ZERO
			b.smooth_quad(at * grid[k], at * grid[l], at * grid[l + around], at * grid[k + around], normals[k], normals[l], normals[l + around], normals[k + around], tone)
	b.finish = Vector2.ZERO


static func _door(u: float) -> float:
	return exp(-pow(angle_difference(u, PI * 0.5) / 0.42, 2.0))


## 여의도 국회의사당: 줄지은 돌기둥이 넓은 지붕을 받치고, 그 위에 푸른 돔이 얹혀 있다.
static func assembly(b: MeshBatch, at: Transform3D) -> void:
	_box(b, at, Vector3(0, 0.9, 0), Vector3(86, 1.8, 58), GRANITE.darkened(0.10))
	for i in 6:  # 앞 계단
		var deep := 6.0 - i
		_box(b, at, Vector3(0, 0.15 * (i + 1), 29.0 + deep / 2.0), Vector3(42, 0.3 * (i + 1), deep), GRANITE.lightened(0.02 * (i % 2)))
	_box(b, at, Vector3(0, 9.8, 0), Vector3(66, 16.0, 40), PALE.darkened(0.22))
	var bays := 13
	for i in bays:
		var x := lerpf(-30.0, 30.0, i / float(bays - 1))
		for z: float in [-20.05, 20.05]:
			KoreaProps._window(b, at, Vector3(x, 9.4, z), Vector3(3.3, 13.4, 0.2), Color("54697a"))
			for y: float in [6.0, 10.4]:
				_box(b, at, Vector3(x, y, z * 1.006), Vector3(3.5, 0.35, 0.2), PALE.darkened(0.12))
	for i in 7:
		var z := lerpf(-16.0, 16.0, i / 6.0)
		for x: float in [-33.05, 33.05]:
			KoreaProps._window(b, at, Vector3(x, 9.4, z), Vector3(0.2, 13.4, 3.3), Color("54697a"))
	b.finish = Vector2(2, 0)
	for i in 8:  # 돌기둥 스물네 개
		var x := lerpf(-38.0, 38.0, i / 7.0)
		for z: float in [-25.0, 25.0]:
			_pillar(b, at, Vector3(x, 1.8, z))
	for i in 4:
		var z := lerpf(-15.0, 15.0, i / 3.0)
		for x: float in [-38.0, 38.0]:
			_pillar(b, at, Vector3(x, 1.8, z))
	_box(b, at, Vector3(0, 19.4, 0), Vector3(82, 2.6, 56), PALE)
	b.finish = Vector2.ZERO
	_box(b, at, Vector3(0, 18.0, 0), Vector3(79, 0.5, 53), PALE.darkened(0.3))
	_box(b, at, Vector3(0, 20.95, 0), Vector3(83.4, 0.6, 57.4), PALE.darkened(0.06))
	_box(b, at, Vector3(0, 22.7, 0), Vector3(52, 3.2, 38), PALE.darkened(0.05))
	b.cone(at * Vector3(0, 24.2, 0), 20.0, 1.2, 36, PALE, 1.0)
	b.cone(at * Vector3(0, 25.4, 0), 18.6, 2.6, 36, PALE.darkened(0.12), 1.0)
	b.finish = Vector2(2, 0)
	var dome: Array = []
	for i in 10:
		var a := PI / 2.0 * i / 9.0
		dome.append(Vector2(sin(a) * 13.0, cos(a) * 19.2))
	b.lathe(_upright(at, 28.0), dome, 40, Color("83a99c"), Color("769c90"))
	b.finish = Vector2.ZERO
	b.cone(at * Vector3(0, 40.8, 0), 1.0, 1.6, 10, Color("6f9488"), 0.3)


static func _pillar(b: MeshBatch, at: Transform3D, foot: Vector3) -> void:
	_box(b, at, foot + Vector3(0, 0.35, 0), Vector3(3.2, 0.7, 3.2), PALE.darkened(0.08))
	b.cone(at * (foot + Vector3(0, 0.7, 0)), 1.25, 14.4, 12, PALE.lightened(0.12), 0.92)
	_box(b, at, foot + Vector3(0, 15.5, 0), Vector3(3.3, 0.9, 3.3), PALE)


## 이순신 장군 동상: 높은 돌 받침 위에 갑옷을 입고 오른손에 큰 칼을 쥔 모습. 받침 앞에는 거북선이 놓인다.
static func admiral(b: MeshBatch, at: Transform3D) -> void:
	for i in 3:
		_box(b, at, Vector3(0, 0.25 + i * 0.5, 0.6 - i * 0.2), Vector3(10.0 - i * 1.5, 0.5, 11.0 - i * 1.7), GRANITE.darkened(0.05 * (i % 2)))
	b.finish = Vector2(2, 0)
	_taper(b, at.translated_local(Vector3(0, 1.5, 0)), Vector2(2.75, 2.5), Vector2(2.0, 1.8), 8.0, GRANITE.lightened(0.06))
	_box(b, at, Vector3(0, 9.7, 0), Vector3(4.7, 0.45, 4.3), GRANITE.lightened(0.12))
	for y: float in [3.4, 5.4, 7.4]:  # 돌을 쌓은 이음매
		var part := (y - 1.5) / 8.0
		_box(b, at, Vector3(0, y, 0), Vector3(lerpf(5.5, 4.0, part) + 0.03, 0.06, lerpf(5.0, 3.6, part) + 0.03), GRANITE.darkened(0.35))
	var tilt := at * Transform3D(Basis(Vector3.RIGHT, -0.087), Vector3(0, 6.2, 2.13))
	_box(b, tilt, Vector3.ZERO, Vector3(1.5, 4.6, 0.16), BRONZE.darkened(0.45))
	for i in 5:  # 새김글
		_box(b, tilt, Vector3(0, 1.75 - i * 0.86, 0.09), Vector3(0.62, 0.56, 0.05), Color("d9c27a"))
	_little_ship(b, at.translated_local(Vector3(0, 1.5, 4.1)))
	for x: float in [-1.0, 1.0]:  # 북
		b.lathe(at * Transform3D(Basis.IDENTITY, Vector3(x * 3.5 - 0.55, 2.35, 3.6)), [Vector2(0, 0.0), Vector2(0, 0.62), Vector2(0.55, 0.78), Vector2(1.1, 0.62), Vector2(1.1, 0.0)], 12, Color("8e3a2c"))
	_warrior(b, at.translated_local(Vector3(0, 9.9, 0)))
	b.finish = Vector2.ZERO


static func _little_ship(b: MeshBatch, at: Transform3D) -> void:
	var wood := BRONZE.darkened(0.2)
	b.rounded_box(at.translated_local(Vector3(0, 0.55, 0)), Vector3(3.6, 0.8, 1.5), 0.3, wood)
	b.rounded_box(at.translated_local(Vector3(0, 1.05, 0)), Vector3(3.3, 0.75, 1.7), 0.35, BRONZE.darkened(0.05))
	for i in 5:
		b.cone(at * Vector3(-1.2 + i * 0.6, 1.4, 0), 0.05, 0.25, 5, BRONZE.lightened(0.2))
	_rod(b, at * Vector3(1.6, 1.1, 0), at * Vector3(2.4, 1.75, 0), 0.2, wood)
	b.rounded_box(at.translated_local(Vector3(2.6, 1.85, 0)), Vector3(0.7, 0.45, 0.45), 0.12, BRONZE)


static func _warrior(b: MeshBatch, at: Transform3D) -> void:
	var metal := BRONZE
	for x: float in [-0.55, 0.55]:
		b.rounded_box(at.translated_local(Vector3(x, 0.32, 0.22)), Vector3(0.8, 0.64, 1.4), 0.18, metal.darkened(0.2))
		_rod(b, at * Vector3(x, 0.5, 0), at * Vector3(x * 0.9, 1.6, 0), 0.40, metal.darkened(0.1))
	# 비늘 갑옷 자락은 아래로 넓게 퍼지고 층이 진다.
	for i in 5:
		var y := 1.05 + i * 0.52
		b.cone(at * Vector3(0, y, 0), 1.52 - i * 0.10, 0.56, 16, metal.darkened(0.12 * (i % 2)), 0.90)
	b.cone(at * Vector3(0, 3.62, 0), 1.10, 0.34, 16, metal.darkened(0.3), 1.0)
	b.cone(at * Vector3(0, 3.94, 0), 1.04, 1.55, 16, metal, 1.12)
	for i in 3:
		b.cone(at * Vector3(0, 4.15 + i * 0.45, 0), 1.10 + i * 0.03, 0.06, 16, metal.darkened(0.3), 1.0)
	b.rounded_box(at.translated_local(Vector3(0, 5.55, 0)), Vector3(3.0, 0.75, 1.5), 0.36, metal.lightened(0.04))
	for x: float in [-1.0, 1.0]:  # 어깨 갑옷
		var guard := at * Transform3D(Basis(Vector3.BACK, x * 0.22), Vector3(x * 1.52, 5.1, 0))
		b.rounded_box(guard, Vector3(0.78, 1.45, 1.5), 0.28, metal.darkened(0.06))
		_box(b, guard, Vector3(0, -0.25, 0), Vector3(0.84, 0.07, 1.55), metal.darkened(0.35))
	# 오른손(보는 쪽에서 왼쪽)은 앞에 세운 칼을 쥐고, 왼손은 허리에 둔다.
	_rod(b, at * Vector3(-1.60, 4.75, 0.05), at * Vector3(-1.72, 3.75, 0.45), 0.34, metal)
	_rod(b, at * Vector3(-1.72, 3.75, 0.45), at * Vector3(-1.50, 3.55, 1.35), 0.29, metal.lightened(0.05))
	b.rounded_box(at.translated_local(Vector3(-1.46, 3.55, 1.45)), Vector3(0.5, 0.55, 0.5), 0.2, metal.lightened(0.12))
	_rod(b, at * Vector3(1.60, 4.75, 0.05), at * Vector3(1.85, 3.80, 0.25), 0.34, metal)
	_rod(b, at * Vector3(1.85, 3.80, 0.25), at * Vector3(1.15, 3.55, 0.95), 0.29, metal.lightened(0.05))
	b.rounded_box(at.translated_local(Vector3(1.05, 3.55, 1.0)), Vector3(0.5, 0.45, 0.5), 0.2, metal.lightened(0.12))
	_rod(b, at * Vector3(-1.46, 0.10, 1.62), at * Vector3(-1.46, 3.95, 1.45), 0.15, metal.darkened(0.35))
	_box(b, at, Vector3(-1.46, 4.0, 1.45), Vector3(0.62, 0.12, 0.62), Color("c9ab5a"))
	_rod(b, at * Vector3(-1.46, 4.05, 1.45), at * Vector3(-1.46, 5.35, 1.39), 0.12, Color("7a5a3a"))
	# 머리와 투구
	b.cone(at * Vector3(0, 5.85, 0), 0.42, 0.4, 10, metal, 1.0)
	b.rounded_box(at.translated_local(Vector3(0, 6.5, 0.05)), Vector3(0.86, 1.0, 0.95), 0.36, metal.lightened(0.16))
	b.rounded_box(at.translated_local(Vector3(0, 6.12, 0.42)), Vector3(0.44, 0.5, 0.3), 0.12, metal.darkened(0.12))
	b.cone(at * Vector3(0, 6.78, 0.04), 0.86, 0.13, 16, metal.darkened(0.28), 0.92)
	b.cone(at * Vector3(0, 6.88, 0), 0.68, 0.42, 16, metal.darkened(0.08), 0.86)
	b.cone(at * Vector3(0, 7.30, 0), 0.585, 0.38, 16, metal.darkened(0.08), 0.30)
	b.cone(at * Vector3(0, 7.62, 0), 0.10, 0.95, 8, Color("c9ab5a"), 0.3)
	for x: float in [-1.0, 1.0]:  # 투구 드림
		_box(b, at * Transform3D(Basis(Vector3.BACK, x * 0.28), Vector3(x * 0.66, 6.35, -0.08)), Vector3.ZERO, Vector3(0.16, 1.0, 0.8), metal.darkened(0.18))
	_box(b, at, Vector3(0, 6.35, -0.62), Vector3(1.0, 1.0, 0.16), metal.darkened(0.18))


## 올림픽대교: 길을 감싼 네 다리가 꼭대기에서 모이는 주탑과 부챗살처럼 펼친 케이블.
## at의 원점은 다리 위 길 가운데, -Z가 길 방향이다. half는 길 가운데에서 주탑 다리까지의 거리.
static func cable_bridge(b: MeshBatch, at: Transform3D, half: float, below: float) -> void:
	var stone := Color("dedace")
	var levels := 14
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			for i in levels:
				var low := _leg(i / float(levels), half, below)
				var high := _leg((i + 1) / float(levels), half, below)
				var w0 := lerpf(1.9, 1.2, i / float(levels))
				var w1 := lerpf(1.9, 1.2, (i + 1) / float(levels))
				for face in 4:
					var u := Vector2(1, 1).rotated(face * PI / 2.0)
					var v := Vector2(1, 1).rotated((face + 1) * PI / 2.0)
					b.quad(at * Vector3(low.x * x + u.x * w0, low.y, low.z * z + u.y * w0), at * Vector3(low.x * x + v.x * w0, low.y, low.z * z + v.y * w0),
						at * Vector3(high.x * x + v.x * w1, high.y, high.z * z + v.y * w1), at * Vector3(high.x * x + u.x * w1, high.y, high.z * z + u.y * w1), stone.darkened(0.07 * (face % 2)))
	for t: float in [0.42, 0.70]:  # 다리를 묶는 가로보
		var p := _leg(t, half, below)
		for side: float in [-1.0, 1.0]:
			_box(b, at, Vector3(0, p.y, side * p.z), Vector3(p.x * 2.0, 1.9, 1.7), stone.darkened(0.05))
			_box(b, at, Vector3(side * p.x, p.y, 0), Vector3(1.7, 1.9, p.z * 2.0), stone.darkened(0.09))
	var top := _leg(1.0, half, below).y
	_box(b, at, Vector3(0, top + 3.0, 0), Vector3(5.6, 8.0, 5.6), stone)
	b.cone(at * Vector3(0, top + 7.0, 0), 2.4, 2.6, 12, STEEL, 1.5)
	b.cone(at * Vector3(0, top + 9.6, 0), 3.3, 9.5, 12, Color("e8b64a"), 0.08)
	for k in 11:
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				_rod(b, at * Vector3(x * 2.4, top + 5.6 - k * 0.75, z * 2.4), at * Vector3(x * (half - 1.2), 0.2, z * (30.0 + k * 13.0)), 0.13, Color("f0ead8"), 4)


static func _leg(t: float, half: float, below: float) -> Vector3:
	var lean := pow(t, 1.35)
	return Vector3(lerpf(half + 0.8, 1.6, lean), lerpf(-below, 60.0, t), lerpf(16.0, 1.6, lean))


## 지하철역 출입구: 돌 난간 위에 유리벽과 둥근 지붕. 계단은 +X 쪽에서 내려간다.
static func subway_entrance(b: MeshBatch, at: Transform3D) -> void:
	_box(b, at, Vector3(0.6, 0.06, 0), Vector3(8.6, 0.08, 2.9), Color("1f2226"))
	for i in 5:
		_box(b, at, Vector3(4.4 - i * 0.5, 0.09, 0), Vector3(0.3, 0.06, 2.8), Color("8d8f8f").darkened(0.13 * i))
	for z: float in [-1.7, 1.7]:
		_box(b, at, Vector3(0, 0.55, z), Vector3(9.6, 1.1, 0.35), GRANITE)
		KoreaProps._window(b, at, Vector3(0, 1.95, z), Vector3(9.4, 1.7, 0.06), Color("8fb6c0"))
		for i in 6:
			_box(b, at, Vector3(-4.7 + i * 1.88, 1.9, z), Vector3(0.10, 1.9, 0.14), STEEL)
	_box(b, at, Vector3(-4.75, 1.4, 0), Vector3(0.3, 2.8, 3.6), GRANITE.darkened(0.08))
	for i in 8:
		var a := PI * (i / 8.0)
		var c := PI * ((i + 1) / 8.0)
		var p := Vector2(cos(a) * 2.15, 2.75 + sin(a) * 0.8)
		var q := Vector2(cos(c) * 2.15, 2.75 + sin(c) * 0.8)
		b.quad(at * Vector3(-5.0, p.y, p.x), at * Vector3(5.4, p.y, p.x), at * Vector3(5.4, q.y, q.x), at * Vector3(-5.0, q.y, q.x), STEEL.lightened(0.15 * (i % 2)))
	b.finish = Vector2(2, 0)
	_box(b, at, Vector3(5.35, 2.95, 0), Vector3(0.3, 0.75, 3.7), Color("2f9e4f"))
	b.finish = Vector2.ZERO


## 출입구 앞의 번호 기둥.
static func exit_post(b: MeshBatch, at: Transform3D) -> void:
	_box(b, at, Vector3(0, 1.7, 0), Vector3(0.22, 3.4, 0.22), STEEL.darkened(0.2))
	b.finish = Vector2(2, 0)
	_box(b, at, Vector3(0, 4.0, 0), Vector3(1.5, 1.5, 0.24), Color("f2c230"))
	_box(b, at, Vector3(0, 2.95, 0), Vector3(1.5, 0.5, 0.24), Color("2f9e4f"))
	b.finish = Vector2.ZERO


## 유리로 덮인 고층 빌딩. 층과 창틀은 재질이 그린다. crown: 0 평평, 1 비스듬, 2 두 단, 3 모서리를 깎은 것.
static func glass_tower(b: MeshBatch, at: Transform3D, size: Vector2, floors: int, tone: Color, crown: int) -> void:
	var tall := floors * 3.6
	var trim := tone.lerp(Color("c9ccca"), 0.65)
	_box(b, at, Vector3(0, 2.4, 0), Vector3(size.x + 1.0, 8.8, size.y + 1.0), trim.darkened(0.12))
	KoreaProps._window(b, at, Vector3(0, 2.7, size.y / 2.0 + 0.5), Vector3(size.x * 0.86, 4.6, 0.12), Color("6f8a96"))
	var x := size.x / 2.0
	var z := size.y / 2.0
	var cut := 4.0 if crown == 3 else 0.0
	var plan: Array[Vector2] = [Vector2(-x + cut, z), Vector2(x - cut, z), Vector2(x, z - cut), Vector2(x, -z + cut), Vector2(x - cut, -z), Vector2(-x + cut, -z), Vector2(-x, -z + cut), Vector2(-x, z - cut)]
	var middle := tall * 0.68 if crown == 2 else tall
	_curtain(b, at, plan, 6.0, middle, 1.0, tone, 6.0 if crown == 1 else 0.0)
	if crown == 2:
		_box(b, at, Vector3(0, middle + 0.3, 0), Vector3(size.x + 0.3, 0.8, size.y + 0.3), trim)
		_curtain(b, at, plan, middle + 0.6, tall, 0.72, tone, 0.0)
	var top := 0.72 if crown == 2 else 1.0
	if crown != 1:
		_box(b, at, Vector3(0, tall + 0.4, 0), Vector3(size.x * top - cut * 1.2 + 0.2, 1.0, size.y * top - cut * 1.2 + 0.2), trim)
		_box(b, at, Vector3(size.x * 0.12, tall + 2.2, -size.y * 0.1), Vector3(size.x * 0.4, 3.0, size.y * 0.4), trim.darkened(0.2))
	b.finish = Vector2(2, 0)  # 꼭대기의 불빛 띠
	if crown == 0:
		_box(b, at, Vector3(0, tall - 0.7, 0), Vector3(size.x + 0.25, 0.5, size.y + 0.25), Color("e8ecee"))
	b.finish = Vector2.ZERO


## 평면 모양을 위로 세운 유리벽. slant만큼 뒤쪽이 더 높다.
static func _curtain(b: MeshBatch, at: Transform3D, plan: Array[Vector2], low: float, high: float, shrink: float, tone: Color, slant: float) -> void:
	b.finish = Vector2(3, 0)
	var deep := 0.0
	for p in plan:
		deep = maxf(deep, absf(p.y))
	var roof: Array[Vector3] = []
	for i in plan.size():
		var p := plan[i] * shrink
		var q := plan[(i + 1) % plan.size()] * shrink
		var hp := high - slant * p.y / deep
		var hq := high - slant * q.y / deep
		roof.append(Vector3(p.x, hp, p.y))
		if p.distance_to(q) > 0.05:
			b.quad(at * Vector3(p.x, low, p.y), at * Vector3(q.x, low, q.y), at * Vector3(q.x, hq, q.y), at * Vector3(p.x, hp, p.y), tone)
	b.finish = Vector2.ZERO
	for i in range(1, roof.size() - 1):
		b.tri(at * roof[0], at * roof[i], at * roof[i + 1], tone.lerp(Color("9a9d9c"), 0.6))


## 벽돌이나 타일로 덮은 건물. 창문은 재질이 그리고, 아래층은 가게다.
static func brick_block(b: MeshBatch, at: Transform3D, size: Vector2, floors: int, tone: Color, sign: Color) -> void:
	var tall := floors * 2.9 + 1.6
	var x := size.x / 2.0
	var z := size.y / 2.0
	b.finish = Vector2(4, 0)
	for side: float in [-1.0, 1.0]:
		b.quad(at * Vector3(-x, 2, z * side), at * Vector3(x, 2, z * side), at * Vector3(x, tall, z * side), at * Vector3(-x, tall, z * side), tone)
		b.quad(at * Vector3(x * side, 2, -z), at * Vector3(x * side, 2, z), at * Vector3(x * side, tall, z), at * Vector3(x * side, tall, -z), tone.darkened(0.06))
	b.finish = Vector2.ZERO
	_box(b, at, Vector3(0, 1.2, 0), Vector3(size.x + 0.5, 6.0, size.y + 0.5), tone.darkened(0.3))
	KoreaProps._window(b, at, Vector3(0, 1.75, z + 0.27), Vector3(size.x * 0.88, 2.7, 0.08), Color("6f8a96"))
	_box(b, at, Vector3(0, tall + 0.3, 0), Vector3(size.x + 0.3, 0.8, size.y + 0.3), tone.darkened(0.14))
	_box(b, at, Vector3(x * 0.3, tall + 1.9, -z * 0.2), Vector3(size.x * 0.32, 2.6, size.y * 0.4), tone.darkened(0.22))
	b.finish = Vector2(2, 0)
	_box(b, at, Vector3(0, 3.75, z + 0.34), Vector3(size.x * 0.84, 0.8, 0.26), sign)
	b.finish = Vector2.ZERO


## 강남역 네거리의 물결치는 유리 빌딩.
static func wave_tower(b: MeshBatch, at: Transform3D) -> void:
	var floors := 30
	_box(b, at, Vector3(0, 2.0, 0), Vector3(26, 8.0, 24), Color("a9b2b4"))
	for i in floors:
		var a := _wave(i)
		var c := _wave(i + 1)
		var y0 := 6.0 + i * 3.6
		var y1 := y0 + 3.6
		var low: Array[Vector3] = [Vector3(-a.x, y0, a.y), Vector3(a.x, y0, a.y), Vector3(a.x, y0, -a.y), Vector3(-a.x, y0, -a.y)]
		var high: Array[Vector3] = [Vector3(-c.x, y1, c.y), Vector3(c.x, y1, c.y), Vector3(c.x, y1, -c.y), Vector3(-c.x, y1, -c.y)]
		b.finish = Vector2(3, 0)
		for k in 4:
			b.quad(at * low[k], at * low[(k + 1) % 4], at * high[(k + 1) % 4], at * high[k], Color("5d8a94"))
		b.finish = Vector2.ZERO
	var end := _wave(floors)
	_box(b, at, Vector3(0, 6.3 + floors * 3.6, 0), Vector3(end.x * 2.0, 0.8, end.y * 2.0), Color("b9c2c4"))


static func _wave(i: int) -> Vector2:
	return Vector2(11.5 + 1.7 * sin(i * 0.36), 10.5 + 1.7 * sin(i * 0.36 + 2.0))


## 판상형 아파트 한 동. 창문은 재질이 그리고, 옆면에는 색 띠를 두른다.
static func flat_block(b: MeshBatch, at: Transform3D, floors: int, stripe: Color) -> void:
	var tall := floors * 2.9
	var wall := Color("d6d3ca")
	b.finish = Vector2(4, 0)
	for z: float in [-5.5, 5.5]:
		b.quad(at * Vector3(-16, -1.5, z), at * Vector3(16, -1.5, z), at * Vector3(16, tall, z), at * Vector3(-16, tall, z), wall)
	b.finish = Vector2.ZERO
	for x: float in [-16.0, 16.0]:
		b.quad(at * Vector3(x, -1.5, -5.5), at * Vector3(x, -1.5, 5.5), at * Vector3(x, tall, 5.5), at * Vector3(x, tall, -5.5), wall.darkened(0.06))
		_box(b, at, Vector3(x * 1.003, tall * 0.5, 0), Vector3(0.1, tall, 3.2), stripe)
		_box(b, at, Vector3(x * 0.5, tall + 1.4, -0.5), Vector3(5.0, 2.8, 5.5), wall.darkened(0.12))
	_box(b, at, Vector3(0, tall + 0.2, 0), Vector3(32.6, 0.9, 11.6), wall.darkened(0.05))
	for z: float in [-5.6, 5.6]:
		_box(b, at, Vector3(0, tall - 1.0, z), Vector3(32.0, 1.0, 0.12), stripe)


## 정류장에 서 있는 시내버스. 앞은 +X.
static func city_bus(b: MeshBatch, at: Transform3D, paint: Color) -> void:
	b.rounded_box(at.translated_local(Vector3(0, 1.75, 0)), Vector3(11.0, 2.8, 2.5), 0.22, paint)
	_box(b, at, Vector3(0, 3.2, 0), Vector3(8.0, 0.25, 2.0), Color("e6e8e8"))
	for z: float in [-1.27, 1.27]:
		KoreaProps._window(b, at, Vector3(-0.2, 2.25, z), Vector3(10.0, 1.05, 0.05), Color("2f3e4a"))
	for x: float in [-5.5, 5.5]:
		KoreaProps._window(b, at, Vector3(x, 2.15, 0), Vector3(0.08, 1.35, 2.2), Color("2f3e4a"))
	for x: float in [-3.4, 3.3]:
		for z: float in [-1.15, 1.15]:
			b.lathe(at * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(x, 0.5, z + 0.14)), [Vector2(0, 0.0), Vector2(0, 0.5), Vector2(0.28, 0.5), Vector2(0.28, 0.0)], 12, Color("26282b"))


## 받침처럼 위로 좁아지는 네모 기둥. 크기는 반지름(가로, 세로).
static func _taper(b: MeshBatch, at: Transform3D, low: Vector2, high: Vector2, tall: float, color: Color) -> void:
	for face in 4:
		var u := Vector2(-1, 1).rotated(-face * PI / 2.0)
		var v := Vector2(1, 1).rotated(-face * PI / 2.0)
		b.quad(at * Vector3(u.x * low.x, 0, u.y * low.y), at * Vector3(v.x * low.x, 0, v.y * low.y),
			at * Vector3(v.x * high.x, tall, v.y * high.y), at * Vector3(u.x * high.x, tall, u.y * high.y), color.darkened(0.04 * (face % 2)))


static func _rod(b: MeshBatch, from: Vector3, to: Vector3, radius: float, color: Color, sides := 8) -> void:
	var way := (to - from).normalized()
	var u := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	b.lathe(Transform3D(Basis(way, u, way.cross(u)), from), [Vector2(0, radius), Vector2(from.distance_to(to), radius)], sides, color)


## 세운 물레. 아래에서 height만큼 올린 자리에서 위로 돌려 만든다.
static func _upright(at: Transform3D, height: float) -> Transform3D:
	return at * Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0, height, 0))


static func _box(b: MeshBatch, at: Transform3D, center: Vector3, size: Vector3, color: Color) -> void:
	b.box(at.translated_local(center), size, color)
