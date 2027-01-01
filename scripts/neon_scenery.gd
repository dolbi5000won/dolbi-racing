class_name NeonScenery
extends StreetKit
## 네온 밤거리의 풍경. 길 양옆을 건물로 빈틈없이 막고, 1층에는 가게, 위층에는 창문과 간판을 단다. 건물은 언제나 같고 명소 자리만 바뀐다.
## 차례: 땅 나누기(_lay_out) → 가게와 간판 고르기(_furnish) → 거리의 빛 셈하기(_gather_light) → 면 만들기.

const PLAZA := Vector2(46, 28)  # 명소가 들어서는 빈터의 너비와 깊이

## 명소가 들어서는 빈터 [길을 따라간 거리, 왼쪽이면 1]. 어느 명소가 어디에 설지는 판마다 다르다.
const PLAZAS := [[238.0, -1], [470.0, 1], [905.0, 1], [1130.0, -1], [1540.0, 1], [1876.0, -1], [2205.0, 1], [2470.0, -1]]

var sites: Array = PLAZAS
var plaza := PLAZA
var _order: Array = []  # 빈터마다 세울 명소의 번호
var _sites: Array = []  # 명소마다 [가운데, 반지름]
var _show := MeshBatch.new()  # 불을 밝힌 명소


func _init() -> void:
	crosswalks.assign([186.0, 520.0, 966.0, 1236.0, 1414.0, 1762.0, 2092.0, 2380.0])
	bus_stops = [[348.0, 1], [664.0, -1], [1062.0, 1], [1690.0, -1], [1980.0, 1], [2322.0, -1], [2560.0, 1]]


func footprints() -> Array:
	return _sites


func _build() -> void:
	_shops = StreetArt.book()["shops"]
	for side: int in [1, -1]:
		_lay_out(side)
	_lots.sort_custom(func(a: Lot, b: Lot) -> bool: return a.from < b.from)  # 마주 보는 건물에 같은 가게가 들지 않게 양쪽을 함께 고른다
	for lot in _lots:
		if lot.kind in ["house", "screen"]:
			_furnish(lot)
	_open_sides()
	_place_lamps()
	_gather_light()
	for lot in _lots:
		match lot.kind:
			"alley": _alley(lot)
			"plaza": _plaza(lot)
			_: _house(lot)
	_lay_floor()
	_kerb_body()
	_fences()
	_lamp_posts()
	_trees()
	_corner_boards()
	_signals()
	_bus_stops()
	_walkers()
	_gates()
	_skyline()
	_commit_street(StreetMirror.create(_parent, self))
	if not _show.verts.is_empty():
		_show.commit(_parent, SurfaceArt.solid()).layers = 1 | StreetMirror.SEEN


## 한쪽 앞면을 따라 걸으며 건물 자리를 나눈다. 빈터와 전광판 건물 자리를 먼저 떼어 놓고 남은 곳을 채운다.
func _lay_out(side: int) -> void:
	var c := _course
	var run := _walk_along(side)
	var kept: Array = []
	for n in sites.size():
		if sites[n][1] == side:
			var middle := _walked(run, sites[n][0])
			kept.append([middle - plaza.x / 2.0, middle + plaza.x / 2.0, "plaza", n])
	for bend: Vector2 in _tight_bends():  # 급한 코너의 바깥쪽, 달려오는 차의 정면
		if signf(bend.y) != side:
			var middle := _walked(run, bend.x + absf(bend.y) * acos(absf(bend.y) / (absf(bend.y) + front)))
			kept.append([middle - 7.0, middle + 7.0, "screen", -1])
	kept.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	kept.append([run[run.size() - 1], run[run.size() - 1], "", -1])
	var at := 0.0
	for gap: Array in kept:
		_fill(side, run, at, gap[0])
		if gap[2] != "":
			_add_lot(side, run, gap[0], gap[1], gap[2]).site = gap[3]
		at = gap[1]


# ---- 명소 ----

