class_name WorldLandmarks
extends RefCounted
## 세계 월드투어의 명소. 모두 func(b: MeshBatch, at: Transform3D)이고, at의 원점은 바닥 가운데, +z가 길 쪽이다.
## 밤의 재질(StreetArt.mass)로 그린다: _lit은 조명을 비춘 돌과 쇠, _glow는 스스로 빛나는 것, _glass는 방마다 불이 켜진 유리 건물.

const SAND := Color("e2c592")
const IVORY := Color("efe6cf")
const STONE := Color("cdbd9c")
const SLATE := Color("6f8298")
const BRICK := Color("b5553a")
const GOLD := Color("ffc44a")
const COPPER := Color("6fc4a4")
const WARM := Color("ffc878")
const DARK := Color("1c1a1e")
const STEEL := Color("aab4c2")


static func _lit(b: MeshBatch, power := 1.0) -> void:
	b.finish = Vector2(9, power)


static func _glow(b: MeshBatch, power := 2.0) -> void:
	b.finish = Vector2(11, power)


static func _glass(b: MeshBatch) -> void:
	b.finish = Vector2(3, 0)


# ---- 모양을 만드는 연장 ----

## 바닥 가운데가 p인 상자.
static func _box(b: MeshBatch, at: Transform3D, p: Vector3, size: Vector3, color: Color) -> void:
	b.box(at.translated_local(p + Vector3.UP * size.y / 2.0), size, color)


