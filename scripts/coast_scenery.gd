class_name CoastScenery
extends CourseScenery
## 염전 해안길의 풍경. 서남해안처럼 왼쪽은 섬이 많은 바다, 오른쪽은 염전과 마을이다.
## 모두 중심선에서 자동으로 만든다. 랜드마크의 자리만 판을 열 때마다 무작위로 바뀐다.

const CELL := 8.0
const MARGIN := 330.0
const REACH := 56.0
const LAND_Y := -0.6
const SEA_Y := -1.5

const SAND := Color("cdb680")
const TIMBER := Color("5b4636")

## 마을이 들어서는 구간 [시작, 끝]. 이 구간에는 나무와 소금밭 대신 집이 선다.
const VILLAGES := [[300.0, 470.0], [1180.0, 1330.0]]

## 길가 랜드마크가 들어갈 수 있는 지점. 여기에 여섯 개를 섞어 놓는다.
const LANDMARK_SPOTS: Array[float] = [205.0, 610.0, 860.0, 1010.0, 1420.0, 1590.0, 1765.0, 1975.0]
const LANDMARK_OFFSET := -40.0
const RIVER_SPOTS := [[520.0, 800.0], [1345.0, 1550.0]]
const TOWER_SPOTS: Array[float] = [330.0, 650.0, 900.0, 1240.0, 1420.0, 1800.0, 1980.0]
const SHIP_SPOTS: Array[float] = [180.0, 640.0, 1120.0, 1700.0, 1960.0]

var _spots: Array[float] = []
var _bank := SAND
var _inland := Color("a08a5c")
var _river: Array = []
var _last_wire := {}  # 앞 전봇대의 전깃줄 끝

var _distance := PackedFloat32Array()
var _road_y := PackedFloat32Array()
var _side := PackedByteArray()  # 0 모름, 1 바다 쪽, 2 육지 쪽


func _build() -> void:
	_measure_ground()
	_choose_spots()
	_shoulders()
	_terrain()
	_sea()
	_ponds()
	for v: Array in VILLAGES:
		_village(v[0], v[1])
	_landmarks()
	_famous_places()
	_river_scene()
	for v: Array in VILLAGES:
		_lamps(v[0] - 30.0, v[1] + 30.0)
	_lamps(_course.start_distance - 60.0, _course.start_distance + 90.0)
	_lamps(_course.finish - 130.0, _course.finish + 60.0)
	_barriers()
	_spectators()
	_roadside()
	_gates()
	_horizon()


## 격자마다 가장 가까운 도로까지의 거리, 높이, 바다 쪽인지 육지 쪽인지를 구한다.
func _measure_ground() -> void:
	_lay_grid(CELL, MARGIN)
	_distance.resize(_columns * _rows)
	_distance.fill(INF)
	_road_y.resize(_columns * _rows)
	_side.resize(_columns * _rows)
	var span := ceili(REACH / CELL)
	for i in range(0, _course.size(), 2):
		var p := _course.points[i]
		var left := Course.direction(_course.headings[i] + PI / 2.0)
		var cx := roundi((p.x - _origin.x) / CELL)
		var cz := roundi((p.z - _origin.y) / CELL)
		for z in range(maxi(cz - span, 0), mini(cz + span + 1, _rows)):
			for x in range(maxi(cx - span, 0), mini(cx + span + 1, _columns)):
				var d := Vector3(_origin.x + x * CELL - p.x, 0, _origin.y + z * CELL - p.z)
				var length := d.length()
				var k := z * _columns + x
				if length < _distance[k] and length < REACH:
					_distance[k] = length
					_road_y[k] = p.y
					_side[k] = 1 if d.dot(left) > 0.0 else 2
	# 도로에서 먼 칸은 같은 줄 왼쪽 칸을 따른다. 맨 왼쪽은 언제나 바다다.
	var filled := -1
	for z in _rows:
		var last := 1
		var touched := false
		for x in _columns:
			var k := z * _columns + x
			if _side[k] == 0:
				_side[k] = last
			else:
				touched = true
				last = _side[k]
		if touched:
			if filled < 0:
				for above in z:
					_copy_row(z, above)
			filled = z
		elif filled >= 0:
			_copy_row(filled, z)


