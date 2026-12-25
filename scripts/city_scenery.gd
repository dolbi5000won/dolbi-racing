class_name CityScenery
extends CoastScenery
## 한강 도심길의 풍경. 왼쪽은 한강과 강 건너 아파트 숲, 오른쪽은 빌딩 거리다. 땅과 물은 해안길의 것을 빌려 쓴다.

const TONES: Array[Color] = [Color("c9c4b8"), Color("a9b4bb"), Color("b8a58e"), Color("8f9aa3"), Color("d6d2c9"), Color("a88f80"), Color("7f8d99")]
const SIGNS: Array[Color] = [Color("d8402f"), Color("2a62b8"), Color("2f8f56"), Color("e8a520"), Color("8a3fa0"), Color("e06a2a")]
## 줄마다 [도로에서의 거리, 가장 낮은 층수, 가장 높은 층수].
const ROWS := [[33.0, 3, 6], [62.0, 6, 11], [95.0, 9, 15], [132.0, 11, 18]]

var _built: Array[Vector3] = []


func _build() -> void:
	_grass = Color("8b9d62")
	_earth = Color("a39c8e")
	_banner = Color("2a62b8")
	_bank = Color("8f9a6c")
	_inland = Color("a5a49d")
	_measure_ground()
	_pick_places()
	_shoulders()
	_terrain()
	_sea()
	_landmarks()
	_blocks()
	_far_bank()
	_street()
	_barriers()
	_spectators()
	_gates()


## 문화재 세 곳의 자리를 먼저 정해 빌딩이 가리지 않게 한다.
func _pick_places() -> void:
	var open: Array = []
	var s := 260.0
	while s < _course.finish - 60.0:
		if _far_from_road(_course.place(s, LANDMARK_OFFSET).origin, 31.0):
			open.append(s)
		s += 30.0
	for at: float in _shuffled(open):
		if _spots.size() < 3 and _spots.all(func(o: float) -> bool: return absf(o - at) > 320.0):
			_spots.append(at)


func _landmarks() -> void:
	var gates := [KoreaLandmarks.roadside()[0], KoreaLandmarks.roadside()[1], KoreaLandmarks.roadside()[4]]
	gates = _shuffled(gates)
	for i in _spots.size():
		var at := _beside(_spots[i], LANDMARK_OFFSET)
		at.basis = at.basis * Basis(Vector3.UP, 0.6)
		var b := _batch(_solid, _spots[i])
		_floodlit(b, (gates[i][1] as Callable).bind(b, at))
		_built.append(at.origin)
		_tourist_sign(_spots[i] - 48.0, gates[i][0])
		placed.append([gates[i][0], _spots[i]])
	var towers := _shuffled(["남산타워", "잠실 롯데월드타워"])
	var used: Array[Vector3] = []
	var spots: Array = []
	for k in 12:
		spots.append(380.0 + k * 150.0)
	for s: float in _shuffled(spots):
		var p := _course.place(s, -235.0).origin
		if towers.is_empty() or not _far_from_road(p, 180.0) or used.any(func(o: Vector3) -> bool: return o.distance_to(p) < 330.0):
			continue
		var title: String = towers.pop_back()
		var b := MeshBatch.new()
		if title == "남산타워":
			var hill := MeshBatch.new()
			KoreaProps.round_hill(hill, Vector3(p.x, LAND_Y - 1.0, p.z), Vector2(105, 105), 58.0, Color("456a42"), _rng)
			hill.commit(_parent, SurfaceArt.ground(_rock, 0.05))
			_floodlit(b, KoreaLandmarks.namsan_tower.bind(b, Vector3(p.x, 56.0, p.z)))
		else:
			_floodlit(b, KoreaLandmarks.lotte_tower.bind(b, Vector3(p.x, LAND_Y, p.z)))
		b.commit(_parent, SurfaceArt.solid())
		used.append(p)
		_tourist_sign(s - 150.0, title)
		placed.append([title, s])
	for p in used:  # 탑 둘레에는 빌딩을 세우지 않는다
		for k in 8:
			_built.append(p + Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0)) * 62.0)
		_built.append(p)


## 길 오른쪽의 빌딩 거리. 뒤로 갈수록 높아진다.
func _blocks() -> void:
	for row: Array in ROWS:
		var s := 30.0
		while s < _course.length - 10.0:
			var at := _beside(s, -float(row[0]), _rng.randf_range(-0.04, 0.04))
			at.origin.y = minf(at.origin.y, _course.points[_course.index_at(s)].y)
			var wide := _rng.randf_range(15.0, 21.0)
			var deep := _rng.randf_range(12.0, 15.0)
			var here := at.origin
			var free := _far_from_road(here, 24.0) and _built.all(func(o: Vector3) -> bool: return o.distance_to(here) > 25.0) \
				and _spots.all(func(p: float) -> bool: return _course.place(p, LANDMARK_OFFSET).origin.distance_to(here) > 42.0)
			if free:
				_built.append(here)
				KoreaProps.office(_batch(_solid, s), at, Vector2(wide, deep), _rng.randi_range(row[1], row[2]), TONES[_rng.randi() % TONES.size()], SIGNS[_rng.randi() % SIGNS.size()])
			s += 9.0