## 명소 [이름, 반지름, 만드는 함수(명소 가운데 자리)].
func _landmarks() -> Array:
	return [
		["숭례문 (남대문)", 18.0, func(at: Transform3D) -> void: _floodlit(_show, func() -> void: KoreaLandmarks.south_gate(_show, at, 31.8))],
		["광화문", 15.0, func(at: Transform3D) -> void: _floodlit(_show, func() -> void: KoreaLandmarks.palace_gate(_show, at, 26.0, 3))],
		["독립문", 9.0, func(at: Transform3D) -> void: _floodlit(_show, func() -> void: KoreaLandmarks.independence_gate(_show, at))],
		["첨성대", 6.0, func(at: Transform3D) -> void: _floodlit(_show, func() -> void: KoreaLandmarks.cheomseongdae(_show, at))],
		["불국사 석가탑", 6.0, func(at: Transform3D) -> void: _floodlit(_show, func() -> void: KoreaLandmarks.seokgatap(_show, at))],
		["보름달 광장", 6.0, _moon_square],
		["포장마차 거리", 13.0, _tent_street],
		["달맞이 시장", 13.0, _market],
	]


## 빈터마다 세울 명소의 번호.
func _deal() -> Array:
	return _shuffled(range(sites.size()))


## 빈터: 안쪽을 건물로 막고 가운데에 명소를 세운다.
func _plaza(lot: Lot) -> void:
	var at := lot.at
	var w := lot.width
	var deep := plaza.y
	# 뒤와 옆의 건물
	var walls := _part("wall", lot.from)
	var x := 0.0
	var n := 0
	while x < w - 0.1:
		var wide := minf(w / 3.0, w - x)
		var h := 13.0 + 3.0 * ((n + lot.site) % 3)
		var tone := Color(0.020, 0.016, 0.018) * (1.0 + 0.4 * n)
		walls.pane(at, Vector4(x, 0, x + wide, h), -deep, Vector4(0, h, wide, 0), tone, Vector4(StreetArt.Wall.FAR, lot.luck + n * 0.21, 0, 0))
		x += wide
		n += 1
	var floor := _part("ground", lot.from)
	var bright := StreetBatch.pack(Color(0.9, 0.66, 0.42))
	var dim := StreetBatch.pack(Color(0.35, 0.26, 0.22))
	for k in 4:
		var z0 := -deep * k / 4.0
		var z1 := -deep * (k + 1) / 4.0
		floor.wash(at * Vector3(0, kerb, z0), at * Vector3(w, kerb, z0), at * Vector3(w, kerb, z1), at * Vector3(0, kerb, z1), Vector4(100, -z1, 100 + w, -z0),
			dim if k == 0 else bright, dim if k == 0 else bright, dim if k == 3 else bright, dim if k == 3 else bright, Vector4(10000, StreetArt.Floor.PAVING, 0, 0))
	if _order.is_empty():
		_order = _deal()
	var mark: Array = _landmarks()[_order[lot.site]]
	var middle := at.translated_local(Vector3(w / 2.0, kerb, -maxf(mark[1] - 2.2, 8.0)))
	mark[2].call(middle)
	placed.append([mark[0], sites[lot.site][0]])
	_sites.append([middle.origin, mark[1]])
	_name_board(at.translated_local(Vector3(6.0 if lot.side > 0 else w - 6.0, 0, 1.6)), mark[0], lot.from)
	for side: float in [2.6, w - 2.6]:  # 빈터 안쪽의 나무
		_yellow_tree(lot.from, at * Vector3(side, kerb, -9.0), 6.0, LEAF * 0.9)