func _copy_row(from: int, to: int) -> void:
	for x in _columns:
		_side[to * _columns + x] = _side[from * _columns + x]


func _height(k: int) -> float:
	var d := _distance[k]
	var base := LAND_Y
	if _side[k] == 1:
		base = lerpf(LAND_Y, -5.0, clampf((minf(d, 60.0) - 20.0) / 32.0, 0.0, 1.0))
	if d == INF:
		return base
	return lerpf(_road_y[k] - 0.5, base, smoothstep(14.0, 30.0, d))


func _terrain() -> void:
	var total := _columns * _rows
	var heights := PackedFloat32Array()
	var colors := PackedColorArray()
	heights.resize(total)
	colors.resize(total)
	for k in total:
		heights[k] = _height(k)
		if _side[k] == 2:
			colors[k] = _grass.lerp(_inland, smoothstep(30.0, 52.0, minf(_distance[k], 300.0)))
		else:
			colors[k] = _bank
	_commit_ground(heights, colors, -3.0)


func footprints() -> Array:
	return _spots.map(func(s: float) -> Array: return [_course.place(s, LANDMARK_OFFSET).origin, 18.0])


func _sea(middle := Vector2(0, -900), size := Vector2(7000, 7000)) -> void:
	var m := SurfaceArt.water(Color("0f5f86"), Color("1f8f97"), Daylight.sun_direction(_course.scenery))
	var plane := PlaneMesh.new()
	plane.size = size
	plane.material = m
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.position = Vector3(middle.x, SEA_Y, middle.y)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parent.add_child(node)


## 바둑판처럼 나뉜 소금밭. 물이 찬 칸, 소금이 뜬 칸, 갈대가 자란 칸이 섞여 있다.
func _ponds() -> void:
	var b := MeshBatch.new()
	var step := Vector2(34, 24)
	var tones := [Color("a9d3dd"), Color("8fc4d4"), Color("c7e2e4"), Color("e3b9b4"), Color("b7d6cf")]
	var end := Vector2(_columns - 1, _rows - 1) * CELL
	for ix in int(end.x / step.x):
		for iz in int(end.y / step.y):
			var center := Vector3(_origin.x + (ix + 0.5) * step.x, LAND_Y + 0.05, _origin.y + (iz + 0.5) * step.y)
			var clear := true
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2.ZERO]:
				var k := _cell(center + Vector3(corner.x * step.x, 0, corner.y * step.y) * 0.5)
				clear = clear and _side[k] == 2 and _distance[k] > 34.0
			clear = clear and not _near_village(center) and not _taken(center)
			if not clear:
				continue
			var h := Vector3(step.x * 0.5 - 1.6, 0, step.y * 0.5 - 1.6)
			var roll := _rng.randf()
			var color: Color = tones[_rng.randi() % tones.size()]
			if roll > 0.82:
				color = Color("f6f7f4")
			b.quad(center + Vector3(-h.x, 0, -h.z), center + Vector3(h.x, 0, -h.z), center + h, center + Vector3(-h.x, 0, h.z), color)
			if roll > 0.70:
				for n in 4:
					b.cone(center + Vector3(-h.x + 4 + n * 7.5, 0, h.z - 3), 2.4, 1.7, 7, WHITE)
			elif roll < 0.10:
				KoreaProps.water_wheel(b, Transform3D(Basis(Vector3.UP, _rng.randf_range(0, PI)), center + Vector3(h.x + 0.9, 0.1, h.z)))
			elif roll < 0.13:
				_shed(b, Transform3D(Basis(Vector3.UP, PI / 2.0 * (_rng.randi() % 2)), center), Vector3(8, 3.4, 16))
	b.commit(_parent, SurfaceArt.solid())


