class_name KoreaLandmarks
extends RefCounted
## 한국의 랜드마크를 단순한 모양으로 옮긴 것. at의 원점은 바닥 가운데, +Z가 앞면이다.

const GRANITE := Color("bdb7a8")
const DARK := Color("2b2a2c")
const RED := KoreaProps.DANCHEONG_RED
const GREEN := KoreaProps.DANCHEONG_GREEN

## 숭례문 현판의 세 글자(崇禮門). 가로세로 열 칸인 모눈에 놓은 획들의 [왼쪽, 위, 너비, 높이].
const PLAQUE: Array[Array] = [
	[4.5, 0, 1, 3, 1.6, 1, 0.8, 2, 7.6, 1, 0.8, 2, 1.6, 2.4, 6.8, 0.7, 4.5, 3.4, 1, 0.7, 0.7, 4, 8.6, 0.7, 0.7, 4, 0.8, 1.6, 8.5, 4, 0.8, 1.6,
		2.8, 5.3, 4.4, 0.6, 1.4, 6.5, 7.2, 0.7, 4.5, 6.5, 1, 3.3, 2.3, 7.7, 0.8, 1.5, 6.9, 7.7, 0.8, 1.5],
	[0.9, 0.4, 2, 0.7, 0.1, 2, 3.6, 0.7, 1.5, 2, 0.8, 7.8, 0.2, 3.6, 0.7, 2, 2.9, 3.6, 0.7, 1.6, 4.5, 0.6, 5.2, 0.6, 4.5, 0.6, 0.6, 3.4, 9.1, 0.6, 0.6, 3.4,
		4.5, 3.6, 5.2, 0.6, 4.5, 2.1, 5.2, 0.5, 6, 0, 0.6, 4, 7.6, 0, 0.6, 4, 4.2, 4.7, 5.8, 0.6, 5.1, 5.8, 4, 0.5, 5.1, 5.8, 0.6, 1.9, 8.5, 5.8, 0.6, 1.9,
		5.1, 7.3, 4, 0.5, 5.7, 8.1, 0.6, 1.1, 7.9, 8.1, 0.6, 1.1, 4.1, 9.2, 5.9, 0.6],
	[0.7, 0.3, 0.9, 9.5, 0.7, 0.3, 3.6, 0.6, 3.6, 0.3, 0.7, 3.7, 0.7, 1.8, 3.6, 0.5, 0.7, 3.4, 3.6, 0.6, 8.4, 0.3, 0.9, 9.5, 5.7, 0.3, 3.6, 0.6,
		5.7, 0.3, 0.7, 3.7, 5.7, 1.8, 3.6, 0.5, 5.7, 3.4, 3.6, 0.6, 7.4, 9.2, 1.4, 0.6],
]


## 길가에 놓는 것: [안내판 이름, 만드는 함수]
static func roadside() -> Array:
	return [
		["숭례문 (남대문)", south_gate.bind(31.8)],
		["광화문", func(b: MeshBatch, at: Transform3D) -> void: palace_gate(b, at, 28.0, 3)],
		["첨성대", cheomseongdae],
		["불국사 석가탑", seokgatap],
		["독립문", independence_gate],
		["제주 돌하르방", dolhareubang],
	]


## 산길에 놓는 것. 바닷가 것에 절과 탑을 더한다.
static func mountain() -> Array:
	return roadside() + [["불국사 다보탑", dabotap], ["산사 일주문", temple_gate]]


## 홍예문이 뚫린 석축 위에 2층 문루를 얹은 성문. 동대문은 문이 하나, 광화문은 셋이다.
static func palace_gate(b: MeshBatch, at: Transform3D, width: float, arches: int) -> void:
	var depth := 9.0
	var stone := 6.6
	for row in 6:  # 석축은 위로 갈수록 조금 좁다
		var inset := row * 0.12
		_box(b, at, Vector3(0, stone / 6.0 * (row + 0.5), 0), Vector3(width - inset, stone / 6.0, depth - inset), GRANITE.darkened(0.07 * (row % 2)))
	for i in arches:
		var x := (i - (arches - 1) / 2.0) * width * 0.27
		var big := 1.0 if i == (arches - 1) / 2 else 0.84
		_arch(b, at.translated_local(Vector3(x, 0, depth / 2.0 + 0.03)), 1.9 * big, 2.9 * big)
	_box(b, at, Vector3(0, stone + 0.35, depth / 2.0 - 0.2), Vector3(width, 0.7, 0.3), GRANITE.lightened(0.08))
	_storey(b, at.translated_local(Vector3(0, stone, 0)), width * 0.40, 3.0, 2.6, 5)
	_hip_roof(b, at.translated_local(Vector3(0, stone + 2.6, 0)), width * 0.40 + 2.2, 5.2, 1.5, 0.62, false)
	_storey(b, at.translated_local(Vector3(0, stone + 3.9, 0)), width * 0.33, 2.3, 2.0, 5)
	_hip_roof(b, at.translated_local(Vector3(0, stone + 5.9, 0)), width * 0.33 + 2.2, 4.5, 2.9, 0.55, true)
	# 현판
	_box(b, at, Vector3(0, stone + 5.35, 2.75), Vector3(1.7, 0.9, 0.12), DARK)
	_box(b, at, Vector3(0, stone + 5.35, 2.82), Vector3(1.2, 0.35, 0.06), Color("d9b45a"))