## 보름달 광장: 받침 위에 뜬 커다란 달과 계수나무.
func _moon_square(at: Transform3D) -> void:
	var b := _show
	b.finish = Vector2(2, 0)
	var moon := at.translated_local(Vector3(0, 6.6, 0))
	var profile: Array = []
	for k in 13:
		var a := PI * k / 12.0
		profile.append(Vector2(-cos(a) * 4.2, sin(a) * 4.2))
	b.lathe(moon, profile, 24, Color("fff0b8") * 1.15)
	b.cone(at.origin, 2.6, 0.8, 16, Color("8d8fa8"), 0.9)
	b.cone(at.origin + Vector3.UP * 0.8, 0.9, 1.8, 12, Color("6d6f88"), 0.7)
	b.finish = Vector2.ZERO
	var s := _course.nearest(at.origin) * _course.spacing
	_halo(at.translated_local(Vector3(0, 6.6, 0.0)), Vector2(3.4, 3.4), 6.0, Color(0.60, 0.48, 0.26), s)
	for x: float in [-9.0, 9.0]:
		_yellow_tree(s, at * Vector3(x, 0, 1), 7.0, LEAF * 1.3)


## 포장마차 거리: 안에서 불이 켜진 주황 천막과 사람들.
func _tent_street(at: Transform3D) -> void:
	var s := _course.nearest(at.origin) * _course.spacing
	var walls := _part("wall", s)
	var stripe := Vector4(StreetArt.Wall.PLASTER, 0.4, 0, 0)
	for n in 3:
		var tent := at.translated_local(Vector3(-8.6 + n * 8.6, 0, 2.0 - 1.2 * (n % 2)))
		var cloth := (Color(1.0, 0.30, 0.05) if n != 1 else Color(0.95, 0.12, 0.08)) * 1.9
		var glow := cloth.lerp(Color(1.0, 0.72, 0.36) * 2.2, 0.35)
		walls.quad(tent * Vector3(-3.3, 2.1, 2.4), tent * Vector3(3.3, 2.1, 2.4), tent * Vector3(3.3, 3.2, 0), tent * Vector3(-3.3, 3.2, 0), Vector4(0, 3, 6.6, 0), glow, stripe)
		walls.quad(tent * Vector3(3.3, 2.1, -2.4), tent * Vector3(-3.3, 2.1, -2.4), tent * Vector3(-3.3, 3.2, 0), tent * Vector3(3.3, 3.2, 0), Vector4(0, 3, 6.6, 0), cloth, stripe)
		walls.quad(tent * Vector3(-3.3, 1.5, 2.45), tent * Vector3(3.3, 1.5, 2.45), tent * Vector3(3.3, 2.1, 2.42), tent * Vector3(-3.3, 2.1, 2.42), Vector4(0, 1, 6.6, 0), glow * 1.2, stripe)
		walls.pane(tent, Vector4(-3.3, 0, 3.3, 2.1), -2.35, Vector4(0, 2.1, 6.6, 0), Color(1.0, 0.62, 0.30) * 1.5, stripe)
		walls.block(tent, Vector3(-2.6, 0, 0.7), Vector3(2.6, 0.95, 1.3), Color(0.35, 0.16, 0.07), stripe)
		_halo(tent.translated_local(Vector3(0, 1.6, 2.5)), Vector2(2.6, 0.6), 2.2, Color(0.9, 0.42, 0.14) * 0.5, s)
		for k in 4:
			var spot := tent.translated_local(Vector3(-2.1 + k * 1.4, 0, 1.9))
			_plant("person", s, Transform3D(spot.basis.rotated(Vector3.UP, PI).scaled(Vector3.ONE * _rng.randf_range(1.5, 1.75)), spot.origin), Color(1.3, 0.9, 0.6), _rng.randi() % Flora.PEOPLE)
		for k in 5:  # 처마에 단 등
			var bulb := tent.translated_local(Vector3(-2.8 + k * 1.4, 2.0, 2.55))
			_part("bulb", s).pane(bulb, Vector4(-0.08, -0.08, 0.08, 0.08), 0.0, StreetBatch.WHOLE, Color(1.0, 0.75, 0.42) * 6.0)


