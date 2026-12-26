class_name CityScenery
extends CoastScenery
## 한강 도심길의 풍경. 여의도에서 강변을 달려 남산터널을 지나고, 광화문과 동대문을 거쳐 한강을 건너 강남과 잠실까지 간다.
## 터널 앞까지는 왼쪽이 한강이고, 그 뒤로는 양쪽이 시가지다. 거리 숫자는 모두 hangang_city.json의 길에 맞춘 것이다.

const EDGE := 130.0  # 땅 격자가 도로 바깥으로 나가는 거리. 그 밖은 넓은 판으로 잇는다
const WIDE := 1700.0
const TUNNEL := [4226.0, 4446.0]
const RIVERSIDE := 4336.0  # 여기까지 왼쪽이 강이다
const CROSSING := [8198.0, 8726.0]  # 다리가 강 위를 지나는 구간
const PYLON := 8462.0
const STATION := 9445.0
const SQUARE := [5296.0, 5506.0]  # 이순신 장군 동상이 선 광장. 길 오른쪽이다

const TONES: Array[Color] = [Color("c9c4b8"), Color("a9b4bb"), Color("b8a58e"), Color("8f9aa3"), Color("d6d2c9"), Color("a88f80"), Color("7f8d99")]
const GLASS: Array[Color] = [Color("5f8ba6"), Color("6b8f8c"), Color("8a7d6a"), Color("4c6a86"), Color("7f95a3"), Color("5b7a78"), Color("3f5a78")]
const BRICKS: Array[Color] = [Color("a5654c"), Color("c8bfae"), Color("7d5f52"), Color("9aa3a5"), Color("b98a5e")]
const SIGNS: Array[Color] = [Color("d8402f"), Color("2a62b8"), Color("2f8f56"), Color("e8a520"), Color("8a3fa0"), Color("e06a2a")]
const STRIPES: Array[Color] = [Color("3a78b0"), Color("c9573a"), Color("4f9a6c"), Color("d9a53a")]
const BLOSSOM := Color("ffd9e6")
const LEAF := Color("7fae4e")
const GINKGO := Color("d9b93f")

## 건물이 늘어서는 구간: [시작, 끝, 왼쪽에도 서는지, 줄마다 [도로에서의 거리, 종류, 가장 낮은 층수, 가장 높은 층수]].
const BLOCKS := [
	[880.0, 1370.0, false, [[36.0, "office", 4, 9], [68.0, "office", 9, 15], [106.0, "glass", 16, 28]]],
	[1735.0, 2230.0, false, [[36.0, "office", 4, 9], [68.0, "office", 9, 15], [106.0, "glass", 16, 28]]],
	[2250.0, 3880.0, false, [[46.0, "flat", 12, 18], [92.0, "flat", 16, 24]]],
	[4478.0, 6390.0, true, [[31.0, "office", 4, 9], [60.0, "office", 8, 14], [97.0, "glass", 14, 25]]],
	[6400.0, 8110.0, true, [[24.5, "shop", 2, 4], [47.0, "office", 5, 10], [78.0, "office", 10, 17], [150.0, "flat", 14, 22]]],
	[8800.0, 9330.0, true, [[44.0, "flat", 14, 20], [88.0, "flat", 18, 28]]],
	[9335.0, 9600.0, true, [[31.0, "office", 7, 13], [64.0, "glass", 18, 28], [104.0, "glass", 22, 34]]],
	[9610.0, 10640.0, true, [[34.0, "glass", 18, 34], [74.0, "glass", 24, 40]]],
	[10650.0, 11230.0, true, [[31.0, "office", 4, 9], [60.0, "office", 8, 14], [97.0, "glass", 16, 26]]],
	[11250.0, 12915.0, true, [[45.0, "flat", 16, 26], [92.0, "flat", 22, 32]]],
]
## 가로수: [시작, 끝, 간격, 왼쪽에도 심는지, 색].
const TREE_ROWS := [
	[36.0, 1700.0, 11.0, true, BLOSSOM], [1715.0, 4190.0, 20.0, false, LEAF], [4480.0, 5200.0, 21.0, true, LEAF], [5215.0, 5500.0, 13.0, true, GINKGO],
	[5600.0, 8060.0, 23.0, true, LEAF], [8880.0, 9390.0, 19.0, true, LEAF], [9600.0, 10620.0, 17.0, true, LEAF], [10640.0, 12915.0, 21.0, true, LEAF],
]


## 명소 한 곳. distance는 안내할 때 쓰는 거리.
class Site:
	var title := ""
	var distance := 0.0
	var at := Transform3D.IDENTITY
	var radius := 18.0
	var clear := 40.0
	var build: Callable


var _sites: Array[Site] = []
var _built := {}  # 바둑판 칸 -> [[자리, 반지름], ...]
var _stamps := {}  # [종류, 층수, 변형] -> 미리 만든 건물
var _row_at := PackedFloat32Array()  # 격자의 줄마다 그 줄을 지나는 도로의 거리
var _shore := PackedFloat32Array()  # 강 건너 땅끝의 x. 100m마다
var _distant := {}  # 강 건너처럼 멀리 보이는 건물
var _towers := {}  # 길가의 높은 건물