## 두 점을 잇는 네모난 보.
static func _beam(b: MeshBatch, at: Transform3D, p: Vector3, q: Vector3, thick: float, color: Color) -> void:
	var way := (q - p).normalized()
	var side := way.cross(Vector3.FORWARD if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
	b.box(at * Transform3D(Basis(side, way, side.cross(way)), (p + q) / 2.0), Vector3(thick, p.distance_to(q), thick), color)


## p에 세워 둥글게 돌려 깎은 물체. profile은 [높이, 반지름]의 목록이다.
static func _turn(b: MeshBatch, at: Transform3D, p: Vector3, profile: Array, sides: int, color: Color, other := Color.TRANSPARENT) -> void:
	b.lathe(at * Transform3D(Basis(Vector3.UP, Vector3.LEFT, Vector3.BACK), p), profile.map(func(v: Array) -> Vector2: return Vector2(v[0], v[1])), sides, color, other)


## 반구에 가까운 지붕. 양파 모양이면 bulge를 1보다 크게 준다.
static func _dome(b: MeshBatch, at: Transform3D, p: Vector3, r: float, h: float, color: Color, bulge := 1.0, sides := 20, other := Color.TRANSPARENT) -> void:
	var profile: Array = []
	for k in 13:
		var t := k / 12.0
		var wide := cos(t * PI / 2.0)
		if bulge > 1.0:  # 아래가 부풀고 위가 뾰족한 양파
			wide = (0.72 + (bulge - 0.72) * sin(minf(t / 0.34, 1.0) * PI / 2.0)) if t < 0.34 else bulge * pow(1.0 - (t - 0.34) / 0.66, 1.25)
		profile.append([h * (sin(t * PI / 2.0) if bulge <= 1.0 else t), r * wide])
	_turn(b, at, p, profile, sides, color, other)


## 밑면이 네모난 뿔이나 잘린 뿔. top은 꼭대기의 비율.
static func _taper(b: MeshBatch, at: Transform3D, p: Vector3, half: Vector2, h: float, top: float, color: Color) -> void:
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for c: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		low.append(at * (p + Vector3(c.x * half.x, 0, c.y * half.y)))
		high.append(at * (p + Vector3(c.x * half.x * top, h, c.y * half.y * top)))
	for k in 4:
		b.quad(low[k], high[k], high[(k + 1) % 4], low[(k + 1) % 4], color)
	if top > 0.0:
		b.quad(high[0], high[3], high[2], high[1], color)


## 앞뒤가 세모난 박공지붕. 용마루는 x를 따라간다.
static func _gable(b: MeshBatch, at: Transform3D, p: Vector3, half: Vector2, h: float, color: Color, face := Color.TRANSPARENT) -> void:
	var q := func(x: float, y: float, z: float) -> Vector3: return at * (p + Vector3(x * half.x, y * h, z * half.y))
	for z: float in [1.0, -1.0]:
		b.quad(q.call(-1, 0, z), q.call(-1, 1, 0), q.call(1, 1, 0), q.call(1, 0, z), color)
	for x: float in [1.0, -1.0]:
		b.tri(q.call(x, 0, 1), q.call(x, 1, 0), q.call(x, 0, -1), color if face.a == 0.0 else face)


## 처마 끝이 들린 동양의 지붕. 처마를 따라 불빛 한 줄을 두른다.
static func _eaves(b: MeshBatch, at: Transform3D, p: Vector3, hx: float, hz: float, rise: float, flare: float, color: Color, ridge := 0.45, line := GOLD, power := 1.0) -> void:
	var point := func(side: int, u: float, t: float) -> Vector3:
		var y := rise * pow(t, 1.5) + flare * pow(absf(u), 4.0) * (1.0 - t) * (1.0 - t)
		var x := lerpf(hx, hx * ridge, t)
		var z := lerpf(hz, 0.02, t)
		match side:
			0: return at * (p + Vector3(u * x, y, z))
			1: return at * (p + Vector3(-u * x, y, -z))
			2: return at * (p + Vector3(x, y, -u * z))
			_: return at * (p + Vector3(-x, y, u * z))
	for side in 4:
		_lit(b, power)
		for i in 10:
			for j in 4:
				var u0 := i / 5.0 - 1.0
				var u1 := (i + 1) / 5.0 - 1.0
				b.quad(point.call(side, u0, j / 4.0), point.call(side, u0, (j + 1) / 4.0), point.call(side, u1, (j + 1) / 4.0), point.call(side, u1, j / 4.0), color.darkened(0.12 * (i % 2)))
		_glow(b, 1.9)
		for i in 10:
			var a: Vector3 = point.call(side, i / 5.0 - 1.0, 0.0)
			var c: Vector3 = point.call(side, (i + 1) / 5.0 - 1.0, 0.0)
			b.quad(a, c, c + Vector3.DOWN * 0.22, a + Vector3.DOWN * 0.22, line)
	_lit(b, power)


## 아치가 줄지은 벽 한 면. p는 바닥 가운데, 아치 속은 depth만큼 들어간 곳이 inner 빛깔로 빛난다.
static func _arcade(b: MeshBatch, at: Transform3D, p: Vector3, w: float, h: float, count: int, open: float, spring: float, color: Color, inner: Color, glow := 1.0, depth := 1.2, pointed := false) -> void:
	var each := w / count
	var r := each * open / 2.0
	var power := b.finish
	for n in count:
		var x := p.x - w / 2.0 + each * (n + 0.5)
		var q := func(dx: float, y: float, z := 0.0) -> Vector3: return at * Vector3(x + dx, p.y + y, p.z + z)
		b.finish = power
		for s: float in [-1.0, 1.0]:
			b.quad(q.call(s * each / 2.0, 0), q.call(s * each / 2.0, h), q.call(s * r, h), q.call(s * r, 0), color)
			b.quad(q.call(s * r, 0), q.call(s * r, spring), q.call(s * r, spring, -depth), q.call(s * r, 0, -depth), color.darkened(0.25))
		var last := Vector2(-r, spring)
		for k in range(1, 9):
			var a := PI - PI * k / 8.0
			var next := Vector2(cos(a) * r, spring + sin(a) * r)
			if pointed:
				var t := absf(k / 4.0 - 1.0)
				next.y = spring + r * 1.7 * pow(1.0 - t * t, 0.62)
			b.quad(q.call(last.x, last.y), q.call(last.x, h), q.call(next.x, h), q.call(next.x, next.y), color)
			b.quad(q.call(last.x, last.y), q.call(next.x, next.y), q.call(next.x, next.y, -depth), q.call(last.x, last.y, -depth), color.darkened(0.15))
			last = next
		_glow(b, glow * 1.5)
		b.quad(q.call(-r, 0, -depth), q.call(-r, spring, -depth), q.call(r, spring, -depth), q.call(r, 0, -depth), inner)
		last = Vector2(-r, spring)
		for k in range(1, 9):
			var a := PI - PI * k / 8.0
			var next := Vector2(cos(a) * r, spring + sin(a) * r * (1.7 if pointed else 1.0))
			b.tri(q.call(0, spring, -depth), q.call(last.x, last.y, -depth), q.call(next.x, next.y, -depth), inner.darkened(0.2))
			last = next
	b.finish = power


## 불 켜진 창문들. p는 아래 가운데.
static func _panes(b: MeshBatch, at: Transform3D, p: Vector3, w: float, h: float, nx: int, ny: int, size: Vector2, color: Color, power := 0.9) -> void:
	var keep := b.finish
	_glow(b, power * 1.7)
	for i in nx:
		for j in ny:
			var x := p.x - w / 2.0 + w * (i + 0.5) / nx
			var y := p.y + h * (j + 0.5) / ny
			var tone := color * (0.55 + 0.45 * absf(sin(i * 12.9 + j * 78.2 + p.x)))
			b.quad(at * Vector3(x - size.x / 2, y - size.y / 2, p.z), at * Vector3(x - size.x / 2, y + size.y / 2, p.z), at * Vector3(x + size.x / 2, y + size.y / 2, p.z), at * Vector3(x + size.x / 2, y - size.y / 2, p.z), tone)
	b.finish = keep


static func _columns(b: MeshBatch, at: Transform3D, p: Vector3, w: float, count: int, r: float, h: float, color: Color) -> void:
	for n in count:
		var x := p.x - w / 2.0 + w * n / (count - 1)
		_turn(b, at, Vector3(x, p.y, p.z), [[0, r * 1.3], [h * 0.04, r * 1.3], [h * 0.05, r], [h * 0.92, r * 0.84], [h * 0.97, r * 1.25], [h, r * 1.3]], 10, color)


## 앞(+z)을 보는 시계.
static func _clock(b: MeshBatch, at: Transform3D, p: Vector3, r: float) -> void:
	var keep := b.finish
	var ring := func(radius: float, z: float, color: Color) -> void:
		for k in 24:
			var a := TAU * k / 24.0
			var c := TAU * (k + 1) / 24.0
			b.tri(at * (p + Vector3(0, 0, z)), at * (p + Vector3(cos(a) * radius, sin(a) * radius, z)), at * (p + Vector3(cos(c) * radius, sin(c) * radius, z)), color)
	_lit(b, 1.0)
	ring.call(r * 1.16, 0.0, GOLD)
	_glow(b, 1.6)
	ring.call(r, 0.06, Color("fff3d0"))
	_lit(b, 0.1)
	for k in 12:
		var d := Vector3(cos(TAU * k / 12.0), sin(TAU * k / 12.0), 0)
		_beam(b, at, p + d * r * 0.80 + Vector3(0, 0, 0.1), p + d * r * 0.94 + Vector3(0, 0, 0.1), r * 0.05, DARK)
	_beam(b, at, p + Vector3(0, 0, 0.12), p + Vector3(r * 0.36, r * 0.40, 0.12), r * 0.08, DARK)
	_beam(b, at, p + Vector3(0, 0, 0.12), p + Vector3(-r * 0.30, r * 0.74, 0.12), r * 0.06, DARK)
	b.finish = keep


## 네 방향을 보는 자리.
static func _faces(at: Transform3D) -> Array:
	return range(4).map(func(k: int) -> Transform3D: return at * Transform3D(Basis(Vector3.UP, k * PI / 2.0), Vector3.ZERO))


static func _star(b: MeshBatch, at: Transform3D, p: Vector3, r: float, color: Color, power := 3.0) -> void:
	var keep := b.finish
	_glow(b, power)
	for k in 10:
		var a := PI / 2.0 + TAU * k / 10.0
		var c := a + TAU / 10.0
		var ra := r if k % 2 == 0 else r * 0.42
		var rc := r if k % 2 else r * 0.42
		b.tri(at * p, at * (p + Vector3(cos(a) * ra, sin(a) * ra, 0)), at * (p + Vector3(cos(c) * rc, sin(c) * rc, 0)), color)
	b.finish = keep


## 상자꼴 몸통에 세로 기둥을 덧댄 마천루 한 단.
static func _shaft(b: MeshBatch, at: Transform3D, p: Vector3, size: Vector3, rib: Color, each := 3.2) -> void:
	_glass(b)
	_box(b, at, p, size, Color("5a6070"))
	_lit(b, 0.62)
	for face: Transform3D in _faces(Transform3D.IDENTITY):
		var wide := size.x if absf(face.basis.x.x) > 0.5 else size.z
		var deep := size.z if absf(face.basis.x.x) > 0.5 else size.x
		var count := maxi(roundi(wide / each), 2)
		for n in count + 1:
			var x := -wide / 2.0 + wide * n / count
			b.box(at * Transform3D(Basis.IDENTITY, p + Vector3.UP * size.y / 2.0) * face * Transform3D(Basis.IDENTITY, Vector3(x, 0, deep / 2.0 + 0.1)), Vector3(0.7, size.y, 0.7), rib)


# ---- 상하이 ----

## 예원: 처마가 하늘로 솟은 이층 누각. 처마마다 금빛 불을 둘렀다.
static func yu_garden(b: MeshBatch, at: Transform3D) -> void:
	var red := Color("c4402a")
	_lit(b, 0.9)
	_box(b, at, Vector3.ZERO, Vector3(42, 1.2, 18), STONE)
	for wing: Array in [[-15.0, 10.0, 11.0], [15.0, 10.0, 11.0], [0.0, 20.0, 14.0]]:
		var x: float = wing[0]
		var w: float = wing[1]
		var d: float = wing[2]
		var tall := 1.0 if x == 0.0 else 0.82
		var y := 1.2
		for f in 3 if x == 0.0 else 2:
			var k := 1.0 - 0.16 * f
			_lit(b, 0.8)
			_box(b, at, Vector3(x, y, 0), Vector3(w * k, 5.0 * tall, d * k), Color("6a2a1c"))
			_panes(b, at, Vector3(x, y + 0.6, d * k / 2.0 + 0.05), w * k, 3.6 * tall, int(w * k / 1.6), 1, Vector2(1.2, 3.2 * tall), WARM, 1.0)
			_lit(b, 1.1)
			for n in int(w * k / 3.2) + 1:
				_turn(b, at, Vector3(x - w * k / 2.0 + w * k * n / int(w * k / 3.2), y, d * k / 2.0 + 0.9), [[0, 0.26], [5.0 * tall, 0.24]], 8, red)
			_eaves(b, at, Vector3(x, y + 5.0 * tall, 0), w * k / 2.0 + 2.6, d * k / 2.0 + 2.6, 2.6 * tall, 2.4, Color("4f5a60"), 0.62)
			y += 6.6 * tall
		_glow(b, 1.6)
		_box(b, at, Vector3(x, y - 0.4, 0), Vector3(w * 0.5, 0.35, 0.3), GOLD)


## 와이탄의 시계탑: 기둥을 두른 석조 건물과 네모난 시계탑.
static func bund_clock(b: MeshBatch, at: Transform3D) -> void:
	_lit(b, 1.05)
	_box(b, at, Vector3.ZERO, Vector3(46, 20, 15), SAND)
	_arcade(b, at, Vector3(0, 0, 8.2), 46, 7.0, 9, 0.56, 3.6, SAND, WARM, 1.0, 0.6)
	_box(b, at, Vector3(0, 7.0, 0.4), Vector3(47, 0.9, 16.6), IVORY)
	_columns(b, at, Vector3(0, 7.9, 8.4), 40, 10, 0.62, 8.6, IVORY)
	_panes(b, at, Vector3(0, 8.2, 7.56), 44, 8.0, 18, 2, Vector2(1.1, 2.6), WARM, 0.8)
	_box(b, at, Vector3(0, 16.5, 0.6), Vector3(47.4, 1.4, 17.2), IVORY)
	_box(b, at, Vector3(0, 20, 0), Vector3(20, 7, 13), SAND)
	_panes(b, at, Vector3(0, 20.6, 6.55), 18, 5.6, 7, 2, Vector2(1.0, 1.9), WARM, 0.8)
	_box(b, at, Vector3(0, 27, 0), Vector3(10.5, 12, 10.5), SAND)
	_box(b, at, Vector3(0, 39, 0), Vector3(12, 1.2, 12), IVORY)
	for face: Transform3D in _faces(at):
		_clock(b, face, Vector3(0, 33.6, 5.35), 3.6)
		_box(b, face, Vector3(4.6, 40.2, 4.6), Vector3(1.6, 4.0, 1.6), IVORY)
	_box(b, at, Vector3(0, 40.2, 0), Vector3(7.5, 5.5, 7.5), SAND)
	_taper(b, at, Vector3(0, 45.7, 0), Vector2(4.3, 4.3), 5.5, 0.1, COPPER)
	_beam(b, at, Vector3(0, 51, 0), Vector3(0, 57, 0), 0.25, IVORY)


## 패루: 다섯 지붕을 인 채색 문.
static func paifang(b: MeshBatch, at: Transform3D) -> void:
	var red := Color("c8301e")
	_lit(b, 1.15)
	for x: float in [-17.0, -7.0, 7.0, 17.0]:
		var tall := 14.0 if absf(x) < 10.0 else 9.5
		_box(b, at, Vector3(x, 0, 0), Vector3(2.4, 1.8, 3.4), STONE)
		_turn(b, at, Vector3(x, 1.8, 0), [[0, 0.72], [tall, 0.66]], 12, red)
	for part: Array in [[0.0, 14.0, 10.4], [-12.0, 10.0, 7.2], [12.0, 10.0, 7.2]]:
		var x: float = part[0]
		var w: float = part[1]
		var y: float = part[2]
		for k in 2:
			_lit(b, 1.0)
			_box(b, at, Vector3(x, y + k * 2.5, 0), Vector3(w + 1.0, 0.8, 1.3), Color("2a7a8a") if k else Color("2f8a58"))
		_lit(b, 1.0)
		_box(b, at, Vector3(x, y + 0.8, 0), Vector3(w - 1.6, 1.7, 0.7), red)
		for z: float in [0.42, -0.42]:
			_panes(b, at, Vector3(x, y + 0.9, z), w - 2.4, 1.5, int(w / 2.0), 1, Vector2(1.0, 1.0), GOLD, 1.5)
		_eaves(b, at, Vector3(x, y + 4.0, 0), w / 2.0 + 1.9, 3.2, 2.4, 2.1, Color("c89a3a"), 0.7)
	_eaves(b, at, Vector3(0, 17.4, 0), 5.4, 2.6, 2.2, 1.8, Color("c89a3a"), 0.6)


## 동방명주: 붉은 구슬을 꿴 높은 탑.
static func oriental_pearl(b: MeshBatch, at: Transform3D) -> void:
	var pink := Color("ff5aa8")
	_lit(b, 0.9)
	_turn(b, at, Vector3.ZERO, [[0, 26], [3, 25], [8, 15], [9, 0.1]], 28, STEEL)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		var d := Vector3(cos(a), 0, sin(a))
		_turn(b, at, d * 7.0, [[0, 2.2], [110, 2.0]], 12, STEEL)
		_beam(b, at, d * 30.0, d * 7.0 + Vector3.UP * 34.0, 2.6, STEEL)
		_glow(b, 1.1)
		_turn(b, at, d * 7.2, [[40, 2.3], [100, 2.15]], 8, Color("7a5aff"))
		_lit(b, 0.9)
	for ball: Array in [[38.0, 15.0], [112.0, 11.0], [141.0, 4.6]]:
		var y: float = ball[0]
		var r: float = ball[1]
		var profile: Array = []
		for k in 15:
			var a := PI * k / 14.0
			profile.append([y - cos(a) * r, maxf(sin(a) * r, 0.05)])
		_glow(b, 0.85)
		_turn(b, at, Vector3.ZERO, profile, 26, pink, Color("b0308a"))
		_glow(b, 2.4)
		_turn(b, at, Vector3.ZERO, [[y - 0.9, r + 0.25], [y + 0.9, r + 0.25]], 26, Color("ffd0f0"))
	for k in 5:
		var profile: Array = []
		for j in 9:
			profile.append([56.0 + k * 10.0 - cos(PI * j / 8.0) * 2.8, maxf(sin(PI * j / 8.0) * 2.8, 0.05)])
		_glow(b, 1.1)
		_turn(b, at, Vector3.ZERO, profile, 14, pink)
	_lit(b, 1.0)
	_turn(b, at, Vector3.ZERO, [[122, 2.6], [137, 2.2], [145, 1.4], [166, 0.9], [188, 0.15]], 10, STEEL)
	_star(b, at, Vector3(0, 189, 0), 1.0, Color("ff3a30"))


## 비틀리며 올라가는 마천루.
static func twisted_tower(b: MeshBatch, at: Transform3D) -> void:
	var h := 205.0
	var ring := func(t: float) -> Array:
		var list: Array = []
		for k in 24:
			var a := TAU * k / 24.0
			var r := (1.0 + 0.10 * cos(a * 3.0)) * lerpf(22.0, 11.0, pow(t, 0.8)) * (0.82 if k == 0 else 1.0)
			list.append(at * Vector3(cos(a + t * 2.1) * r, h * t - (9.0 * (0.5 + 0.5 * cos(a)) if t > 0.99 else 0.0), sin(a + t * 2.1) * r))
		return list
	var low: Array = ring.call(0.0)
	for j in 41:
		var high: Array = ring.call((j + 1) / 41.0)
		for k in 24:
			var m := (k + 1) % 24
			if k in [0, 23]:
				_glow(b, 1.3)
				b.quad(low[k], high[k], high[m], low[m], Color("8ad8ff"))
			elif j % 5 == 4:
				_glow(b, 0.55)
				b.quad(low[k], high[k], high[m], low[m], Color("4a7ab8"))
			else:
				_glow(b, 0.12 + 0.3 * absf(sin(j * 3.7 + k * 9.1)) * float((j * 7 + k * 5) % 3 == 0))
				b.quad(low[k], high[k], high[m], low[m], Color("7fa8d8"))
		low = high


## 꼭대기에 네모난 구멍이 뚫린 마천루.
static func opener_tower(b: MeshBatch, at: Transform3D) -> void:
	var h := 178.0
	_glass(b)
	_taper(b, at, Vector3.ZERO, Vector2(17, 17), h * 0.84, 0.72, Color("50607a"))
	_lit(b, 0.8)
	for x: float in [-1.0, 1.0]:
		_beam(b, at, Vector3(x * 12.0, h * 0.84, 0), Vector3(x * 10.5, h, 0), 4.6, STEEL)
		_glow(b, 1.6)
		for z: float in [-1.0, 1.0]:
			_beam(b, at, Vector3(x * 17.1, 0, z * 17.1), Vector3(x * 12.4, h * 0.84, z * 12.4), 0.6, Color("9fd0ff"))
		_lit(b, 0.8)
	_box(b, at, Vector3(0, h - 2.5, 0), Vector3(26, 4.6, 5), STEEL)
	_glow(b, 2.0)
	_box(b, at, Vector3(0, h + 2.2, 0), Vector3(26, 0.7, 5.2), Color("9fd0ff"))


# ---- 모스크바 ----

## 성 바실리 대성당: 저마다 다른 무늬의 양파 지붕 아홉 개.
static func saint_basil(b: MeshBatch, at: Transform3D) -> void:
	var brick := Color("c0523a")
	_lit(b, 1.0)
	_box(b, at, Vector3.ZERO, Vector3(36, 3.4, 26), brick)
	_arcade(b, at, Vector3(0, 0, 13.7), 36, 5.4, 9, 0.6, 2.6, Color("ecdcc4"), WARM, 0.8, 0.6)
	_box(b, at, Vector3(0, 3.4, 0), Vector3(30, 3.4, 20), brick)
	var towers := [[0.0, -1.0, 4.4, 27.0, "1e9a5a", "ffd75a"], [-11.5, 6.0, 3.2, 14.0, "2a62c8", "f4f0e4"], [11.5, 6.0, 3.2, 14.0, "1f9a70", "ffd23e"], [-4.6, 9.5, 2.5, 10.0, "d8402c", "f2e6c0"],
		[4.8, 9.5, 2.6, 11.5, "ffc23a", "2a8a4a"], [-13.5, -5.0, 3.3, 16.0, "1f8a6a", "e8402c"], [13.5, -5.0, 3.2, 15.0, "e0e4ea", "2a62c8"], [-6.5, -9.0, 2.6, 19.0, "ff8a2a", "2f6fd0"], [7.0, -9.0, 2.6, 18.5, "c83a6a", "f4e8d0"]]
	for t: Array in towers:
		var p := Vector3(t[0], 5.0, t[1])
		var r: float = t[2]
		var h: float = t[3]
		_lit(b, 1.05)
		_turn(b, at, p, [[0, r * 1.05], [h * 0.45, r], [h * 0.46, r * 1.16], [h * 0.52, r * 1.16], [h * 0.54, r * 0.86], [h, r * 0.80], [h + 0.02, r * 0.98], [h + 0.6, r * 0.98]], 12, brick, Color("e6cfb0"))
		_glow(b, 0.9)
		for k in 8:
			var a := TAU * (k + 0.5) / 8.0
			var d := Vector3(sin(a), 0, cos(a))
			b.box(at * Transform3D(Basis(Vector3.UP, a), p + d * r * 0.84 + Vector3.UP * h * 0.76), Vector3(r * 0.24, h * 0.26, 0.2), WARM)
		_lit(b, 1.35)
		if t[0] == 0.0:  # 가운데는 천막꼴 첨탑
			_turn(b, at, p + Vector3.UP * (h + 0.6), [[0, r * 0.95], [13, r * 0.25]], 8, brick, Color("e6cfb0"))
			_dome(b, at, p + Vector3.UP * (h + 13.4), 1.9, 4.6, GOLD, 1.15, 14)
			_lit(b, 1.6)
			_beam(b, at, p + Vector3.UP * (h + 17.6), p + Vector3.UP * (h + 22), 0.28, GOLD)
			_beam(b, at, p + Vector3(-0.9, h + 20.4, 0), p + Vector3(0.9, h + 20.4, 0), 0.24, GOLD)
			continue
		_dome(b, at, p + Vector3.UP * (h + 0.6), r, r * 2.5, Color(str(t[4])), 1.28, 16, Color(str(t[5])))
		_lit(b, 1.6)
		_beam(b, at, p + Vector3.UP * (h + r * 2.3), p + Vector3.UP * (h + r * 2.5 + 3.4), 0.22, GOLD)
		_beam(b, at, p + Vector3(-0.7, h + r * 2.5 + 2.2, 0), p + Vector3(0.7, h + r * 2.5 + 2.2, 0), 0.2, GOLD)


## 볼쇼이 극장: 여덟 기둥과 지붕 위의 네 마리 말.
static func bolshoi(b: MeshBatch, at: Transform3D) -> void:
	_lit(b, 1.15)
	_box(b, at, Vector3(0, 0, -4), Vector3(44, 17, 22), IVORY)
	_panes(b, at, Vector3(0, 1.5, 7.1), 42, 13, 11, 2, Vector2(1.5, 3.6), WARM, 0.9)
	_box(b, at, Vector3(0, 0, 10), Vector3(30, 1.6, 8), STONE)
	_columns(b, at, Vector3(0, 1.6, 12), 25, 8, 1.0, 13.2, Color("fff6e2"))
	_box(b, at, Vector3(0, 14.8, 10), Vector3(29, 2.4, 7.6), IVORY)
	var q := at.translated_local(Vector3(0, 17.2, 10)) * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO)
	_gable(b, q, Vector3.ZERO, Vector2(3.9, 15.0), 5.0, Color("8a9a8a"), IVORY)
	_box(b, at, Vector3(0, 17, -5), Vector3(36, 6.5, 18), IVORY)
	var back := at.translated_local(Vector3(0, 23.5, -5)) * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO)
	_gable(b, back, Vector3.ZERO, Vector2(9.2, 18.6), 5.6, Color("7a9a88"), IVORY)
	_lit(b, 1.5)
	var bronze := Color("d8a84a")
	_box(b, at, Vector3(0, 22.0, 9.5), Vector3(8.0, 0.8, 4), bronze)
	for k in 4:  # 네 마리 말과 수레
		var x := -3.3 + k * 2.2
		_box(b, at, Vector3(x, 24.0, 11.0), Vector3(0.8, 1.3, 2.6), bronze)
		_beam(b, at, Vector3(x, 24.9, 12.0), Vector3(x, 26.9, 13.1), 0.6, bronze)
		_beam(b, at, Vector3(x, 26.7, 13.0), Vector3(x, 26.2, 14.0), 0.5, bronze)
		for z: float in [10.1, 11.9]:
			_beam(b, at, Vector3(x, 24.2, z), Vector3(x, 22.6, z + 0.5), 0.28, bronze)
	_box(b, at, Vector3(0, 22.8, 8.0), Vector3(2.6, 1.7, 1.6), bronze)
	_beam(b, at, Vector3(0, 24.4, 8.0), Vector3(0, 27.8, 8.0), 0.8, bronze)


