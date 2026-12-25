class_name MountainScenery
extends CourseScenery
## 단풍 고갯길과 탄광 산길의 풍경. 도로 높이를 따라 산비탈을 만들고 나무와 마을, 탄광을 얹는다.

const CELL := 10.0
const MARGIN := 240.0
const REACH := 130.0
const COARSE := 40.0
## 도로에서 이보다 가까운 나무만 입체로 세우고, 먼 나무는 그림으로 대신한다.
const NEAR_TREES := 46.0

const THEMES := {
	"autumn": {
		"grass": "8f8c3f", "earth": "a9814f", "banner": "c8402b", "relief": 46.0,
		"slope": ["b5652c", "a8792f", "8b8238", "bf5530"], "rock": "8d867a",
		"ridge": [["b4562e", "b9792f", "8f7d3a"], ["a77452", "9d8558"], ["9c8f86", "8f979c"]],
		"trees": [["maple", "e0452b"], ["maple", "ee7f2d"], ["maple", "f2b733"], ["maple", "c23a2e"], ["maple", "e89a35"], ["pine", "ffffff"]],
		"terrace": "d9ac3c", "village": [140.0, 222.0], "terraces": [1024.0, 1116.0, 1.0], "landmarks": 4,
	},
	"coal": {
		"grass": "66774a", "earth": "766a5c", "banner": "2f5f8a", "relief": 56.0,
		"slope": ["55703f", "4b6840", "63774a", "5a6b45"], "rock": "7c7a74",
		"ridge": [["41644a", "4d6f4b", "3b5c4b"], ["587a68", "64836d"], ["7c98a0", "88a3a9"]],
		"trees": [["spruce", "ffffff"], ["spruce", "e0f0dc"], ["pine", "ffffff"], ["birch", "b9d765"], ["spruce", "c9dcc8"]],
		"terrace": "67994a", "village": [140.0, 205.0], "terraces": [1036.0, 1120.0, -1.0], "landmarks": 4,
	},
	"jeju": {
		"grass": "7fa246", "earth": "6b5344", "banner": "e07b28", "relief": 30.0,
		"slope": ["6d9a3e", "7fa84a", "5d8a3c", "93b04f"], "rock": "4d4a49",
		"ridge": [["5f9448", "6fa152", "578a48"], ["6f9f72", "7dab7c"], ["86aeb0", "93b8ba"]],
		"trees": [["pine", "ffffff"], ["birch", "8fc04a"], ["spruce", "e8ffd8"], ["birch", "a9d05c"], ["maple", "ffc6d6"]],
		"terrace": "f2d02c", "village": [140.0, 222.0], "terraces": [1010.0, 1120.0, -1.0], "landmarks": 5,
	},
}
const TUNNEL := [768.0, 852.0]


class Pad:
	var center: Vector3
	var radius: float


var _theme := {}
var _spots: Array = []  # [거리, 왼쪽 offset]
var _pads: Array[Pad] = []
var _distance := PackedFloat32Array()
var _near := PackedInt32Array()
var _heights := PackedFloat32Array()
var _temple := Vector2.ZERO
var _mine := Vector2.ZERO
var _tower := Vector2.ZERO


func _build() -> void:
	_theme = THEMES[_course.scenery]
	_grass = Color(str(_theme["grass"]))
	_earth = Color(str(_theme["earth"]))
	_banner = Color(str(_theme["banner"]))
	_rock = Color(str(_theme["rock"]))
	_lay_grid(CELL, MARGIN)
	_choose_spots()
	_measure_ground()
	_shoulders()
	_terrain()
	_terraces()
	_trees()
	_famous_places()
	if _is_coal():
		_miners_village()
		_mine_works()
		_coal_train(1066.0)
		_tunnel()
	elif _is_jeju():
		_village(_theme["village"][0], _theme["village"][1])
		_street_trees()
		_stone_grandfathers()
		placed.append(["유채꽃밭", _theme["terraces"][0]])
	else:
		_village(_theme["village"][0], _theme["village"][1])
		_temple_grounds()
		_cable_car(1712.0)
		_street_trees()
	_lamps(_theme["village"][0] - 80.0, _theme["village"][1] + 40.0)
	_lamps(_course.finish - 130.0, _course.finish + 60.0)
	_roadside()
	_barriers()
	_spectators()
	_gates()
	_ridges()