func _build() -> void:
	_paved = true
	_solid_range = 1200.0
	_tree_range = 700.0
	_grass = Color("8b9d62")
	_banner = Color("2a62b8")
	_bank = Color("8f9a6c")
	_inland = Color("8b8a83")
	_measure_ground()
	_choose_sites()
	_shoulders()
	_terrain()
	_sea(Vector2(_origin.x + _columns * _cell_size / 2.0, _origin.y + _rows * _cell_size / 2.0), Vector2(6000, _rows * _cell_size + 5000.0))
	_banks()
	_raise_sites()
	_station()
	_blocks()
	_far_bank()
	_crossing()
	_tunnel(TUNNEL, "남산터널", Color("b9b4a4"))
	_street()
	_barriers()
	_spectators()
	_gates()
	_horizon()
	for batch: MeshBatch in _distant.values():
		batch.commit(_parent, SurfaceArt.solid())
	for batch: MeshBatch in _towers.values():
		batch.commit(_parent, SurfaceArt.solid()).visibility_range_end = 1900.0


func footprints() -> Array:
	return _sites.map(func(s: Site) -> Array: return [s.at.origin, s.radius])


## 격자마다 도로까지의 거리와 도로 높이, 왼쪽인지 오른쪽인지를 구한다.
## 길이 언제나 앞(-Z)으로 나아가므로 한 줄에는 길이 한 번만 지난다.
func _measure_ground() -> void:
	_lay_grid(10.0, EDGE)
	var total := _columns * _rows
	_distance.resize(total)
	_distance.fill(INF)
	_road_y.resize(total)
	_side.resize(total)
	_row_at.resize(_rows)
	var span := ceili(REACH / _cell_size)
	for i in range(0, _course.size(), 3):
		var p := _course.points[i]
		var gx := (p.x - _origin.x) / _cell_size
		var gz := (p.z - _origin.y) / _cell_size
		for z in range(maxi(int(gz) - span, 0), mini(int(gz) + span + 2, _rows)):
			var dz := (z - gz) * _cell_size
			for x in range(maxi(int(gx) - span, 0), mini(int(gx) + span + 2, _columns)):
				var dx := (x - gx) * _cell_size
				var d := sqrt(dx * dx + dz * dz)
				var k := z * _columns + x
				if d < _distance[k]:
					_distance[k] = d
					_road_y[k] = p.y
	var i := 0
	for z in range(_rows - 1, -1, -1):
		while i < _course.size() - 1 and _course.points[i].z > _origin.y + z * _cell_size:
			i += 1
		_row_at[z] = i * _course.spacing
		var middle := (_course.points[i].x - _origin.x) / _cell_size
		for x in _columns:
			_side[z * _columns + x] = 1 if x < middle else 2


func _height(k: int) -> float:
	var s := _row_at[k / _columns]
	if s > CROSSING[0] and s < CROSSING[1]:
		return -5.0
	var d := _distance[k]
	var base := LAND_Y
	if _side[k] == 1 and s < RIVERSIDE:
		base = lerpf(LAND_Y, -5.0, clampf((minf(d, 60.0) - 20.0) / 32.0, 0.0, 1.0))
	return base if d > 60.0 else lerpf(_road_y[k] - 0.5, base, smoothstep(14.0, 30.0, d))


## 건물이 촘촘한 시가지인지. 땅과 보도의 색이 달라진다.
func _in_town(s: float) -> bool:
	return (s > 1720.0 and s < 2240.0) or (s > RIVERSIDE and s < 8860.0) or (s > 9330.0 and s < 11240.0)


func _strip(at: float) -> Color:
	return Color("b5aea2") if _in_town(at) else _grass


func _terrain() -> void:
	var total := _columns * _rows
	var heights := PackedFloat32Array()
	var colors := PackedColorArray()
	heights.resize(total)
	colors.resize(total)
	for k in total:
		heights[k] = _height(k)
		if _in_town(_row_at[k / _columns]):
			colors[k] = _inland
		elif _side[k] == 1 and _row_at[k / _columns] < RIVERSIDE:
			colors[k] = _bank
		else:
			colors[k] = _grass.lerp(_inland, smoothstep(50.0, 60.0, minf(_distance[k], 60.0)) * 0.6)
	_commit_ground(heights, colors, -3.0)