## 크렘린의 스파스카야 탑과 제비꼬리 성벽.
static func kremlin(b: MeshBatch, at: Transform3D) -> void:
	var red := Color("b8442e")
	_lit(b, 1.0)
	_box(b, at, Vector3(0, 0, -3), Vector3(56, 9.5, 4), red)
	for n in 23:
		var x := -27.0 + n * 2.45
		if absf(x) < 7.0:
			continue
		_box(b, at, Vector3(x, 9.5, -1.6), Vector3(1.5, 1.6, 0.8), red)
		for s: float in [-1.0, 1.0]:
			_taper(b, at, Vector3(x + s * 0.48, 11.1, -1.6), Vector2(0.27, 0.4), 1.1, 0.3, Color("efe2cc"))
	_box(b, at, Vector3.ZERO, Vector3(13, 20, 13), red)
	_arcade(b, at, Vector3(0, 0, 7.4), 13, 9.5, 1, 0.5, 5.0, red, WARM, 0.7, 0.8)
	for face: Transform3D in _faces(at):
		_arcade(b, face, Vector3(0, 12.0, 6.7), 12, 6.0, 5, 0.6, 3.6, Color("efe2cc"), Color("7a2a1c"), 0.4, 0.16)
		for s: float in [-1.0, 1.0]:
			_taper(b, face, Vector3(s * 5.8, 20, 5.8), Vector2(0.8, 0.8), 5.0, 0.0, Color("efe2cc"))
		_clock(b, face, Vector3(0, 27.0, 4.7), 3.0)
	_box(b, at, Vector3(0, 20, 0), Vector3(9.2, 12, 9.2), red)
	_box(b, at, Vector3(0, 32, 0), Vector3(10.4, 0.9, 10.4), Color("efe2cc"))
	_turn(b, at, Vector3(0, 32.9, 0), [[0, 4.2], [5.2, 4.0], [5.3, 4.6], [6.0, 4.6]], 8, red, Color("efe2cc"))
	_lit(b, 1.25)
	_turn(b, at, Vector3(0, 38.9, 0), [[0, 4.3], [13, 0.5]], 8, Color("3a9a68"), Color("2a7a52"))
	_star(b, at, Vector3(0, 54.0, 0), 2.1, Color("ff2a20"), 3.4)
	_star(b, at * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO), Vector3(0, 54.0, 0), 2.1, Color("ff2a20"), 3.4)


## 계단처럼 솟은 모스크바의 높은 건물. 꼭대기 첨탑에 별이 달렸다.
static func stalin_tower(b: MeshBatch, at: Transform3D) -> void:
	_lit(b, 0.85)
	for part: Array in [[0.0, 92.0, 30.0, 34.0], [0.0, 52.0, 26.0, 58.0], [0.0, 30.0, 24.0, 98.0], [0.0, 20.0, 18.0, 112.0], [-40.0, 14.0, 20.0, 52.0], [40.0, 14.0, 20.0, 52.0]]:
		_box(b, at, Vector3(part[0], 0, 0), Vector3(part[1], part[3], part[2]), SAND)
		_box(b, at, Vector3(part[0], part[3], 0), Vector3(part[1] + 1.0, 1.4, part[2] + 1.0), IVORY)
		_panes(b, at, Vector3(part[0], 4.0, part[2] / 2.0 + 0.1), part[1] - 2.0, part[3] - 6.0, int(part[1] / 3.4), int(part[3] / 4.4), Vector2(1.3, 2.3), WARM, 0.55)
		_panes(b, at * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO), Vector3(0, 4.0, absf(part[0]) + part[1] / 2.0 + 0.1), part[2] - 2.0, part[3] - 6.0, int(part[2] / 3.4), int(part[3] / 4.4), Vector2(1.3, 2.3), WARM, 0.55)
	for x: float in [-40.0, 40.0]:
		_taper(b, at, Vector3(x, 53.4, 0), Vector2(5, 5), 16, 0.05, IVORY)
	for face: Transform3D in _faces(at):
		for s: float in [-1.0, 1.0]:
			_taper(b, face, Vector3(s * 12.0, 98, 9.5), Vector2(1.6, 1.6), 10, 0.1, IVORY)
	_lit(b, 1.2)
	_taper(b, at, Vector3(0, 113, 0), Vector2(6.5, 6.5), 12, 0.5, IVORY)
	_taper(b, at, Vector3(0, 125, 0), Vector2(2.8, 2.8), 30, 0.08, GOLD)
	_star(b, at, Vector3(0, 158, 0), 3.4, Color("ff3a28"), 3.2)


# ---- 로마 ----

## 콜로세움: 아치를 세 층 쌓고 한쪽이 무너진 둥근 경기장.
static func colosseum(b: MeshBatch, at: Transform3D) -> void:
	var half := Vector2(28.0, 18.5)
	var count := 40
	var place := func(k: int) -> Transform3D:
		var a := TAU * k / count
		var p := Vector3(sin(a) * half.x, 0, cos(a) * half.y)
		var n := Vector3(sin(a) / half.x, 0, cos(a) / half.y).normalized()
		return at * Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), p)
	var wide := PI * (half.x + half.y) / count * 1.03
	for k in count:
		var me: Transform3D = place.call(k)
		var ruin := k >= 3 and k <= 10  # 길에서 볼 때 오른쪽 앞이 낮다
		for f in 2 if ruin else 3:
			_lit(b, 1.2 - 0.1 * f)
			_arcade(b, me, Vector3(0, f * 7.0, 0), wide, 6.4, 1, 0.60, 3.3, SAND, Color("ffa040"), 1.1 - 0.15 * f, 1.8)
			_box(b, me, Vector3(0, f * 7.0 + 6.4, -0.4), Vector3(wide, 0.6, 1.7), IVORY)
			_turn(b, me, Vector3(-wide / 2.0, f * 7.0, 0.1), [[0, 0.5], [6.4, 0.44]], 8, IVORY)
		_lit(b, 0.95)
		if not ruin:
			_box(b, me, Vector3(0, 21.0, -0.8), Vector3(wide, 7.0, 1.6), SAND)
			_panes(b, me, Vector3(0, 22.6, 0.05), wide, 2.4, 1, 1, Vector2(0.9, 1.2), Color("7a4418"), 0.5)
			_box(b, me, Vector3(0, 28.0, -0.8), Vector3(wide, 0.9, 2.2), IVORY)
		elif k in [3, 10]:
			_taper(b, me, Vector3(0, 14.0, -0.8), Vector2(wide / 2.0, 0.8), 12.0, 0.4, SAND)
	_lit(b, 0.7)  # 안쪽 벽
	for k in count:
		var me: Transform3D = place.call(k)
		_box(b, me, Vector3(0, 0, -6.0), Vector3(wide * 0.78, 15.5, 1.0), STONE)


## 판테온: 열여섯 기둥의 현관과 둥근 지붕.
static func pantheon(b: MeshBatch, at: Transform3D) -> void:
	_lit(b, 1.1)
	_turn(b, at, Vector3(0, 0, -9), [[0, 17.5], [19, 17.5], [19.1, 18.2], [20, 18.2], [20.1, 16.5], [21.4, 16.4], [21.5, 15.2], [22.8, 15.0]], 36, Color("c98a5a"))
	_dome(b, at, Vector3(0, 22.8, -9), 15.0, 9.5, Color("b8b4a8"), 1.0, 36)
	_box(b, at, Vector3(0, 0, 7), Vector3(33, 1.2, 15), STONE)
	for z: float in [13.2, 8.6]:
		_columns(b, at, Vector3(0, 1.2, z), 29.5, 8, 0.95, 12.2, IVORY)
	_glow(b, 0.8)
	_box(b, at, Vector3(0, 1.2, 4.6), Vector3(30, 12, 0.2), Color("a86a30"))
	_lit(b, 1.2)
	_box(b, at, Vector3(0, 13.4, 9), Vector3(33, 2.2, 10.6), IVORY)
	_gable(b, at.translated_local(Vector3(0, 15.6, 6)) * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO), Vector3.ZERO, Vector2(8.4, 17.0), 7.0, Color("b0704a"), SAND)
	_glow(b, 0.5)
	for n in 24:
		_box(b, at, Vector3(-11.5 + n, 14.1, 14.35), Vector3(0.55, 0.9, 0.1), Color("6a3a1a"))


## 트레비 분수: 궁전 벽 앞의 조각과 푸른 물.
static func trevi(b: MeshBatch, at: Transform3D) -> void:
	_lit(b, 1.1)
	_box(b, at, Vector3(0, 0, -6), Vector3(46, 21, 8), SAND)
	_panes(b, at, Vector3(0, 6.0, -1.9), 44, 13, 11, 2, Vector2(1.6, 3.0), WARM, 0.6)
	_box(b, at, Vector3(0, 19.4, -5.6), Vector3(47, 1.4, 9.4), IVORY)
	_box(b, at, Vector3(0, 0, -2), Vector3(18, 21, 4), IVORY)
	_arcade(b, at, Vector3(0, 4.0, 0.3), 9.0, 13.6, 1, 0.74, 7.4, IVORY, Color("8ab8d0"), 0.55, 0.25)
	_columns(b, at, Vector3(-6.4, 4.0, 0.9), 3.6, 2, 0.62, 12.4, IVORY)
	_columns(b, at, Vector3(6.4, 4.0, 0.9), 3.6, 2, 0.62, 12.4, IVORY)
	_box(b, at, Vector3(0, 17.6, 0), Vector3(19, 1.8, 3.4), IVORY)
	_box(b, at, Vector3(0, 21, -2), Vector3(12, 4.6, 3.6), IVORY)
	for x: float in [-6.6, -2.6, 2.6, 6.6]:
		_turn(b, at, Vector3(x, 21.0, 0.6), [[0, 0.6], [1.8, 0.5], [2.6, 0.55], [3.0, 0.22], [3.6, 0.34], [4.0, 0.05]], 8, IVORY)
	_turn(b, at, Vector3(0, 6.2, 1.2), [[0, 1.3], [2.0, 1.0], [3.8, 1.25], [4.4, 0.45], [5.0, 0.62], [5.7, 0.1]], 10, IVORY)  # 넵투누스
	_beam(b, at, Vector3(0.9, 9.6, 1.4), Vector3(2.3, 10.4, 2.2), 0.45, IVORY)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for n in 34:  # 바위
		var x := rng.randf_range(-15, 15)
		var z := rng.randf_range(0.5, 5.0)
		b.cone(at * Vector3(x, 0, z), rng.randf_range(1.2, 2.6), (6.2 - z) * rng.randf_range(0.5, 1.0), 6, STONE.darkened(rng.randf() * 0.2), 0.5)
	_glow(b, 1.0)
	for n in 3:
		var y := 4.4 - n * 1.5
		var w := 4.0 + n * 3.2
		var z := 2.6 + n * 1.5
		b.quad(at * Vector3(-w, y, z), at * Vector3(w, y, z), at * Vector3(w, y - 1.5, z + 1.1), at * Vector3(-w, y - 1.5, z + 1.1), Color("bfeaff"))
	_glow(b, 0.75)
	b.quad(at * Vector3(-18, 0.7, 12.4), at * Vector3(18, 0.7, 12.4), at * Vector3(20, 0.7, 3), at * Vector3(-20, 0.7, 3), Color("3fc4d8"))
	_lit(b, 1.0)
	_beam(b, at, Vector3(-18.6, 0.5, 12.8), Vector3(18.6, 0.5, 12.8), 1.0, IVORY)
	for s: float in [-1.0, 1.0]:
		_beam(b, at, Vector3(s * 18.4, 0.5, 12.8), Vector3(s * 20.8, 0.5, 2.5), 1.0, IVORY)