func _is_coal() -> bool:
	return _course.scenery == "coal"


func _is_jeju() -> bool:
	return _course.scenery == "jeju"


func _height(k: int) -> float:
	return _heights[k]


## 길가에서 limit만큼 트인 자리를 찾는다. used에 있는 자리와는 gap 이상 떨어진다.
func _open_spots(offset: float, limit: float, gap: float, used: Array) -> Array:
	var found: Array = []
	var s := 260.0
	while s < _course.finish - 40.0:
		for side: float in [-1.0, 1.0]:
			var p := _course.place(s, side * offset).origin
			if _reserved(s, side, offset) or not _far_from_road(p, limit):
				continue
			if used.all(func(u: Vector2) -> bool: return _course.place(u.x, u.y).origin.distance_to(p) > gap):
				found.append(Vector2(s, side * offset))
		s += 30.0
	return found


func _reserved(s: float, side: float, offset: float) -> bool:
	var rice: Array = _theme["terraces"]
	if side == rice[2] and s > rice[0] - 40.0 and s < rice[1] + 40.0:
		return true
	return _is_coal() and s > TUNNEL[0] - 50.0 and s < TUNNEL[1] + 50.0 and offset < 100.0


func _choose_spots() -> void:
	var village: Array = _theme["village"]
	var s: float = village[0] - 10.0
	while s <= village[1] + 20.0:
		_level(Vector2(s, -40.0), 25.0)
		s += 20.0
	var used: Array = []
	# 절과 탄광은 언제나 같은 자리, 랜드마크는 판마다 다른 자리
	if _is_coal():
		_mine = _open_spots(70.0, 52.0, 0.0, [])[0]
		used.append(_mine)
		_level(_mine, 44.0)
	elif not _is_jeju():
		var places := _open_spots(46.0, 38.0, 0.0, [])
		_temple = places[places.size() / 3]
		used.append(_temple)
		_level(_temple, 28.0)
		var far := _shuffled(_open_spots(200.0, 150.0, 150.0, used))
		if not far.is_empty():
			_tower = far[0]
			used.append(_tower)
	for spot: Vector2 in _shuffled(_open_spots(38.0, 31.0, 0.0, [])):
		if _spots.size() == int(_theme["landmarks"]):
			break
		var here := _course.place(spot.x, spot.y).origin
		if used.all(func(u: Vector2) -> bool: return _course.place(u.x, u.y).origin.distance_to(here) > 130.0):
			_spots.append(spot)
			used.append(spot)
			_level(spot, 17.0)


## 건물이 설 자리를 도로 높이로 고른다.
func _level(at: Vector2, radius: float) -> void:
	var pad := Pad.new()
	pad.center = _course.place(at.x, at.y).origin + Vector3.DOWN * 0.7
	pad.radius = radius
	_pads.append(pad)


## 격자마다 가까운 도로를 찾고, 산비탈의 높이를 정한다.
func _measure_ground() -> void:
	var total := _columns * _rows
	_distance.resize(total)
	_distance.fill(INF)
	_near.resize(total)
	_heights.resize(total)
	var span := ceili(REACH / CELL)
	for i in range(0, _course.size(), 3):
		var p := _course.points[i]
		var gx := (p.x - _origin.x) / CELL
		var gz := (p.z - _origin.y) / CELL
		for z in range(maxi(int(gz) - span, 0), mini(int(gz) + span + 1, _rows)):
			var dz := (z - gz) * CELL
			for x in range(maxi(int(gx) - span, 0), mini(int(gx) + span + 1, _columns)):
				var dx := (x - gx) * CELL
				var d := dx * dx + dz * dz
				var k := z * _columns + x
				if d < _distance[k]:
					_distance[k] = d
					_near[k] = i
	for k in total:
		_distance[k] = sqrt(_distance[k]) if _distance[k] < REACH * REACH else INF

	var wide := _coarse_heights()
	var coarse_columns := ceili(_columns * CELL / COARSE) + 2
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 1.0 / 210.0
	noise.fractal_octaves = 3
	for z in _rows:
		for x in _columns:
			var k := z * _columns + x
			var fx := x * CELL / COARSE
			var fz := z * CELL / COARSE
			var a := int(fz) * coarse_columns + int(fx)
			var tx := fx - int(fx)
			var base := lerpf(lerpf(wide[a], wide[a + 1], tx), lerpf(wide[a + coarse_columns], wide[a + coarse_columns + 1], tx), fz - int(fz))
			var d := minf(_distance[k], 300.0)
			var rough := noise.get_noise_2d(x * CELL, z * CELL) * 1.3 + 0.5
			_heights[k] = base + float(_theme["relief"]) * rough * smoothstep(17.0, 120.0, d)
	for pad in _pads:
		var reach := ceili(pad.radius * 1.7 / CELL)
		var c := _cell(pad.center)
		for z in range(maxi(c / _columns - reach, 0), mini(c / _columns + reach + 1, _rows)):
			for x in range(maxi(c % _columns - reach, 0), mini(c % _columns + reach + 1, _columns)):
				var k := z * _columns + x
				var away := Vector2(_origin.x + x * CELL - pad.center.x, _origin.y + z * CELL - pad.center.z).length()
				_heights[k] = lerpf(pad.center.y, _heights[k], smoothstep(pad.radius, pad.radius * 1.7, away))
	for k in total:
		if _distance[k] < 90.0:
			var road := _course.points[_near[k]].y
			var level := _terrace_level(k)
			if level >= 0:
				_heights[k] = road - 2.2 + level * 1.3
			_heights[k] = lerpf(road - 0.9, _heights[k], smoothstep(12.0, 30.0, _distance[k]))


