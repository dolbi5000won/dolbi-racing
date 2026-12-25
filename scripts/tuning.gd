class_name Tuning
extends RefCounted
## 차량, 드리프트, 노면 수치. 달리면서 바꿀 수 있도록 매 물리 프레임에 읽는다.

const DEFAULT_PATH := "res://config/tuning.json"
const USER_PATH := "user://tuning.json"

static var car: Dictionary = {}
static var drift: Dictionary = {}
static var surfaces: Dictionary = {}


## 기본값을 읽고, use_saved면 플레이어가 저장한 값을 그 위에 덮어쓴다.
static func load_all(use_saved := true) -> void:
	var data := read_json(DEFAULT_PATH)
	if use_saved and FileAccess.file_exists(USER_PATH):
		_overlay(data, read_json(USER_PATH))
	car = data["car"]
	drift = data["drift"]
	surfaces = data["surfaces"]


## 에디터에서 실행 중이면 프로젝트 설정 파일에, 배포판이면 사용자 폴더에 저장한다.
static func save() -> String:
	var path := DEFAULT_PATH if OS.has_feature("editor") else USER_PATH
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return "저장 실패: %s" % error_string(FileAccess.get_open_error())
	file.store_string(JSON.stringify({"car": car, "drift": drift, "surfaces": surfaces}, "\t", false))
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