## 성 베드로 대성당: 갈빗대를 두른 큰 돔.
static func saint_peter(b: MeshBatch, at: Transform3D) -> void:
	_lit(b, 1.05)
	_box(b, at, Vector3(0, 0, 0), Vector3(96, 36, 50), SAND)
	_box(b, at, Vector3(0, 32, 1), Vector3(98, 3.0, 52), IVORY)
	_columns(b, at, Vector3(0, 0, 26.5), 88, 12, 1.7, 32, IVORY)
	_panes(b, at, Vector3(0, 3, 25.2), 90, 27, 12, 3, Vector2(2.4, 5.0), WARM, 0.7)
	for n in 13:
		_turn(b, at, Vector3(-44 + n * 7.33, 35, 25), [[0, 1.0], [4.0, 0.8], [5.0, 0.4], [6.2, 0.6], [7.0, 0.1]], 8, IVORY)
	_turn(b, at, Vector3(0, 35, -8), [[0, 23], [6, 23], [6.1, 21], [22, 21], [22.1, 23], [24.5, 23]], 32, SAND)
	_glow(b, 0.8)
	for k in 16:
		var a := TAU * k / 16.0
		b.box(at * Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * 21.1, 49, -8 + cos(a) * 21.1)), Vector3(3.0, 8.5, 0.4), WARM)
	_lit(b, 1.15)
	for k in 32:
		var a := TAU * (k + 0.5) / 32.0
		_turn(b, at, Vector3(sin(a) * 22.2, 41, -8 + cos(a) * 22.2), [[0, 0.8], [16, 0.7]], 6, IVORY)
	_lit(b, 1.2)
	var profile: Array = []
	for k in 13:
		var t := k / 12.0
		profile.append([30.0 * sin(t * PI / 2.0), lerpf(20.5, 3.6, 1.0 - cos(t * PI / 2.0))])
	_turn(b, at, Vector3(0, 59.5, -8), profile, 32, Color("93a8b8"), Color("c8d4da"))
	_turn(b, at, Vector3(0, 89, -8), [[0, 4.2], [1, 4.2], [1.1, 3.0], [8, 2.8], [8.1, 3.6], [9, 3.6], [14, 0.3]], 12, IVORY)
	_lit(b, 1.8)
	_beam(b, at, Vector3(0, 102, -8), Vector3(0, 110, -8), 0.7, GOLD)
	_beam(b, at, Vector3(-2.2, 107, -8), Vector3(2.2, 107, -8), 0.6, GOLD)


# ---- 파리 ----

## 개선문.
static func arc_de_triomphe(b: MeshBatch, at: Transform3D) -> void:
	_lit(b, 1.2)
	for x: float in [-1.0, 1.0]:
		_box(b, at, Vector3(x * 12.3, 0, 0), Vector3(11.4, 24, 15), SAND)
		_box(b, at, Vector3(x * 12.3, 0, 7.9), Vector3(6.4, 2.0, 1.4), IVORY)
		_turn(b, at, Vector3(x * 12.3, 2.0, 7.9), [[0, 2.3], [3.5, 1.9], [6.0, 2.1], [8.5, 1.2], [10.5, 0.2]], 9, IVORY)  # 돋을새김 조각
		_box(b, at, Vector3(x * 12.3, 16.4, 7.5), Vector3(7.2, 4.0, 0.7), IVORY)
	_arcade(b, at, Vector3(0, 0, 7.45), 13.4, 24.0, 1, 0.98, 14.0, SAND, Color("ffb050"), 0.28, 14.8)
	_box(b, at, Vector3(0, 22.4, 0), Vector3(36, 1.6, 17), IVORY)
	_box(b, at, Vector3(0, 24.0, 0), Vector3(35, 2.6, 16), SAND)
	_box(b, at, Vector3(0, 26.6, 0), Vector3(37, 1.2, 18), IVORY)
	_box(b, at, Vector3(0, 27.8, 0), Vector3(34.4, 5.4, 15.4), SAND)
	_box(b, at, Vector3(0, 33.2, 0), Vector3(36, 1.3, 17), IVORY)
	for n in 12:
		_box(b, at, Vector3(-15.4 + n * 2.8, 28.6, 7.8), Vector3(1.5, 3.4, 0.5), IVORY)
	for n in 17:
		_box(b, at, Vector3(-16.8 + n * 2.1, 24.5, 8.1), Vector3(0.9, 1.6, 0.5), IVORY.darkened(0.15))
	for k in 3:  # 아치에 건 삼색 깃발
		_glow(b, 0.62)
		b.quad(at * Vector3(-2.7 + k * 1.8, 7.5, 1.0), at * Vector3(-2.7 + k * 1.8, 17.5, 0), at * Vector3(-0.9 + k * 1.8, 17.5, 0), at * Vector3(-0.9 + k * 1.8, 7.5, 1.0), [Color("2a4ac8"), Color("f4f2ea"), Color("d8303a")][k])


## 루브르의 유리 피라미드와 궁전.
static func louvre(b: MeshBatch, at: Transform3D) -> void:
	_lit(b, 1.0)
	_box(b, at, Vector3(0, 0, -15), Vector3(56, 15, 8), SAND)
	_arcade(b, at, Vector3(0, 0, -10.5), 56, 6.6, 14, 0.58, 3.4, SAND, WARM, 0.9, 0.4)
	_panes(b, at, Vector3(0, 7.2, -10.9), 54, 6.6, 18, 1, Vector2(1.4, 3.6), WARM, 0.9)
	_box(b, at, Vector3(0, 14.4, -14.8), Vector3(57, 1.0, 9), IVORY)
	for x: float in [-22.0, 0.0, 22.0]:
		_box(b, at, Vector3(x, 0, -14), Vector3(12, 19, 9), IVORY)
		_panes(b, at, Vector3(x, 1.0, -9.4), 11, 17, 3, 3, Vector2(1.5, 3.4), WARM, 0.9)
		_taper(b, at, Vector3(x, 19, -14), Vector2(6.6, 5), 7.5, 0.62, SLATE)
	_taper(b, at, Vector3(0, 15.4, -15), Vector2(28.5, 4.6), 4.4, 0.9, SLATE)
	for pyramid: Array in [[0.0, 3.5, 14.0, 17.0], [-21.0, 6.5, 4.4, 5.4], [21.0, 6.5, 4.4, 5.4]]:
		var p := Vector3(pyramid[0], 0, pyramid[1])
		var r: float = pyramid[2]
		var h: float = pyramid[3]
		var n := 10 if r > 10.0 else 4
		var spin := at * Transform3D(Basis(Vector3.UP, PI / 4.0 if r > 10.0 else 0.0), p)
		for face: Transform3D in _faces(spin):
			var half := r * 0.72
			for j in n:
				for i in n - j:
					var t0 := j / float(n)
					var t1 := (j + 1) / float(n)
					var x0 := -half * (1.0 - t0) + 2.0 * half * i / n
					var q := func(x: float, t: float) -> Vector3: return face * Vector3(x, h * t, half * (1.0 - t))
					var a: Vector3 = q.call(x0, t0)
					var c: Vector3 = q.call(x0 + 2.0 * half / n, t0)
					var top: Vector3 = q.call(x0 + half / n, t1)
					_glow(b, 0.55 + 0.45 * (1.0 - t0))
					b.tri(a.lerp(top, 0.05).lerp(c, 0.04), top.lerp((a + c) / 2.0, 0.08), c.lerp(top, 0.05).lerp(a, 0.04), Color("ffd9a0") if (i + j) % 3 else Color("fff0cc"))
					if i < n - j - 1:
						b.tri(top.lerp(c, 0.06), q.call(x0 + 3.0 * half / n, t1).lerp(c, 0.06), c.lerp(top, 0.08), Color("e8b878"))
			_lit(b, 0.5)
			_beam(b, face, Vector3(-half, 0, half), Vector3(0, h, 0), 0.28, STEEL)
	_glow(b, 0.5)
	b.quad(at * Vector3(-16, 0.06, 14.5), at * Vector3(16, 0.06, 14.5), at * Vector3(16, 0.06, 11.5), at * Vector3(-16, 0.06, 11.5), Color("3a8ab0"))


## 노트르담: 두 종탑과 장미창.
static func notre_dame(b: MeshBatch, at: Transform3D) -> void:
	_lit(b, 1.1)
	_box(b, at, Vector3(0, 0, -6), Vector3(31, 24, 22), SAND)
	_arcade(b, at, Vector3(0, 0, 5.4), 31, 11.0, 3, 0.55, 4.6, SAND, WARM, 0.9, 0.35, true)
	_box(b, at, Vector3(0, 11.0, 0), Vector3(32, 2.0, 11.8), IVORY)
	_arcade(b, at, Vector3(0, 11.2, 5.95), 31, 2.0, 21, 0.6, 0.9, IVORY, Color("6a3a18"), 0.5, 0.3)
	_arcade(b, at, Vector3(-10.6, 13, 5.5), 9, 10.5, 2, 0.5, 5.0, SAND, WARM, 0.6, 0.42, true)
	_arcade(b, at, Vector3(10.6, 13, 5.5), 9, 10.5, 2, 0.5, 5.0, SAND, WARM, 0.6, 0.42, true)
	_lit(b, 1.2)
	for k in 24:  # 장미창
		var a := TAU * k / 24.0
		var c := TAU * (k + 1) / 24.0
		for ring: Array in [[0.0, 1.0], [1.3, 2.6], [2.9, 4.2]]:
			_glow(b, 1.1)
			b.quad(at * Vector3(cos(a) * ring[0], 18.2 + sin(a) * ring[0], 5.3), at * Vector3(cos(a) * ring[1], 18.2 + sin(a) * ring[1], 5.3), at * Vector3(cos(c) * ring[1], 18.2 + sin(c) * ring[1], 5.3), at * Vector3(cos(c) * ring[0], 18.2 + sin(c) * ring[0], 5.3),
				[Color("5a6aff"), Color("ff6a8a"), Color("7ac8ff"), Color("c86aff")][k % 4])
	_lit(b, 1.15)
	_arcade(b, at, Vector3(0, 23.5, 5.6), 31, 6.0, 15, 0.56, 3.0, IVORY, Color("7a4418"), 0.5, 0.6, true)
	_box(b, at, Vector3(0, 29.3, 0), Vector3(32, 0.9, 11.8), IVORY)
	for x: float in [-10.4, 10.4]:
		_box(b, at, Vector3(x, 24, 0), Vector3(9.6, 21, 10), SAND)
		for face: Transform3D in _faces(at.translated_local(Vector3(x, 0, 0))):
			_arcade(b, face, Vector3(0, 30.4, 5.25), 9.0, 13.5, 2, 0.5, 7.4, SAND, Color("a86a30"), 0.5, 0.2, true)
			for s: float in [-1.0, 1.0]:
				_taper(b, face, Vector3(s * 4.6, 45, 4.6), Vector2(0.6, 0.6), 2.6, 0.0, IVORY)
		_box(b, at, Vector3(x, 44.2, 0), Vector3(10.8, 1.2, 11.2), IVORY)
	_taper(b, at, Vector3(0, 24, -14), Vector2(7, 10), 9, 0.1, SLATE)
	_turn(b, at, Vector3(0, 32, -14), [[0, 1.5], [6, 1.0], [26, 0.1]], 8, SLATE)


## 에펠탑: 금빛 철골이 위로 모이는 탑.
static func eiffel(b: MeshBatch, at: Transform3D) -> void:
	var h := 172.0
	var width := func(y: float) -> float: return 31.0 * exp(-y / 46.0) + 1.5 * (1.0 - y / h) + 0.6
	var leg := func(y: float) -> float: return maxf(8.6 * exp(-y / 52.0), 0.9)
	var gold := Color("ffb84a")
	_glow(b, 0.95)
	var y := 0.0
	while y < h - 8.0:
		var step := lerpf(7.0, 4.2, y / h)
		var next := minf(y + step, h - 8.0)
		var w0: float = width.call(y)
		var w1: float = width.call(next)
		var l0: float = leg.call(y)
		var l1: float = leg.call(next)
		var joined := w0 - l0 * 2.0 < 0.6  # 네 다리가 하나로 모인 윗부분
		for face: Transform3D in _faces(at):
			_glow(b, lerpf(1.05, 0.75, y / h))
			for s: float in [-1.0, 1.0]:
				var thick := lerpf(1.0, 0.45, y / h)
				var outer0 := Vector3(s * w0, y, w0)
				var outer1 := Vector3(s * w1, next, w1)
				var inner0 := Vector3(0.0 if joined else s * (w0 - l0 * 2.0), y, w0)
				var inner1 := Vector3(0.0 if joined else s * maxf(w1 - l1 * 2.0, 0.0), next, w1)
				_beam(b, face, outer0, outer1, thick, gold)
				if not joined:
					_beam(b, face, inner0, inner1, thick * 0.8, gold)
				_beam(b, face, outer0, inner1, thick * 0.42, gold.darkened(0.1))
				_beam(b, face, inner0, outer1, thick * 0.42, gold.darkened(0.1))
				_beam(b, face, outer1, inner1, thick * 0.5, gold)
				_glow(b, 0.16)  # 뒤쪽 철골이 겹쳐 보이는 빛
				b.quad(face * outer0, face * outer1, face * inner1, face * inner0, gold)
				_glow(b, lerpf(1.05, 0.75, y / h))
		y = next
	for deck: Array in [[33.0, 2.6], [66.0, 2.2], [142.0, 1.6]]:
		var w: float = width.call(deck[0]) + deck[1]
		_glow(b, 1.0)
		_box(b, at, Vector3(0, deck[0] - 1.4, 0), Vector3(w * 2.0, 2.8, w * 2.0), Color("ffc866"))
		_glow(b, 2.4)
		_box(b, at, Vector3(0, deck[0] + 1.3, 0), Vector3(w * 2.05, 0.5, w * 2.05), Color("fff0c0"))
	_glow(b, 0.95)
	for face: Transform3D in _faces(at):  # 다리 사이의 큰 아치
		var r: float = width.call(16.0) - leg.call(8.0) * 1.1
		for k in 14:
			var a := PI * k / 14.0
			var c := PI * (k + 1) / 14.0
			for g: float in [0.0, 2.2]:
				_beam(b, face, Vector3(cos(a) * (r + g), 8.0 + sin(a) * (r + g) * 0.95, width.call(20.0)), Vector3(cos(c) * (r + g), 8.0 + sin(c) * (r + g) * 0.95, width.call(20.0)), 0.7, gold)
	_beam(b, at, Vector3(0, h - 8, 0), Vector3(0, h + 9, 0), 1.0, gold)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	_glow(b, 7.0)
	for n in 150:  # 반짝이는 등
		var ty := h * pow(rng.randf(), 1.25) * 0.92
		var w: float = width.call(ty)
		var side := rng.randi() % 4
		var x := rng.randf_range(maxf(w - leg.call(ty) * 2.0, 0.0), w) * (1.0 if rng.randf() < 0.5 else -1.0)
		b.box(_faces(at)[side] * Transform3D(Basis.IDENTITY, Vector3(x, ty, w + 0.5)), Vector3.ONE * 0.55, Color("fff6e0"))