## 도로 높이를 거리로 가중 평균한 넓은 지형. 듬성듬성 계산해 불러오는 시간을 줄인다.
func _coarse_heights() -> PackedFloat32Array:
	var columns := ceili(_columns * CELL / COARSE) + 2
	var rows := ceili(_rows * CELL / COARSE) + 2
	var result := PackedFloat32Array()
	result.resize(columns * rows)
	for z in rows:
		for x in columns:
			var at := Vector2(_origin.x + x * COARSE, _origin.y + z * COARSE)
			var sum := 0.0
			var weight := 0.0
			for i in range(0, _course.size(), 10):
				var p := _course.points[i]
				var w := 1.0 / (at.distance_squared_to(Vector2(p.x, p.z)) + 100.0)
				w *= w
				sum += p.y * w
				weight += w
			result[z * columns + x] = sum / weight
	return result


## 계단 논밭 위의 칸이면 몇 번째 단인지, 아니면 -1.
func _terrace_level(k: int) -> int:
	var rice: Array = _theme["terraces"]
	var s := _near[k] * _course.spacing
	if s < rice[0] or s > rice[1] or _distance[k] < 15.0 or _distance[k] > 66.0:
		return -1
	var p := Vector3(_origin.x + (k % _columns) * CELL, 0, _origin.y + (k / _columns) * CELL)
	if signf(_course.locate(p, _near[k]).y) != rice[2]:
		return -1
	return int((_distance[k] - 15.0) / 10.0)


func _terrain() -> void:
	var tones: Array = _theme["slope"].map(func(c: String) -> Color: return Color(c))
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 1.0 / 70.0
	var colors := PackedColorArray()
	colors.resize(_columns * _rows)
	for z in _rows:
		for x in _columns:
			var k := z * _columns + x
			var t := clampf(noise.get_noise_2d(x * CELL, z * CELL) * 1.6 + 0.5, 0.0, 0.999) * (tones.size() - 1)
			var wild: Color = (tones[int(t)] as Color).lerp(tones[int(t) + 1], t - int(t))
			colors[k] = _grass.lerp(wild, smoothstep(16.0, 42.0, minf(_distance[k], 300.0)))
	_commit_ground(_heights, colors)