## 달맞이 시장: 아치 문과 줄줄이 매단 등, 천막 친 가게.
func _market(at: Transform3D) -> void:
	var s := _course.nearest(at.origin) * _course.spacing
	var bulbs := _part("bulb", s)
	var walls := _part("wall", s)
	var arch := at.translated_local(Vector3(0, 0, PLAZA.y * 0.5 - 2.5))
	for x: float in [-7.4, 7.4]:
		walls.block(arch, Vector3(x - 0.45, 0, -0.45), Vector3(x + 0.45, 6.4, 0.45), Color(0.10, 0.02, 0.02), Vector4(StreetArt.Wall.PLASTER, 0.2, 0, 0))
	walls.block(arch, Vector3(-7.9, 5.6, -0.4), Vector3(7.9, 7.6, 0.4), Color(0.16, 0.02, 0.05), Vector4(StreetArt.Wall.PLASTER, 0.2, 0, 0))
	for k in 24:  # 둥근 지붕을 따라 켠 네온
		var a := PI * k / 24.0
		var b := PI * (k + 1) / 24.0
		for ring: Array in [[8.0, Color(1.0, 0.16, 0.36)], [7.6, Color(1.0, 0.62, 0.16)]]:
			var reach: float = ring[0]
			bulbs.quad(arch * Vector3(cos(b) * (reach - 0.10), 7.6 + sin(b) * reach * 0.30, 0.3), arch * Vector3(cos(a) * (reach - 0.10), 7.6 + sin(a) * reach * 0.30, 0.3),
				arch * Vector3(cos(a) * reach, 7.72 + sin(a) * reach * 0.31, 0.3), arch * Vector3(cos(b) * reach, 7.72 + sin(b) * reach * 0.31, 0.3), StreetBatch.WHOLE, ring[1] * 6.0)
	_text(arch.translated_local(Vector3(0, 6.6, 0.45)), "달맞이 시장", 0.0125, Color("fff0b0")).add_to_group("lit")
	_halo(arch.translated_local(Vector3(0, 7.0, 0.35)), Vector2(6.5, 1.0), 3.0, Color(0.5, 0.16, 0.16), s)
	for row in 5:
		for k in 9:
			var x := -7.2 + k * 1.8
			var lamp := arch.translated_local(Vector3(x, 4.6 - 0.5 * sin(PI * k / 8.0), -3.0 - row * 4.6))
			bulbs.pane(lamp, Vector4(-0.17, -0.2, 0.17, 0.2), 0.0, StreetBatch.WHOLE, (Color(1.0, 0.30, 0.10) if (k + row) % 2 else Color(1.0, 0.70, 0.28)) * 4.0)
	for n in 4:
		for side: float in [-1.0, 1.0]:
			var stall := arch.translated_local(Vector3(side * 6.6, 0, -4.0 - n * 5.2))
			var cloth: Color = TUBES[(n + int(side > 0.0) * 2) % 4].srgb_to_linear()
			walls.block(stall, Vector3(-1.7, 0, -1.6), Vector3(1.7, 0.9, 1.6), Color(0.30, 0.17, 0.09), Vector4(StreetArt.Wall.PLASTER, 0.7, 0, 0))
			walls.quad(stall * Vector3(-2.0, 2.3, 2.1), stall * Vector3(2.0, 2.3, 2.1), stall * Vector3(2.0, 2.9, -1.8), stall * Vector3(-2.0, 2.9, -1.8), Vector4(0, 1, 4, 0), cloth * 0.8, Vector4(StreetArt.Wall.STRIPE, 0, 0, 0))
			walls.quad(stall * Vector3(-2.0, 2.05, 2.12), stall * Vector3(2.0, 2.05, 2.12), stall * Vector3(2.0, 2.3, 2.1), stall * Vector3(-2.0, 2.3, 2.1), Vector4(0, 1, 4, 0), cloth, Vector4(StreetArt.Wall.STRIPE, 0, 0, 0))
			bulbs.pane(stall, Vector4(-0.12, 1.9, 0.12, 2.1), 1.7, StreetBatch.WHOLE, Color(1.0, 0.8, 0.5) * 6.0)
		var spot := arch.translated_local(Vector3(_rng.randf_range(-3.5, 3.5), 0, -3.0 - n * 5.0))
		_plant("person", s, Transform3D(Basis(Vector3.UP, _rng.randf_range(0, TAU)).scaled(Vector3.ONE * 1.65), spot.origin), Color(1.3, 0.9, 0.6), _rng.randi() % Flora.PEOPLE)