## 명소의 자리를 먼저 정해 건물이 가리지 않게 한다. 앞의 문화재 두 곳과 여의도, 롯데타워, 다리 자리는 판마다 바뀐다.
func _choose_sites() -> void:
	# 굽은 길 안쪽의 너른 터. 하나에는 국회의사당, 하나에는 63빌딩이 선다.
	var greens := _shuffled([[552.0, 500.0], [1626.0, 1575.0]])
	_site("여의도 국회의사당", greens[0][0], -97.0, greens[0][1], 50.0, 80.0, SeoulLandmarks.assembly)
	_site("63빌딩", greens[1][0] + _luck.randf_range(-30, 30), -64.0, greens[1][1], 16.0, 36.0, KoreaLandmarks.building_63)
	# 곧은 길 끝, 길이 꺾이는 바깥쪽. 달려가는 내내 정면에 보인다.
	var ends := _shuffled([[4839.0, -40.0, 4740.0, 4790.0], [5745.0, -41.0, 5640.0, 5683.0], [5958.0, 38.0, 5850.0, 5911.0]])
	var old := _shuffled([KoreaLandmarks.roadside()[0], KoreaLandmarks.roadside()[4]])
	for i in 2:
		var gate: Callable = old[i][1]
		_site(old[i][0], ends[i][0], ends[i][1], ends[i][2], 16.0, 44.0, _lit(gate), ends[i][3])
	_site("이순신 장군 동상", 5400.0 + _luck.randf_range(-15, 15), -22.0, 5300.0, 6.0, 26.0, SeoulLandmarks.admiral)
	for k in 8:
		_occupy(_course.place(SQUARE[0] + 14.0 + k * 26.0, -32.0).origin, 22.0)
	_site("광화문", 5564.0, 42.0, 5450.0, 17.0, 52.0, _lit(KoreaLandmarks.roadside()[1][1]), 5500.0)
	var street := _course.place(5400.0, 0.0)
	for k in 6:  # 광화문 뒤로 산이 훤히 보이게 비운다
		_occupy(street.origin - street.basis.z * (240.0 + k * 60.0), 40.0 + k * 9.0)
	_site("동대문", 6650.0, -49.0, 6540.0, 18.0, 46.0, _lit(SeoulLandmarks.east_gate), 6599.0)
	_site("동대문디자인플라자 DDP", 7098.0, -79.0, 6965.0, 64.0, 74.0, SeoulLandmarks.design_plaza, 7021.0)
	for s: float in [6962.0, 6990.0, 7018.0, 7044.0, 7070.0, 7098.0, 7126.0]:  # 앞마당
		_occupy(_course.place(s, -40.0).origin, 27.0)
	var tall: Array = _shuffled([[12472.0, -78.0, 12330.0], [11601.0, 72.0, 11450.0]])[0]
	_site("잠실 롯데월드타워", tall[0], tall[1], tall[2], 36.0, 66.0, _lit(func(b: MeshBatch, at: Transform3D) -> void: KoreaLandmarks.lotte_tower(b, at.origin)))
	_site("남산타워", 4336.0, -162.0, 4200.0, 128.0, 138.0, func(b: MeshBatch, at: Transform3D) -> void:
		var hill := MeshBatch.new()
		KoreaProps.round_hill(hill, at.origin + Vector3.DOWN, Vector2(118, 118), 62.0, Color("456a42"), _rng)
		hill.commit(_parent, SurfaceArt.ground(_rock, 0.05))
		_floodlit(b, KoreaLandmarks.namsan_tower.bind(b, at.origin + Vector3.UP * 57.0)))


## 길 옆 s, offset에 face 쪽을 보게 세운다. radius는 명소의 크기, clear는 다른 건물이나 가로수로 가리지 않는 반지름,
## passing은 안내할 거리가 s와 다를 때 준다.
func _site(title: String, s: float, offset: float, face: float, radius: float, clear: float, build: Callable, passing := 0.0) -> void:
	var site := Site.new()
	site.title = title
	site.distance = passing if passing > 0.0 else s
	var p := _course.place(s, offset).origin
	var to := _course.place(face, 0.0).origin - p
	site.at = Transform3D(Basis(Vector3.UP, atan2(to.x, to.z)), Vector3(p.x, _height(_cell(p)) - 0.05, p.z))
	site.radius = radius
	site.clear = clear
	site.build = build
	_sites.append(site)
	_occupy(p, clear)


func _lit(build: Callable) -> Callable:
	return func(b: MeshBatch, at: Transform3D) -> void: _floodlit(b, build.bind(b, at))


func _raise_sites() -> void:
	for site in _sites:
		var b := MeshBatch.new()
		site.build.call(b, site.at)
		b.commit(_parent, SurfaceArt.solid())
		_tourist_sign(site.distance - (150.0 if "타워" in site.title else 62.0), site.title)
		placed.append([site.title, site.distance])
		if site.title == "이순신 장군 동상":  # 동상이 선 돌 광장
			_plaza(SQUARE[0], SQUARE[1], -12.6, -47.0, Color("cfcabd"))
			for k in 11:  # 광장 안쪽의 은행나무와 물줄기
				_plant_at("maple", SQUARE[0], _course.place(SQUARE[0] + 8.0 + k * 18.0, -44.0).origin + Vector3.DOWN * 0.4, _rng.randf_range(6.0, 7.4), GINKGO)
			for k in 7:
				var jet := site.at * Vector3(-9.0 + k * 3.0, 0.0, 13.0)
				_batch(_solid, site.distance).cone(jet, 0.16, 2.6 + (k % 2) * 0.8, 6, Color("e8f2f6"), 0.5)
		elif site.title == "여의도 국회의사당":
			for k in 26:
				var a := TAU * k / 26.0
				var p := site.at * Vector3(cos(a) * 66.0, 0, sin(a) * 52.0)
				if _far_from_road(p, 16.0):
					_plant_at("maple", site.distance, p + Vector3.DOWN * 0.3, _rng.randf_range(6.0, 8.0), BLOSSOM if k % 2 else LEAF)