## 계단처럼 올라가는 다랑논(단풍 고갯길)이나 고랭지 배추밭(탄광 산길).
func _terraces() -> void:
	var rice: Array = _theme["terraces"]
	var side: float = rice[2]
	var tone := Color(str(_theme["terrace"]))
	var b := _batch(_solid, rice[0])
	var first := _course.index_at(rice[0])
	var last := _course.index_at(rice[1])
	for level in 5:
		for i in range(first, last, 4):
			var j := mini(i + 4, last)
			var up := Vector3.UP * (level * 1.3 - 0.35)
			var near := side * (15.0 + level * 10.0)
			var far := side * (24.6 + level * 10.0)
			var a := _course.edge(i, near) + up
			var c := _course.edge(j, near) + up
			b.quad(a, c, _course.edge(j, far) + up, _course.edge(i, far) + up, tone.darkened(0.06 * ((i / 4 + level) % 2)))
			b.quad(a, c, c + Vector3.DOWN * 2.4, a + Vector3.DOWN * 2.4, KoreaProps.STONE.darkened(0.1 * ((i / 4) % 2)))
			if _is_coal():  # 배추 이랑
				for row in 4:
					var o := near + side * (1.4 + row * 2.2)
					b.quad(_course.edge(i, o) + up + Vector3.UP * 0.35, _course.edge(j, o) + up + Vector3.UP * 0.35, _course.edge(j, o + 0.9) + up, _course.edge(i, o + 0.9) + up, Color("8ab55c"))
		if not _is_coal() and not _is_jeju() and level < 3:  # 허수아비
			var at := _course.place(lerpf(rice[0], rice[1], 0.3 + 0.2 * level), side * (19.0 + level * 10.0)).translated(Vector3.UP * (level * 1.3 - 0.35))
			b.box(at.translated_local(Vector3(0, 1.0, 0)), Vector3(0.12, 2.0, 0.12), KoreaProps.WOOD)
			b.box(at.translated_local(Vector3(0, 1.45, 0)), Vector3(1.8, 0.5, 0.2), KoreaProps.OBANG[level])
			b.cone(at * Vector3(0, 1.9, 0), 0.6, 0.45, 8, Color("d8b56a"), 0.2)


func _trees() -> void:
	var kinds: Array = _theme["trees"]
	for z in range(1, _rows - 1):
		for x in range(1, _columns - 1):
			var k := z * _columns + x
			var d := _distance[k]
			if d < 21.0 or d == INF or _rng.randf() > lerpf(0.95, 0.45, d / REACH) or _terrace_level(k) >= 0:
				continue
			var p := Vector3(_origin.x + x * CELL + _rng.randf_range(-4, 4), 0, _origin.y + z * CELL + _rng.randf_range(-4, 4))
			var s := _near[k] * _course.spacing
			if _cleared(p, s, d):
				continue
			p.y = _ground(p) - 0.4
			var kind: Array = kinds[_rng.randi() % kinds.size()]
			var tall := _rng.randf_range(6.5, 10.5) * (1.2 if kind[0] == "spruce" else 1.0)
			var tint := Color(str(kind[1])).darkened(_rng.randf_range(0.0, 0.18))
			if d < NEAR_TREES:
				_plant_at(kind[0], s, p, tall, tint)
				if _rng.randf() < 0.5:  # 나무 밑의 덤불
					var bush := p + Vector3(_rng.randf_range(-4, 4), 0, _rng.randf_range(-4, 4))
					bush.y = _ground(bush) - 0.55
					if _far_from_road(bush, 15.0):
						_plant_at("birch" if _is_coal() else "maple", s, bush, _rng.randf_range(1.6, 2.6), Color("6f8f45") if _is_coal() else tint.darkened(0.1))
			else:
				_plant_far(kind[0], s, p, tall, tint)


## 건물 터이거나, 랜드마크를 가리는 자리인지.
func _cleared(p: Vector3, s: float, d: float) -> bool:
	for pad in _pads:
		if Vector2(p.x - pad.center.x, p.z - pad.center.z).length() < pad.radius + 5.0:
			return true
	for spot: Vector2 in _spots:
		if s > spot.x - 60.0 and s < spot.x + 12.0 and d < 50.0 and signf(_course.locate(p, _course.index_at(s)).y) == signf(spot.y):
			return true
	return _is_coal() and s > TUNNEL[0] - 8.0 and s < TUNNEL[1] + 8.0 and d < 34.0


## 격자 사이를 이어 구한 땅 높이.
func _ground(p: Vector3) -> float:
	var fx := clampf((p.x - _origin.x) / CELL, 0.0, _columns - 1.01)
	var fz := clampf((p.z - _origin.y) / CELL, 0.0, _rows - 1.01)
	var k := int(fz) * _columns + int(fx)
	var tx := fx - int(fx)
	return lerpf(lerpf(_heights[k], _heights[k + 1], tx), lerpf(_heights[k + _columns], _heights[k + _columns + 1], tx), fz - int(fz))