# ---- 길바닥과 길가 ----

func _lay_floor() -> void:
	var c := _course
	var strips := [[-front, 1], [-11.4, 1], [-8.75, 2], [-8.6, 0], [-5.2, 0], [-1.6, 0], [1.6, 0], [5.2, 0], [8.6, 2], [8.75, 1], [11.4, 1], [front, 1]]
	var row := func(i: int) -> Array:
		return strips.map(func(l: Array) -> Color: return StreetBatch.pack(_on_floor(i * c.spacing, l[0])))
	var now: Array = row.call(0)
	for i in c.span_count():
		var next: Array = row.call(i + 1)
		var s0 := i * c.spacing
		var s1 := s0 + c.spacing
		var floor := _part("ground", s0)
		var cross := 10000.0
		for s in crosswalks:
			if absf(s - s0) < 12.0:
				cross = s
		for k in strips.size() - 1:
			var u0: float = strips[k][0]
			var u1: float = strips[k + 1][0]
			var kind: int = StreetArt.Floor.ROAD if absf(u0 + u1) < 17.0 else (StreetArt.Floor.KERB if absf(u0 + u1) < 17.6 else StreetArt.Floor.PAVING)
			var up := Vector3.ZERO if kind == StreetArt.Floor.ROAD else Vector3.UP * kerb
			# 오른쪽(u0)에서 왼쪽(u1)으로 그린다. 위에서 볼 때 u1 쪽이 왼쪽이다.
			floor.wash(c.edge(i, u1) + up, c.edge(i, u0) + up, c.edge(i + 1, u0) + up, c.edge(i + 1, u1) + up, Vector4(u1, s1, u0, s0), now[k + 1], now[k], next[k], next[k + 1], Vector4(cross, kind, 0, 0))
		for side: float in [-1.0, 1.0]:  # 연석의 옆면
			var a := c.edge(i, side * 8.6)
			var b := c.edge(i + 1, side * 8.6)
			if side < 0.0:
				var swap := a
				a = b
				b = swap
			var tone := StreetBatch.pack(StreetBatch.unpack(now[3 if side < 0.0 else 8]) * 0.8)
			floor.wash(a, b, b + Vector3.UP * kerb, a + Vector3.UP * kerb, Vector4(side * 8.7, s0, side * 8.7, s1), tone, tone, tone, tone, Vector4(cross, StreetArt.Floor.KERB, 0, 0))
		now = next


## 도로 가장자리에서 벽까지의 바닥 충돌체.
func _kerb_body() -> void:
	var c := _course
	var faces := PackedVector3Array()
	for i in c.span_count():
		for side: float in [-1.0, 1.0]:
			var a := c.edge(i, side * c.half_width)
			var b := c.edge(i + 1, side * c.half_width)
			var d := c.edge(i, side * (c.wall_offset + 1.0))
			var e := c.edge(i + 1, side * (c.wall_offset + 1.0))
			faces.append_array([a, b, e, a, e, d])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	WorldBuilder._body(_parent, "asphalt", shape)


## 보도 울타리.
func _fences() -> void:
	var c := _course
	for i in range(0, c.span_count() - 1, 2):
		var s := i * c.spacing
		if crosswalks.any(func(x: float) -> bool: return absf(x - s - c.spacing) < 3.5):
			continue
		for side: float in [-1.0, 1.0]:
			var a := c.edge(i, side * (c.wall_offset + 0.12)) + Vector3.UP * kerb
			var b := c.edge(i + 2, side * (c.wall_offset + 0.12)) + Vector3.UP * kerb
			var light := Color(0.20, 0.21, 0.22) * _on_floor(s, side * 8.7)
			_part("fence", s).quad(a, b, b + Vector3.UP * 0.95, a + Vector3.UP * 0.95, Vector4(s, 0.95, s + c.spacing * 2.0, 0), light)