## 숭례문(남대문). 서울의 얼굴이라 달리면서도 한눈에 들어오게 크게 짓는다. width는 석축의 폭이고 높이는 그 4분의 3쯤이다.
## 가운데 홍예문은 뚫려 있어 건너편이 보이고, 위층에는 세로로 쓴 현판이 걸린다.
static func south_gate(b: MeshBatch, at: Transform3D, width: float) -> void:
	at = at.scaled_local(Vector3.ONE * width / 21.0)  # 아래 치수는 모두 폭이 21일 때의 것
	_gate_stone(b, at)
	for side: float in [-1.0, 1.0]:  # 석축 위에 두른 낮은 담
		for wall: Array in [[Vector3(0, 7.0, side * 4.04), Vector3(20.38, 0.8, 0.3)], [Vector3(side * 10.04, 7.0, 0), Vector3(0.3, 0.8, 7.8)]]:
			_box(b, at, wall[0], wall[1], GRANITE.darkened(0.14))
			_box(b, at, wall[0] + Vector3.UP * 0.46, wall[1] + Vector3(0.14, -0.66, 0.14), KoreaProps.TILE)
		for i in 14:
			_box(b, at, Vector3((i - 6.5) * 1.42, 7.02, side * 4.04), Vector3(0.24, 0.26, 0.36), DARK)
	for storey: Array in [[6.6, 8.4, 3.0, 2.6, 1.5, 0.62, false], [10.5, 6.93, 2.3, 2.0, 2.9, 0.55, true]]:
		var foot := at.translated_local(Vector3(0, storey[0], 0))
		_storey(b, foot, storey[1], storey[2], storey[3], 5)
		_woodwork(b, foot, storey[1], storey[2], storey[3])
		_hip_roof(b, foot.translated_local(Vector3(0, storey[3], 0)), storey[1] + 2.2, storey[2] + 2.2, storey[4], storey[5], storey[6], 40, true)
	var board := at * Transform3D(Basis(Vector3.RIGHT, 0.13), Vector3(0, 11.24, 3.08))
	_box(b, board, Vector3.ZERO, Vector3(0.98, 1.84, 0.12), Color("8c3a2c"))
	_box(b, board, Vector3(0, 0, 0.04), Vector3(0.78, 1.64, 0.1), DARK)
	for i in 3:
		for k in range(0, PLAQUE[i].size(), 4):  # 열 칸짜리 모눈에 놓인 획 하나
			var stroke := Rect2(PLAQUE[i][k], PLAQUE[i][k + 1], PLAQUE[i][k + 2], PLAQUE[i][k + 3])
			var p := (stroke.get_center() - Vector2.ONE * 5.0) * 0.05
			_box(b, board, Vector3(p.x, 0.53 - i * 0.53 - p.y, 0.095), Vector3(stroke.size.x * 0.05, stroke.size.y * 0.05, 0.02), Color("f1ead8"))


## 숭례문의 석축: 빛깔이 조금씩 다른 돌을 어긋나게 쌓고 가운데에 홍예문을 뚫는다. 위로 갈수록 안으로 기운다.
static func _gate_stone(b: MeshBatch, at: Transform3D) -> void:
	var tall := 6.6
	var lean := 0.045
	var arch := 2.1  # 문의 반너비. 높이는 너비와 같다
	var rows := 10
	var rng := RandomNumberGenerator.new()
	rng.seed = 1398  # 숭례문을 지은 해
	var open := func(y: float) -> float: return arch if y < arch else sqrt(maxf(arch * arch - (y - arch) * (y - arch), 0.0))
	for face in 4:
		var turn := at * Transform3D(Basis(Vector3.UP, face * PI / 2.0), Vector3.ZERO)
		var long := 10.5 if face % 2 == 0 else 4.5
		var out := 4.5 if face % 2 == 0 else 10.5
		var on := func(x: float, y: float) -> Vector3: return turn * Vector3(clampf(x, lean * y - long, long - lean * y), y, out - lean * y)
		for row in rows:
			var parts := 3 if face % 2 == 0 and tall * row / rows < arch * 2.0 else 1  # 문의 둥근 가장자리를 따라간다
			var x := -long - rng.randf() * 1.2
			while x < long:
				var next := x + rng.randf_range(1.1, 1.9)
				var tone := GRANITE.darkened(rng.randf() * 0.15)
				for n in parts:
					var y0 := tall * (row + n / float(parts)) / rows
					var y1 := tall * (row + (n + 1) / float(parts)) / rows
					if parts == 1:
						b.quad(on.call(x, y0), on.call(next, y0), on.call(next, y1), on.call(x, y1), tone)
						continue
					for side: float in [-1.0, 1.0]:
						var near := maxf(minf(x * side, next * side), 0.0)
						var far := maxf(x * side, next * side)
						var a := Vector2(maxf(near, open.call(y0)), maxf(far, open.call(y0)))
						var c := Vector2(maxf(near, open.call(y1)), maxf(far, open.call(y1)))
						if a.y - a.x + c.y - c.x > 0.01:
							b.quad(on.call(side * a.x, y0), on.call(side * a.y, y0), on.call(side * c.y, y1), on.call(side * c.x, y1), tone)
				x = next
	_box(b, at, Vector3(0, -0.6, 0), Vector3(21.2, 1.2, 9.2), GRANITE.darkened(0.2))  # 비탈에 서도 뜨지 않게 하는 주춧돌
	_box(b, at, Vector3(0, tall, 0), Vector3(20.3, 0.1, 8.3), GRANITE.darkened(0.08))
	var line: Array[Vector2] = [Vector2(-arch, 0.0), Vector2(-arch, 0.7), Vector2(-arch, 1.4)]  # 문의 둘레
	for i in 12:
		var angle := PI * (1.0 - i / 11.0)
		line.append(Vector2(cos(angle), sin(angle)) * arch + Vector2(0, arch))
	line.append_array([Vector2(arch, 1.4), Vector2(arch, 0.7), Vector2(arch, 0.0)])
	for side: float in [-1.0, 1.0]:
		var ring := func(z: float, slope: float, wider: float) -> Array:  # 문의 둘레를 앞뒤로 z만큼 옮긴 점들
			return line.map(func(p: Vector2) -> Vector3:
				p += (Vector2(signf(p.x), 0) if p.y < arch - 0.01 else (p - Vector2(0, arch)).normalized()) * wider
				return at * Vector3(p.x, p.y, side * (z - slope * p.y)))
		var mouth: Array = ring.call(4.57, lean, 0.0)
		var frame: Array = ring.call(4.57, lean, 0.5)
		var inner: Array = ring.call(2.4, 0.0, 0.0)
		var middle: Array = ring.call(0.0, 0.0, 0.0)
		for i in line.size() - 1:
			b.quad(mouth[i], mouth[i + 1], frame[i + 1], frame[i], GRANITE.lightened(0.14 if i % 2 else 0.05))
			b.quad(mouth[i], mouth[i + 1], inner[i + 1], inner[i], GRANITE.darkened(0.38 + 0.05 * (i % 2)))  # 안으로 갈수록 어둡다
			b.quad(inner[i], inner[i + 1], middle[i + 1], middle[i], GRANITE.darkened(0.58 + 0.05 * (i % 2)))
		_box(b, at, Vector3(side * (arch - 0.12), 1.45, 1.8), Vector3(0.14, 2.9, 1.9), Color("40352f"))  # 안으로 열어 둔 문짝
	_box(b, at, Vector3(0, 0.0, 0), Vector3(arch * 2.0, 0.08, 9.1), GRANITE.darkened(0.34))