## 소금 창고: 검게 바랜 판자벽과 맞배지붕.
func _shed(b: MeshBatch, at: Transform3D, size: Vector3) -> void:
	b.box(at.translated_local(Vector3(0, size.y / 2.0, 0)), size, TIMBER)
	var w := size.x / 2.0 + 0.5
	var l := size.z / 2.0 + 0.6
	var eave := size.y - 0.1
	var ridge := size.y + size.x * 0.32
	b.quad(at * Vector3(-w, eave, -l), at * Vector3(0, ridge, -l), at * Vector3(0, ridge, l), at * Vector3(-w, eave, l), Color("8d9aa3"))
	b.quad(at * Vector3(w, eave, l), at * Vector3(0, ridge, l), at * Vector3(0, ridge, -l), at * Vector3(w, eave, -l), Color("77858f"))
	for z: float in [-l + 0.6, l - 0.6]:
		b.tri(at * Vector3(-w + 0.5, eave, z), at * Vector3(0, ridge, z), at * Vector3(w - 0.5, eave, z), TIMBER.lightened(0.08))
	b.box(at.translated_local(Vector3(0, 1.3, l - 0.55)), Vector3(2.4, 2.6, 0.12), Color("35291f"))


func _roadside() -> void:
	var c := _course
	var s := 6.0
	while s < c.length - 10.0:
		var i := c.index_at(s)
		var solid := _batch(_solid, s)
		var salty := c.surfaces[i] == "salt"
		# 육지 쪽은 전봇대와 해송, 바다 쪽은 갈대. 소금밭 구간은 소금 더미가 늘어선다.
		if int(s / 6.0) % 7 == 0:
			var foot := c.place(s, -15.0).origin + Vector3.DOWN * 0.6
			_utility_pole(solid, Transform3D(c.place(s, 0).basis, foot), int(s / 6.0) % 3 == 0)
		if salty:
			if int(s / 6.0) % 2 == 0:
				for side: float in [-1.0, 1.0]:
					var p := c.place(s, side * _rng.randf_range(16.5, 19.0)).origin
					solid.cone(p + Vector3.DOWN * 0.7, _rng.randf_range(1.8, 2.8), _rng.randf_range(1.6, 2.4), 8, WHITE)
		elif _rng.randf() < 0.55 and not _in_village(s) and not _in_view(s):
			var p := c.place(s, -_rng.randf_range(17.0, 26.0)).origin
			var tall := _rng.randf_range(6.0, 9.5)
			if _far_from_road(p, 14.0):
				_plant_at("pine", s, p + Vector3.DOWN * 0.8, tall, Color.WHITE.darkened(_rng.randf_range(0.0, 0.2)))
		s += 6.0
	_verge(8.0, c.length - 10.0, _grass, 0.35)
	# 길가의 소금 창고
	for at: Array in [[250.0, -30.0], [720.0, -27.0], [790.0, -27.0], [1500.0, -30.0], [1690.0, -28.0]]:
		var xf := c.place(at[0], at[1])
		if _far_from_road(xf.origin, 22.0):
			_shed(_batch(_solid, at[0]), Transform3D(Basis(Vector3.UP, c.headings[c.index_at(at[0])]), Vector3(xf.origin.x, LAND_Y, xf.origin.z)), Vector3(8, 3.6, 18))


## 전깃줄로 이어진 콘크리트 전봇대.
func _utility_pole(b: MeshBatch, at: Transform3D, transformer: bool) -> void:
	b.cone(at.origin, 0.19, 9.2, 8, Color("a9a69c"), 0.62)
	for y: float in [8.7, 7.9]:
		b.box(at.translated_local(Vector3(0, y, 0)), Vector3(2.3, 0.11, 0.11), Color("7c8084"))
		for x: float in [-1.0, -0.45, 0.45, 1.0]:
			b.cone(at * Vector3(x, y + 0.05, 0), 0.07, 0.22, 6, Color("dcdcd4"), 0.6)
	if transformer:
		b.cone(at * Vector3(0.42, 6.2, 0), 0.30, 0.95, 10, Color("8e959b"), 0.96)
		b.cone(at * Vector3(0.42, 7.15, 0), 0.30, 0.08, 10, Color("7a8187"), 0.4)
	for x: float in [-1.0, 1.0]:  # 노란 안전 띠
		b.cone(at * Vector3(0, 0.6 + 0.35 * x, 0), 0.196, 0.3, 8, Color("e3b52e") if x > 0 else Color("2b2b2b"), 0.98)
	for x: float in [-1.0, 1.0]:
		var from := at * Vector3(x, 8.95, 0)
		if not _last_wire.has(x) or from.distance_to(_last_wire[x]) > 60.0:
			_last_wire[x] = from
			continue
		var to: Vector3 = _last_wire[x]
		_last_wire[x] = from
		for i in 7:
			var p := from.lerp(to, i / 7.0) + Vector3.DOWN * 4.0 * (i / 7.0) * (1.0 - i / 7.0) * 0.9
			var q := from.lerp(to, (i + 1) / 7.0) + Vector3.DOWN * 4.0 * ((i + 1) / 7.0) * (1.0 - (i + 1) / 7.0) * 0.9
			b.quad(p, q, q + Vector3.UP * 0.035, p + Vector3.UP * 0.035, Color("26282b"))