## 노랗게 물든 가로수. 가로등과 엇갈려 선다.
func _trees() -> void:
	var c := _course
	var side := -1.0
	var s := 20.5
	while s < c.length - 6.0:
		var crowded := crosswalks.any(func(x: float) -> bool: return absf(x - s) < 5.0) or bus_stops.any(func(b: Array) -> bool: return b[1] == side and absf(b[0] - s) < 6.0)
		if not crowded:
			var light := _on_floor(s, side * 10.4)
			_yellow_tree(s, c.place(s, side * 10.4).origin + Vector3.UP * kerb, _rng.randf_range(5.6, 7.2), LEAF * Color(0.25, 0.25, 0.25).lerp(light, 0.65))
		side = -side
		s += 11.5


## 급한 코너 바깥의 화살 표지판.
func _corner_boards() -> void:
	var c := _course
	for bend in _tight_bends():
		var turn := signf(bend.y)
		var s := bend.x - 4.0
		while c.curvature[c.index_at(maxf(s, bend.x + 1.0))] != 0.0 and s < bend.x + 60.0:
			var at := c.place(s, -turn * (c.wall_offset + 1.1))
			at.basis = at.basis * Basis(Vector3.UP, turn * 0.5)
			_arrow_board(at, turn, s)
			s += 5.2


## 울타리 뒤에서 구경하는 사람들.
func _walkers() -> void:
	var c := _course
	var s := 30.0
	while s < c.length - 20.0:
		_onlookers(s, -1.0 if _rng.randf() < 0.5 else 1.0, 3.0, _rng.randi_range(1, 4))
		s += _rng.randf_range(9.0, 19.0)
	for middle: float in [c.start_distance + 14.0, c.finish - 14.0]:
		for side: float in [-1.0, 1.0]:
			_onlookers(middle, side, 14.0, 22)


# ---- 먼 곳 ----

## 지붕 너머로 보이는 높은 건물과 남산서울타워.
func _skyline() -> void:
	var c := _course
	var towers := _part("tower", 0.0)
	var low := Vector2(INF, INF)
	var high := -low
	for p in c.points:
		low = low.min(Vector2(p.x, p.z))
		high = high.max(Vector2(p.x, p.z))
	for n in 260:
		var p := Vector3(_rng.randf_range(low.x - 260.0, high.x + 260.0), 0, _rng.randf_range(low.y - 260.0, high.y + 260.0))
		if not _far_from_road(p, 74.0) or (absf(p.x) < 60.0 and p.z < -300.0):  # 남산타워를 가리지 않는다
			continue
		var half := Vector3(_rng.randf_range(9.0, 15.0), 0, _rng.randf_range(9.0, 15.0))
		var tall := Vector3.UP * _rng.randf_range(34.0, 92.0)
		var tone := Color(0.0045, 0.0042, 0.0075) * _rng.randf_range(0.8, 1.6)
		towers.block(Transform3D(Basis(Vector3.UP, _rng.randf_range(0, TAU)), p), -half, half + tall, tone, Vector4(StreetArt.Wall.FAR, _rng.randf(), 0, 0))
	var b := MeshBatch.new()
	var foot := Vector3(0, 0, -1400)
	KoreaProps.round_hill(b, foot, Vector2(330, 260), 150.0, Color("141a2a"), _rng)
	KoreaLandmarks.namsan_tower(b, foot + Vector3.UP * 148.0)
	var node := b.commit(_parent, StreetArt.beacon())
	node.layers = 1 | StreetMirror.SEEN
	placed.append(["남산서울타워", -1.0])