func _famous_places() -> void:
	var places := _shuffled(KoreaLandmarks.mountain())
	for i in _spots.size():
		var spot: Vector2 = _spots[i]
		var at := _beside(spot.x, spot.y)
		at.basis = at.basis * Basis(Vector3.UP, -0.6 * signf(spot.y))
		var batch := _batch(_solid, spot.x)
		_floodlit(batch, (places[i][1] as Callable).bind(batch, at))
		_tourist_sign(spot.x - 48.0, places[i][0])
		placed.append([places[i][0], spot.x])
	if _tower != Vector2.ZERO:
		var p := _course.place(_tower.x, _tower.y).origin
		var b := MeshBatch.new()
		var foot := _ground(p)
		var hill := MeshBatch.new()
		KoreaProps.round_hill(hill, Vector3(p.x, foot - 14.0, p.z), Vector2(120, 120), 62.0, Color("b0602e"), _rng)
		hill.commit(_parent, SurfaceArt.ground(_rock, 0.05))
		_floodlit(b, KoreaLandmarks.namsan_tower.bind(b, Vector3(p.x, foot + 46.0, p.z)))
		b.commit(_parent, SurfaceArt.solid())
		_tourist_sign(maxf(_tower.x - 140.0, 250.0), "남산타워")
		placed.append(["남산타워", _tower.x])


## 유채꽃밭 앞과 마을 어귀에 늘어선 돌하르방.
func _stone_grandfathers() -> void:
	var rice: Array = _theme["terraces"]
	for from: float in [_theme["village"][1] + 26.0, rice[0] - 44.0]:
		for i in 6:
			var side := -1.0 if i % 2 else 1.0
			var at := _course.place(from + (i / 2) * 9.0, side * (_course.wall_offset + 3.4))
			var small := Transform3D(Basis(Vector3.UP, _course.headings[_course.index_at(from)] + side * 0.5).scaled(Vector3.ONE * 0.42), at.origin + Vector3.DOWN * 0.4)
			KoreaLandmarks.dolhareubang(_batch(_solid, from), small)


## 은행나무(제주에서는 벚나무) 가로수. 아스팔트 구간 양쪽에 줄지어 선다.
func _street_trees() -> void:
	var s := 60.0
	while s < _course.length - 20.0:
		if _course.surfaces[_course.index_at(s)] == "asphalt":
			for side: float in [-1.0, 1.0]:
				var at := _course.place(s, side * (_course.wall_offset + 3.0))
				if _far_from_road(at.origin, _course.wall_offset + 2.0) and not _cleared(at.origin, s, 12.0):
					_plant_at("maple", s, at.origin + Vector3.DOWN * 0.3, _rng.randf_range(6.2, 7.8), Color("ffb9cc" if _is_jeju() else "ffd23a").darkened(_rng.randf_range(0.0, 0.1)))
		s += 13.0


func _roadside() -> void:
	var c := _course
	_verge(10.0, c.length - 10.0, _grass, 0.22)
	for stretch: Array in [[c.start_distance + 24.0, 70.0], [c.finish - 80.0, 75.0]]:
		for i in int(stretch[1] / 9.0):
			for side: float in [-1.0, 1.0]:
				var d: float = stretch[0] + i * 9.0
				KoreaProps.banner_flag(_batch(_solid, d), c.place(d, side * (c.wall_offset + 1.4)), i + int(side))
	if _is_coal():
		_road_sign(262.0, "검은골 탄광  1.5\n바람재  2")
		_road_sign(1150.0, "고랭지 배추밭\n검은골 역  0.4")
		_road_sign(1900.0, "안개마을  0.5")
		_cloth(150.0, "광부의 길, 랠리의 길", Color("2a62b8"))
		_cloth(2190.0, "마지막 직선! 밟아!", Color("c9352b"))
	elif _is_jeju():
		_road_sign(300.0, "감귤마을  0.6\n바람오름  1.5")
		_road_sign(940.0, "유채꽃길")
		_road_sign(1850.0, "숨비소리 해변  2")
		_cloth(150.0, "혼저옵서예!", Color("e07b28"))
		_cloth(2230.0, "끝까지 밟아라!", Color("2f8f56"))
	else:
		_road_sign(300.0, "단풍재  1.2\n솔바람 절  0.7")
		_road_sign(1010.0, "다랑논 전망대")
		_road_sign(1900.0, "은행나무길  0.4")
		_cloth(150.0, "단풍 축제 환영합니다", Color("c9352b"))
		_cloth(2270.0, "끝까지 밟아라!", Color("2a62b8"))