# ---- 런던 ----

## 타워 브리지를 옆에서 본 모습. 두 탑 사이로 다리 판이 들려 있다.
static func tower_bridge(b: MeshBatch, at: Transform3D) -> void:
	var blue := Color("5fb4e0")
	for x: float in [-13.0, 13.0]:
		_lit(b, 1.1)
		_box(b, at, Vector3(x, 0, 0), Vector3(13, 5, 13), STONE)
		_box(b, at, Vector3(x, 5, 0), Vector3(9.6, 26, 9.6), SAND)
		for face: Transform3D in _faces(at.translated_local(Vector3(x, 0, 0))):
			_panes(b, face, Vector3(0, 15, 4.9), 6.4, 14, 3, 3, Vector2(1.1, 2.6), WARM, 1.0)
			_arcade(b, face, Vector3(0, 5.2, 4.95), 8.6, 8.6, 1, 0.56, 4.4, IVORY, Color("ffb050"), 0.6, 0.12, true)
			for s: float in [-1.0, 1.0]:
				_turn(b, face, Vector3(s * 4.8, 5, 4.8), [[0, 1.2], [28, 1.1], [28.1, 1.5], [29, 1.5], [36, 0.05]], 8, IVORY)
		for y: float in [13.8, 22.0, 30.4]:
			_box(b, at, Vector3(x, y, 0), Vector3(10.6, 0.7, 10.6), IVORY)
		_taper(b, at, Vector3(x, 31, 0), Vector2(4.8, 4.8), 11, 0.12, SLATE)
		_lit(b, 1.7)
		_beam(b, at, Vector3(x, 42, 0), Vector3(x, 46.5, 0), 0.3, GOLD)
	for z: float in [-3.0, 3.0]:  # 위쪽 통로
		_lit(b, 1.25)
		_box(b, at, Vector3(0, 26.0, z), Vector3(17, 0.8, 1.8), blue)
		_box(b, at, Vector3(0, 29.2, z), Vector3(17, 0.5, 1.8), blue)
		for n in 8:
			_beam(b, at, Vector3(-8.2 + n * 2.1, 26.6, z), Vector3(-6.1 + n * 2.1, 29.2, z), 0.3, IVORY)
			_beam(b, at, Vector3(-6.1 + n * 2.1, 26.6, z), Vector3(-8.2 + n * 2.1, 29.2, z), 0.3, IVORY)
		_glow(b, 2.4)
		_box(b, at, Vector3(0, 25.7, z), Vector3(17, 0.3, 2.0), Color("9fd8ff"))
	for s: float in [-1.0, 1.0]:
		_lit(b, 1.1)
		_beam(b, at, Vector3(s * 8.0, 7.2, 0), Vector3(s * 1.4, 11.0, 0), 1.2, blue)  # 들린 다리
		for z: float in [-3.6, 3.6]:
			var last := Vector3(s * 17.8, 25.0, z)
			for k in range(1, 9):  # 바깥으로 드리운 쇠사슬
				var t := k / 8.0
				var p := Vector3(s * lerpf(17.8, 29.0, t), 25.0 - 15.6 * (1.0 - pow(1.0 - t, 2.0)), z)
				_lit(b, 1.2)
				_beam(b, at, last, p, 0.9, blue)
				_beam(b, at, p, Vector3(p.x, 7.4, z), 0.24, IVORY)
				last = p
		_lit(b, 1.0)
		_box(b, at, Vector3(s * 24, 5.8, 0), Vector3(12, 1.6, 8.6), blue)
		_box(b, at, Vector3(s * 28.4, 0, 0), Vector3(3.2, 11, 9.6), SAND)
	_glow(b, 0.5)
	b.quad(at * Vector3(-29, 0.05, 15), at * Vector3(29, 0.05, 15), at * Vector3(29, 0.05, -8), at * Vector3(-29, 0.05, -8), Color("0e2c4a"))


## 런던 아이: 유리 캡슐을 단 큰 바퀴.
static func london_eye(b: MeshBatch, at: Transform3D) -> void:
	_wheel(b, at, 25.5, 30.0, 32, Color("7a5aff"), Color("4aa8ff"), true)
	_lit(b, 1.0)
	for s: float in [-1.0, 1.0]:
		_beam(b, at, Vector3(s * 13.0, 0, -11), Vector3(0, 30, -1.5), 1.1, IVORY)
	_box(b, at, Vector3(0, 0, 2), Vector3(26, 2.2, 7), STEEL)
	_panes(b, at, Vector3(0, 0.4, 5.55), 25, 1.4, 12, 1, Vector2(1.6, 1.0), WARM, 1.2)


## 살이 달린 큰 바퀴. 관람차와 런던 아이가 함께 쓴다.
static func _wheel(b: MeshBatch, at: Transform3D, r: float, y: float, cars: int, rim: Color, spoke: Color, pods: bool) -> void:
	var hub := Vector3(0, y, 0)
	for k in 64:
		var a := TAU * k / 64.0
		var c := TAU * (k + 1) / 64.0
		for ring: Array in [[r, 0.9], [r - 2.2, -0.9]]:
			_glow(b, 1.7)
			_beam(b, at, hub + Vector3(cos(a) * ring[0], sin(a) * ring[0], ring[1]), hub + Vector3(cos(c) * ring[0], sin(c) * ring[0], ring[1]), 0.42, rim)
		_glow(b, 0.7)
		_beam(b, at, hub + Vector3(cos(a) * r, sin(a) * r, 0.9), hub + Vector3(cos(c) * (r - 2.2), sin(c) * (r - 2.2), -0.9), 0.18, rim)
	for k in cars:
		var a := TAU * k / cars
		var d := Vector3(cos(a), sin(a), 0)
		_glow(b, 0.6)
		_beam(b, at, hub, hub + d * (r - 1.0), 0.13, spoke)
		var p := hub + d * (r + 1.7)
		if pods:
			_glow(b, 1.1)
			var profile: Array = []
			for j in 7:
				profile.append(Vector2(-cos(PI * j / 6.0) * 2.1, maxf(sin(PI * j / 6.0) * 1.15, 0.02)))
			b.lathe(at * Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), p), profile, 10, Color("cfe4ff"))
		else:
			_glow(b, 0.9)
			_box(b, at, hub + d * r + Vector3(0, -2.9, 0), Vector3(1.9, 1.7, 1.9), [Color("ff5a4a"), Color("ffd23e"), Color("4ac8ff"), Color("7ae05a")][k % 4])
			_box(b, at, hub + d * r + Vector3(0, -0.9, 0), Vector3(2.2, 0.35, 2.2), Color("fff3d0"))
	_lit(b, 1.0)
	b.lathe(at * Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), hub), [Vector2(-2.6, 0.1), Vector2(-2.6, 1.5), Vector2(2.6, 1.5), Vector2(2.6, 0.1)], 16, IVORY)


## 트래펄가 광장: 높은 기둥 위의 제독과 사자, 미술관의 기둥 현관.
static func trafalgar(b: MeshBatch, at: Transform3D) -> void:
	_lit(b, 1.0)
	_box(b, at, Vector3(0, 0, -16), Vector3(54, 11, 9), SAND)
	_panes(b, at, Vector3(0, 2.0, -11.4), 50, 7, 16, 1, Vector2(1.3, 4.0), WARM, 0.8)
	_box(b, at, Vector3(0, 11, -16), Vector3(55, 1.2, 10), IVORY)
	_columns(b, at, Vector3(0, 1.4, -8.6), 20, 8, 0.8, 10.0, IVORY)
	_box(b, at, Vector3(0, 11.4, -10.5), Vector3(22.6, 1.6, 5), IVORY)
	_gable(b, at.translated_local(Vector3(0, 13, -10.5)) * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO), Vector3.ZERO, Vector2(2.8, 11.6), 3.8, SLATE, IVORY)
	_dome(b, at, Vector3(0, 15.4, -17), 4.6, 5.0, Color("8fb8b0"), 1.0, 18)
	_lit(b, 1.2)
	_box(b, at, Vector3(0, 0, 3), Vector3(11, 1.2, 11), STONE)
	_box(b, at, Vector3(0, 1.2, 3), Vector3(6, 7, 6), IVORY)
	_turn(b, at, Vector3(0, 8.2, 3), [[0, 2.3], [1.0, 1.9], [30, 1.55], [31, 2.3], [32.4, 2.5]], 16, IVORY)
	_box(b, at, Vector3(0, 40.6, 3), Vector3(4.4, 0.9, 4.4), IVORY)
	_turn(b, at, Vector3(0, 41.5, 3), [[0, 1.0], [2.4, 0.8], [4.4, 1.05], [5.0, 0.4], [5.8, 0.6], [6.4, 0.35]], 10, STONE)
	_box(b, at, Vector3(0, 47.6, 3), Vector3(2.0, 0.6, 0.7), DARK)
	for x: float in [-1.0, 1.0]:  # 사자
		for z: float in [8.6]:
			var p := Vector3(x * 7.6, 0, z)
			_lit(b, 1.0)
			_box(b, at, p, Vector3(3.2, 2.2, 6.0), STONE)
			_lit(b, 1.3)
			var bronze := Color("a88a58")
			_box(b, at, p + Vector3(0, 2.2, -0.4), Vector3(1.9, 1.7, 4.2), bronze)
			_box(b, at, p + Vector3(0, 3.0, 1.6), Vector3(1.8, 2.3, 1.7), bronze)
			_box(b, at, p + Vector3(0, 3.7, 2.5), Vector3(1.1, 1.1, 0.9), bronze)
			for s: float in [-0.6, 0.6]:
				_box(b, at, p + Vector3(s, 2.2, 2.4), Vector3(0.5, 0.6, 1.4), bronze)
		_glow(b, 0.8)
		_turn(b, at, Vector3(x * 18.0, 0, 3), [[0, 6.2], [0.9, 6.2], [0.91, 0.1]], 24, Color("2f9ac0"))
		_glow(b, 1.5)
		_turn(b, at, Vector3(x * 18.0, 0.9, 3), [[0, 0.9], [4.0, 0.25], [5.2, 0.9], [5.3, 0.05]], 10, Color("bfeaff"))


## 빅벤과 의사당.
static func big_ben(b: MeshBatch, at: Transform3D) -> void:
	_lit(b, 1.05)
	_box(b, at, Vector3(-44, 0, -4), Vector3(74, 27, 18), SAND)
	_arcade(b, at, Vector3(-44, 2, 5.3), 74, 24, 22, 0.56, 17.0, SAND, WARM, 0.62, 0.25, true)
	for n in 12:
		_taper(b, at, Vector3(-8.0 - n * 6.6, 27, 4.6), Vector2(0.9, 0.9), 8, 0.0, IVORY)
	_taper(b, at, Vector3(-44, 27, -4), Vector2(37, 9), 7, 0.7, SLATE)
	var body := Vector2(6.6, 6.6)
	_box(b, at, Vector3.ZERO, Vector3(body.x * 2, 62, body.y * 2), SAND)
	for face: Transform3D in _faces(at):
		for n in 5:
			_lit(b, 1.25)
			_box(b, face, Vector3(-6.0 + n * 3.0, 0, body.y + 0.2), Vector3(0.9, 60, 0.7), IVORY)
		_panes(b, face, Vector3(0, 6, body.y + 0.1), 12, 52, 4, 9, Vector2(0.9, 3.4), WARM, 0.55)
		_lit(b, 1.3)
		_box(b, face, Vector3(0, 60, 0.9), Vector3(15.6, 16, 14.2), SAND)
		_clock(b, face, Vector3(0, 68.2, 8.1), 6.0)
		_lit(b, 1.3)
		for s: float in [-1.0, 1.0]:
			_taper(b, face, Vector3(s * 7.2, 76, 7.2), Vector2(0.9, 0.9), 7, 0.0, GOLD)
	_lit(b, 1.3)
	_box(b, at, Vector3(0, 76, 0), Vector3(16.6, 1.4, 16.6), IVORY)
	_taper(b, at, Vector3(0, 77.4, 0), Vector2(7.6, 7.6), 10, 0.62, SLATE)
	_glow(b, 1.6)
	_box(b, at, Vector3(0, 87.4, 0), Vector3(8.4, 4.6, 8.4), Color("ffd98a"))
	_lit(b, 1.4)
	_box(b, at, Vector3(0, 92, 0), Vector3(10.4, 1.0, 10.4), GOLD)
	_taper(b, at, Vector3(0, 93, 0), Vector2(4.9, 4.9), 17, 0.03, SLATE)
	_lit(b, 1.9)
	_beam(b, at, Vector3(0, 109, 0), Vector3(0, 115, 0), 0.5, GOLD)