## 길 옆 바닥에 까는 돌판.
func _plaza(from: float, to: float, near: float, far: float, color: Color) -> void:
	var c := _course
	var up := Vector3.UP * 0.06
	for i in range(c.index_at(from), c.index_at(to), 2):
		var b := _batch(_solid, i * c.spacing)
		var out := c.edge(i, far)
		var out_next := c.edge(i + 2, far)
		out.y = LAND_Y
		out_next.y = LAND_Y
		b.quad(c.edge(i, near) + Vector3.DOWN * 0.1, c.edge(i + 2, near) + Vector3.DOWN * 0.1, out_next + up, out + up, color.darkened(0.05 * ((i / 2) % 2)))


## 자리 둘레 radius 안에는 다른 건물을 세우지 않게 적어 둔다. 큰 자리는 여러 칸에 나누어 적는다.
func _occupy(p: Vector3, radius: float) -> void:
	var low := Vector2i(floori((p.x - radius) / 50.0), floori((p.z - radius) / 50.0))
	var high := Vector2i(floori((p.x + radius) / 50.0), floori((p.z + radius) / 50.0))
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			var key := Vector2i(x, z)
			if not _built.has(key):
				_built[key] = []
			_built[key].append([p, radius])


func _is_free(p: Vector3, radius: float) -> bool:
	var here := Vector2i(floori(p.x / 50.0), floori(p.z / 50.0))
	for x in range(here.x - 1, here.x + 2):
		for z in range(here.y - 1, here.y + 2):
			for o: Array in _built.get(Vector2i(x, z), []):
				var at: Vector3 = o[0]
				if Vector2(at.x - p.x, at.z - p.z).length() < float(o[1]) + radius:
					return false
	return true


func _blocks() -> void:
	for zone: Array in BLOCKS:
		for side: float in ([-1.0, 1.0] if zone[2] else [-1.0]):
			for row: Array in zone[3]:
				var s: float = zone[0]
				while s < zone[1]:
					s += _raise(s, side * float(row[0]), row[1], _rng.randi_range(row[2], row[3]))


## 건물 하나를 세우고, 다음 자리까지의 거리를 돌려준다.
func _raise(s: float, offset: float, kind: String, floors: int) -> float:
	var variant := _rng.randi() % 5
	var at := _beside(s, offset, _rng.randf_range(-0.03, 0.03))
	var half: float = {"shop": 6.0, "office": 9.6, "glass": 13.6, "flat": 17.0}[kind]
	if kind == "flat" and variant < 2:  # 옆면이 길을 보는 동도 섞는다
		at.basis = at.basis * Basis(Vector3.UP, PI / 2.0)
	if s > TUNNEL[0] - 30.0 and s < TUNNEL[1] + 20.0 or not _far_from_road(at.origin, half + 13.0) or not _is_free(at.origin, half):
		return 7.0
	_occupy(at.origin, half)
	at.origin.y = minf(at.origin.y, _course.points[_course.index_at(s)].y)
	var key := [kind, floors, variant]
	if not _stamps.has(key):
		_stamps[key] = _model(kind, floors, variant)
	_batch(_towers if floors > 9 else _solid, s).stamp(_stamps[key], at)
	return half * 2.0 + 0.5


func _model(kind: String, floors: int, variant: int) -> MeshBatch:
	var b := MeshBatch.new()
	var pick := floors * 5 + variant
	match kind:
		"shop":
			KoreaProps.office(b, Transform3D.IDENTITY, Vector2(10.0 + variant * 0.4, 9.5), floors, TONES[pick % 7], SIGNS[pick % 6])
			b.finish = Vector2(2, 0)
			for i in floors - 1:  # 층마다 다른 가게 간판
				b.box(Transform3D(Basis.IDENTITY, Vector3(-1.2 + variant * 0.5, 6.9 + i * 3.4, 5.0)), Vector3(6.4, 0.75, 0.3), SIGNS[(pick + i * 2 + 1) % 6])
			b.box(Transform3D(Basis.IDENTITY, Vector3(-4.6, 5.0, 5.35)), Vector3(0.28, 3.4, 0.95), SIGNS[(pick + 3) % 6].lightened(0.2))
			b.finish = Vector2.ZERO
		"office":
			var size := Vector2(15.5 + variant * 0.7, 12.0 + variant % 3)
			if variant == 3:
				SeoulLandmarks.glass_tower(b, Transform3D.IDENTITY, size - Vector2.ONE, floors, GLASS[pick % 7], 3 * (floors % 2))
			elif variant == 4:
				SeoulLandmarks.brick_block(b, Transform3D.IDENTITY, size, floors, BRICKS[pick % 5], SIGNS[pick % 6])
			else:
				KoreaProps.office(b, Transform3D.IDENTITY, size, floors, TONES[pick % 7], SIGNS[pick % 6])
		"glass":
			SeoulLandmarks.glass_tower(b, Transform3D.IDENTITY, Vector2(21.0 + variant, 19.0 + (variant * 2) % 5), floors, GLASS[pick % 7], pick % 4)
		"flat":
			SeoulLandmarks.flat_block(b, Transform3D.IDENTITY, floors, STRIPES[pick % 4])
	return b