## 산사: 대웅전, 석등, 석탑과 길가의 연등.
func _temple_grounds() -> void:
	var s := _temple.x
	var side := signf(_temple.y)
	var b := _batch(_solid, s)
	KoreaLandmarks.temple_hall(b, _beside(s, side * 56.0))
	KoreaLandmarks.stone_lantern(b, _beside(s - 4.0, side * 38.0))
	KoreaLandmarks.stone_lantern(b, _beside(s + 6.0, side * 38.0))
	KoreaProps.pavilion(b, _beside(s + 20.0, side * 34.0))
	for i in 12:
		var at := _course.place(s - 48.0 + i * 8.0, side * (_course.wall_offset + 1.8))
		b.box(at.translated_local(Vector3(0, 1.7, 0)), Vector3(0.1, 3.4, 0.1), KoreaProps.WOOD)
		var lantern := at * Vector3(0, 2.6, 0)
		b.cone(lantern, 0.42, 0.42, 8, KoreaProps.OBANG[i % 3], 0.5)
		b.cone(lantern, 0.42, -0.42, 8, KoreaProps.OBANG[i % 3].darkened(0.1), 0.5)
	_tourist_sign(s - 62.0, "솔바람 절")


## 도로 위를 가로지르는 케이블카.
func _cable_car(distance: float) -> void:
	var b := _batch(_solid, distance)
	var here := _course.place(distance, 0.0)
	here.basis = Basis(Vector3.UP, _course.headings[_course.index_at(distance)])
	for x: float in [-75.0, 75.0]:
		var foot := here * Vector3(x, 0, 0)
		var y := _ground(foot)
		b.box(Transform3D(here.basis, Vector3(foot.x, (y + here.origin.y + 26.0) / 2.0, foot.z)), Vector3(1.6, here.origin.y + 26.0 - y, 1.6), Color("c8ccd0"))
		b.box(here.translated_local(Vector3(x, 26.0, 0)), Vector3(1.4, 0.8, 9.0), Color("8f979e"))
	for z: float in [-3.6, 3.6]:
		b.box(here.translated_local(Vector3(0, 25.6, z)), Vector3(150.0, 0.12, 0.12), Color("2c3036"))
		var cabin := here.translated_local(Vector3(-14.0 if z < 0 else 22.0, 22.6, z))
		b.box(cabin.translated_local(Vector3(0, 1.9, 0)), Vector3(0.2, 2.4, 0.2), Color("2c3036"))
		b.box(cabin, Vector3(4.6, 2.6, 2.6), KoreaProps.DANCHEONG_RED if z < 0 else Color("e8b92f"))
		b.box(cabin.translated_local(Vector3(0, 0.35, 0)), Vector3(4.66, 1.0, 2.66), Color("2a3f52"))


## 탄광 사택: 똑같이 생긴 낮은 집이 줄지어 있다.
func _miners_village() -> void:
	var span: Array = _theme["village"]
	var roofs := [Color("3a6f97"), Color("8a4636"), Color("4c7a62")]
	var s: float = span[0]
	while s < span[1] + 10.0:
		for row in 3:
			KoreaProps.village_house(_batch(_solid, s), _beside(s, -24.0 - row * 13.0), Vector3(9.5, 2.5, 5.0), roofs[row])
		s += 13.0


## 권양탑, 선탄장, 저탄장.
func _mine_works() -> void:
	var b := _batch(_solid, _mine.x)
	var at := _beside(_mine.x, _mine.y)
	KoreaLandmarks.mine_headframe(b, at)
	KoreaLandmarks.coal_plant(b, at.translated_local(Vector3(26, 0, 6)))
	for i in 6:
		var p := at * Vector3(-30 + i * 9.0, 0, 26 - 5.0 * (i % 2))
		b.cone(p, 6.5 - 0.6 * (i % 3), 4.6 - 0.5 * (i % 2), 10, Color("26262a"), 0.06)
	_tourist_sign(_mine.x - 60.0, "검은골 탄광")
	placed.append(["검은골 탄광", _mine.x])