## 문루 한 층의 문짝과, 처마를 받치는 공포.
static func _woodwork(b: MeshBatch, at: Transform3D, half_x: float, half_z: float, height: float) -> void:
	for face in 4:
		var turn := at * Transform3D(Basis(Vector3.UP, face * PI / 2.0), Vector3.ZERO)
		var long := half_x if face % 2 == 0 else half_z
		var out := half_z if face % 2 == 0 else half_x
		var leaves := 20 if face % 2 == 0 else 6
		for i in leaves:
			_box(b, turn, Vector3(lerpf(-long, long, (i + 0.5) / leaves), height * 0.44, out - 0.14), Vector3(long * 2.0 / leaves - 0.1, height * 0.62, 0.1), Color("96523c").darkened(0.18 * (i % 2)))
		if face % 2:  # 옆은 두 칸이라 가운데에도 기둥이 선다
			_box(b, turn, Vector3(0, height / 2.0, out), Vector3(0.34, height, 0.34), RED)
		var count := roundi(long * 2.4)
		for i in count + 1:
			_box(b, turn, Vector3(lerpf(-long, long, i / float(count)), height - 0.46, out + 0.42), Vector3(0.26, 0.36, 0.5), Color("c2563a") if i % 2 else GREEN.lightened(0.14))


## 붉은 기둥과 초록 창방으로 된 문루 한 층.
static func _storey(b: MeshBatch, at: Transform3D, half_x: float, half_z: float, height: float, bays: int) -> void:
	_box(b, at, Vector3(0, height / 2.0, 0), Vector3(half_x * 2.0 - 0.4, height, half_z * 2.0 - 0.4), Color("7d3a2c"))
	for i in bays + 1:
		var x := lerpf(-half_x, half_x, i / float(bays))
		for z: float in [-half_z, half_z]:
			_box(b, at, Vector3(x, height / 2.0, z), Vector3(0.34, height, 0.34), RED)
	for z: float in [-half_z, half_z]:
		_box(b, at, Vector3(0, height - 0.3, z), Vector3(half_x * 2.0 + 0.5, 0.5, 0.4), GREEN)
		_box(b, at, Vector3(0, 0.6, z), Vector3(half_x * 2.0, 0.18, 0.16), GREEN)
	for x: float in [-half_x, half_x]:
		_box(b, at, Vector3(x, height - 0.3, 0), Vector3(0.4, 0.5, half_z * 2.0 + 0.5), GREEN)


## 네 면이 기울고 추녀가 들린 기와지붕. ridge는 용마루 길이의 비율, across는 기왓골의 수이고,
## white면 추녀마루를 희게 바르고 작은 짐승 상을 앉힌다.
static func _hip_roof(b: MeshBatch, at: Transform3D, half_x: float, half_z: float, rise: float, ridge: float, top: bool, across := 20, white := false) -> void:
	var steps := 4
	for face in 4:
		var along_x := face < 2
		var side := 1.0 if face % 2 == 0 else -1.0
		var grid: Array[Vector3] = []
		for j in steps + 1:
			var t := j / float(steps)
			var hx := lerpf(half_x * ridge, half_x, t)
			var hz := lerpf(0.05 if top else half_z * 0.45, half_z, t)
			for i in across + 1:
				var u := i / float(across) * 2.0 - 1.0
				var y := rise * pow(1.0 - t, 1.5) + 0.75 * pow(absf(u), 3.0) * t * t + 0.09 * (i % 2)
				grid.append(at * (Vector3(u * hx, y, side * hz) if along_x else Vector3(side * hx, y, u * hz)))
		for j in steps:
			for i in across:
				var k := j * (across + 1) + i
				b.quad(grid[k], grid[k + 1], grid[k + across + 2], grid[k + across + 1], KoreaProps.TILE if (i / 2) % 2 else KoreaProps.TILE.lightened(0.05))
				if j == steps - 1:
					var down := at.basis.y * -0.25
					var inner := at * Vector3(0, -0.35, 0)
					b.quad(grid[k + across + 1], grid[k + across + 2], grid[k + across + 2] + down, grid[k + across + 1] + down, GREEN.darkened(0.25))
					b.tri(inner, grid[k + across + 1] + down, grid[k + across + 2] + down, RED.darkened(0.35))
	if top:
		_box(b, at, Vector3(0, rise + 0.25, 0), Vector3(half_x * ridge * 2.0 + 0.4, 0.55, 0.45), Color("dcdad0"))
		for x: float in [-1.0, 1.0]:
			_box(b, at, Vector3(x * half_x * ridge, rise + 0.65, 0), Vector3(0.4, 0.8, 0.5), KoreaProps.TILE.darkened(0.2))
	if not white:
		return
	var thick := 0.17 * at.basis.x.length()
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var on := func(t: float) -> Vector3:
				return at * Vector3(x * lerpf(half_x * ridge, half_x, t), rise * pow(1.0 - t, 1.5) + 0.75 * t * t + 0.12, z * lerpf(0.05 if top else half_z * 0.45, half_z, t))
			for j in steps:
				SeoulLandmarks._rod(b, on.call(j / float(steps)), on.call((j + 1) / float(steps)), thick, Color("dcdad0"), 6)
			for k in 4:
				b.box(Transform3D(at.basis, on.call(0.66 + k * 0.08) + at.basis.y * 0.32), Vector3(0.2, 0.4, 0.2), DARK)


