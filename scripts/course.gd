class_name Course
extends RefCounted
## 중심선 데이터. 직선과 원호 목록을 일정 간격의 점으로 펼친다.

const STEP := 2.0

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


static func load_file(path: String) -> Course:
	var data := Tuning.read_json(path)
	var c := Course.new()
	c.title = data["name"]
	c.half_width = data["half_width"]
	c.wall_offset = data["wall_offset"]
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
			c.points.append(_advance(pos, heading, k, local))
			c.headings.append(heading + k * local)
			c.curvature.append(k)
			c.surfaces.append(seg["surface"])
		pos = _advance(pos, heading, k, seg_length)
		heading += k * seg_length
		walked += seg_length
	c.closing_error = pos.length()
	return c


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


## 중심선에서 왼쪽으로 offset만큼 떨어진 점.
func edge(i: int, offset: float) -> Vector3:
	i = posmod(i, size())
	return points[i] + direction(headings[i] + PI / 2.0) * offset


func start_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, headings[0]), points[0] + Vector3.UP * Vehicle.SPAWN_HEIGHT)


## 가장 가까운 중심선 번호. hint가 있으면 그 근처만 찾는다.
func nearest(pos: Vector3, hint := -1) -> int:
	var best := 0
	var best_d := INF
	var candidates: Array = range(size()) if hint < 0 else range(hint - 15, hint + 16)
	for raw: int in candidates:
		var i := posmod(raw, size())
		var d := points[i].distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best = i
	return best