## 바다 위의 섬, 육지 쪽 산줄기.
func _horizon() -> void:
	var b := MeshBatch.new()
	var middle := _origin + Vector2(_columns, _rows) * CELL / 2.0
	var half := Vector2(_columns, _rows) * CELL / 2.0
	# 육지 쪽은 앞산과 뒷산이 겹친 산줄기. 멀수록 옅다.
	for layer in 3:
		var tone: Color = [Color("456f4c"), Color("5a8069"), Color("7399a0")][layer]
		for i in 13:
			var z := middle.y + lerpf(-half.y - 450.0, half.y + 350.0, (i + 0.5 * (layer % 2)) / 12.0)
			var r := _rng.randf_range(130, 210) + layer * 40.0
			var x := middle.x + half.x + 90.0 + layer * 210.0 + _rng.randf_range(-40, 40)
			KoreaProps.round_hill(b, Vector3(x, -4, z), Vector2(r, r * 1.25), r * _rng.randf_range(0.3, 0.42) + layer * 34.0, tone, _rng)
	# 바다에는 다도해처럼 크고 작은 섬이 겹친다.
	for i in 20:
		var angle := lerpf(PI * 0.52, PI * 1.48, i / 19.0)
		var far := _rng.randf_range(620, 1350)
		var r := _rng.randf_range(35, 105) * (0.6 + far / 1300.0)
		var tone := Color("3d5f48").lerp(Color("7393a0"), clampf((far - 500.0) / 900.0, 0.0, 1.0))
		KoreaProps.round_hill(b, Vector3(middle.x + cos(angle) * (far + half.x * 0.4), -4, middle.y + sin(angle) * (far + half.y * 0.5)), Vector2(r * 1.4, r), r * _rng.randf_range(0.35, 0.5), tone, _rng)
	for i in 6:
		var r := _rng.randf_range(150, 230)
		KoreaProps.round_hill(b, Vector3(middle.x - half.x + i * half.x * 0.45, -4, middle.y - half.y - _rng.randf_range(260, 520)), Vector2(r * 1.3, r), r * 0.36, Color("56776a"), _rng)
	b.commit(_parent, SurfaceArt.ground(Color("6f8f86"), 0.022))


func _in_village(distance: float) -> bool:
	return VILLAGES.any(func(v: Array) -> bool: return distance > v[0] - 12.0 and distance < v[1] + 12.0)


func _near_village(p: Vector3) -> bool:
	for v: Array in VILLAGES:
		var s: float = v[0]
		while s <= v[1]:
			if p.distance_to(_course.place(s, -44.0).origin) < 34.0:
				return true
			s += 20.0
	return false