static func _arch(b: MeshBatch, at: Transform3D, radius: float, straight: float) -> void:
	for ring: Array in [[radius + 0.45, 0.0, GRANITE.lightened(0.12)], [radius, 0.05, DARK]]:
		var r: float = ring[0]
		var z: float = ring[1]
		b.quad(at * Vector3(-r, 0, z), at * Vector3(r, 0, z), at * Vector3(r, straight, z), at * Vector3(-r, straight, z), ring[2])
		for i in 10:
			var a := PI * i / 10.0
			var c := PI * (i + 1) / 10.0
			b.tri(at * Vector3(0, straight, z), at * Vector3(cos(a) * r, straight + sin(a) * r, z), at * Vector3(cos(c) * r, straight + sin(c) * r, z), ring[2])


## 첨성대: 아래가 넓은 병 모양으로 돌을 쌓고 가운데 창, 꼭대기에 井자 돌.
static func cheomseongdae(b: MeshBatch, at: Transform3D) -> void:
	var courses := 18
	var height := 13.0
	_box(b, at, Vector3(0, 0.35, 0), Vector3(9.0, 0.7, 9.0), GRANITE.darkened(0.12))
	for i in courses:
		var y := 0.7 + height * i / courses
		var r := _bottle(i / float(courses))
		var next := _bottle((i + 1) / float(courses))
		b.cone(at * Vector3(0, y, 0), r, height / courses, 18, GRANITE.darkened(0.09 * (i % 2)), next / r)
	_box(b, at, Vector3(0, 0.7 + height * 0.55, _bottle(0.55) - 0.05), Vector3(1.6, 1.6, 0.5), GRANITE.lightened(0.1))
	_box(b, at, Vector3(0, 0.7 + height * 0.55, _bottle(0.55) + 0.02), Vector3(1.15, 1.15, 0.5), DARK)
	for level in 2:
		for side: float in [-1.0, 1.0]:
			var y := 0.7 + height + 0.3 + level * 0.6
			_box(b, at, Vector3(side * 1.7, y, 0), Vector3(0.6, 0.6, 4.8), GRANITE)
			_box(b, at, Vector3(0, y + 0.02, side * 1.7), Vector3(4.8, 0.6, 0.6), GRANITE.darkened(0.08))


static func _bottle(t: float) -> float:
	return lerpf(3.9, 2.25, smoothstep(0.0, 0.85, t))


## 석가탑: 2단 기단 위 3층 몸돌과 지붕돌, 상륜부.
static func seokgatap(b: MeshBatch, at: Transform3D) -> void:
	_box(b, at, Vector3(0, 0.6, 0), Vector3(8.4, 1.2, 8.4), GRANITE.darkened(0.1))
	_box(b, at, Vector3(0, 2.3, 0), Vector3(6.4, 2.2, 6.4), GRANITE)
	_box(b, at, Vector3(0, 3.55, 0), Vector3(7.0, 0.35, 7.0), GRANITE.lightened(0.08))
	var y := 3.7
	for i in 3:
		var w := 4.2 - i * 0.65
		var h: float = [3.0, 1.35, 1.25][i]
		_box(b, at, Vector3(0, y + h / 2.0, 0), Vector3(w, h, w), GRANITE.lightened(0.04))
		for x: float in [-1.0, 1.0]:
			_box(b, at, Vector3(x * (w / 2.0 - 0.2), y + h / 2.0, w / 2.0 + 0.02), Vector3(0.35, h, 0.08), GRANITE.lightened(0.16))
		y += h
		for k in 3:  # 층급받침
			_box(b, at, Vector3(0, y + 0.1 + k * 0.18, 0), Vector3(w + 0.5 + k * 0.6, 0.2, w + 0.5 + k * 0.6), GRANITE.darkened(0.08))
		y += 0.55
		_hip_stone(b, at.translated_local(Vector3(0, y, 0)), w / 2.0 + 1.25, 0.85)
		y += 0.85
	for k in 4:
		b.cone(at * Vector3(0, y + k * 0.75, 0), 0.75 - k * 0.13, 0.5, 8, GRANITE.darkened(0.05 * k), 0.8)
	b.cone(at * Vector3(0, y, 0), 0.16, 4.4, 6, DARK, 0.3)


static func _hip_stone(b: MeshBatch, at: Transform3D, half: float, rise: float) -> void:
	for i in 4:
		var turn := at * Transform3D(Basis(Vector3.UP, i * PI / 2.0), Vector3.ZERO)
		b.quad(turn * Vector3(-half, 0.25, half), turn * Vector3(half, 0.25, half), turn * Vector3(half * 0.45, rise, half * 0.45), turn * Vector3(-half * 0.45, rise, half * 0.45), GRANITE.lightened(0.1))
		b.quad(turn * Vector3(-half, 0, half), turn * Vector3(half, 0, half), turn * Vector3(half, 0.25, half), turn * Vector3(-half, 0.25, half), GRANITE.darkened(0.05))


## 독립문: 화강암을 쌓은 네모난 개선문과 그 앞의 돌기둥 두 개.
static func independence_gate(b: MeshBatch, at: Transform3D) -> void:
	for row in 9:
		_box(b, at, Vector3(0, 0.75 + row * 1.5, 0), Vector3(11.5, 1.5, 6.2), GRANITE.darkened(0.06 * (row % 2)))
	_arch(b, at.translated_local(Vector3(0, 0, 3.13)), 2.5, 5.0)
	_box(b, at, Vector3(0, 9.6, 3.1), Vector3(12.1, 0.5, 0.7), GRANITE.lightened(0.12))
	_box(b, at, Vector3(0, 11.3, 3.14), Vector3(4.6, 1.5, 0.14), GRANITE.lightened(0.18))
	_box(b, at, Vector3(0, 13.7, 0), Vector3(12.4, 0.7, 7.0), GRANITE.lightened(0.1))
	for x in 7:
		_box(b, at, Vector3(-5.4 + x * 1.8, 14.4, 3.1), Vector3(0.9, 0.8, 0.5), GRANITE)
	for x: float in [-1.0, 1.0]:
		_box(b, at, Vector3(x * 4.2, 3.2, 7.0), Vector3(0.9, 6.4, 0.9), GRANITE.darkened(0.12))
		_box(b, at, Vector3(x * 4.2, 6.6, 7.0), Vector3(1.3, 0.4, 1.3), GRANITE)