## 강남역 네거리: 출입구 네 곳, 횡단보도, 전광판이 걸린 빌딩과 물결치는 유리 빌딩, 정류장의 버스.
func _station() -> void:
	var c := _course
	placed.append(["강남역", STATION])
	placed.append(["테헤란로", 9690.0])
	_tourist_sign(STATION - 95.0, "강남역")
	_side_street(STATION, 15.0)
	_crosswalk(STATION - 15.0)
	_crosswalk(STATION + 13.0)
	var exits := [[STATION - 38.0, -16.4], [STATION - 38.0, 16.4], [STATION + 36.0, -16.4], [STATION + 36.0, 16.4]]
	for i in exits.size():
		var s: float = exits[i][0]
		var side := signf(exits[i][1])
		var at := _beside(s, exits[i][1], 0.0 if side < 0.0 else PI)  # 계단은 다가오는 쪽으로 열린다
		at.origin.y = c.points[c.index_at(s)].y - 0.1
		var b := _batch(_solid, s)
		SeoulLandmarks.subway_entrance(b, at)
		var post := at * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(7.4, 0, -side * 1.2))
		SeoulLandmarks.exit_post(b, post)
		_text(at * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(5.52, 2.95, 0)), "강남역", 0.0042).add_to_group("lit")
		_text(post.translated_local(Vector3(0, 4.0, 0.14)), str([11, 10, 12, 9][i]), 0.0085, Color("26323c"))
		_occupy(at.origin, 8.0)
	SeoulLandmarks.wave_tower(_batch(_solid, STATION + 34.0), _corner_lot(STATION + 34.0, -43.0, 0.25))
	for lot: Array in [[STATION - 36.0, -38.0, 17, "강남"], [STATION - 36.0, 38.0, 14, "SEOUL"], [STATION + 34.0, 38.0, 20, "안전 운전!"]]:
		var at := _corner_lot(lot[0], lot[1], -0.45 * signf(lot[1]))
		SeoulLandmarks.glass_tower(_batch(_solid, lot[0]), at, Vector2(22, 20), lot[2], GLASS[int(lot[2]) % 7], 0)
		_screen(at.translated_local(Vector3(0, 19.0, 10.35)), Vector2(18.0, 11.0), lot[2], lot[3])
	for stop: Array in [[STATION - 66.0, 15.6, Color("2f62b5")], [STATION + 66.0, -15.6, Color("3f9a52")], [5290.0, 15.6, Color("2f62b5")], [7010.0, -15.6, Color("d23b33")], [12250.0, -15.6, Color("3f9a52")]]:
		var at := _beside(stop[0], stop[1], PI if stop[1] < 0.0 else 0.0)
		at.origin.y = c.points[c.index_at(stop[0])].y - 0.15
		SeoulLandmarks.city_bus(_batch(_solid, stop[0]), at, stop[2])
		_occupy(at.origin, 6.0)
	# 동대문 옷 시장의 높은 빌딩에도 전광판을 단다.
	var market := _corner_lot(6960.0, 40.0, -0.4)
	SeoulLandmarks.glass_tower(_batch(_solid, 6960.0), market, Vector2(24, 20), 17, GLASS[2], 0)
	_screen(market.translated_local(Vector3(0, 21.0, 10.35)), Vector2(16.0, 13.0), 3.3, "새벽 시장")


## 네거리 모퉁이의 터. turn만큼 다가오는 쪽으로 돌려 세운다.
func _corner_lot(s: float, offset: float, turn: float) -> Transform3D:
	var at := _beside(s, offset, turn)
	at.origin.y = LAND_Y
	_occupy(at.origin, 17.0)
	return at


## 길을 가로지르는 옆길. 벽이 막고 있어 들어갈 수는 없다.
func _side_street(s: float, width: float) -> void:
	var b := _batch(_solid, s)
	for side: float in [-1.0, 1.0]:
		var at := _course.place(s, side * 75.0)
		b.box(Transform3D(at.basis, Vector3(at.origin.x, _course.place(s, 0.0).origin.y - 0.42, at.origin.z)), Vector3(125.0, 0.7, width), Color("55585f"))
		for k in 9:
			b.box(Transform3D(at.basis, _course.place(s, side * (20.0 + k * 12.0)).origin + Vector3.DOWN * 0.06), Vector3(5.0, 0.03, 0.22), Color("d9a92c"))
		for k in 6:
			_occupy(_course.place(s, side * (24.0 + k * 20.0)).origin, 9.0)


func _crosswalk(s: float) -> void:
	var b := _batch(_solid, s)
	for k in 12:
		b.box(_course.place(s, -6.3 + k * 1.15).translated(Vector3.UP * 0.012), Vector3(0.6, 0.02, 4.4), Color("e4e4de"))


## 건물 앞면의 전광판과 그 위의 글자.
func _screen(at: Transform3D, size: Vector2, seed_value: float, text: String) -> void:
	var frame := MeshBatch.new()
	frame.box(at.translated_local(Vector3(0, 0, -0.12)), Vector3(size.x + 0.8, size.y + 0.8, 0.3), Color("2a2d31"))
	frame.commit(_parent, SurfaceArt.solid())
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = SurfaceArt.screen(fmod(seed_value * 0.37, 7.0))
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.transform = at.translated_local(Vector3(0, 0, 0.08))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parent.add_child(node)
	_text(at.translated_local(Vector3(0, 0, 0.2)), text, 0.021 if text.length() < 6 else 0.017).add_to_group("lit")