## 도로 위 철교를 건너는 석탄 열차.
func _coal_train(distance: float) -> void:
	var b := _batch(_solid, distance)
	var at := _course.place(distance, 0.0)
	at.basis = Basis(Vector3.UP, _course.headings[_course.index_at(distance)] + 0.25)
	var steel := Color("7b3f2e")
	b.box(at.translated_local(Vector3(0, 8.4, 0)), Vector3(170, 0.8, 4.4), steel)
	for z: float in [-2.2, 2.2]:
		b.box(at.translated_local(Vector3(0, 9.2, z)), Vector3(170, 1.6, 0.25), steel.darkened(0.15))
	for x: float in [-78.0, -58.0, -36.0, -14.0, 14.0, 36.0, 58.0, 78.0]:
		var foot := at * Vector3(x, 0, 0)
		var y := minf(_ground(foot), at.origin.y + 7.0) - 1.0
		b.box(Transform3D(at.basis, Vector3(foot.x, (y + at.origin.y + 8.0) / 2.0, foot.z)), Vector3(2.0, at.origin.y + 8.0 - y, 4.0), KoreaProps.STONE)
	for i in 8:
		var wagon := at.translated_local(Vector3(-46.0 + i * 11.5, 11.0, 0))
		if i == 7:
			b.box(wagon.translated_local(Vector3(0, 0.6, 0)), Vector3(10.4, 3.4, 3.0), Color("2a62b8"))
			b.box(wagon.translated_local(Vector3(2.5, 1.1, 0)), Vector3(3.0, 1.1, 3.06), Color("1f2d3a"))
			b.box(wagon.translated_local(Vector3(0, -0.4, 0)), Vector3(10.5, 0.4, 3.06), Color("e8b92f"))
		else:
			b.box(wagon, Vector3(10.4, 2.2, 3.0), Color("5c6066") if i % 2 else Color("6b5a4c"))
			b.box(wagon.translated_local(Vector3(0, 1.3, 0)), Vector3(9.4, 0.7, 2.4), Color("1f1f23"))
	placed.append(["석탄 열차", distance])


## 산을 뚫고 지나는 짧은 터널. 그림자를 드리워 안이 어두워진다.
func _tunnel() -> void:
	var c := _course
	roofs = [TUNNEL]
	var b := MeshBatch.new()
	var lamps := MeshBatch.new()
	var w := c.wall_offset + 0.5
	var ring := [Vector2(-w, -0.4), Vector2(-w, 3.4), Vector2(-w * 0.72, 5.8), Vector2(0, 6.8), Vector2(w * 0.72, 5.8), Vector2(w, 3.4), Vector2(w, -0.4)]
	var hill := [Vector2(-w - 24, -3), Vector2(-w - 9, 6.0), Vector2(0, 10.5), Vector2(w + 9, 6.0), Vector2(w + 24, -3)]
	var first := c.index_at(TUNNEL[0])
	var last := c.index_at(TUNNEL[1])
	var at := func(i: int, p: Vector2) -> Vector3: return c.edge(i, -p.x) + Vector3.UP * p.y
	for i in range(first, last, 2):
		var j := mini(i + 2, last)
		for k in ring.size() - 1:
			b.quad(at.call(i, ring[k]), at.call(j, ring[k]), at.call(j, ring[k + 1]), at.call(i, ring[k + 1]), Color("6f6a60").darkened(0.08 * ((i / 2) % 2)))
		for k in hill.size() - 1:
			b.quad(at.call(i, hill[k]), at.call(j, hill[k]), at.call(j, hill[k + 1]), at.call(i, hill[k + 1]), Color("55703f").darkened(0.06 * ((i / 2 + k) % 2)))
		if (i - first) % 6 == 0:
			for x: float in [-w * 0.7, w * 0.7]:
				lamps.box(c.place(i * c.spacing, x).translated(Vector3.UP * 5.55), Vector3(0.5, 0.14, 1.6), Color("ffe6a0"))
	# 입구의 콘크리트 벽
	for i: int in [first, last]:
		for k in ring.size() - 1:
			var t0 := k / float(ring.size() - 1) * (hill.size() - 1)
			var t1 := (k + 1) / float(ring.size() - 1) * (hill.size() - 1)
			var o0: Vector2 = (hill[int(t0)] as Vector2).lerp(hill[mini(int(t0) + 1, hill.size() - 1)], t0 - int(t0))
			var o1: Vector2 = (hill[int(t1)] as Vector2).lerp(hill[mini(int(t1) + 1, hill.size() - 1)], t1 - int(t1))
			b.quad(at.call(i, ring[k]), at.call(i, ring[k + 1]), at.call(i, o1), at.call(i, o0), CONCRETE.darkened(0.12))
	b.commit(_parent, SurfaceArt.solid(), true)
	lamps.commit(_parent, MeshBatch.paint(true))
	var sign_at := c.place(TUNNEL[0] - 0.5, 0.0)
	_text(sign_at.translated_local(Vector3(0, 8.0, 0)), "검은골 터널", 0.011, Color("26323c"))


