class_name Session
extends RefCounted
## 한 번의 도전: 어떤 방식으로, 어떤 차로, 몇 번째 코스를 달리는지와 그동안의 결과.

enum Mode { CHAMPIONSHIP, TIME_ATTACK, PRACTICE, DRIVE }

const MODE_NAMES := ["챔피언십", "타임어택", "연습", "드라이브"]
const COURSES := [
	{"id": "coast", "name": "염전 해안길", "path": "res://config/courses/salt_coast.json", "note": "흙 · 소금 · 아스팔트\n넓은 코너에서 길게 미끄러지기"},
	{"id": "autumn", "name": "단풍 고갯길", "path": "res://config/courses/autumn_pass.json", "note": "자갈 · 진흙 · 아스팔트\n노면이 바뀌는 곳에서 속도 맞추기"},
	{"id": "hangang", "name": "한강 도심길", "path": "res://config/courses/hangang_city.json", "note": "아스팔트 · 약 13km\n여의도에서 광화문, 동대문, 강남을 지나 잠실까지"},
	{"id": "jeju", "name": "제주 숲길", "path": "res://config/courses/jeju_forest.json", "note": "흙 · 아스팔트 · 자갈\n유채꽃과 오름 사이의 굽이길"},
	{"id": "coal", "name": "탄광 산길", "path": "res://config/courses/coal_mountain.json", "note": "자갈 · 좁은 아스팔트\n연속 급코너와 헤어핀"},
	{"id": "neon", "name": "네온 밤거리", "path": "res://config/courses/neon_street.json", "note": "아스팔트 · 언제나 밤\n네온 간판이 늘어선 시내의 직각 코너", "skies": {
		"night": ["비 갠 밤", "비가 막 그쳤다. 젖은 길에 간판 불빛이 비치지만 미끄럽지는 않다."],
		"rain_night": ["비 오는 밤", "빗속을 달린다. 길이 더 미끄럽고, 제한 시간을 조금 더 준다."]}},
	{"id": "snow", "name": "설원 호숫길", "path": "res://config/courses/snow_lake.json", "note": "눈길 · 빙판 · 언제나 맑음\n노을 진 설원과 언 호수를 가로지르는 미끄러운 길", "skies": {
		"day": ["해 질 녘", "해가 산 위에 걸렸다. 눈밭이 붉게 물들고 숲 그림자가 길을 가로지른다."],
		"night": ["달밤", "달빛이 비친 눈길을 전조등으로 가르며 달린다."]}},
	{"id": "world", "name": "세계 월드투어", "path": "res://config/courses/world_tour.json", "note": "아스팔트 · 약 18km · 언제나 밤\n서울에서 상하이, 모스크바, 로마, 파리, 런던, 뉴욕, LA, 도쿄를 돌아 다시 서울로", "skies": {
		"night": ["비 갠 밤", "비가 막 그쳤다. 젖은 길에 도시의 불빛이 비치지만 미끄럽지는 않다."],
		"rain_night": ["비 오는 밤", "빗속의 세계 일주. 길이 더 미끄럽고, 제한 시간을 조금 더 준다."]}},
]
## 연습에서만 고를 수 있는 시험장.
const GROUNDS := [
	{"id": "loop", "name": "시험 코스", "path": "res://config/courses/test_loop.json", "note": "30초짜리 순환 코스"},
	{"id": "ground", "name": "노면 시험장", "path": "", "note": "노면 다섯 가지를 나란히 놓은 평지"},
]
const LAST_PLACE := Rivals.COUNT + 1

static var _roads := {}  # 코스 id -> 코스 파일의 내용

var mode := Mode.CHAMPIONSHIP
var course := 0
var car := "chadol"
var manual := false
## 하늘(Daylight.NAMES의 열쇠). any면 길마다 다르다.
var sky := "day"
var start_place := LAST_PLACE
var retries := 0
## 코스마다 {name, place, time, splits}
var results: Array[Dictionary] = []


func place() -> Dictionary:
	return (COURSES + GROUNDS)[course]


static func find(id: String) -> int:
	for i in (COURSES + GROUNDS).size():
		if (COURSES + GROUNDS)[i]["id"] == id:
			return i
	return 0


static func _road(id: String) -> Dictionary:
	if _roads.is_empty():
		for info: Dictionary in COURSES:
			_roads[info["id"]] = JSON.parse_string(FileAccess.get_file_as_string(info["path"]))
	return _roads.get(id, {})


## 기록이 지금의 길에서 나온 것인지 가릴 때 쓰는 구간 수. 모르는 길이면 -1.
static func section_count(id: String) -> int:
	var road := _road(id)
	return -1 if road.is_empty() else (road["checkpoints"] as Array).size() + 1


## 챔피언십에서 달리는 거리의 합(m). 길이 바뀌면 옛 성적과 견줄 수 없어 이것으로 가린다.
static func season_length() -> float:
	return roundf(COURSES.reduce(func(sum: float, info: Dictionary) -> float: return sum + _road(info["id"])["finish"] - _road(info["id"])["start"], 0.0))


## 고른 하늘이 없는 길에서 대신할 하늘. 가까운 것부터 적는다.
const INSTEAD := {"day": ["night"], "night": ["day"], "rain": ["rain_night", "day"], "rain_night": ["night"]}


## 이번 길의 하늘. 밤이나 맑은 날에만 달리는 길에서는 고른 것에 가까운 하늘로 바꾼다.
func pick_sky() -> String:
	var skies: Array = place().get("skies", Daylight.NAMES).keys()
	if sky == "any":
		return skies.pick_random()
	return ([sky] + INSTEAD[sky]).filter(func(id: String) -> bool: return id in skies)[0]


func has_rivals() -> bool:
	return mode == Mode.CHAMPIONSHIP


## 완주한 코스를 적는다. 같은 코스를 다시 달려 완주하면 새 결과로 바꾼다.
func finish(race: Race) -> void:
	while results.size() > course:
		results.pop_back()
	results.append({"name": place()["name"], "place": race.position, "time": race.elapsed, "splits": race.splits.duplicate()})


func has_next() -> bool:
	return mode == Mode.CHAMPIONSHIP and results.size() == course + 1 and course + 1 < COURSES.size()


## 이번 순위가 다음 코스의 출발 순위가 된다. 드라이브는 모든 길을 끝없이 돈다.
func advance() -> void:
	if mode == Mode.DRIVE:
		course = (course + 1) % COURSES.size()
		return
	start_place = results[course]["place"]
	course += 1


func is_complete() -> bool:
	return mode == Mode.CHAMPIONSHIP and results.size() == COURSES.size()


func total_time() -> float:
	return results.reduce(func(sum: float, r: Dictionary) -> float: return sum + r["time"], 0.0)


static func clock(seconds: float) -> String:
	return "%d:%05.2f" % [int(seconds) / 60, fmod(seconds, 60.0)]
