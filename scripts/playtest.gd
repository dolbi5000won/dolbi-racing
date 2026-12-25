class_name Playtest
extends RefCounted
## 외부 시험용. 의견을 묻고, 주행 기록과 함께 바탕 화면에 압축 파일 하나로 묶는다.
## 인터넷으로 보내지 않는다. 참가자가 파일을 직접 전달한다.

const SURVEY_FILE := "survey.json"
## [이름, 질문, 고를 답]
const QUESTIONS := [
	["drift", "드리프트로 코너를 돌 수 있었나요?", ["마음대로 됐다", "가끔 됐다", "거의 안 됐다", "드리프트가 뭔지 모르겠다"]],
	["again", "지금 한 판 더 달리고 싶나요?", ["바로 더 달리고 싶다", "나중에 생각나면", "그만하고 싶다"]],
	["surface", "소리나 진동만으로 노면이 바뀐 걸 알 수 있었나요?", ["알 수 있었다", "조금", "몰랐다"]],
	["time", "제한 시간은 어땠나요?", ["너무 짧다", "알맞다", "너무 넉넉하다"]],
	["course", "가장 재미있던 코스는?", ["염전 해안길", "단풍 고갯길", "탄광 산길", "없다"]],
	["trouble", "가장 답답했던 것은?", ["벽에 자꾸 부딪힘", "차가 너무 미끄러짐", "길이 헷갈림", "상대 차량이 막음", "없다"]],
	["smooth", "화면이 끊겼나요?", ["안 끊겼다", "가끔", "자주"]],
	["blocked", "더 진행할 수 없거나 게임이 꺼진 적이 있나요?", ["없다", "한 번", "여러 번"]],
]


## 묶은 파일을 둘 곳. 비어 있으면 바탕 화면이다.
static var folder := ""


static func save_answers(answers: Dictionary) -> void:
	var file := FileAccess.open(SaveData.root + SURVEY_FILE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(answers))


## 기록을 묶어 파일 경로를 돌려준다. 실패하면 빈 글자다.
static func pack() -> String:
	var place := folder if folder != "" else OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	var path := place.path_join("돌비랠리_시험기록_%s.zip" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_"))
	var zip := ZIPPacker.new()
	if zip.open(path) != OK:
		return ""
	_add(zip, "system.json", JSON.stringify(system_info()))
	for name: String in ["laps.csv", "survey.json", "save.json"]:
		if FileAccess.file_exists(SaveData.root + name):
			_add(zip, name, FileAccess.get_file_as_string(SaveData.root + name))
	for name in DirAccess.get_files_at("user://logs"):
		_add(zip, "logs/" + name, scrub(FileAccess.get_file_as_string("user://logs/" + name)))
	zip.close()
	return path


static func system_info() -> Dictionary:
	return {
		"version": ProjectSettings.get_setting("application/config/version"),
		"os": "%s %s" % [OS.get_name(), OS.get_version()], "cpu": OS.get_processor_name(),
		"gpu": RenderingServer.get_video_adapter_name(), "screen": str(DisplayServer.screen_get_size()),
		"refresh": DisplayServer.screen_get_refresh_rate(), "pads": Input.get_connected_joypads().size(),
	}


## 오류 기록에 섞일 수 있는 사용자 폴더 이름을 지운다.
static func scrub(text: String) -> String:
	var home := OS.get_environment("USERPROFILE")
	if home == "":
		return text
	return text.replace(home, "~").replace(home.replace("\\", "/"), "~")


static func _add(zip: ZIPPacker, name: String, text: String) -> void:
	zip.start_file(name)
	zip.write_file(text.to_utf8_buffer())
	zip.close_file()