## 강 건너: 아파트 단지, 63빌딩, 뒷산. 다리 두 개가 이어 준다.
func _far_bank() -> void:
	var b := MeshBatch.new()
	var low := Vector2(INF, INF)
	var high := -low
	for p in _course.points:
		low = low.min(Vector2(p.x, p.z))
		high = high.max(Vector2(p.x, p.z))
	var shore := low.x - 210.0
	b.box(Transform3D(Basis.IDENTITY, Vector3(shore - 700.0, LAND_Y - 3.0, (low.y + high.y) / 2.0)), Vector3(1400.0, 6.0, high.y - low.y + 2400.0), Color("8b9670"))
	b.box(Transform3D(Basis.IDENTITY, Vector3(shore + 0.5, LAND_Y - 1.0, (low.y + high.y) / 2.0)), Vector3(3.0, 3.0, high.y - low.y + 2400.0), CONCRETE.darkened(0.1))
	var stripes := [Color("3a78b0"), Color("c9573a"), Color("4f9a6c"), Color("d9a53a")]
	var turn := Basis(Vector3.UP, PI / 2.0)
	var special := lerpf(high.y, low.y, _luck.randf_range(0.35, 0.65))
	var n := 0
	for row in 3:
		var z := low.y - 500.0 + row * 13.0
		while z < high.y + 350.0:
			var at := Transform3D(turn, Vector3(shore - 34.0 - row * 46.0, LAND_Y, z))
			if row > 0 or absf(z - special) > 34.0:
				KoreaLandmarks.apartment(b, at, _rng.randi_range(12, 20) + row * 4, stripes[(n / 4) % 4])
			n += 1
			z += 38.0 if n % 5 else 62.0
	KoreaLandmarks.building_63(b, Transform3D(turn, Vector3(shore - 32.0, LAND_Y, special)))
	var hills := MeshBatch.new()
	for i in 16:
		var r := _rng.randf_range(190, 290)
		KoreaProps.round_hill(hills, Vector3(shore - 420.0 - 120.0 * (i % 3), -6, lerpf(low.y - 700.0, high.y + 500.0, i / 15.0)), Vector2(r, r * 1.2), r * _rng.randf_range(0.34, 0.46), Color("5b7f62"), _rng)
		KoreaProps.round_hill(hills, Vector3(high.x + 520.0 + 110.0 * (i % 3), -6, lerpf(low.y - 700.0, high.y + 500.0, i / 15.0)), Vector2(r, r * 1.2), r * _rng.randf_range(0.4, 0.55), Color("5f8268"), _rng)
	for i in 7:  # 길 앞쪽의 북한산 줄기
		var r := _rng.randf_range(200, 300)
		KoreaProps.round_hill(hills, Vector3(lerpf(shore, high.x + 500.0, i / 6.0), -6, low.y - 620.0 - 90.0 * (i % 2)), Vector2(r * 1.2, r), r * 0.62, Color("66877a"), _rng)
	hills.commit(_parent, SurfaceArt.ground(Color("a9a59b"), 0.022))
	for part: float in [0.30, 0.72]:
		var i := _course.index_at(_course.length * part)
		var near := _course.edge(i, 26.0)
		_floodlit(b, KoreaLandmarks.river_bridge.bind(b, Vector3(near.x, LAND_Y, near.z), Vector3(shore, LAND_Y, near.z)))
	for i in 5:  # 유람선
		var p := _course.place(260.0 + i * 430.0, 88.0).origin
		if _far_from_road(p, 60.0):
			_cruise_boat(b, Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.3, 0.3)), Vector3(p.x, SEA_Y, p.z)))
	b.commit(_parent, SurfaceArt.solid())
	var from := 0
	while _course.points[from].z > special and from < _course.size() - 1:
		from += 1
	placed.append(["한강 · 63빌딩", maxf(from * _course.spacing, 150.0)])
	placed.append(["한강 다리", _course.length * 0.30])


func _cruise_boat(b: MeshBatch, at: Transform3D) -> void:
	b.box(at.translated_local(Vector3(0, 0.9, 0)), Vector3(6.0, 1.8, 24.0), Color("eef0f0"))
	b.box(at.translated_local(Vector3(0, 0.5, 0)), Vector3(6.1, 0.5, 24.1), Color("2a62b8"))
	for level in 2:
		KoreaProps._window(b, at, Vector3(0, 2.9 + level * 2.4, 1.0 + level), Vector3(5.0, 1.5, 18.0 - level * 5.0), Color("3f5f78"))
		b.box(at.translated_local(Vector3(0, 3.9 + level * 2.4, 1.0 + level)), Vector3(5.6, 0.3, 19.0 - level * 5.0), Color("e4e6e6"))


## 가로수와 가로등, 표지판.
func _street() -> void:
	var c := _course
	_verge(10.0, c.length - 10.0, _grass, 0.10)
	_lamps(20.0, c.length - 12.0, 38.0)
	var s := 38.0
	while s < c.length - 20.0:
		for side: float in [-1.0, 1.0]:
			var p := c.place(s, side * (c.wall_offset + 3.4)).origin
			if _far_from_road(p, c.wall_offset + 2.6):
				_plant_at("birch", s, p + Vector3.DOWN * 0.3, _rng.randf_range(5.0, 6.6), Color("7fae4e").darkened(_rng.randf_range(0.0, 0.15)))
		s += 19.0
	for stretch: Array in [[c.start_distance + 24.0, 7], [c.finish - 80.0, 8]]:
		for i: int in stretch[1]:
			for side: float in [-1.0, 1.0]:
				var d: float = stretch[0] + i * 9.0
				KoreaProps.banner_flag(_batch(_solid, d), c.place(d, side * (c.wall_offset + 1.6)), i + int(side))
	_road_sign(300.0, "강변북길\n한강공원  0.4")
	_road_sign(1180.0, "시청  2\n남산  3")
	_road_sign(1890.0, "나루공원  0.5")
	_cloth(105.0, "서울 도심 랠리", Color("2a62b8"))
	_cloth(c.finish - 110.0, "끝까지 밟아라!", Color("c9352b"))