## 돌하르방 한 쌍: 벙거지, 퉁방울눈, 주먹코, 배에 얹은 두 손.
static func dolhareubang(b: MeshBatch, at: Transform3D) -> void:
	var basalt := Color("5b5a5c")
	var size := at.basis.x.length()
	for side: float in [-1.0, 1.0]:
		var me := at.translated_local(Vector3(side * 4.2, 0, 0))
		var o := me.origin
		# [높이, 반지름, 두께, 각, 색, 위로 좁아지는 비율]. 원뿔은 at의 크기를 따르지 않으므로 곱해 준다.
		for part: Array in [[0.0, 2.4, 0.9, 8, basalt.darkened(0.2), 0.95], [0.9, 1.75, 4.2, 12, basalt, 0.93],
				[5.1, 1.45, 2.7, 12, basalt.lightened(0.05), 0.95], [7.5, 1.95, 0.45, 12, basalt.darkened(0.1), 0.85],
				[7.95, 1.45, 1.3, 12, basalt, 0.6]]:
			b.cone(o + Vector3.UP * part[0] * size, part[1] * size, part[2] * size, part[3], part[4], part[5])
		b.cone(o + Vector3.UP * 9.25 * size, 0.87 * size, 0.35 * size, 12, basalt.lightened(0.05))
		for x: float in [-1.0, 1.0]:
			_box(b, me, Vector3(x * 0.6, 6.7, 1.3), Vector3(0.7, 0.6, 0.5), basalt.lightened(0.18))
			_box(b, me, Vector3(x * 0.6, 6.7, 1.58), Vector3(0.3, 0.3, 0.1), DARK)
			_box(b, me, Vector3(x * 0.85, 3.2 + (0.8 if x == side else 0.0), 1.55), Vector3(1.5, 0.75, 0.5), basalt.lightened(0.13))
			_box(b, me, Vector3(x * 1.5, 6.3, 0), Vector3(0.35, 1.4, 0.7), basalt.lightened(0.1))
		_box(b, me, Vector3(0, 6.1, 1.5), Vector3(0.65, 1.0, 0.6), basalt.lightened(0.15))
		_box(b, me, Vector3(0, 5.4, 1.42), Vector3(1.0, 0.16, 0.2), DARK)


## 거북선: 뾰족한 철갑 등판, 용머리, 양옆의 노와 포구.
static func turtle_ship(b: MeshBatch, at: Transform3D) -> void:
	var hull := Color("6b4128")
	var shell := Color("3c4a44")
	for side: float in [-1.0, 1.0]:
		b.quad(at * Vector3(side * 4.4, 3.2, -11), at * Vector3(side * 4.4, 3.2, 11), at * Vector3(side * 2.6, -1, 9.5), at * Vector3(side * 2.6, -1, -9.0), hull)
		b.quad(at * Vector3(side * 4.4, 3.2, -11), at * Vector3(side * 4.4, 3.2, 11), at * Vector3(side * 4.6, 4.8, 11), at * Vector3(side * 4.6, 4.8, -11), hull.lightened(0.12))
		for i in 7:
			var z := -8.4 + i * 2.8
			_box(b, at, Vector3(side * 4.62, 4.0, z), Vector3(0.12, 0.8, 0.8), DARK)
			b.quad(at * Vector3(side * 4.2, 2.8, z + 1.1), at * Vector3(side * 4.2, 2.8, z + 1.4), at * Vector3(side * 8.8, -0.4, z + 2.3), at * Vector3(side * 8.8, -0.4, z + 1.9), hull.lightened(0.25))
			for k in 2:  # 철갑 비늘과 송곳
				var y0 := 4.8 + k * 1.3
				var x0 := 4.6 - k * 2.2
				b.quad(at * Vector3(side * x0, y0, z - 1.4), at * Vector3(side * x0, y0, z + 1.4), at * Vector3(side * (x0 - 2.2), y0 + 1.3, z + 1.4), at * Vector3(side * (x0 - 2.2), y0 + 1.3, z - 1.4), shell.lightened(0.08 * ((i + k) % 2)))
				b.cone(at * Vector3(side * (x0 - 1.1), y0 + 0.6, z), 0.16, 0.9, 5, Color("c9ccc8"))
	for z: float in [-11.0, 11.0]:
		b.quad(at * Vector3(-4.5, 4.0, z), at * Vector3(4.5, 4.0, z), at * Vector3(2.6, -1, z * 0.85), at * Vector3(-2.6, -1, z * 0.85), hull.darkened(0.1))
		b.tri(at * Vector3(-4.6, 4.0, z), at * Vector3(0, 7.4, z * 0.9), at * Vector3(4.6, 4.0, z), hull)
	# 용머리
	_box(b, at, Vector3(0, 5.4, -12.0), Vector3(1.1, 1.3, 3.0), Color("b5792d"))
	_box(b, at, Vector3(0, 6.6, -13.6), Vector3(1.5, 1.4, 2.0), Color("c98a33"))
	_box(b, at, Vector3(0, 6.2, -14.7), Vector3(1.1, 0.4, 0.6), RED)
	for x: float in [-1.0, 1.0]:
		_box(b, at, Vector3(x * 0.6, 7.5, -13.0), Vector3(0.2, 1.1, 0.2), Color("e8dcb0"))
	for z: float in [-3.0, 4.5]:
		_box(b, at, Vector3(0, 11.5, z), Vector3(0.3, 9.0, 0.3), hull)
		b.quad(at * Vector3(-2.8, 15.5, z), at * Vector3(2.8, 15.5, z), at * Vector3(2.8, 9.2, z + 0.5), at * Vector3(-2.8, 9.2, z + 0.5), Color("e2d5ae"))