## 땅 격자 밖으로 이어지는 넓은 땅. 다리가 지나는 강만 비워 둔다.
func _banks() -> void:
	var b := MeshBatch.new()
	var left := _origin.x + 6.0
	var right := _origin.x + (_columns - 1) * _cell_size - 6.0
	var behind := _origin.y + (_rows - 1) * _cell_size
	var north := _road_z(CROSSING[0])
	var south := _road_z(CROSSING[1])
	var ahead := _origin.y
	_slab(b, right, right + WIDE, north, behind + 900.0)
	_slab(b, right, right + WIDE, ahead - 1100.0, south)
	_slab(b, left - WIDE, left, north, _road_z(RIVERSIDE))
	_slab(b, left - WIDE, left, ahead - 1100.0, south)
	_slab(b, left, right, ahead - 1100.0, ahead + 6.0)
	_slab(b, _course.points[0].x - 20.0, right, behind - 6.0, behind + 900.0)
	b.commit(_parent, SurfaceArt.ground(CONCRETE.darkened(0.12), 0.07))


func _road_z(s: float) -> float:
	return _course.place(s, 0.0).origin.z


func _slab(b: MeshBatch, x0: float, x1: float, z0: float, z1: float) -> void:
	var y := LAND_Y - 0.04
	b.quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), _inland)
	for z: float in [z0, z1]:
		b.quad(Vector3(x0, y, z), Vector3(x1, y, z), Vector3(x1, y - 5.0, z), Vector3(x0, y - 5.0, z), CONCRETE)
	for x: float in [x0, x1]:
		b.quad(Vector3(x, y, z0), Vector3(x, y, z1), Vector3(x, y - 5.0, z1), Vector3(x, y - 5.0, z0), CONCRETE)


## 강 건너 땅끝의 x. 도로를 따라 굽어 강폭이 200m쯤으로 이어진다.
func _shore_x(z: float) -> float:
	var at := clampf(-z / 100.0, 0.0, _shore.size() - 1.0)
	return lerpf(_shore[int(at)], _shore[mini(int(at) + 1, _shore.size() - 1)], at - int(at))


## 강 건너: 땅과 아파트 단지, 붉은 다리 두 개, 유람선.
func _far_bank() -> void:
	var c := _course
	var last := _road_z(RIVERSIDE) + 240.0
	var raw := PackedFloat32Array()
	for n in int(-last / 100.0) + 2:
		var edge := INF
		for i in range(0, c.index_at(RIVERSIDE), 8):
			if absf(c.points[i].z + n * 100.0) < 330.0:
				edge = minf(edge, c.points[i].x)
		raw.append(edge - 205.0)
	for n in raw.size():
		var sum := 0.0
		for k in range(n - 3, n + 4):
			sum += raw[clampi(k, 0, raw.size() - 1)]
		_shore.append(sum / 7.0)
	var land := MeshBatch.new()
	var y := LAND_Y
	var z := 1400.0
	while z > last:
		var next := maxf(z - 100.0, last)
		var a := _shore_x(z)
		var d := _shore_x(next)
		land.quad(Vector3(a, y, z), Vector3(d, y, next), Vector3(d - WIDE, y, next), Vector3(a - WIDE, y, z), Color("8b9670"))
		land.quad(Vector3(a, y, z), Vector3(d, y, next), Vector3(d, y - 5.0, next), Vector3(a, y - 5.0, z), CONCRETE)
		z = next
	var end := _shore_x(last)
	land.quad(Vector3(end, y, last), Vector3(end - WIDE, y, last), Vector3(end - WIDE, y - 5.0, last), Vector3(end, y - 5.0, last), CONCRETE)
	land.commit(_parent, SurfaceArt.ground(CONCRETE.darkened(0.12), 0.07))
	for row in 3:
		z = 620.0 + row * 13.0
		var n := 0
		while z > last + 30.0:
			var at := Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(_shore_x(z) - 34.0 - row * 48.0, y, z))
			_skyline(at, _rng.randi_range(12, 20) + row * 4, (n / 4 + row) % 4)
			n += 1
			z -= 39.0 if n % 5 else 64.0
	var bridges := _shuffled([905.0, 1480.0, 2900.0, 3700.0]).slice(0, 2)
	bridges.sort()
	for s: float in bridges:
		var near := c.place(s, 25.0).origin
		var b := MeshBatch.new()
		_floodlit(b, KoreaLandmarks.river_bridge.bind(b, Vector3(near.x, y, near.z), Vector3(_shore_x(near.z), y, near.z)))
		b.commit(_parent, SurfaceArt.solid())
	placed.append(["한강 다리", bridges[0]])
	for i in 9:  # 유람선
		var s := 260.0 + i * 440.0
		var p := c.place(s, _rng.randf_range(84.0, 120.0)).origin
		if _far_from_road(p, 62.0) and bridges.all(func(o: float) -> bool: return absf(o - s) > 60.0):
			_cruise_boat(_batch(_distant, s), Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.3, 0.3)), Vector3(p.x, SEA_Y, p.z)))