func _landmarks() -> void:
	# 정자는 바다가 보이는 자리와 결승선 앞에 둔다.
	for at: Array in [[215.0, 20.0], [1120.0, 21.0], [1890.0, -24.0]]:
		var xf := _beside(at[0], at[1])
		if _far_from_road(xf.origin, 17.0):
			KoreaProps.pavilion(_batch(_solid, at[0]), xf)
	for at: Array in [[430.0, 75.0, KoreaProps.DANCHEONG_RED], [1000.0, 80.0, Color("e2e2dc")], [2060.0, 80.0, KoreaProps.DANCHEONG_RED]]:
		var p := _course.place(at[0], at[1]).origin
		if _far_from_road(p, 50.0):
			KoreaProps.lighthouse(_batch(_solid, at[0]), Vector3(p.x, SEA_Y, p.z), at[2])
	var hulls := [Color("2f6f9f"), Color("d8d8d0"), Color("3b8a6a"), Color("b8443a")]
	for i in 22:
		var s := 60.0 + i * 95.0
		var p := _course.place(s, _rng.randf_range(62.0, 135.0)).origin
		if _far_from_road(p, 56.0) and _side[_cell(p)] == 1:
			KoreaProps.fishing_boat(_batch(_solid, s), Transform3D(Basis(Vector3.UP, _rng.randf_range(0, TAU)), Vector3(p.x, SEA_Y + 0.2, p.z)), hulls[i % 4])
	# 출발선과 결승선, 마을 앞을 따라 오방색 깃발
	for stretch: Array in [[_course.start_distance + 22.0, 90.0], [VILLAGES[1][0], 100.0], [_course.finish - 90.0, 85.0]]:
		var i := 0
		while i * 9.0 < stretch[1]:
			for side: float in [-1.0, 1.0]:
				var s: float = stretch[0] + i * 9.0
				var at := _course.place(s, side * 10.4)
				if _far_from_road(at.origin, 10.0):
					KoreaProps.banner_flag(_batch(_solid, s), at, i + int(side))
			i += 1
	_road_sign(118.0, "소금마을  1\n솔섬포구  2")
	_road_sign(535.0, "염전 체험장  0.3")
	_road_sign(1140.0, "솔섬포구  0.2\n갯벌 전망대  1")
	_road_sign(1870.0, "갯벌 전망대  0.4")
	_cloth(90.0, "달려라! 힘내라!", Color("2a62b8"))
	_cloth(1230.0, "솔섬마을 랠리 환영", Color("c9352b"))
	_cloth(1990.0, "끝까지 밟아라!", Color("2f8f56"))


## 풍경을 만들기 전에 자리를 먼저 뽑아, 나무와 소금밭이 랜드마크를 가리지 않게 한다.
func _choose_spots() -> void:
	_river = _shuffled(RIVER_SPOTS)[0]
	for s: float in _shuffled(LANDMARK_SPOTS):
		if _spots.size() < KoreaLandmarks.roadside().size() and _far_from_road(_course.place(s, LANDMARK_OFFSET).origin, 30.0) \
				and (s < _river[0] - 40.0 or s > _river[1] + 15.0):
			_spots.append(s)


## 랜드마크 자리나 강이 차지한 땅인지.
func _taken(p: Vector3) -> bool:
	for s in _spots:
		if p.distance_to(_course.place(s, LANDMARK_OFFSET).origin) < 34.0:
			return true
	var i := _course.nearest(p)
	return i * _course.spacing > _river[0] - 20.0 and i * _course.spacing < _river[1] + 20.0


## 달리면서 랜드마크가 보이는 구간. 나무를 심지 않는다.
func _in_view(distance: float) -> bool:
	return _spots.any(func(s: float) -> bool: return distance > s - 55.0 and distance < s + 14.0) \
		or (distance > _river[0] - 40.0 and distance < _river[1])