## 언덕 위의 남산타워: 콘크리트 몸통, 둥근 전망대, 붉고 흰 안테나.
static func namsan_tower(b: MeshBatch, foot: Vector3) -> void:
	b.cone(foot + Vector3.DOWN * 6.0, 15.0, 11.0, 12, Color("cfcabd"), 0.92)
	b.cone(foot + Vector3.UP * 5.0, 4.4, 42.0, 12, Color("d8d6cd"), 0.72)
	var y := 45.0
	for ring: Array in [[4.0, 9.0, 2.5, "d8d6cd"], [9.2, 9.6, 3.0, "31536b"], [9.8, 9.8, 1.0, "e6e4dc"], [9.4, 9.4, 3.0, "31536b"], [9.8, 8.6, 1.2, "e6e4dc"], [6.6, 6.2, 3.2, "3d6079"], [6.6, 3.0, 1.4, "e6e4dc"]]:
		b.cone(foot + Vector3.UP * y, ring[0], ring[2], 16, Color(str(ring[3])), float(ring[1]) / float(ring[0]))
		y += ring[2]
	b.cone(foot + Vector3.UP * y, 2.2, 8.0, 8, Color("d8d6cd"), 0.8)
	y += 8.0
	for i in 7:
		b.cone(foot + Vector3.UP * y, 1.5 - i * 0.18, 5.0, 6, Color("d2402f") if i % 2 == 0 else Color("e8e6de"), 0.88)
		y += 5.0


