class_name KoreaProps
extends RefCounted
## 한국 시골과 바닷가의 소품. at의 원점은 바닥 가운데, +Z가 앞면이다.

const TILE := Color("4b5560")
const PLASTER := Color("d9d4c4")
const WOOD := Color("7a4c30")
const STONE := Color("9b9a92")
const DANCHEONG_RED := Color("a8382c")
const DANCHEONG_GREEN := Color("2f8a6c")
const OBANG: Array[Color] = [Color("2a62b8"), Color("c9352b"), Color("e8b92f"), Color("e2e2dc"), Color("2f8f56")]


## 기와집: 흰 회벽과 나무 기둥, 처마 끝이 들린 기와지붕.
static func hanok(b: MeshBatch, at: Transform3D, size: Vector3) -> void:
	_box(b, at, Vector3(0, 0.2, 0), Vector3(size.x + 1.4, 0.4, size.z + 1.4), STONE)
	_box(b, at, Vector3(0, 0.4 + size.y / 2.0, 0), size, PLASTER)
	var bays := maxi(int(size.x / 2.6), 2)
	for i in bays + 1:
		var x := lerpf(-size.x / 2.0, size.x / 2.0, i / float(bays))
		_box(b, at, Vector3(x, 0.4 + size.y / 2.0, size.z / 2.0 + 0.02), Vector3(0.24, size.y, 0.2), WOOD)
	for i in bays:
		var x := lerpf(-size.x / 2.0, size.x / 2.0, (i + 0.5) / bays)
		_window(b, at, Vector3(x, 1.45, size.z / 2.0 + 0.03), Vector3(1.5, 1.7, 0.08), Color("e9dfbf"))
		_box(b, at, Vector3(x, 1.45, size.z / 2.0 + 0.08), Vector3(0.07, 1.7, 0.06), WOOD)
		_box(b, at, Vector3(x, 1.45, size.z / 2.0 + 0.08), Vector3(1.5, 0.07, 0.06), WOOD)
	_box(b, at, Vector3(0, 0.4 + size.y - 0.1, size.z / 2.0 + 0.04), Vector3(size.x, 0.22, 0.2), WOOD)
	_tiled_roof(b, at.translated_local(Vector3(0, 0.4 + size.y, 0)), size.x / 2.0 + 1.1, size.z / 2.0 + 1.3, size.z * 0.42)


