class_name SaveData
extends RefCounted
## 설정, 코스별 최고 기록, 고스트, 챔피언십 최고 성적. 모두 사용자 폴더에 둔다.

const PATH := "user://save.json"
const GHOST_PATH := "user://ghost_%s.json"

## 4K 창 모드는 화면 합성 때문에 끊길 수 있어 전체 화면이 기본이다.
static var settings := {"voice": "ko", "volume": 0.8, "vibration": true, "fullscreen": true, "car": "chadol", "manual": false}
static var best := {}  # 코스 id -> {time, splits, car}
static var championship := {}  # {place, time, car}
## 시험과 자동 운전 중에는 꺼서 플레이어의 기록을 건드리지 않는다.
static var enabled := true


static func load_all() -> void:
	if not enabled or not FileAccess.file_exists(PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not data is Dictionary:
		return
	for key: String in settings:
		var saved: Variant = data.get("settings", {}).get(key)
		if typeof(saved) == typeof(settings[key]):
			settings[key] = saved
	best = data.get("best", {})
	championship = data.get("championship", {})


static func save() -> void:
	if enabled:
		_write(PATH, {"settings": settings, "best": best, "championship": championship})


## 새 최고 기록이면 고스트와 함께 저장하고 true를 돌려준다.
static func submit_time(course: String, time: float, splits: Array, car: String, frames: Array) -> bool:
	if best.has(course) and float(best[course]["time"]) <= time:
		return false
	best[course] = {"time": time, "splits": splits.duplicate(), "car": car}
	if enabled:
		_write(GHOST_PATH % course, {"car": car, "time": time, "step": Ghost.STEP, "frames": frames})
	save()
	return true


static func submit_championship(place: int, time: float, car: String) -> bool:
	var better: bool = championship.is_empty() or place < int(championship["place"]) \
		or (place == int(championship["place"]) and time < float(championship["time"]))
	if better:
		championship = {"place": place, "time": time, "car": car}
		save()
	return better


static func load_ghost(course: String) -> Dictionary:
	var path := GHOST_PATH % course
	if not enabled or not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary and data.has("frames") else {}


static func _write(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))