## 멀리 보이는 아파트 한 동.
func _skyline(at: Transform3D, floors: int, stripe: int) -> void:
	var key := ["far", floors, stripe]
	if not _stamps.has(key):
		_stamps[key] = MeshBatch.new()
		SeoulLandmarks.flat_block(_stamps[key], Transform3D.IDENTITY, floors, STRIPES[stripe])
	_batch(_distant, -at.origin.z / 2.0).stamp(_stamps[key], at)


## 한강을 건너는 다리와 양쪽 강변.
func _crossing() -> void:
	var c := _course
	var at := c.place(PYLON, 0.0)
	var b := MeshBatch.new()
	_floodlit(b, SeoulLandmarks.cable_bridge.bind(b, at, 13.4, at.origin.y - SEA_Y + 4.0))
	b.commit(_parent, SurfaceArt.solid())
	_tourist_sign(CROSSING[0] - 70.0, "올림픽대교")
	placed.append(["올림픽대교", CROSSING[0] + 60.0])
	var steel := Color("c3c9cc")
	var s: float = CROSSING[0] - 24.0
	while s < CROSSING[1] + 24.0:  # 상판 옆면과 난간
		var part := _batch(_solid, s)
		var here := c.place(s + 2.0, 0.0)
		for side: float in [-1.0, 1.0]:
			part.box(here.translated_local(Vector3(side * 12.62, -0.75, 0)), Vector3(0.3, 1.5, 4.0), Color("d3d0c6"))
			part.box(here.translated_local(Vector3(side * 12.4, 0.9, 0)), Vector3(0.09, 0.09, 4.0), steel)
			part.box(here.translated_local(Vector3(side * 12.4, 0.45, 0)), Vector3(0.07, 0.07, 4.0), steel)
			part.box(here.translated_local(Vector3(side * 12.4, 0.45, -2.0)), Vector3(0.11, 1.0, 0.11), steel)
		s += 4.0
	for k in 7:  # 교각
		var p := c.place(lerpf(CROSSING[0] + 20.0, CROSSING[1] - 20.0, k / 6.0), 0.0)
		if k != 3:
			_batch(_solid, CROSSING[0] + k * 85.0).box(p.translated_local(Vector3(0, -6.0, 0)), Vector3(17.0, 8.0, 3.0), Color("b9bcbd"))
	var north := _road_z(CROSSING[0])
	var south := _road_z(CROSSING[1])
	var middle := at.origin.x
	for x: float in [-520.0, 470.0]:  # 나란히 놓인 다른 다리
		var red := MeshBatch.new()
		_floodlit(red, KoreaLandmarks.river_bridge.bind(red, Vector3(middle + x, LAND_Y, north), Vector3(middle + x, LAND_Y, south)))
		red.commit(_parent, SurfaceArt.solid())
	for row in 3:
		for k in 46:
			var x := middle - 990.0 + k * 43.0 + row * 17.0
			for bank: float in [-1.0, 1.0]:
				var p := Vector3(x, LAND_Y, (south - 34.0 - row * 46.0) if bank < 0.0 else (north + 34.0 + row * 46.0))
				if _far_from_road(p, 34.0) and _is_free(p, 17.0):
					_occupy(p, 17.0)
					_skyline(Transform3D(Basis(Vector3.UP, 0.0 if bank < 0.0 else PI), p), _rng.randi_range(12, 20) + row * 5, (k / 5 + row) % 4)
	for x: float in [-380.0, -230.0, -110.0, 120.0, 260.0, 400.0]:
		_cruise_boat(_batch(_distant, PYLON), Transform3D(Basis(Vector3.UP, PI / 2.0 + _rng.randf_range(-0.3, 0.3)), Vector3(middle + x, SEA_Y, lerpf(north, south, _rng.randf_range(0.25, 0.75)))))


func _cruise_boat(b: MeshBatch, at: Transform3D) -> void:
	b.box(at.translated_local(Vector3(0, 0.9, 0)), Vector3(6.0, 1.8, 24.0), Color("eef0f0"))
	b.box(at.translated_local(Vector3(0, 0.5, 0)), Vector3(6.1, 0.5, 24.1), Color("2a62b8"))
	for level in 2:
		KoreaProps._window(b, at, Vector3(0, 2.9 + level * 2.4, 1.0 + level), Vector3(5.0, 1.5, 18.0 - level * 5.0), Color("3f5f78"))
		b.box(at.translated_local(Vector3(0, 3.9 + level * 2.4, 1.0 + level)), Vector3(5.6, 0.3, 19.0 - level * 5.0), Color("e4e6e6"))