## 한강 다리: 줄지은 교각 위 상판과 붉은 아치 트러스.
static func river_bridge(b: MeshBatch, from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	var way := (to - from) / length
	var basis := Basis(Vector3.UP, atan2(way.x, way.z))
	var at := Transform3D(basis, from)
	_box(b, at, Vector3(0, 7.0, length / 2.0), Vector3(9.0, 1.0, length), Color("b9bcbd"))
	var spans := maxi(roundi(length / 36.0), 2)
	var step := length / spans
	for i in spans + 1:
		_box(b, at, Vector3(0, 2.5, i * step), Vector3(6.0, 9.0, 2.2), Color("a5a8a8"))
	for i in spans:
		for side: float in [-4.4, 4.4]:
			var last := Vector3(side, 7.5, i * step)
			for k in range(1, 9):
				var t := k / 8.0
				var p := Vector3(side, 7.5 + sin(PI * t) * 8.0, (i + t) * step)
				var up := Vector3.UP * 0.9
				b.quad(at * last, at * p, at * (p + up), at * (last + up), Color("c4472f"))
				b.quad(at * (p + Vector3(0, 0, -0.15)), at * (p + Vector3(0, 0, 0.15)), at * Vector3(side, 7.5, p.z + 0.15), at * Vector3(side, 7.5, p.z - 0.15), Color("d8714f"))
				last = p


## 강 건너 아파트 단지 한 동. 옆면에 색 띠를 두른 판상형이다.
static func apartment(b: MeshBatch, at: Transform3D, floors: int, stripe: Color) -> void:
	var h := floors * 2.9
	_box(b, at, Vector3(0, h / 2.0, 0), Vector3(30.0, h, 10.0), Color("d3d0c6"))
	for i in floors:
		KoreaProps._window(b, at, Vector3(0, i * 2.9 + 1.7, 5.02), Vector3(27.5, 1.35, 0.1), Color("5d7688"))
	for x: float in [-1.0, 1.0]:
		_box(b, at, Vector3(x * 15.02, h * 0.5, 0), Vector3(0.1, h, 3.4), stripe)
		_box(b, at, Vector3(x * 7.0, h + 1.4, 0), Vector3(4.0, 2.8, 4.5), Color("bdb9ae"))
	_box(b, at, Vector3(0, h - 1.2, 5.06), Vector3(30.0, 1.0, 0.1), stripe)


## 63빌딩: 금빛 유리로 덮이고 위로 갈수록 살짝 좁아진다.
static func building_63(b: MeshBatch, at: Transform3D) -> void:
	b.finish = Vector2(2, 0)
	for i in 21:
		var w := 26.0 - absf(i - 6) * 0.32
		_box(b, at, Vector3(0, i * 5.0 + 2.5, 0), Vector3(w, 5.0, 15.0 - i * 0.2), Color("c79a4b") if i % 2 else Color("a87b38"))
	_box(b, at, Vector3(0, 107.0, 0), Vector3(12.0, 4.0, 7.0), Color("8a6a3a"))
	b.finish = Vector2.ZERO


## 롯데월드타워: 붓끝처럼 매끈하게 가늘어지고 꼭대기가 두 갈래로 갈라진다.
static func lotte_tower(b: MeshBatch, foot: Vector3) -> void:
	var levels := 26
	var height := 178.0
	b.cone(foot + Vector3.DOWN * 2.0, 34.0, 14.0, 4, Color("aeb9bf"), 0.96)
	for i in levels:
		var t := i / float(levels)
		var next := (i + 1) / float(levels)
		var r := _lotte_radius(t)
		var tone := Color("8fb4c6") if i % 2 else Color("7ba3b8")
		b.cone(foot + Vector3.UP * height * t, r, height / levels, 16, tone, _lotte_radius(next) / r)
	# 몸통을 세로로 가르는 밝은 이음새
	for side: float in [-1.0, 1.0]:
		for i in levels:
			var y0 := height * i / levels
			var y1 := height * (i + 1) / levels
			var x0 := side * (_lotte_radius(i / float(levels)) + 0.25)
			var x1 := side * (_lotte_radius((i + 1) / float(levels)) + 0.25)
			b.quad(foot + Vector3(x0, y0, -1.1), foot + Vector3(x0, y0, 1.1), foot + Vector3(x1, y1, 1.1), foot + Vector3(x1, y1, -1.1), Color("e4eaea"))
	# 갈라진 첨탑
	var r_top := _lotte_radius(1.0)
	for side: float in [-1.0, 1.0]:
		var base := foot + Vector3.UP * height
		for z: float in [-1.0, 1.0]:
			b.tri(base + Vector3(side * r_top, 0, z * r_top * 0.8), base + Vector3(side * 1.2, 0, z * r_top * 0.8), base + Vector3(side * 2.4, 24.0, 0), Color("a8c4d0"))
		b.tri(base + Vector3(side * r_top, 0, -r_top * 0.8), base + Vector3(side * r_top, 0, r_top * 0.8), base + Vector3(side * 2.4, 24.0, 0), Color("c4d6dc"))
		b.tri(base + Vector3(side * 1.2, 0, -r_top * 0.8), base + Vector3(side * 1.2, 0, r_top * 0.8), base + Vector3(side * 2.4, 24.0, 0), Color("5f8296"))


static func _lotte_radius(t: float) -> float:
	return lerpf(18.0, 6.5, pow(t, 1.35))


## 한라산: 넓고 완만한 방패 모양, 꼭대기의 눈과 움푹한 백록담.
static func hallasan(b: MeshBatch, foot: Vector3, radius: float, rng: RandomNumberGenerator) -> void:
	var sides := 28
	# [중심에서의 거리 비율, 높이 비율, 색]
	var rings := [[1.0, 0.0, "4b6b4c"], [0.72, 0.13, "4a6a50"], [0.48, 0.33, "567262"], [0.30, 0.56, "6a817c"], [0.19, 0.76, "e6edf0"], [0.115, 0.93, "f2f6f7"], [0.075, 1.0, "f2f6f7"], [0.04, 0.93, "9fb6c0"], [0.0, 0.92, "7fa3b5"]]
	var height := radius * 0.36
	var bumps: Array[float] = []
	for i in sides:
		bumps.append(rng.randf_range(0.9, 1.1))
	for j in rings.size() - 1:
		for i in sides:
			var corner: Array[Vector3] = []
			for c: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var ring: Array = rings[c.y]
				var a := TAU * c.x / sides
				# 눈이 덮인 아래쪽 경계는 골짜기를 따라 들쭉날쭉하다.
				var r: float = ring[0] * radius * bumps[(c.x * (1 + c.y % 2)) % sides]
				corner.append(foot + Vector3(cos(a) * r, float(ring[1]) * height * lerpf(1.0, bumps[c.x % sides], 0.35), sin(a) * r))
			b.quad(corner[0], corner[1], corner[2], corner[3], Color(str(rings[j][2])).darkened(0.05 * (i % 2)))


## 다보탑: 계단 달린 기단, 네 기둥, 팔각 난간이 겹친 화려한 석탑.
static func dabotap(b: MeshBatch, at: Transform3D) -> void:
	_box(b, at, Vector3(0, 0.9, 0), Vector3(8.0, 1.8, 8.0), GRANITE)
	for i in 4:
		var turn := at * Transform3D(Basis(Vector3.UP, i * PI / 2.0), Vector3.ZERO)
		for k in 5:
			_box(b, turn, Vector3(0, 0.18 + k * 0.36, 6.0 - k * 0.45), Vector3(2.6, 0.36, 0.5), GRANITE.lightened(0.08))
		_box(b, turn, Vector3(2.4, 3.3, 2.4), Vector3(0.9, 3.0, 0.9), GRANITE.lightened(0.05))
	_box(b, at, Vector3(0, 3.3, 0), Vector3(1.4, 3.0, 1.4), GRANITE.darkened(0.12))
	_box(b, at, Vector3(0, 5.0, 0), Vector3(7.6, 0.5, 7.6), GRANITE.lightened(0.1))
	_box(b, at, Vector3(0, 5.5, 0), Vector3(5.4, 0.5, 5.4), GRANITE)
	var y := 5.7
	for ring: Array in [[2.4, 1.1, 1.0], [2.9, 0.3, 1.0], [1.7, 1.4, 1.0], [2.7, 0.35, 1.15], [1.3, 1.2, 1.0], [2.9, 0.7, 0.35]]:
		b.cone(at * Vector3(0, y, 0), ring[0], ring[1], 8, GRANITE.lightened(0.06), ring[2])
		y += ring[1]
	for k in 4:
		b.cone(at * Vector3(0, y + k * 0.6, 0), 0.7 - k * 0.12, 0.4, 8, GRANITE.darkened(0.06 * k), 0.8)
	b.cone(at * Vector3(0, y, 0), 0.14, 3.4, 6, DARK, 0.3)


## 일주문: 기둥 두 줄이 커다란 기와지붕을 받치는 절의 첫 문.
static func temple_gate(b: MeshBatch, at: Transform3D) -> void:
	for x: float in [-4.2, 4.2]:
		b.cone(at * Vector3(x, 0, 0), 1.1, 1.2, 10, GRANITE, 0.85)
		b.cone(at * Vector3(x, 1.2, 0), 0.62, 5.2, 10, RED, 1.0)
	_box(b, at, Vector3(0, 5.9, 0), Vector3(10.6, 0.8, 0.9), GREEN)
	_box(b, at, Vector3(0, 6.7, 0), Vector3(11.4, 0.7, 1.8), RED.lightened(0.08))
	for i in 9:
		_box(b, at, Vector3(-5.0 + i * 1.25, 7.3, 0), Vector3(0.6, 0.7, 2.8), KoreaProps.OBANG[i % 5])
	_box(b, at, Vector3(0, 6.0, 0.62), Vector3(3.2, 1.2, 0.15), DARK)
	_box(b, at, Vector3(0, 6.0, 0.72), Vector3(2.5, 0.4, 0.06), Color("e9e4d2"))
	_hip_roof(b, at.translated_local(Vector3(0, 7.7, 0)), 8.0, 3.8, 3.0, 0.7, true)


## 대웅전: 돌 기단 위의 단청 법당.
static func temple_hall(b: MeshBatch, at: Transform3D) -> void:
	_box(b, at, Vector3(0, 0.7, 0), Vector3(21.0, 1.4, 13.0), GRANITE)
	for k in 4:
		_box(b, at, Vector3(0, 0.18 + k * 0.35, 8.0 - k * 0.5), Vector3(5.0, 0.36, 0.6), GRANITE.lightened(0.08))
	_storey(b, at.translated_local(Vector3(0, 1.4, 0)), 8.4, 4.4, 4.2, 5)
	for i in 5:
		_box(b, at, Vector3(-6.7 + i * 3.36, 3.1, 4.42), Vector3(2.5, 2.8, 0.1), Color("d9b76a"))
		_box(b, at, Vector3(-6.7 + i * 3.36, 3.1, 4.5), Vector3(0.12, 2.8, 0.08), GREEN)
	_hip_roof(b, at.translated_local(Vector3(0, 5.7, 0)), 11.6, 7.4, 4.4, 0.6, true)


static func stone_lantern(b: MeshBatch, at: Transform3D) -> void:
	b.cone(at.origin, 1.1, 0.5, 8, GRANITE, 0.8)
	b.cone(at.origin + Vector3.UP * 0.5, 0.35, 1.7, 8, GRANITE, 0.9)
	b.cone(at.origin + Vector3.UP * 2.2, 0.55, 0.4, 8, GRANITE, 1.6)
	b.cone(at.origin + Vector3.UP * 2.6, 0.6, 0.9, 8, Color("e8c66a"), 1.0)
	b.cone(at.origin + Vector3.UP * 3.5, 1.2, 0.7, 8, GRANITE.darkened(0.1), 0.2)


## 탄광의 권양탑: 바퀴 두 개를 이고 비스듬히 버틴 철탑.
static func mine_headframe(b: MeshBatch, at: Transform3D) -> void:
	var steel := Color("a8452f")
	for x: float in [-3.4, 3.4]:
		for z: float in [-3.0, 3.0]:
			_box(b, at, Vector3(x, 13.0, z), Vector3(0.7, 26.0, 0.7), steel)
		b.quad(at * Vector3(x - 0.4, 25, -2), at * Vector3(x + 0.4, 25, -2), at * Vector3(x + 0.4, 0, -19), at * Vector3(x - 0.4, 0, -19), steel.darkened(0.12))
	for i in 5:
		var y := 4.0 + i * 5.0
		for z: float in [-3.0, 3.0]:
			_box(b, at, Vector3(0, y, z), Vector3(7.4, 0.45, 0.45), steel.lightened(0.08))
			for flip: float in [-1.0, 1.0]:
				b.quad(at * Vector3(-3.4 * flip, y, z), at * Vector3(-3.4 * flip, y + 0.5, z), at * Vector3(3.4 * flip, y + 5.0, z), at * Vector3(3.4 * flip, y + 4.5, z), steel.darkened(0.08))
		for x: float in [-3.4, 3.4]:
			_box(b, at, Vector3(x, y, 0), Vector3(0.45, 0.45, 6.4), steel.lightened(0.08))
	_box(b, at, Vector3(0, 26.2, 0), Vector3(9.0, 0.6, 8.0), DARK)
	for x: float in [-1.8, 1.8]:
		for i in 16:
			var a := TAU * i / 16.0
			var c := TAU * (i + 1) / 16.0
			var p := Vector3(x, 29.6 + sin(a) * 3.0, cos(a) * 3.0)
			var q := Vector3(x, 29.6 + sin(c) * 3.0, cos(c) * 3.0)
			var hub := Vector3(x, 29.6, 0)
			b.quad(at * (p - Vector3(0.3, 0, 0)), at * (q - Vector3(0.3, 0, 0)), at * (q + Vector3(0.3, 0, 0)), at * (p + Vector3(0.3, 0, 0)), DARK)
			b.quad(at * p, at * q, at * hub.lerp(q, 0.84), at * hub.lerp(p, 0.84), Color("d7b23c"))
			if i % 4 == 0:
				b.quad(at * hub, at * (hub + Vector3(0, 0.25, 0.25)), at * p, at * q, Color("d7b23c"))
	_box(b, at, Vector3(0, 2.6, 0), Vector3(10.0, 5.2, 9.0), Color("8e8f88"))
	_box(b, at, Vector3(0, 1.9, 4.55), Vector3(4.0, 3.8, 0.1), DARK)


## 선탄장: 함석 건물과 비스듬한 컨베이어 통로.
static func coal_plant(b: MeshBatch, at: Transform3D) -> void:
	var tin := Color("6f8793")
	for part: Array in [[0.0, 14.0, 12.0], [11.0, 9.0, 10.0]]:
		_box(b, at, Vector3(part[0], part[1] / 2.0, 0), Vector3(part[2], part[1], 11.0), tin)
		for i in 5:
			_box(b, at, Vector3(part[0] - part[2] / 2.0 + (i + 0.5) * part[2] / 5.0, part[1] / 2.0, 5.53), Vector3(0.25, part[1], 0.1), tin.darkened(0.15))
		b.quad(at * Vector3(part[0] - part[2] / 2.0 - 0.5, part[1], 6), at * Vector3(part[0] + part[2] / 2.0 + 0.5, part[1], 6), at * Vector3(part[0] + part[2] / 2.0 + 0.5, part[1] + 2.4, -6), at * Vector3(part[0] - part[2] / 2.0 - 0.5, part[1] + 2.4, -6), Color("8a4636"))
	for i in 3:
		_box(b, at, Vector3(-3.6 + i * 3.6, 9.5, 5.55), Vector3(1.8, 1.4, 0.1), Color("26343f"))
	b.quad(at * Vector3(-6, 12.5, -1.4), at * Vector3(-6, 12.5, 1.4), at * Vector3(-24, 4.0, 1.4), at * Vector3(-24, 4.0, -1.4), Color("59636a"))
	for z: float in [-1.4, 1.4]:
		b.quad(at * Vector3(-6, 12.5, z), at * Vector3(-6, 9.8, z), at * Vector3(-24, 1.4, z), at * Vector3(-24, 4.0, z), tin.lightened(0.1))
	for x: float in [-11.0, -17.0]:
		_box(b, at, Vector3(x, 3.6, 0), Vector3(0.5, 7.2, 0.5), DARK)
	b.cone(at * Vector3(5.0, 14.0, -3.0), 0.9, 12.0, 8, Color("b9b4a8"), 0.8)


## 화강암 봉우리가 병풍처럼 늘어선 바위산.
static func rock_ridge(b: MeshBatch, foot: Vector3, rng: RandomNumberGenerator) -> void:
	var stone := Color("b9b3a8")
	for i in 22:
		var x := (i - 10.5) * 24.0
		var tall := 95.0 + 55.0 * cos((i - 10.5) * 0.14) + rng.randf_range(-24, 24)
		b.cone(foot + Vector3(x, -40, rng.randf_range(-20, 20)), rng.randf_range(24, 34), tall + 40.0, 6, stone.darkened(rng.randf_range(0.0, 0.16)), rng.randf_range(0.12, 0.34))


static func _box(b: MeshBatch, at: Transform3D, center: Vector3, size: Vector3, color: Color) -> void:
	b.box(at.translated_local(center), size, color)
