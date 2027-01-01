class_name Course
extends RefCounted
## 중심선 데이터. 직선과 원호 목록을 일정 간격의 점으로 펼친다.
## closed면 순환 코스, 아니면 출발점에서 결승선까지 한 번 달리는 코스다.

const STEP := 2.0
## 가까운 점을 빨리 찾으려고 점을 나누어 담는 바둑판 한 칸의 크기.
const TILE := 64.0

var id := ""
var title := ""
var half_width := 5.5
var wall_offset := 8.0
var points := PackedVector3Array()
var headings := PackedFloat32Array()  # 왼쪽으로 도는 각도(라디안), 0은 -Z 방향
var curvature := PackedFloat32Array()
var surfaces := PackedStringArray()
var length := 0.0
var spacing := STEP
var closing_error := 0.0
var closed := true
var scenery := ""
var start_distance := 0.0
var checkpoints: Array[float] = []
var finish := 0.0
var dev_splits: Array[float] = []
var towns: Array = []  # 체크포인트를 지나면 들어서는 도시. 월드투어에만 있다

var _tiles: Dictionary[Vector2i, PackedInt32Array] = {}


static func load_file(path: String) -> Course:
	var data := Tuning.read_json(path)
	var c := Course.new()
	c.id = data.get("id", "")
	c.title = data["name"]
	c.half_width = data["half_width"]
	c.wall_offset = data["wall_offset"]
	c.closed = data.get("closed", true)
	c.scenery = data.get("scenery", "")
	c.start_distance = data.get("start", 0.0)
	c.finish = data.get("finish", 0.0)
	c.checkpoints.assign(data.get("checkpoints", []))
	c.dev_splits.assign(data.get("dev_splits", []))
	c.towns = data.get("towns", [])
	for seg: Dictionary in data["segments"]:
		c.length += _segment_length(seg)
	var count := roundi(c.length / STEP)
	c.spacing = c.length / count
	var pos := Vector3.ZERO
	var heading := 0.0
	var walked := 0.0
	for seg: Dictionary in data["segments"]:
		var seg_length := _segment_length(seg)
		var k := 0.0
		if seg["type"] == "arc":
			k = signf(seg["turn_left_deg"]) / float(seg["radius"])
		while c.points.size() < count and c.points.size() * c.spacing < walked + seg_length - 0.0001:
			var local := c.points.size() * c.spacing - walked
			var point := _advance(pos, heading, k, local)
			point.y += float(seg.get("rise", 0.0)) * smoothstep(0.0, seg_length, local)
			c.points.append(point)
			c.headings.append(heading + k * local)
			c.curvature.append(k)
			c.surfaces.append(seg["surface"])
		pos = _advance(pos, heading, k, seg_length)
		pos.y += float(seg.get("rise", 0.0))
		heading += k * seg_length
		walked += seg_length
	c.closing_error = pos.length()
	return c


## 결과 화면에 적을 구간 이름. 도시가 있는 길은 그 구간에서 달린 도시의 이름을 쓴다.
func section_name(index: int) -> String:
	if towns.is_empty():
		return "구간 %d" % (index + 1)
	return "서울" if index == 0 else towns[index - 1]


static func _segment_length(seg: Dictionary) -> float:
	if seg["type"] == "straight":
		return seg["length"]
	return float(seg["radius"]) * deg_to_rad(absf(seg["turn_left_deg"]))


static func _advance(pos: Vector3, heading: float, k: float, dist: float) -> Vector3:
	if is_zero_approx(k):
		return pos + direction(heading) * dist
	var left := direction(heading + PI / 2.0)
	var center := pos + left / k
	return center - direction(heading + k * dist + PI / 2.0) / k


static func direction(heading: float) -> Vector3:
	return Vector3(-sin(heading), 0.0, -cos(heading))


func size() -> int:
	return points.size()


## 번호를 코스 안으로 되돌린다. 순환 코스는 이어지고, 아니면 끝에서 멈춘다.
func wrap_index(i: int) -> int:
	return posmod(i, size()) if closed else clampi(i, 0, size() - 1)