func _famous_places() -> void:
	var places := _shuffled(KoreaLandmarks.roadside())
	for i in _spots.size():
		var at := _beside(_spots[i], LANDMARK_OFFSET)
		# 다가오는 운전자 쪽으로 앞면을 돌린다.
		at.basis = at.basis * Basis(Vector3.UP, 0.6)
		var build_place: Callable = places[i][1]
		var batch := _batch(_solid, _spots[i])
		_floodlit(batch, build_place.bind(batch, at))
		_tourist_sign(_spots[i] - 48.0, places[i][0])
		placed.append([places[i][0], _spots[i]])

	var b := MeshBatch.new()
	# 멀리서도 보이는 두 탑. 서로, 그리고 강과 겹치지 않는 자리를 고른다.
	var towers := _shuffled(["남산타워", "잠실 롯데월드타워"])
	var used: Array[Vector3] = [_course.place((_river[0] + _river[1]) / 2.0, -120.0).origin]
	for s: float in _shuffled(TOWER_SPOTS):
		var p := _course.place(s, -230.0).origin
		if towers.is_empty() or not _far_from_road(p, 170.0) or used.any(func(o: Vector3) -> bool: return o.distance_to(p) < 270.0):
			continue
		var title: String = towers.pop_back()
		if title == "남산타워":
			var hill := MeshBatch.new()
			KoreaProps.round_hill(hill, Vector3(p.x, LAND_Y - 1.0, p.z), Vector2(125, 125), 58.0, Color("456a42"), _rng)
			hill.commit(_parent, SurfaceArt.ground(_rock, 0.05))
			_floodlit(b, KoreaLandmarks.namsan_tower.bind(b, Vector3(p.x, 56.0, p.z)))
		else:
			_floodlit(b, KoreaLandmarks.lotte_tower.bind(b, Vector3(p.x, LAND_Y, p.z)))
		used.append(p)
		_tourist_sign(s - 150.0, title)
		placed.append([title, s])
	var middle := _origin + Vector2(_columns, _rows) * CELL / 2.0
	var angle := _luck.randf_range(PI * 0.80, PI * 1.32)
	KoreaLandmarks.hallasan(b, Vector3(middle.x + cos(angle) * 1650.0, -4.0, middle.y + sin(angle) * 1650.0), 780.0, _rng)
	placed.append(["한라산", rad_to_deg(angle)])
	var ship: float = _shuffled(SHIP_SPOTS)[0]
	for s: float in _shuffled(SHIP_SPOTS):
		var p := _course.place(s, 62.0).origin
		if _far_from_road(p, 52.0) and _side[_cell(p)] == 1:
			ship = s
			break
	var sea := _course.place(ship, 62.0)
	KoreaLandmarks.turtle_ship(b, Transform3D(Basis(Vector3.UP, _course.headings[_course.index_at(ship)] + 2.5), Vector3(sea.origin.x, SEA_Y + 0.6, sea.origin.z)))
	placed.append(["거북선", ship])
	b.commit(_parent, SurfaceArt.solid())


## 한강: 도로와 나란한 넓은 강, 건너는 다리, 강 건너 아파트 단지와 금빛 빌딩.
func _river_scene() -> void:
	var c := _course
	var water := MeshBatch.new()
	var b := MeshBatch.new()
	var first := c.index_at(_river[0])
	var last := c.index_at(_river[1])
	for i in range(first, last, 4):
		var j := mini(i + 4, last)
		var rows := [-36.0, -40.0, -165.0, -172.0]
		for k in 3:
			var tone: Color = [_grass.darkened(0.12), Color("3f86a8"), CONCRETE.darkened(0.1)][k]
			var quad: Array[Vector3] = []
			for corner: Vector2 in [Vector2(i, rows[k]), Vector2(j, rows[k]), Vector2(j, rows[k + 1]), Vector2(i, rows[k + 1])]:
				var p := c.edge(int(corner.x), corner.y)
				quad.append(Vector3(p.x, LAND_Y + (0.12 if k == 1 else 0.3), p.z))
			(water if k == 1 else b).quad(quad[0], quad[1], quad[2], quad[3], tone.lightened(0.05 * ((i / 4) % 2)) if k == 1 else tone)
	var middle := lerpf(_river[0], _river[1], 0.62)
	var near_bank := c.place(middle, -38.0).origin
	var far_bank := c.place(middle, -170.0).origin
	near_bank.y = LAND_Y
	far_bank.y = LAND_Y
	_floodlit(b, KoreaLandmarks.river_bridge.bind(b, near_bank, far_bank))
	var stripes := [Color("3a78b0"), Color("c9573a"), Color("4f9a6c"), Color("d9a53a")]
	var n := 0
	var s: float = _river[0]
	while s < _river[1]:
		for row in 2:
			var at := _beside(s + row * 16.0, -192.0 - row * 34.0)
			at.origin.y = LAND_Y
			if not _far_from_road(at.origin, 120.0):
				continue
			if n == 2:
				KoreaLandmarks.building_63(b, at)
			else:
				KoreaLandmarks.apartment(b, at, _luck.randi_range(12, 22), stripes[(n / 3) % 4])
			n += 1
		s += 26.0
	b.commit(_parent, SurfaceArt.solid())
	water.commit(_parent, SurfaceArt.water(Color("1d5f86"), Color("3a86a0"), Daylight.sun_direction(_course.scenery)))
	_tourist_sign(_river[0] - 25.0, "한강 · 63빌딩")
	placed.append(["한강 · 63빌딩", _river[0]])