## 멀리 겹쳐 보이는 산줄기. 단풍 고갯길에는 바위 봉우리, 탄광 산길에는 풍력발전기가 선다.
func _ridges() -> void:
	var b := MeshBatch.new()
	var hills := MeshBatch.new()
	var middle := _origin + Vector2(_columns, _rows) * CELL / 2.0
	var half := Vector2(_columns, _rows) * CELL / 2.0
	var top := 0.0
	for p in _course.points:
		top = maxf(top, p.y)
	for layer in 3:
		var tones: Array = _theme["ridge"][layer]
		var count := 20 + layer * 2
		for i in count:
			var angle := TAU * (i + 0.5 * (layer % 2)) / count
			var r := _rng.randf_range(170, 250) + layer * 50.0
			var reach := half + Vector2.ONE * (40.0 + layer * 230.0)
			var at := Vector3(middle.x + cos(angle) * reach.x * 1.12, -12, middle.y + sin(angle) * reach.y * 1.05)
			KoreaProps.round_hill(hills, at, Vector2(r, r), r * _rng.randf_range(0.38, 0.5) + top + layer * 48.0, Color(str(tones[i % tones.size()])), _rng)
	var ahead := middle.y - half.y
	if _is_coal():
		for i in 9:
			var side := i % 3
			var foot: Vector3 = [
				Vector3(middle.x - half.x * 0.7 + i * half.x * 0.17, top + 78.0, ahead - 60.0),
				Vector3(middle.x - half.x - 70.0, top + 70.0, middle.y - half.y * 0.5 + i * 60.0),
				Vector3(middle.x + half.x + 70.0, top + 70.0, middle.y - half.y * 0.6 + i * 70.0)][side]
			_wind_turbine(b, foot, i)
		placed.append(["바람재 풍력발전", 0.0])
	elif _is_jeju():
		KoreaLandmarks.hallasan(b, Vector3(middle.x + half.x * 0.3, top - 6.0, ahead - 1250.0), 1150.0, _rng)
		placed.append(["한라산", 0.0])
	else:
		KoreaLandmarks.rock_ridge(b, Vector3(middle.x - half.x * 0.2, top + 40.0, ahead - 120.0), _rng)
		placed.append(["설악산 바위 봉우리", 0.0])
	hills.commit(_parent, SurfaceArt.ground(_rock.lerp(Color(str(_theme["ridge"][1][0])), 0.6), 0.022))
	b.commit(_parent, SurfaceArt.solid())


func _wind_turbine(b: MeshBatch, foot: Vector3, i: int) -> void:
	b.cone(foot + Vector3.DOWN * 40.0, 2.6, 105.0, 8, Color("eef0f0"), 0.5)
	var rotor := MeshBatch.new()
	for k in 3:
		var turn := Basis(Vector3.BACK, TAU * k / 3.0)
		rotor.quad(turn * Vector3(-1.2, 1.0, 0), turn * Vector3(1.4, 1.0, 0), turn * Vector3(0.4, 34.0, 0), turn * Vector3(-0.3, 34.0, 0), Color("f7f8f8"))
	rotor.box(Transform3D(Basis.IDENTITY, Vector3(0, 0, -2.5)), Vector3(2.6, 2.6, 6.0), Color("dfe3e4"))
	var node := rotor.commit(_parent, MeshBatch.paint())
	node.position = foot + Vector3(0, 65.0, 3.4)
	node.rotation.z = i * 0.7
	var spin := node.create_tween().set_loops()
	spin.tween_property(node, "rotation:z", TAU, 5.0 + 0.3 * i).as_relative()
