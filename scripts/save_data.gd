class_name SaveData
extends RefCounted
## 설정, 코스별 최고 기록, 고스트, 챔피언십 최고 성적. 모두 사용자 폴더에 둔다.

const FILE := "save.json"
const GHOST_FILE := "ghost_%s.json"

## 저장 위치. 시험에서는 플레이어의 파일을 건드리지 않게 다른 폴더로 바꾼다.
static var root := "user://"

## rich는 그래픽 "높음". 끄면 해상도, 계단 현상 제거, 나무 그림자를 줄여 느린 PC에 맞춘다.
## 4K 창 모드는 화면 합성 때문에 끊길 수 있어 전체 화면이 기본이다.
static var settings := {"voice": "ko", "volume": 0.8, "music": 0.6, "sky": "day", "vibration": true, "fullscreen": true, "rich": true, "car": "chadol", "manual": false}
static var best := {}  # 코스 id -> {time, splits, car}
static var championship := {}  # {place, time, car}
## 시험과 자동 운전 중에는 꺼서 플레이어의 기록을 건드리지 않는다.
static var enabled := true


static func load_all() -> void:
	if not enabled or not FileAccess.file_exists(root + FILE):
		return
	var data := _read(root + FILE)
	if data.is_empty():  # 깨진 파일은 지우지 않고 옆에 둔다
		DirAccess.rename_absolute(root + FILE, root + "save_broken.json")
		return
	var saved := _dict(data.get("settings"))
	for key: String in settings:
		if typeof(saved.get(key)) == typeof(settings[key]):
			settings[key] = saved[key]
	settings["volume"] = clampf(settings["volume"], 0.0, 1.0)
	settings["music"] = clampf(settings["music"], 0.0, 1.0)
	if not (settings["sky"] == "any" or Daylight.NAMES.has(settings["sky"])):
		settings["sky"] = "day"
	if not settings["voice"] in ["ko", "en"]:
		settings["voice"] = "ko"
	best = {}
	var records := _dict(data.get("best"))
	for id: String in records:
		var r := _dict(records[id])
		# 구간 수가 다르면 길이 바뀌기 전의 기록이다.
		if r.get("time") is float and r.get("splits") is Array and _all_numbers(r["splits"]) and (r["splits"] as Array).size() == Session.section_count(id.trim_suffix("_rain")):
			best[id] = r
	championship = _dict(data.get("championship"))
	# 코스 수나 길이가 다른 때의 성적은 견줄 수 없으므로 쓰지 않는다.
	if not (championship.get("time") is float and championship.get("place") is float and championship.get("meters") == Session.season_length()):
		championship = {}


static func save() -> void:
	if enabled:
		_write(root + FILE, {"settings": settings, "best": best, "championship": championship})


## 기록과 고스트의 이름표. 젖은 길은 느리므로 맑은 날과 따로 겨룬다.
static func record_id(course: String) -> String:
	return course + "_rain" if Tuning.wet else course


## 새 최고 기록이면 고스트와 함께 저장하고 true를 돌려준다.
static func submit_time(course: String, time: float, splits: Array, car: String, frames: Array) -> bool:
	if best.has(course) and float(best[course]["time"]) <= time:
		return false
	best[course] = {"time": time, "splits": splits.duplicate(), "car": car}
	if enabled:
		_write(root + GHOST_FILE % course, {"car": car, "time": time, "step": Ghost.STEP, "frames": frames})
	save()
	return true


static func submit_championship(place: int, time: float, car: String) -> bool:
	var better: bool = championship.is_empty() or place < int(championship["place"]) \
		or (place == int(championship["place"]) and time < float(championship["time"]))
	if better:
		championship = {"place": place, "time": time, "car": car, "meters": Session.season_length()}
		save()
	return better


static func load_ghost(course: String) -> Dictionary:
	var path := root + GHOST_FILE % course
	if not enabled or not FileAccess.file_exists(path):
		return {}
	var data := _read(path)
	# 지금의 최고 기록에서 나온 고스트만 쓴다. 길이 바뀌기 전의 고스트는 엉뚱한 곳을 달린다.
	if not (best.has(course) and data.get("time") is float and absf(data["time"] - float(best[course]["time"])) < 0.01):
		return {}
	var frames: Variant = data.get("frames")
	if not frames is Array or not (frames as Array).all(func(f: Variant) -> bool: return f is Array and f.size() == 4 and _all_numbers(f)):
		return {}
	return data


static func _read(path: String) -> Dictionary:
	var json := JSON.new()  # parse_string과 달리 깨진 파일에 오류를 띄우지 않는다
	return _dict(json.data) if json.parse(FileAccess.get_file_as_string(path)) == OK else {}


static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


static func _all_numbers(list: Array) -> bool:
	return list.all(func(v: Variant) -> bool: return v is float)


static func _write(path: String, data: Dictionary) -> void:
	# 쓰다가 꺼져도 원래 파일이 남도록 옆에 쓰고 바꿔 끼운다.
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data))
	file.close()
	DirAccess.rename_absolute(path + ".tmp", path)