## 유리 조각을 세운 듯 뾰족한 런던의 마천루.
static func shard(b: MeshBatch, at: Transform3D) -> void:
	_glass(b)
	_taper(b, at, Vector3.ZERO, Vector2(23, 21), 150, 0.16, Color("56688a"))
	_glow(b, 0.9)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_beam(b, at, Vector3(x * 23.1, 0, z * 21.1), Vector3(x * 3.4, 158 + x * 5.0 + z * 3.0, z * 3.1), 0.5, Color("bfe0ff"))
	_glow(b, 0.7)
	_taper(b, at, Vector3(0, 150, 0), Vector2(3.7, 3.4), 12, 0.5, Color("dfeeff"))


# ---- 뉴욕 ----

## 자유의 여신상: 별 모양 받침 위에 횃불을 들고 섰다.
static func liberty(b: MeshBatch, at: Transform3D) -> void:
	_lit(b, 1.0)
	_turn(b, at, Vector3.ZERO, [[0, 15], [4.5, 13.6], [4.6, 0.1]], 11, STONE, STONE.darkened(0.2))
	_taper(b, at, Vector3(0, 4.5, 0), Vector2(7.4, 7.4), 6, 0.86, SAND)
	_taper(b, at, Vector3(0, 10.5, 0), Vector2(5.6, 5.6), 9.5, 0.84, SAND)
	for face: Transform3D in _faces(at):
		_columns(b, face, Vector3(0, 11.2, 5.5), 6.4, 4, 0.42, 6.4, IVORY)
	_box(b, at, Vector3(0, 19.6, 0), Vector3(11.4, 1.5, 11.4), IVORY)
	_lit(b, 1.35)
	var profile := [[0, 4.3], [1.5, 4.0], [7, 3.3], [13, 2.9], [16.5, 3.1], [18.8, 2.9], [20.3, 1.7], [21.0, 1.05]]
	_turn(b, at, Vector3(0, 21.1, 0), profile, 22, COPPER, COPPER.darkened(0.22))  # 주름진 옷
	for k in 5:  # 어깨에서 흘러내린 자락
		_beam(b, at, Vector3(-2.6 + k * 0.5, 39.6 - k * 0.5, 2.3), Vector3(2.4 + k * 0.35, 30.0 - k * 2.2, 3.2), 0.55, COPPER.lightened(0.1))
	_turn(b, at, Vector3(0, 42.0, 0.2), [[0, 1.0], [0.8, 1.35], [2.0, 1.5], [3.2, 1.35], [4.0, 0.7], [4.2, 0.05]], 14, COPPER)
	_turn(b, at, Vector3(0, 44.6, 0.1), [[0, 1.65], [0.6, 1.85], [0.61, 1.0]], 14, COPPER)
	_box(b, at, Vector3(0, 43.2, 1.6), Vector3(0.35, 1.0, 0.5), COPPER)
	for k in 7:  # 왕관의 일곱 가시
		var a := PI * (k + 0.5) / 7.0
		_beam(b, at, Vector3(cos(a) * 1.6, 45.0 + sin(a) * 0.4, 0), Vector3(cos(a) * 4.0, 45.4 + sin(a) * 3.0, -0.3), 0.3, COPPER)
	_beam(b, at, Vector3(-2.4, 40.2, 0), Vector3(-4.2, 45.6, 0.4), 1.5, COPPER)  # 든 팔
	_beam(b, at, Vector3(-4.2, 45.4, 0.4), Vector3(-4.0, 51.6, 0.6), 1.1, COPPER)
	_turn(b, at, Vector3(-4.0, 51.2, 0.6), [[0, 0.4], [1.6, 0.6], [1.7, 1.5], [2.3, 1.5]], 12, GOLD)
	_glow(b, 4.0)
	_turn(b, at, Vector3(-4.0, 53.4, 0.6), [[0, 0.9], [1.0, 1.2], [2.4, 0.7], [3.8, 0.05]], 10, Color("ffc050"))
	_lit(b, 1.35)
	_beam(b, at, Vector3(2.5, 39.6, 0.4), Vector3(3.6, 35.0, 1.9), 1.4, COPPER)
	b.box(at * Transform3D(Basis(Vector3.BACK, 0.25), Vector3(3.9, 36.6, 2.7)), Vector3(2.0, 3.6, 0.6), COPPER.lightened(0.1))


## 브루클린 다리의 돌탑: 뾰족 아치 두 개와 부챗살 케이블.
static func brooklyn_bridge(b: MeshBatch, at: Transform3D) -> void:
	_lit(b, 1.1)
	_box(b, at, Vector3(0, 0, 0), Vector3(27, 9, 10), STONE)
	_arcade(b, at, Vector3(0, 9, 4.0), 25, 31, 2, 0.52, 17.0, STONE, Color("2a2a3a"), 0.25, 7.6, true)
	for x: float in [-12.9, 0.0, 12.9]:
		_box(b, at, Vector3(x, 9, 0), Vector3(3.2, 31, 9.2), STONE)
	_box(b, at, Vector3(0, 38.4, 0), Vector3(29, 2.2, 10.4), SAND)
	_box(b, at, Vector3(0, 40.6, 0), Vector3(27, 3.4, 9), STONE)
	_box(b, at, Vector3(0, 44.0, 0), Vector3(29.4, 1.3, 10.6), SAND)
	_box(b, at, Vector3(0, 11.0, 0), Vector3(58, 1.8, 8), Color("8a7a68"))
	for s: float in [-1.0, 1.0]:
		for z: float in [-3.6, 3.6]:
			var last := Vector3(s * 13.5, 42, z)
			for k in range(1, 9):
				var t := k / 8.0
				var p := Vector3(s * lerpf(13.5, 29.0, t), lerpf(42.0, 17.0, 1.0 - pow(1.0 - t, 1.7)), z)
				_lit(b, 1.0)
				_beam(b, at, last, p, 0.42, IVORY)
				_beam(b, at, p, Vector3(p.x, 12.6, z), 0.12, IVORY)
				_beam(b, at, Vector3(s * 13.5, 40, z), Vector3(p.x, 12.6, z), 0.12, IVORY)
				_glow(b, 5.0)
				b.box(at.translated_local(p), Vector3.ONE * 0.5, Color("fff0cc"))
				last = p
	_glow(b, 0.5)
	b.quad(at * Vector3(-29, 0.05, 14), at * Vector3(29, 0.05, 14), at * Vector3(29, 0.05, -12), at * Vector3(-29, 0.05, -12), Color("0e243e"))


## 플랫아이언: 뱃머리처럼 모가 난 세모 건물.
static func flatiron(b: MeshBatch, at: Transform3D) -> void:
	var nose := Vector3(0, 0, 13)
	var wide := 15.0
	var back := -15.0
	var y := 0.0
	for part: Array in [[9.0, SAND, 1.2], [1.0, IVORY, 1.3], [36.0, Color("d0b894"), 1.0], [1.0, IVORY, 1.2], [8.0, SAND, 1.05], [1.8, IVORY, 1.3]]:
		var grow := 1.06 if part[0] < 2.0 else 1.0
		var h: float = part[0]
		var p := [Vector3(-1.5 * grow, y, nose.z * grow), Vector3(1.5 * grow, y, nose.z * grow), Vector3(wide * grow, y, back), Vector3(-wide * grow, y, back)]
		for k in 4:
			_lit(b, part[2])
			var a: Vector3 = p[k]
			var c: Vector3 = p[(k + 1) % 4]
			b.quad(at * a, at * (a + Vector3.UP * h), at * (c + Vector3.UP * h), at * c, part[1])
			if h > 2.0:
				var way := (c - a).normalized()
				var out := way.cross(Vector3.UP)
				if out.dot((a + c) / 2.0 - Vector3(0, y, -5)) < 0.0:
					out = -out
				var long := a.distance_to(c)
				_panes(b, at * Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), (a + c) / 2.0 + out * 0.12), Vector3.ZERO, long - 0.6, h, maxi(int(long / 2.3), 1), maxi(int(h / 3.4), 1), Vector2(1.1, 2.0), WARM, 0.8)
		b.quad(at * (p[0] + Vector3.UP * h), at * (p[3] + Vector3.UP * h), at * (p[2] + Vector3.UP * h), at * (p[1] + Vector3.UP * h), part[1])
		y += h


## 엠파이어 스테이트: 계단처럼 물러나며 솟은 몸통과 빛나는 꼭대기.
static func empire_state(b: MeshBatch, at: Transform3D) -> void:
	for part: Array in [[62.0, 36.0, 0.0, 22.0], [46.0, 30.0, 22.0, 20.0], [36.0, 26.0, 42.0, 82.0], [30.0, 22.0, 124.0, 14.0], [22.0, 17.0, 138.0, 9.0]]:
		_shaft(b, at, Vector3(0, part[2], 0), Vector3(part[0], part[3], part[1]), STONE)
		_lit(b, 1.0)
		_box(b, at, Vector3(0, part[2] + part[3], 0), Vector3(part[0] + 0.8, 0.9, part[1] + 0.8), IVORY)
	_glow(b, 1.5)
	_box(b, at, Vector3(0, 130, 0), Vector3(31.4, 1.2, 23.4), Color("ff4a5a"))
	_box(b, at, Vector3(0, 139.5, 0), Vector3(23, 5.5, 18), Color("f4f2ff"))
	_box(b, at, Vector3(0, 147.5, 0), Vector3(12, 5, 10), Color("5a7aff"))
	_turn(b, at, Vector3(0, 152, 0), [[0, 4.6], [12, 4.2], [12.1, 5.0], [13.4, 4.8], [17, 2.0], [19, 1.0]], 14, Color("f4f2ff"))
	_lit(b, 1.3)
	_turn(b, at, Vector3(0, 170, 0), [[0, 1.0], [14, 0.7], [30, 0.12]], 8, STEEL)
	_star(b, at, Vector3(0, 200, 0), 1.2, Color("ff3a30"), 4.0)


## 크라이슬러: 햇살무늬 아치를 겹친 은빛 꼭대기.
static func sunburst_tower(b: MeshBatch, at: Transform3D) -> void:
	_shaft(b, at, Vector3.ZERO, Vector3(38, 40, 38), IVORY)
	_shaft(b, at, Vector3(0, 40, 0), Vector3(25, 74, 25), IVORY)
	for j in 7:
		var k := 1.0 - j / 7.6
		var y := 114.0 + j * 5.6
		_lit(b, 1.25)
		_taper(b, at, Vector3(0, y, 0), Vector2(12.4 * k, 12.4 * k), 6.0, 0.88, Color("c8d4e2"))
		for face: Transform3D in _faces(at):
			_glow(b, 2.2)
			for n in 7:  # 부챗살로 놓인 세모 창
				var a := PI * (n + 0.5) / 7.0
				var d := Vector3(cos(a), sin(a) * 0.9, 0)
				var side := Vector3(-d.y, d.x, 0) * 0.75 * k
				var mid := Vector3(0, y - 1.0, 12.5 * k)
				b.tri(face * (mid + d * 9.6 * k - side), face * (mid + d * 9.6 * k + side), face * (mid + d * 6.4 * k), Color("fff4d8"))
	_lit(b, 1.4)
	_turn(b, at, Vector3(0, 152, 0), [[0, 1.9], [34, 0.08]], 8, Color("dfe8f2"))


## 세모로 깎아 올린 가장 높은 유리탑.
static func prism_tower(b: MeshBatch, at: Transform3D) -> void:
	var h := 185.0
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for k in 4:
		low.append(at * (Vector3(cos(PI / 4 + k * PI / 2), 0, sin(PI / 4 + k * PI / 2)) * 26.0))
		high.append(at * (Vector3(cos(k * PI / 2 + PI / 2), 0, sin(k * PI / 2 + PI / 2)) * 18.0 + Vector3.UP * h))
	_glass(b)
	for k in 4:
		b.tri(low[k], high[k], low[(k + 1) % 4], Color("60789a"))
		b.tri(high[k], high[(k + 1) % 4], low[(k + 1) % 4], Color("4a5f80"))
	_glow(b, 1.1)
	for k in 4:
		for pair: Array in [[low[k], high[k]], [low[(k + 1) % 4], high[k]]]:
			_beam(b, Transform3D.IDENTITY, pair[0], pair[1], 0.5, Color("a8d0ff"))
	_glow(b, 1.8)
	_turn(b, at, Vector3(0, h, 0), [[0, 11], [2.2, 11], [2.3, 1.4], [20, 1.0], [46, 0.15]], 16, Color("cfe4ff"))


# ---- 로스앤젤레스 ----