## 가운데가 오목하고 네 귀퉁이가 들린 지붕면.
static func _tiled_roof(b: MeshBatch, at: Transform3D, half_x: float, half_z: float, rise: float) -> void:
	var nx := 26
	var nz := 4
	for side: float in [-1.0, 1.0]:
		var grid: Array[Vector3] = []
		for j in nz + 1:
			var t := j / float(nz)
			for i in nx + 1:
				var u := i / float(nx) * 2.0 - 1.0
				var y := rise * pow(1.0 - t, 1.6) + 0.55 * pow(absf(u), 3.0) * t + 0.22 * pow(absf(u), 3.0)
				y += 0.075 * (i % 2)  # 수키와의 골
				grid.append(at * Vector3(u * half_x, y, side * t * half_z))
		for j in nz:
			for i in nx:
				var k := j * (nx + 1) + i
				b.quad(grid[k], grid[k + 1], grid[k + nx + 2], grid[k + nx + 1], TILE if (i / 2) % 2 else TILE.lightened(0.05))
				if j == nz - 1:  # 처마 끝 두께
					var down := at.basis.y * -0.2
					b.quad(grid[k + nx + 1], grid[k + nx + 2], grid[k + nx + 2] + down, grid[k + nx + 1] + down, TILE.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		var x := side * half_x * 0.93
		b.tri(at * Vector3(x, 0.1, -half_z * 0.8), at * Vector3(x, rise + 0.1, 0), at * Vector3(x, 0.1, half_z * 0.8), PLASTER.darkened(0.1))
	for i in nx:
		var u := (i + 0.5) / nx * 2.0 - 1.0
		_box(b, at, Vector3(u * half_x, rise + 0.22 * pow(absf(u), 3.0) + 0.12, 0), Vector3(half_x * 2.0 / nx + 0.05, 0.36, 0.42), TILE.lightened(0.28))


## 슬레이트 지붕을 얹은 어촌 집.
static func village_house(b: MeshBatch, at: Transform3D, size: Vector3, roof: Color) -> void:
	_box(b, at, Vector3(0, size.y / 2.0, 0), size, PLASTER.lightened(0.05))
	var w := size.x / 2.0 + 0.5
	var d := size.z / 2.0 + 0.6
	var top := size.y + size.z * 0.3
	for side: float in [-1.0, 1.0]:
		b.quad(at * Vector3(-w, size.y - 0.1, side * d), at * Vector3(w, size.y - 0.1, side * d), at * Vector3(w, top, 0), at * Vector3(-w, top, 0), roof if side > 0 else roof.darkened(0.12))
		b.tri(at * Vector3(side * (w - 0.5), size.y - 0.1, -d + 0.6), at * Vector3(side * (w - 0.5), top - 0.1, 0), at * Vector3(side * (w - 0.5), size.y - 0.1, d - 0.6), PLASTER)
	var face := size.z / 2.0
	_box(b, at, Vector3(0, 0.2, 0), Vector3(size.x + 0.14, 0.4, size.z + 0.14), STONE.darkened(0.15))
	for i in 9:  # 골이 진 지붕
		var x := lerpf(-w, w, (i + 0.5) / 9.0)
		for side: float in [-1.0, 1.0]:
			var out := at.basis * Vector3(0, 0.05, 0.02 * side)
			b.quad(at * Vector3(x - 0.07, size.y - 0.1, side * d) + out, at * Vector3(x + 0.07, size.y - 0.1, side * d) + out, at * Vector3(x + 0.07, top, 0) + out, at * Vector3(x - 0.07, top, 0) + out, roof.lightened(0.10))
	_box(b, at, Vector3(0, top + 0.05, 0), Vector3(w * 2.0, 0.12, 0.3), roof.darkened(0.25))
	_box(b, at, Vector3(0, size.y - 0.16, d), Vector3(w * 2.0, 0.12, 0.12), Color("cfd4d6"))  # 물받이
	# 미닫이 현관과 알루미늄 창
	_box(b, at, Vector3(-size.x * 0.2, 1.1, face + 0.03), Vector3(1.5, 2.2, 0.1), Color("d9dcdc"))
	for k: float in [-0.35, 0.35]:
		_box(b, at, Vector3(-size.x * 0.2 + k, 1.1, face + 0.07), Vector3(0.6, 2.0, 0.08), Color("3f6f8c"))
		_window(b, at, Vector3(size.x * 0.24 + k * 1.2, 1.5, face + 0.07), Vector3(0.74, 0.92, 0.08), Color("4d7185"))
	_box(b, at, Vector3(size.x * 0.24, 1.5, face + 0.03), Vector3(1.75, 1.1, 0.1), Color("e4e6e4"))
	_box(b, at, Vector3(-size.x * 0.2, 0.12, face + 0.6), Vector3(1.9, 0.24, 1.0), STONE)
	for side: float in [-1.0, 1.0]:
		_box(b, at, Vector3(side * (size.x / 2.0 + 0.02), 1.6, 0.4), Vector3(0.08, 0.8, 1.1), Color("4d7185"))
	# 지붕 위 파란 물통과 벽의 실외기
	var tank := at * Vector3(size.x * 0.28, top - 0.35, -face * 0.35)
	b.cone(tank, 0.55, 0.95, 12, Color("2f7fc0"), 0.94)
	b.cone(tank + Vector3.UP * 0.95, 0.52, 0.14, 12, Color("2a6fae"), 0.4)
	_box(b, at, Vector3(size.x * 0.42, 0.75, face + 0.22), Vector3(0.75, 0.6, 0.32), Color("d5d8d8"))
	_box(b, at, Vector3(size.x * 0.42 - 0.1, 0.75, face + 0.39), Vector3(0.42, 0.42, 0.02), Color("5a6064"))


## 낮은 돌담과 장독대.
static func stone_wall(b: MeshBatch, at: Transform3D, length: float) -> void:
	var n := int(length / 1.2)
	for i in n:
		var x := (i + 0.5) / n * length - length / 2.0
		_box(b, at, Vector3(x, 0.5, 0), Vector3(length / n + 0.02, 1.0 + 0.12 * (i % 2), 0.6), STONE.darkened(0.08 * (i % 3)))


static func jars(b: MeshBatch, at: Transform3D) -> void:
	_box(b, at, Vector3(0, 0.12, 0), Vector3(4.2, 0.24, 2.2), STONE)
	for i in 7:
		var p := at * Vector3(-1.5 + (i % 4) * 1.0, 0.24, -0.5 + (i / 4) * 1.0)
		var h := 0.75 + 0.2 * (i % 3)
		b.cone(p + Vector3.UP * h * 0.5, 0.42, h * 0.5, 8, Color("5a3524"), 0.7)
		b.cone(p + Vector3.UP * h * 0.5, 0.42, -h * 0.5, 8, Color("4a2b1e"), 0.65)
		b.cone(p + Vector3.UP * h, 0.34, 0.14, 8, Color("3c2319"), 0.4)


## 정자: 돌 기단, 붉은 기둥 여섯, 초록 창방, 육모지붕.
static func pavilion(b: MeshBatch, at: Transform3D) -> void:
	var o := at.origin
	b.cone(o, 4.4, 0.9, 6, STONE, 0.95)
	b.cone(o + Vector3.UP * 0.9, 3.9, 0.25, 6, WOOD, 1.0)
	b.cone(o + Vector3.UP * 1.14, 3.9, 0.02, 6, WOOD.lightened(0.15))
	for i in 6:
		var a := TAU * i / 6.0
		var next := TAU * (i + 1) / 6.0
		var p := o + Vector3(cos(a), 0, sin(a)) * 3.3
		var q := o + Vector3(cos(next), 0, sin(next)) * 3.3
		b.cone(p + Vector3.UP * 1.1, 0.2, 3.0, 6, DANCHEONG_RED, 1.0)
		for band: Array in [[3.75, 0.4, DANCHEONG_GREEN], [1.55, 0.14, DANCHEONG_RED]]:
			var up := Vector3.UP * float(band[0])
			var tall := Vector3.UP * float(band[1])
			b.quad(p + up, q + up, q + up + tall, p + up + tall, band[2])
		# 처마 귀퉁이가 들린 지붕면을 두 단으로 나눈다.
		var tip := o + Vector3.UP * 7.2
		var ea := o + Vector3(cos(a), 0, sin(a)) * 5.3 + Vector3.UP * 4.55
		var eb := o + Vector3(cos(next), 0, sin(next)) * 5.3 + Vector3.UP * 4.55
		var em := (ea + eb) / 2.0 + Vector3.DOWN * 0.5
		var ma := o + Vector3(cos(a), 0, sin(a)) * 2.4 + Vector3.UP * 5.2
		var mb := o + Vector3(cos(next), 0, sin(next)) * 2.4 + Vector3.UP * 5.2
		var tone := TILE if i % 2 else TILE.lightened(0.08)
		b.tri(ma, mb, tip, tone)
		b.tri(ea, em, ma, tone)
		b.tri(em, mb, ma, tone.lightened(0.04))
		b.tri(em, eb, mb, tone)
		b.tri(o + Vector3.UP * 4.3, ea, em, DANCHEONG_GREEN.darkened(0.2))
		b.tri(o + Vector3.UP * 4.3, em, eb, DANCHEONG_GREEN.darkened(0.2))
	b.cone(o + Vector3.UP * 7.0, 0.35, 0.9, 6, STONE, 0.3)


## 마을 어귀의 장승 한 쌍과 솟대.
static func village_guardians(b: MeshBatch, at: Transform3D) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * 1.3
		var tone := Color("8a5a38") if side < 0 else Color("9c6b45")
		_box(b, at, Vector3(x, 1.6, 0), Vector3(0.6, 3.2, 0.55), tone)
		_box(b, at, Vector3(x, 3.35, 0), Vector3(0.95, 0.3, 0.8), Color("2c2a2a"))
		for eye: float in [-0.15, 0.15]:
			_box(b, at, Vector3(x + eye, 2.75, 0.29), Vector3(0.2, 0.2, 0.06), Color("f1ead6"))
			_box(b, at, Vector3(x + eye, 2.75, 0.33), Vector3(0.09, 0.09, 0.04), Color("1c1a1a"))
		_box(b, at, Vector3(x, 2.45, 0.34), Vector3(0.16, 0.34, 0.16), tone.lightened(0.15))
		_box(b, at, Vector3(x, 2.12, 0.29), Vector3(0.42, 0.18, 0.06), DANCHEONG_RED)
		_box(b, at, Vector3(x, 2.12, 0.33), Vector3(0.36, 0.06, 0.04), Color("f1ead6"))
	for i in 3:
		var p := Vector3(2.8 + i * 0.9, 0, -0.6 + 0.5 * (i % 2))
		var h := 5.2 + 0.9 * (i % 3)
		_box(b, at, p + Vector3(0, h / 2.0, 0), Vector3(0.12, h, 0.12), WOOD)
		_box(b, at, p + Vector3(0, h + 0.12, 0), Vector3(0.85, 0.2, 0.22), WOOD.darkened(0.2))
		_box(b, at, p + Vector3(0.45, h + 0.34, 0), Vector3(0.14, 0.4, 0.14), WOOD.darkened(0.2))


## 염전에서 물을 퍼 올리는 수차.
static func water_wheel(b: MeshBatch, at: Transform3D) -> void:
	var hub := Vector3(0, 1.5, 0)
	for i in 10:
		var a := TAU * i / 10.0
		var c := TAU * (i + 1) / 10.0
		var p := Vector3(0, sin(a), cos(a))
		var q := Vector3(0, sin(c), cos(c))
		var w := Vector3(0.5, 0, 0)
		b.quad(at * (hub + p * 0.3 - w), at * (hub + p * 0.3 + w), at * (hub + p * 1.7 + w), at * (hub + p * 1.7 - w), WOOD.lightened(0.12))
		for side: float in [-1.0, 1.0]:
			b.quad(at * (hub + p * 1.3 + w * side), at * (hub + q * 1.3 + w * side), at * (hub + q * 1.5 + w * side), at * (hub + p * 1.5 + w * side), WOOD)
	for side: float in [-1.0, 1.0]:
		_box(b, at, Vector3(side * 0.75, 0.9, 0), Vector3(0.14, 1.8, 0.14), WOOD.darkened(0.2))
		_box(b, at, Vector3(side * 0.75, 2.6, 0.7), Vector3(0.1, 1.9, 0.1), WOOD.darkened(0.2))
	_box(b, at, Vector3(0, 3.4, 0.7), Vector3(1.6, 0.1, 0.1), WOOD.darkened(0.2))


## 방파제 끝의 등대. 국내 항구처럼 빨간색과 흰색을 짝지어 쓴다.
static func lighthouse(b: MeshBatch, foot: Vector3, color: Color) -> void:
	b.cone(foot + Vector3.DOWN * 4.0, 8.0, 5.2, 8, STONE.darkened(0.15), 0.75)
	b.cone(foot + Vector3.UP * 1.2, 2.0, 10.0, 10, color, 0.68)
	b.cone(foot + Vector3.UP * 11.2, 2.1, 0.4, 10, Color("e2e2dc"), 1.0)
	b.cone(foot + Vector3.UP * 11.6, 1.1, 1.7, 8, Color("ffe9a0"), 1.0)
	b.cone(foot + Vector3.UP * 13.3, 1.5, 1.2, 8, color, 0.1)


## 오방색 깃발을 단 고깃배.
static func fishing_boat(b: MeshBatch, at: Transform3D, hull: Color) -> void:
	var deck := [Vector3(0, 1.5, -6.2), Vector3(1.7, 1.0, -3.0), Vector3(1.8, 0.9, 4.6), Vector3(-1.8, 0.9, 4.6), Vector3(-1.7, 1.0, -3.0)]
	for i in 5:
		var p: Vector3 = deck[i]
		var q: Vector3 = deck[(i + 1) % 5]
		b.quad(at * p, at * q, at * (Vector3(q.x * 0.6, -0.8, q.z * 0.85)), at * (Vector3(p.x * 0.6, -0.8, p.z * 0.85)), hull)
		b.tri(at * p, at * q, at * Vector3(0, 0.95, 0), Color("c79a63"))
	_box(b, at, Vector3(0, 1.9, 2.4), Vector3(2.2, 2.0, 2.6), Color("e2e2dc"))
	_box(b, at, Vector3(0, 2.3, 1.07), Vector3(1.9, 0.7, 0.06), Color("2a3f52"))
	_box(b, at, Vector3(0, 3.0, 2.4), Vector3(2.5, 0.16, 3.0), hull)
	_box(b, at, Vector3(0, 3.6, -1.8), Vector3(0.12, 5.4, 0.12), WOOD)
	for i in 4:
		var y := 5.9 - i * 0.75
		b.tri(at * Vector3(0, y, -1.8), at * Vector3(0, y - 0.6, -1.8), at * Vector3(0.2, y - 0.3, -0.4), OBANG[i])


## 길가에 늘어선 오방색 깃발 하나.
static func banner_flag(b: MeshBatch, at: Transform3D, i: int) -> void:
	_box(b, at, Vector3(0, 2.4, 0), Vector3(0.08, 4.8, 0.08), Color("d8d8d2"))
	var c := OBANG[i % OBANG.size()]
	b.quad(at * Vector3(0.05, 4.7, 0), at * Vector3(0.95, 4.6, 0.12), at * Vector3(0.9, 2.1, 0.05), at * Vector3(0.05, 2.0, 0), c)
	b.quad(at * Vector3(0.25, 3.7, 0.08), at * Vector3(0.72, 3.65, 0.13), at * Vector3(0.7, 3.1, 0.12), at * Vector3(0.25, 3.1, 0.07), Color("f1efe6") if i % 5 != 3 else DANCHEONG_RED)


## 골과 능선이 진 산. 여러 개를 겹쳐 산줄기를 만든다. 먼 산이라 법선만 부드럽게 준다.
static func round_hill(b: MeshBatch, foot: Vector3, radius: Vector2, height: float, color: Color, rng: RandomNumberGenerator) -> void:
	var sides := 30
	var steps := 8
	var spurs: Array[float] = []
	var phase := [rng.randf_range(0, TAU), rng.randf_range(0, TAU), rng.randf_range(0, TAU)]
	for i in sides:
		var a := TAU * i / sides
		spurs.append(1.0 + 0.10 * sin(a * 3.0 + phase[0]) + 0.08 * sin(a * 5.0 + phase[1]) + 0.07 * sin(a * 9.0 + phase[2]) + rng.randf_range(-0.03, 0.03))
	var grid: Array[Vector3] = []
	for j in steps + 1:
		var t := j / float(steps)
		for i in sides:
			var a := TAU * i / sides
			var spur := lerpf(spurs[i], 1.0, t * t)
			var r := spur * (1.0 - t)
			var h := height * 0.5 * (1.0 - cos(PI * pow(t, 0.8))) * lerpf(1.0, spur, 1.6 * t * (1.0 - t) * 4.0)
			grid.append(foot + Vector3(cos(a) * r * radius.x, h, sin(a) * r * radius.y))
	var normals: Array[Vector3] = []
	for j in steps + 1:
		for i in sides:
			var round := grid[j * sides + (i + 1) % sides] - grid[j * sides + (i + sides - 1) % sides]
			var rise := grid[mini(j + 1, steps) * sides + i] - grid[maxi(j - 1, 0) * sides + i]
			var n := rise.cross(round).normalized() if j < steps else Vector3.UP
			normals.append(n if n.y >= 0.0 else -n)
	for j in steps:
		var tone := color.lightened(0.05 * j / steps)
		for i in sides:
			var k := j * sides + i
			var l := j * sides + (i + 1) % sides
			b.smooth_quad(grid[k], grid[l], grid[l + sides], grid[k + sides], normals[k], normals[l], normals[l + sides], normals[k + sides], tone)


static func _box(b: MeshBatch, at: Transform3D, center: Vector3, size: Vector3, color: Color) -> void:
	b.box(at.translated_local(center), size, color)


## 밤에 불이 켜지는 창문.
static func _window(b: MeshBatch, at: Transform3D, center: Vector3, size: Vector3, color: Color) -> void:
	var before := b.finish
	b.finish = Vector2(1, 0)
	b.box(at.translated_local(center), size, color)
	b.finish = before


## 도심의 빌딩. 앞과 옆에 층마다 유리창이 있고, 낮은 층에는 간판이 붙는다.
static func office(b: MeshBatch, at: Transform3D, size: Vector2, floors: int, tone: Color, sign: Color) -> void:
	var tall := floors * 3.4 + 0.8
	var x := size.x / 2.0
	var z := size.y / 2.0
	_box(b, at, Vector3(0, tall / 2.0 - 1.0, 0), Vector3(size.x, tall + 2.0, size.y), tone)
	_box(b, at, Vector3(0, tall + 0.35, 0), Vector3(size.x + 0.4, 0.7, size.y + 0.4), tone.darkened(0.15))
	_box(b, at, Vector3(-x * 0.4, tall + 1.8, -z * 0.2), Vector3(size.x * 0.3, 2.4, size.y * 0.35), tone.darkened(0.25))
	var glass := Color("4f6c80").lerp(tone, 0.15)
	b.finish = Vector2(1, 0)
	for i in floors:
		var y0 := i * 3.4 + 1.1
		var y1 := y0 + 2.1
		b.quad(at * Vector3(-x + 0.7, y0, z + 0.04), at * Vector3(x - 0.7, y0, z + 0.04), at * Vector3(x - 0.7, y1, z + 0.04), at * Vector3(-x + 0.7, y1, z + 0.04), glass)
		for side: float in [-1.0, 1.0]:
			var w := side * (x + 0.04)
			b.quad(at * Vector3(w, y0, -z + 0.7), at * Vector3(w, y0, z - 0.7), at * Vector3(w, y1, z - 0.7), at * Vector3(w, y1, -z + 0.7), glass.darkened(0.08))
	b.finish = Vector2(2, 0)
	_box(b, at, Vector3(0, 3.6, z + 0.25), Vector3(size.x * 0.82, 0.8, 0.3), sign)
	_box(b, at, Vector3(x - 0.8, 8.0 if floors > 3 else 5.6, z + 0.6), Vector3(0.3, 4.2 if floors > 3 else 2.4, 0.9), sign.lightened(0.25))
	b.finish = Vector2.ZERO
