class_name Tuning
extends RefCounted
## 차량, 드리프트, 노면 수치. 달리면서 바꿀 수 있도록 매 물리 프레임에 읽는다.
## 차량마다 다른 값은 cars 안에 적고, 고른 차의 값을 공통 값 위에 덮어 car와 drift를 만든다.

const DEFAULT_PATH := "res://config/tuning.json"
const USER_PATH := "user://tuning.json"

static var car: Dictionary = {}
static var drift: Dictionary = {}
static var surfaces: Dictionary = {}
static var cars: Dictionary = {}
static var selected := "chadol"
## 체크포인트 제한 시간 = 개발자 구간 기록 × 이 값.
static var time_margin := 1.25
## 비가 오면 노면마다 접지력이 이만큼으로 줄고, 제한 시간은 WET_TIME만큼 늘어난다.
const WET_GRIP := {"asphalt": 0.80, "dirt": 0.87, "gravel": 0.93, "salt": 0.85, "mud": 0.88, "snow": 0.85, "ice": 0.75}
const WET_TIME := 1.1
static var wet := false

static var _common: Dictionary = {}


## 기본값을 읽고, use_saved면 플레이어가 저장한 값을 그 위에 덮어쓴다.
static func load_all(use_saved := true) -> void:
	_common = read_json(DEFAULT_PATH)
	if use_saved and FileAccess.file_exists(USER_PATH):
		_overlay(_common, read_json(USER_PATH))
	surfaces = _common["surfaces"]
	cars = _common["cars"]
	time_margin = _common["time_margin"]
	select_car(selected)


static func select_car(id: String) -> void:
	selected = id if cars.has(id) else cars.keys()[0]
	car = (_common["car"] as Dictionary).merged(spec()["car"], true)
	drift = (_common["drift"] as Dictionary).merged(spec()["drift"], true)


## 고른 차와 상관없는 공통 차량 값.
static func common(key: String) -> float:
	return _common["car"][key]


## 고른 차의 이름, 모양, 색.
static func spec() -> Dictionary:
	return cars[selected]


## 노면과 차의 성격을 합친 접지 계수.
static func grip(surface: String) -> float:
	var base: float = road_grip(surface) * car["grip_scale"]
	return base if surface == "asphalt" else base * car["loose_grip"]


## 차와 상관없는 노면의 접지 계수. 비가 오면 낮아진다.
static func road_grip(surface: String) -> float:
	return float(surfaces[surface]["grip"]) * (float(WET_GRIP[surface]) if wet else 1.0)


## 체크포인트까지 주는 시간.
static func time_for(split: float) -> float:
	return split * time_margin * (WET_TIME if wet else 1.0)


## 에디터에서 실행 중이면 프로젝트 설정 파일에, 배포판이면 사용자 폴더에 저장한다.
static func save() -> String:
	for part: String in ["car", "drift"]:
		var own: Dictionary = spec()[part]
		var values := car if part == "car" else drift
		for key: String in values:
			(own if own.has(key) else _common[part])[key] = values[key]
	var path := DEFAULT_PATH if OS.has_feature("editor") else USER_PATH
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return "저장 실패: %s" % error_string(FileAccess.get_open_error())
	file.store_string(JSON.stringify(_common, "\t", false))
	return "저장됨: %s" % ProjectSettings.globalize_path(path)


static func read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("설정 파일을 읽지 못함: %s" % path)
	return {}


## 이미 있는 숫자 항목만 덮어쓴다. 오래된 저장 파일이 구조를 깨지 못하게 한다.
static func _overlay(base: Dictionary, extra: Dictionary) -> void:
	for key: String in extra:
		if not base.has(key):
			continue
		if base[key] is Dictionary and extra[key] is Dictionary:
			_overlay(base[key], extra[key])
		elif base[key] is float and extra[key] is float:
			base[key] = extra[key]