## 그리피스 천문대: 구리 지붕 셋을 인 흰 건물.
static func observatory(b: MeshBatch, at: Transform3D) -> void:
	_lit(b, 1.3)
	_box(b, at, Vector3(0, 0, 1), Vector3(54, 2.2, 26), STONE)
	_box(b, at, Vector3(0, 2.2, -2), Vector3(44, 9, 11), IVORY)
	_panes(b, at, Vector3(0, 3.6, 3.6), 42, 6, 13, 1, Vector2(1.3, 4.6), WARM, 0.9)
	_box(b, at, Vector3(0, 10.9, -2), Vector3(45, 0.8, 12), IVORY)
	_box(b, at, Vector3(0, 2.2, 1), Vector3(13, 11.5, 15), IVORY)
	_arcade(b, at, Vector3(0, 2.2, 8.7), 11, 9.4, 3, 0.62, 5.2, IVORY, WARM, 1.1, 0.16)
	_turn(b, at, Vector3(0, 13.7, 0), [[0, 8.2], [4.2, 8.2], [4.3, 8.8], [5.2, 8.8]], 24, IVORY)
	_lit(b, 1.25)
	_dome(b, at, Vector3(0, 18.9, 0), 8.3, 8.6, Color("5a8a7c"), 1.0, 24, Color("4f7d70"))
	for x: float in [-21.0, 21.0]:
		_lit(b, 1.3)
		_turn(b, at, Vector3(x, 2.2, -1), [[0, 6.4], [10, 6.4], [10.1, 7.0], [11, 7.0]], 20, IVORY)
		_glow(b, 0.9)
		for k in 7:
			var a := -PI / 2.0 + PI * k / 6.0
			b.box(at * Transform3D(Basis(Vector3.UP, a), Vector3(x + sin(a) * 6.45, 7.4, -1 + cos(a) * 6.45)), Vector3(1.1, 5.4, 0.2), WARM)
		_lit(b, 1.25)
		_dome(b, at, Vector3(x, 13.2, -1), 5.8, 6.0, Color("5a8a7c"), 1.0, 20, Color("4f7d70"))
	_lit(b, 1.2)
	_turn(b, at, Vector3(0, 2.2, 12), [[0, 1.6], [1.4, 1.5], [1.5, 0.9], [9.5, 0.5], [10.4, 0.9], [11.4, 0.1]], 6, IVORY)  # 천문학자 기념비


## 바닷가 부두의 관람차와 놀이 열차.
static func pier(b: MeshBatch, at: Transform3D) -> void:
	var hub := at.translated_local(Vector3(-9, 0, 0))
	_wheel(b, hub, 19.0, 23.5, 20, Color("ff5a3a"), Color("ffd23e"), false)
	_lit(b, 1.0)
	for s: float in [-1.0, 1.0]:
		for z: float in [-2.6, 2.6]:
			_beam(b, hub, Vector3(s * 9.0, 1, z * 1.5), Vector3(0, 23.5, z), 0.9, IVORY)
	_box(b, at, Vector3(0, 0, 0), Vector3(56, 1.2, 18), Color("8a5a38"))
	_glow(b, 1.8)
	_box(b, at, Vector3(0, 1.2, 9.05), Vector3(56, 0.25, 0.2), Color("ffd98a"))
	var track := func(t: float) -> Vector3: return Vector3(lerpf(9.0, 28.0, t), 6.5 + 8.0 * absf(cos(t * 8.0)) * (1.0 - 0.4 * t), -3.0)
	var last: Vector3 = track.call(0.0)
	for k in range(1, 31):
		var p: Vector3 = track.call(k / 30.0)
		for z: float in [-1.0, 1.0]:
			_glow(b, 1.6)
			_beam(b, at, last + Vector3(0, 0, z), p + Vector3(0, 0, z), 0.3, Color("ffe14a"))
			if k % 2:
				_lit(b, 1.0)
				_beam(b, at, p + Vector3(0, 0, z), Vector3(p.x, 1.2, -3.0 + z), 0.26, IVORY)
		last = p
	for n in 5:  # 노점
		var x := 11.0 + n * 4.0
		_glow(b, 0.75)
		_box(b, at, Vector3(x, 1.2, 5.4), Vector3(3.0, 2.6, 2.6), Color("ffb060"))
		_lit(b, 1.3)
		_taper(b, at, Vector3(x, 3.8, 5.4), Vector2(2.0, 1.9), 1.7, 0.0, [Color("e8402c"), Color("2a7ad0"), Color("ffd23e")][n % 3])
	_lit(b, 1.1)
	for x: float in [14.0, 26.0]:
		_beam(b, at, Vector3(x, 0, 9.6), Vector3(x, 12, 9.6), 0.5, STEEL)
	_glow(b, 0.5)
	_box(b, at, Vector3(20, 9.0, 9.6), Vector3(14, 4.0, 0.5), Color("1f5ab8"))


## 언덕 위 야외 음악당의 둥근 조개 지붕.
static func music_bowl(b: MeshBatch, at: Transform3D) -> void:
	for k in 7:
		var r := 20.0 - k * 1.7
		var z := 4.0 - k * 2.3
		for j in 20:
			var a := PI * j / 20.0
			var c := PI * (j + 1) / 20.0
			var deep := 2.3
			_glow(b, 0.95 - 0.06 * k)
			b.quad(at * Vector3(cos(a) * r, 1.4 + sin(a) * r, z), at * Vector3(cos(c) * r, 1.4 + sin(c) * r, z), at * Vector3(cos(c) * (r - 1.7), 1.4 + sin(c) * (r - 1.7), z), at * Vector3(cos(a) * (r - 1.7), 1.4 + sin(a) * (r - 1.7), z), Color("ffe9c8"))
			_glow(b, 0.34)
			b.quad(at * Vector3(cos(a) * (r - 1.7), 1.4 + sin(a) * (r - 1.7), z), at * Vector3(cos(c) * (r - 1.7), 1.4 + sin(c) * (r - 1.7), z), at * Vector3(cos(c) * (r - 1.7), 1.4 + sin(c) * (r - 1.7), z - deep), at * Vector3(cos(a) * (r - 1.7), 1.4 + sin(a) * (r - 1.7), z - deep), [Color("ff6ab0"), Color("8a6aff"), Color("4aa8ff")][k % 3])
	_glow(b, 0.5)
	for j in 16:
		var a := PI * j / 16.0
		var c := PI * (j + 1) / 16.0
		b.tri(at * Vector3(0, 1.4, -12), at * Vector3(cos(a) * 9.0, 1.4 + sin(a) * 9.0, -12), at * Vector3(cos(c) * 9.0, 1.4 + sin(c) * 9.0, -12), Color("5a3ad0"))
	_lit(b, 1.2)
	_box(b, at, Vector3(0, 0, 1), Vector3(42, 1.5, 14), Color("a06a40"))
	for s: float in [-1.0, 1.0]:
		_box(b, at, Vector3(s * 24, 0, 2), Vector3(6.5, 13, 8), IVORY)
		_glow(b, 1.0)
		_box(b, at, Vector3(s * 24, 4, 6.1), Vector3(4.6, 7.6, 0.2), Color("c060ff"))
		_lit(b, 1.2)
	for n in 14:  # 무대 위 연주자
		var x := -9.0 + n % 7 * 3.0
		_lit(b, 0.4)
		_turn(b, at, Vector3(x, 1.5, 1.5 - n / 7 * 3.0), [[0, 0.5], [1.2, 0.45], [1.3, 0.2], [1.7, 0.3], [1.9, 0.05]], 6, DARK)


## 언덕에 세운 흰 글자.
static func hill_letters(b: MeshBatch, at: Transform3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	b.finish = Vector2(9, 0.20)
	KoreaProps.round_hill(b, at * Vector3(0, -2, -60), Vector2(190, 110), 120.0, Color("4a5a48"), rng)
	KoreaProps.round_hill(b, at * Vector3(-120, -2, -90), Vector2(150, 90), 90.0, Color("465442"), rng)
	KoreaProps.round_hill(b, at * Vector3(130, -2, -90), Vector2(160, 90), 98.0, Color("465442"), rng)
	# 획은 [x0, y0, x1, y1]. 글자 칸은 가로 1, 세로 1.
	var strokes := {"H": [[0, 0, 0, 1], [1, 0, 1, 1], [0, 0.5, 1, 0.5]], "O": [[0, 0.15, 0, 0.85], [1, 0.15, 1, 0.85], [0.15, 0, 0.85, 0], [0.15, 1, 0.85, 1], [0, 0.85, 0.15, 1], [1, 0.85, 0.85, 1], [0, 0.15, 0.15, 0], [1, 0.15, 0.85, 0]],
		"L": [[0, 0, 0, 1], [0, 0, 0.9, 0]], "Y": [[0.5, 0, 0.5, 0.5], [0.5, 0.5, 0, 1], [0.5, 0.5, 1, 1]], "W": [[0, 1, 0.25, 0], [0.25, 0, 0.5, 0.75], [0.5, 0.75, 0.75, 0], [0.75, 0, 1, 1]], "D": [[0, 0, 0, 1], [0, 0, 0.65, 0], [0, 1, 0.65, 1], [0.65, 0, 1, 0.3], [0.65, 1, 1, 0.7], [1, 0.3, 1, 0.7]]}
	var text := "HOLLYWOOD"
	for n in text.length():
		var x := (n - 4) * 17.0 - 5.2
		var y := 64.0 + 4.0 * sin(n * 1.9) + 7.0 * (1.0 - pow((n - 4) / 4.5, 2.0))
		for s: Array in strokes[text[n]]:
			_glow(b, 2.6)
			_beam(b, at, Vector3(x + s[0] * 10.4, y + s[1] * 17.0, 34), Vector3(x + s[2] * 10.4, y + s[3] * 17.0, 34), 2.9, Color("fff8ea"))
		_lit(b, 0.5)
		for dx: float in [1.0, 9.4]:
			_beam(b, at, Vector3(x + dx, y - 20, 30), Vector3(x + dx, y + 12, 32), 0.6, STEEL)


## 로스앤젤레스 시청: 계단 지붕을 인 흰 탑.
static func city_hall(b: MeshBatch, at: Transform3D) -> void:
	_lit(b, 1.15)
	_box(b, at, Vector3.ZERO, Vector3(64, 24, 30), IVORY)
	_panes(b, at, Vector3(0, 3, 15.1), 62, 19, 20, 5, Vector2(1.4, 2.2), WARM, 0.6)
	_box(b, at, Vector3(0, 24, 0), Vector3(24, 74, 22), IVORY)
	for face: Transform3D in _faces(at):
		_panes(b, face, Vector3(0, 26, 12.1), 20, 68, 6, 15, Vector2(1.3, 2.6), WARM, 0.6)
		_lit(b, 1.3)
		_columns(b, face, Vector3(0, 99, 10.0), 19, 7, 0.7, 10, IVORY)
	_lit(b, 1.3)
	_box(b, at, Vector3(0, 98, 0), Vector3(25.6, 1.4, 25.6), IVORY)
	_glow(b, 0.8)
	_box(b, at, Vector3(0, 99, 0), Vector3(15, 10, 15), Color("ffb870"))
	_lit(b, 1.35)
	_box(b, at, Vector3(0, 109, 0), Vector3(23, 1.6, 23), IVORY)
	for k in 9:
		var w := 20.0 - k * 2.0
		_box(b, at, Vector3(0, 110.6 + k * 1.5, 0), Vector3(w, 1.5, w), IVORY)
	_star(b, at, Vector3(0, 127.5, 0), 1.6, Color("ff4a3a"), 4.0)


# ---- 도쿄 ----

## 가미나리몬: 커다란 붉은 등을 매단 문.
static func thunder_gate(b: MeshBatch, at: Transform3D) -> void:
	var red := Color("d83a22")
	_lit(b, 1.2)
	for x: float in [-13.0, -5.2, 5.2, 13.0]:
		for z: float in [-3.4, 3.4]:
			_box(b, at, Vector3(x, 0, z), Vector3(1.9, 0.9, 1.9), STONE)
			_turn(b, at, Vector3(x, 0.9, z), [[0, 0.74], [10.2, 0.70]], 12, red)
	for x: float in [-9.1, 9.1]:
		_box(b, at, Vector3(x, 0.4, -0.5), Vector3(6.4, 9.0, 4.6), red.darkened(0.25))
		_glow(b, 0.7)
		_box(b, at, Vector3(x, 1.6, 1.85), Vector3(5.4, 6.4, 0.1), Color("c88a4a"))
		_lit(b, 1.3)
		_turn(b, at, Vector3(x, 1.8, 2.2), [[0, 1.3], [2.0, 1.0], [3.6, 1.3], [4.3, 0.5], [5.0, 0.75], [5.8, 0.1]], 9, Color("3a9a70") if x < 0.0 else Color("e8e0d0"))
		for n in 9:
			_box(b, at, Vector3(x - 2.6 + n * 0.65, 1.2, 2.9), Vector3(0.12, 6.6, 0.12), red)
	_lit(b, 1.2)
	for y: float in [9.4, 11.0]:
		_box(b, at, Vector3(0, y, 0), Vector3(29.6, 0.9, 8.4), red)
	_panes(b, at, Vector3(0, 10.2, 4.25), 28, 0.9, 20, 1, Vector2(0.9, 0.6), GOLD, 1.1)
	_eaves(b, at, Vector3(0, 12.2, 0), 18.6, 8.2, 7.4, 1.5, Color("5a6a74"), 0.66, Color("ffb060"))
	_lit(b, 1.3)
	_box(b, at, Vector3(0, 19.2, 0), Vector3(25, 1.1, 1.1), Color("6a7a84"))
	var lantern: Array = []  # 큰 등
	for k in 13:
		var t := k / 12.0
		lantern.append([3.0 + 6.4 * t, 2.1 + 0.75 * sin(t * PI)])
	_glow(b, 0.85)
	_turn(b, at, Vector3.ZERO, lantern, 22, Color("ff3a1e"), Color("e02a14"))
	_lit(b, 0.5)
	for y: float in [2.6, 9.3]:
		_turn(b, at, Vector3.ZERO, [[y, 2.2], [y + 0.5, 2.2]], 18, DARK)
	for s: float in [-9.1, 9.1]:
		_glow(b, 0.8)
		_turn(b, at, Vector3(s, 6.6, 4.3), [[0, 0.6], [1.1, 0.95], [2.2, 0.6]], 12, Color("ffcf8a"))


## 오층탑.
static func pagoda(b: MeshBatch, at: Transform3D) -> void:
	var red := Color("cf3a24")
	_lit(b, 1.1)
	_box(b, at, Vector3.ZERO, Vector3(18, 2.4, 18), STONE)
	var y := 2.4
	for f in 5:
		var w := 10.6 - f * 1.0
		_lit(b, 1.2)
		_box(b, at, Vector3(0, y, 0), Vector3(w, 4.3, w), red)
		for face: Transform3D in _faces(at):
			_panes(b, face, Vector3(0, y + 0.8, w / 2.0 + 0.06), w - 1.2, 2.6, 3, 1, Vector2(w * 0.2, 2.2), WARM, 1.0)
			_lit(b, 1.3)
			_box(b, face, Vector3(0, y + 0.5, w / 2.0 + 1.0), Vector3(w + 2.2, 0.28, 0.2), red)
			_box(b, face, Vector3(0, y + 3.5, w / 2.0 + 0.4), Vector3(w + 1.0, 0.7, 0.9), Color("f0e0c0"))
		_eaves(b, at, Vector3(0, y + 4.3, 0), w / 2.0 + 3.6, w / 2.0 + 3.6, 2.4, 0.9, Color("4f6a72"), 0.4, Color("ffc070"))
		y += 6.9
	_lit(b, 1.7)
	_turn(b, at, Vector3(0, y - 1.0, 0), [[0, 1.6], [1.0, 1.4], [1.1, 0.25], [12.5, 0.14]], 10, GOLD)
	for k in 9:
		_turn(b, at, Vector3(0, y + 1.0 + k * 0.95, 0), [[0, 0.3], [0.1, 1.15 - k * 0.07], [0.3, 1.15 - k * 0.07], [0.4, 0.3]], 12, GOLD)


## 도쿄역: 둥근 지붕을 인 붉은 벽돌 역사.
static func tokyo_station(b: MeshBatch, at: Transform3D) -> void:
	_lit(b, 1.05)
	_box(b, at, Vector3(0, 0, -3), Vector3(56, 13.5, 12), BRICK)
	for y: float in [4.4, 9.0, 13.2]:
		_box(b, at, Vector3(0, y, -2.9), Vector3(56.6, 0.5, 12.6), IVORY)
	_arcade(b, at, Vector3(0, 0, 3.3), 56, 4.4, 18, 0.55, 2.4, BRICK, WARM, 1.0, 0.25)
	for f in 2:
		_panes(b, at, Vector3(0, 5.0 + f * 4.5, 3.1), 54, 3.6, 24, 1, Vector2(1.1, 2.5), WARM, 0.9)
	_taper(b, at, Vector3(0, 13.7, -3), Vector2(28.4, 6.4), 5.0, 0.82, Color("5c6c7c"))
	for x: float in [-20.0, 0.0, 20.0]:
		var w := 13.0 if x != 0.0 else 10.0
		_lit(b, 1.15)
		_box(b, at, Vector3(x, 0, 0), Vector3(w, 16.5, 11), BRICK)
		_box(b, at, Vector3(x, 16.2, 0), Vector3(w + 0.8, 0.8, 11.8), IVORY)
		_panes(b, at, Vector3(x, 5.4, 5.6), w - 1.5, 10, 4, 2, Vector2(1.3, 3.4), WARM, 1.0)
		_arcade(b, at, Vector3(x, 0, 5.7), w - 1.0, 5.2, 3, 0.6, 2.8, IVORY, WARM, 1.1, 0.16)
		for s: float in [-1.0, 1.0]:
			_turn(b, at, Vector3(x + s * w * 0.46, 0, 5.2), [[0, 1.3], [18.5, 1.3], [18.6, 1.6], [19.2, 1.6], [23, 0.05]], 8, BRICK, IVORY)
		if x == 0.0:
			_gable(b, at.translated_local(Vector3(0, 17, 0)) * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO), Vector3.ZERO, Vector2(5.6, 5.4), 6.0, Color("5c6c7c"), BRICK)
			continue
		_lit(b, 1.2)
		_turn(b, at, Vector3(x, 17, 0), [[0, 6.2], [3.0, 6.0], [3.1, 6.6], [3.8, 6.6]], 8, IVORY)
		_dome(b, at, Vector3(x, 20.8, 0), 6.4, 6.6, Color("6a7c8e"), 1.0, 16, Color("5c6c7c"))
		_turn(b, at, Vector3(x, 27.0, 0), [[0, 1.3], [2.0, 1.2], [2.1, 1.6], [4.8, 0.05]], 8, IVORY)