func index_at(distance: float) -> int:
	return wrap_index(floori(distance / spacing))


## 이어 붙일 수 있는 구간의 수. 순환 코스는 마지막 점이 첫 점으로 이어진다.
func span_count() -> int:
	return size() if closed else size() - 1


## 거리와 왼쪽 offset으로 정한 도로 위 위치와 방향.
func place(distance: float, offset: float) -> Transform3D:
	var i := index_at(distance)
	var j := wrap_index(i + 1)
	var t := clampf(distance / spacing - floorf(distance / spacing), 0.0, 1.0)
	var heading := lerp_angle(headings[i], headings[j], t)
	var pos := points[i].lerp(points[j], t) + direction(heading + PI / 2.0) * offset
	var rise := points[j].y - points[i].y
	return Transform3D(Basis(Vector3.UP, heading) * Basis(Vector3.RIGHT, atan2(rise, spacing)), pos)


## 위치를 (코스를 따라간 거리, 왼쪽 offset)으로 바꾼다. i는 nearest()의 결과.
func locate(pos: Vector3, i: int) -> Vector2:
	var d := pos - points[i]
	return Vector2(i * spacing + d.dot(direction(headings[i])), d.dot(direction(headings[i] + PI / 2.0)))


## 상대 차량이 지점마다 낼 수 있는 속도. 코너 한계에서 거꾸로 제동 거리를 반영한다.
## 플레이어가 고른 차와 상관없이 언제나 같은 공통 차량 값을 쓴다.
func speed_profile(braking: float) -> PackedFloat32Array:
	var top := Tuning.common("top_speed") * 0.95
	var profile := PackedFloat32Array()
	profile.resize(size())
	for i in size():
		var grip := Tuning.road_grip(surfaces[i]) * Tuning.common("grip_scale") * Vehicle.GRAVITY
		profile[i] = minf(top, sqrt(grip / maxf(absf(curvature[i]), 0.0001)))
	for i in range(size() - 2, -1, -1):
		profile[i] = minf(profile[i], sqrt(profile[i + 1] ** 2 + 2.0 * braking * spacing))
	return profile


## 중심선에서 왼쪽으로 offset만큼 떨어진 점.
func edge(i: int, offset: float) -> Vector3:
	i = wrap_index(i)
	return points[i] + direction(headings[i] + PI / 2.0) * offset


func start_transform() -> Transform3D:
	var xf := place(start_distance, 0.0)
	return xf.translated(Vector3.UP * Vehicle.SPAWN_HEIGHT)


## 가장 가까운 중심선 번호. hint가 있으면 그 근처만 찾는다.
func nearest(pos: Vector3, hint := -1) -> int:
	if hint < 0:
		return _nearest_of_all(pos)
	var best := 0
	var best_d := INF
	for raw in range(hint - 15, hint + 16):
		var i := wrap_index(raw)
		var d := points[i].distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best = i
	return best


## 둘레 아홉 칸에서 찾고, 한 칸 거리 안에 없으면 듬성듬성 훑은 뒤 그 둘레를 다시 본다.
func _nearest_of_all(pos: Vector3) -> int:
	if _tiles.is_empty():
		for i in size():
			var tile := _tile(points[i])
			if not _tiles.has(tile):
				_tiles[tile] = PackedInt32Array()
			_tiles[tile].append(i)
	var best := -1
	var best_d := TILE * TILE
	var here := _tile(pos)
	for x in range(here.x - 1, here.x + 2):
		for z in range(here.y - 1, here.y + 2):
			for i in _tiles.get(Vector2i(x, z), PackedInt32Array()):
				var d := points[i].distance_squared_to(pos)
				if d < best_d:
					best_d = d
					best = i
	if best >= 0:
		return best
	best_d = INF
	for i in range(0, size(), 12):
		var d := points[i].distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best = i
	return nearest(pos, best)


static func _tile(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / TILE), floori(pos.z / TILE))