## 가로등과 표지판, 가로수.
func _street() -> void:
	var c := _course
	for board: Array in [[250.0, "여의도\n국회 앞길"], [1240.0, "여의도 강변\n시내  4"], [2330.0, "강변북로\n남산터널  2"], [3480.0, "남산터널  0.7\n광화문  2"],
			[4560.0, "시청  0.4\n광화문  1"], [5226.0, "세종대로"], [6340.0, "종로\n동대문  0.3"], [7470.0, "올림픽대교  0.7\n강남  2"],
			[8960.0, "강남역  0.5\n잠실  3"], [9606.0, "테헤란로"], [10560.0, "잠실  1.5\n송파  2"], [11300.0, "잠실  0.5\n올림픽공원  2"]]:
		_road_sign(board[0], board[1])
	for stretch: Array in [[10.0, 1720.0], [2240.0, TUNNEL[0] - 20.0], [8860.0, 9330.0], [11240.0, c.length - 10.0]]:
		_verge(stretch[0], stretch[1], _grass, 0.10)
	_lamps(20.0, TUNNEL[0] - 12.0, 38.0)
	_lamps(TUNNEL[1] + 14.0, c.length - 12.0, 38.0)
	for row: Array in TREE_ROWS:
		var s: float = row[0]
		while s < row[1]:
			for side: float in ([-1.0, 1.0] if row[3] else [-1.0]):
				var p := c.place(s, side * (c.wall_offset + 3.4)).origin
				var opening := absf(s - STATION) < 60.0 or side < 0.0 and (s > SQUARE[0] - 30.0 and s < SQUARE[1] or _hides_sign(s))
				if not opening and not _hides_site(p) and _far_from_road(p, c.wall_offset + 2.6):
					var tint: Color = row[4]
					_plant_at("maple", s, p + Vector3.DOWN * 0.3, _rng.randf_range(5.0, 6.6), tint.darkened(_rng.randf_range(0.0, 0.12)))
			s += row[2]
	for stretch: Array in [[c.start_distance + 24.0, 7], [c.finish - 80.0, 8]]:
		for i: int in stretch[1]:
			for side: float in [-1.0, 1.0]:
				var d: float = stretch[0] + i * 9.0
				KoreaProps.banner_flag(_batch(_solid, d), c.place(d, side * (c.wall_offset + 1.6)), i + int(side))
	_cloth(105.0, "서울 도심 랠리", Color("2a62b8"))
	_cloth(7090.0, "달려라! 힘내라!", Color("2f8f56"))
	_cloth(c.finish - 110.0, "끝까지 밟아라!", Color("c9352b"))


func _hides_site(p: Vector3) -> bool:
	return _sites.any(func(o: Site) -> bool: return Vector2(o.at.origin.x - p.x, o.at.origin.z - p.z).length() < o.clear)


## 길 오른쪽 s에 나무를 심으면 바로 뒤의 안내판을 가리는지.
func _hides_sign(s: float) -> bool:
	return _signs.any(func(at: float) -> bool: return at - s > -5.0 and at - s < 34.0)


## 시가지 둘레의 산줄기. 다리가 지나는 강 자리는 비워 둔다.
func _horizon() -> void:
	var hills := {}
	var left := _origin.x
	var right := _origin.x + _columns * _cell_size
	var ahead := _origin.y
	var river := (_road_z(CROSSING[0]) + _road_z(CROSSING[1])) / 2.0
	var z := 700.0
	var n := 0
	while z > ahead - 500.0:
		for side: float in [-1.0, 1.0]:
			var r := _rng.randf_range(190, 290)
			var far := 430.0 + 120.0 * (n % 3) + (330.0 if side < 0.0 and z > _road_z(RIVERSIDE) else 0.0)
			if absf(z - river) < 600.0:
				far += 900.0
			var x := left - far if side < 0.0 else right + far
			if not hills.has(int(z / 1500.0)):
				hills[int(z / 1500.0)] = MeshBatch.new()
			KoreaProps.round_hill(hills[int(z / 1500.0)], Vector3(x, -6, z), Vector2(r, r * 1.2), r * _rng.randf_range(0.36, 0.5), Color("5d8166"), _rng)
		z -= 205.0
		n += 1
	var front := MeshBatch.new()
	for i in 8:  # 길 앞쪽의 산줄기
		var r := _rng.randf_range(200, 300)
		KoreaProps.round_hill(front, Vector3(lerpf(left - 400.0, right + 400.0, i / 7.0), -6, ahead - 640.0 - 90.0 * (i % 2)), Vector2(r * 1.2, r), r * 0.62, Color("66877a"), _rng)
	for batch: MeshBatch in hills.values() + [front]:
		batch.commit(_parent, SurfaceArt.ground(Color("a9a59b"), 0.022))
	# 광화문 뒤의 바위산. 봉우리 하나가 높고 양쪽으로 산줄기가 내려온다.
	var street := _course.place(5400.0, 0.0)
	var rocks := MeshBatch.new()
	for peak: Array in [[1090.0, 40.0, 400.0, 265.0], [930.0, 360.0, 270.0, 165.0], [1230.0, -130.0, 270.0, 190.0], [1240.0, 640.0, 330.0, 170.0]]:
		var p := street.origin - street.basis.z * float(peak[0]) - street.basis.x * float(peak[1])
		KoreaProps.round_hill(rocks, Vector3(p.x, -8, p.z), Vector2(peak[2], peak[2] * 0.92), peak[3], Color("5f7f63"), _rng)
	rocks.commit(_parent, SurfaceArt.ground(Color("948f86"), 0.022))