## 도쿄타워: 주황과 흰빛이 번갈아 타오르는 철탑.
static func tokyo_tower(b: MeshBatch, at: Transform3D) -> void:
	var h := 150.0
	var width := func(y: float) -> float: return 22.0 * pow(1.0 - y / (h * 1.06), 1.9) + 1.0
	var y := 0.0
	while y < h:
		var next := minf(y + lerpf(6.5, 3.6, y / h), h)
		var w0: float = width.call(y)
		var w1: float = width.call(next)
		var color := Color("ff6a1e") if int(y / 13.0) % 2 == 0 else Color("fff0d8")
		var thick := lerpf(1.1, 0.4, y / h)
		for face: Transform3D in _faces(at):
			_glow(b, 1.05)
			_beam(b, face, Vector3(-w0, y, w0), Vector3(-w1, next, w1), thick, color)
			if y > 13.0:
				_beam(b, face, Vector3(-w0, y, w0), Vector3(w1, next, w1), thick * 0.5, color)
				_beam(b, face, Vector3(w0, y, w0), Vector3(-w1, next, w1), thick * 0.5, color)
				_beam(b, face, Vector3(-w1, next, w1), Vector3(w1, next, w1), thick * 0.55, color)
				_glow(b, 0.15)
				b.quad(face * Vector3(-w0, y, w0), face * Vector3(-w1, next, w1), face * Vector3(w1, next, w1), face * Vector3(w0, y, w0), color)
			else:
				for s: float in [-1.0, 1.0]:
					_beam(b, face, Vector3(s * w0, y, w0), Vector3(s * (w1 - 6.0), next, w1), thick * 0.6, color)
					_beam(b, face, Vector3(s * (w0 - 6.5), y, w0), Vector3(s * (w1 - 6.0), next, w1), thick * 0.7, color)
		y = next
	for deck: Array in [[66.0, 4.6, 7.0], [115.0, 2.2, 4.0]]:
		var w: float = width.call(deck[0]) + deck[1]
		_glow(b, 0.7)
		_box(b, at, Vector3(0, deck[0], 0), Vector3(w * 2, deck[2], w * 2), Color("fff0d8"))
		_glow(b, 2.0)
		for k in 2:
			_box(b, at, Vector3(0, deck[0] + deck[2] * (0.25 + k * 0.45), 0), Vector3(w * 2.04, deck[2] * 0.16, w * 2.04), Color("ffc878"))
	_glow(b, 1.3)
	_turn(b, at, Vector3(0, h, 0), [[0, 1.0], [12, 0.7], [12.1, 0.4], [26, 0.1]], 8, Color("ff8a3a"))


## 스카이트리: 푸르게 빛나는 가장 높은 탑.
static func sky_tree(b: MeshBatch, at: Transform3D) -> void:
	var h := 190.0
	var width := func(y: float) -> float: return 13.0 * pow(1.0 - y / (h * 1.25), 1.4) + 2.2
	var blue := Color("7ac0ff")
	_glow(b, 0.20)
	var profile: Array = []
	for k in 20:
		profile.append([h * k / 19.0, width.call(h * k / 19.0) - 0.5])
	_turn(b, at, Vector3.ZERO, profile, 12, Color("6aa0e8"))
	for k in 12:
		for j in 30:
			var y0 := h * j / 30.0
			var y1 := h * (j + 1) / 30.0
			var a := TAU * k / 12.0
			_glow(b, lerpf(1.1, 0.6, j / 30.0))
			for turn: float in [1.0, -1.0]:
				var c := a + turn * TAU / 12.0
				_beam(b, at, Vector3(cos(a) * width.call(y0), y0, sin(a) * width.call(y0)), Vector3(cos(c) * width.call(y1), y1, sin(c) * width.call(y1)), 0.34, blue)
	for deck: Array in [[118.0, 9.5], [154.0, 7.5]]:
		_glow(b, 0.8)
		_turn(b, at, Vector3(0, deck[0], 0), [[0, deck[1] * 0.55], [5, deck[1]], [8, deck[1]], [8.1, deck[1] * 0.5]], 24, Color("dfeeff"), Color("a8c8f0"))
		_glow(b, 2.6)
		_turn(b, at, Vector3(0, deck[0], 0), [[6.0, deck[1] + 0.15], [6.9, deck[1] + 0.15]], 24, Color("bfe4ff"))
	_glow(b, 1.2)
	_turn(b, at, Vector3(0, h, 0), [[0, 2.6], [10, 2.2], [10.1, 1.1], [44, 0.2]], 10, Color("dff0ff"))


# ---- 길가의 소품 ----

## 빨간 공중전화 부스.
static func phone_box(b: MeshBatch, at: Transform3D) -> void:
	var red := Color("e0201c")
	_lit(b, 1.1)
	_box(b, at, Vector3.ZERO, Vector3(1.15, 0.3, 1.15), red)
	_box(b, at, Vector3(0, 2.35, 0), Vector3(1.2, 0.45, 1.2), red)
	_taper(b, at, Vector3(0, 2.8, 0), Vector2(0.55, 0.55), 0.22, 0.6, red)
	_glow(b, 1.0)
	_box(b, at, Vector3(0, 0.3, 0), Vector3(0.86, 2.05, 0.86), Color("ffe6b0"))
	_lit(b, 1.1)
	for face: Transform3D in _faces(at):
		for x: float in [-0.5, -0.17, 0.17, 0.5]:
			_box(b, face, Vector3(x, 0.3, 0.5), Vector3(0.16 if absf(x) > 0.3 else 0.04, 2.05, 0.1), red)
		for n in 5:
			_box(b, face, Vector3(0, 0.55 + n * 0.38, 0.5), Vector3(0.9, 0.04, 0.06), red)
		_glow(b, 1.5)
		_box(b, face, Vector3(0, 2.45, 0.6), Vector3(0.9, 0.2, 0.04), Color("fff3d8"))
		_lit(b, 1.1)


## 이층 버스. 앞은 +z.
static func double_decker(b: MeshBatch, at: Transform3D) -> void:
	var red := Color("d81e1a")
	_lit(b, 1.15)
	b.rounded_box(at.translated_local(Vector3(0, 2.35, 0)), Vector3(2.4, 4.0, 9.6), 0.28, red)
	_glow(b, 0.95)
	for y: float in [1.55, 3.2]:
		for s: float in [-1.0, 1.0]:
			_box(b, at, Vector3(s * 1.2, y, 0), Vector3(0.06, 0.9, 8.6), Color("ffe0a0"))
		_box(b, at, Vector3(0, y, 4.8), Vector3(2.0, 0.95, 0.06), Color("bfc8d0"))
		_box(b, at, Vector3(0, y, -4.8), Vector3(1.8, 0.8, 0.06), Color("ffe0a0"))
	_lit(b, 1.15)
	for n in 6:
		for s: float in [-1.0, 1.0]:
			_box(b, at, Vector3(s * 1.22, 1.5, -4.2 + n * 1.68), Vector3(0.06, 2.7, 0.14), red)
	_glow(b, 2.2)
	_box(b, at, Vector3(0, 2.62, 4.82), Vector3(1.6, 0.36, 0.05), Color("ffc23a"))
	for s: float in [-0.85, 0.85]:
		_box(b, at, Vector3(s, 0.75, 4.82), Vector3(0.34, 0.26, 0.06), Color("fff3d0"))
		_box(b, at, Vector3(s, 0.85, -4.82), Vector3(0.24, 0.3, 0.06), Color("ff2a1a"))
	_lit(b, 0.15)
	for z: float in [-3.0, 3.0]:
		b.lathe(at.translated_local(Vector3(0, 0.5, z)), [Vector2(-1.22, 0.1), Vector2(-1.22, 0.5), Vector2(1.22, 0.5), Vector2(1.22, 0.1)], 12, DARK)


## 노란 택시. 앞은 +z.
static func yellow_cab(b: MeshBatch, at: Transform3D) -> void:
	var paint := Color("ffb81e")
	_lit(b, 1.2)
	b.rounded_box(at.translated_local(Vector3(0, 0.68, 0)), Vector3(1.85, 0.72, 4.7), 0.2, paint)
	b.rounded_box(at.translated_local(Vector3(0, 1.22, -0.25)), Vector3(1.6, 0.62, 2.5), 0.2, paint)
	_glow(b, 0.14)
	_box(b, at, Vector3(0, 1.04, -0.25), Vector3(1.66, 0.36, 2.1), Color("8aa0b8"))
	_box(b, at, Vector3(0, 1.04, -0.25), Vector3(1.4, 0.36, 2.56), Color("8aa0b8"))
	_glow(b, 2.6)
	_box(b, at, Vector3(0, 1.54, -0.2), Vector3(0.8, 0.22, 0.24), Color("fff0b8"))
	for s: float in [-0.66, 0.66]:
		_box(b, at, Vector3(s, 0.64, 2.34), Vector3(0.36, 0.18, 0.05), Color("fff6dc"))
		_box(b, at, Vector3(s, 0.72, -2.34), Vector3(0.34, 0.16, 0.05), Color("ff2214"))
	_lit(b, 0.12)
	for z: float in [-1.45, 1.45]:
		b.lathe(at.translated_local(Vector3(0, 0.34, z)), [Vector2(-0.95, 0.1), Vector2(-0.95, 0.34), Vector2(0.95, 0.34), Vector2(0.95, 0.1)], 12, DARK)
