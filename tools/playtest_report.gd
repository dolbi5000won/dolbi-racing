extends SceneTree
## 참가자가 보낸 시험 기록 zip들을 읽어 4단계 관문과 고칠 곳을 요약한다.
## 실행: sh tools/playtest_report.sh 폴더

const COURSES := {"coast": "염전 해안길", "autumn": "단풍 고갯길", "hangang": "한강 도심길", "jeju": "제주 숲길", "coal": "탄광 산길", "neon": "네온 밤거리", "snow": "설원 호숫길", "world": "세계 월드투어"}
const TESTERS_WANTED := 20

var _out: Array[String] = []


func _init() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var people: Array[Dictionary] = []
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".zip"):
			var person := read_zip(folder.path_join(file))
			if person.is_empty():
				_say("읽지 못한 파일: " + file)
			else:
				people.append(person)
	summarize(people)
	print("\n".join(_out))
	quit()


static func read_zip(path: String) -> Dictionary:
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		return {}
	var person := {"file": path.get_file(), "rows": [], "answers": {}, "system": {}, "errors": {}, "crashes": 0}
	for name in zip.get_files():
		var text := zip.read_file(name).get_string_from_utf8()
		if name == "laps.csv":
			person["rows"] = _rows(text)
		elif name in ["survey.json", "system.json"]:
			var data: Variant = JSON.parse_string(text)
			if data is Dictionary:
				person["answers" if name == "survey.json" else "system"] = data
		elif name.begins_with("logs/"):
			for line in text.split("\n"):
				if line.begins_with("ERROR") or line.begins_with("SCRIPT ERROR"):
					person["errors"][line.strip_edges()] = person["errors"].get(line.strip_edges(), 0) + 1
	zip.close()
	# 끝낸 기록 없이 다시 켜졌으면 갑자기 꺼진 것이다.
	var open := false
	for row: Dictionary in person["rows"]:
		if row["event"] == "launch":
			person["crashes"] += int(open)
			open = true
		elif row["event"] == "exit":
			open = false
	return person


static func _rows(text: String) -> Array:
	var lines := text.strip_edges().split("\n")
	var names := lines[0].strip_edges().split(",")
	var rows := []
	for line in lines.slice(1):
		var cells := line.strip_edges().split(",")
		if cells.size() == names.size():
			var row := {}
			for i in names.size():
				row[names[i]] = cells[i]
			rows.append(row)
	return rows


func summarize(people: Array[Dictionary]) -> void:
	_say("# 외부 시험 집계\n")
	_say("참가자 %d명 (목표 %d명)\n" % [people.size(), TESTERS_WANTED])
	if people.is_empty():
		return
	var crashes := 0
	var blocked := 0
	var again := 0
	var drifted := 0
	var retried := 0
	var errors := {}
	for p in people:
		crashes += p["crashes"]
		blocked += int(int(p["answers"].get("blocked", 0)) > 0)
		again += int(int(p["answers"].get("again", 9)) == 0)
		drifted += int(int(p["answers"].get("drift", 9)) <= 1)
		var runs: Array = p["rows"].filter(func(r: Dictionary) -> bool: return r["event"].get_slice("_", 0) in COURSES)
		retried += int(runs.size() >= 2)
		for e: String in p["errors"]:
			errors[e] = errors.get(e, 0) + 1
	_say("## 관문\n")
	_say("| 기준 | 결과 |\n| --- | --- |")
	_say("| 갑자기 꺼짐 0건 | %d건 |" % crashes)
	_say("| 진행 불가를 겪었다고 답한 사람 0명 | %d명 |" % blocked)
	_say("| 드리프트로 코너 통과 (5명 중 4명) | %d / %d명 |" % [drifted, people.size()])
	_say("| 바로 더 달리고 싶다 (5명 중 3명) | %d / %d명 |" % [again, people.size()])
	_say("| 두 판 이상 달린 사람 | %d / %d명 |" % [retried, people.size()])
	_courses(people)
	_answers(people)
	if not errors.is_empty():
		_say("\n## 오류 기록\n")
		for e: String in errors:
			_say("- %d명: %s" % [errors[e], e])
	_say("\n## 참가자 PC\n")
	_say("| 파일 | 그래픽 | 화면 | 최저 fps | 꺼짐 |\n| --- | --- | --- | --- | --- |")
	for p in people:
		var fps: Array = p["rows"].filter(func(r: Dictionary) -> bool: return r["fps"].is_valid_int()).map(func(r: Dictionary) -> int: return int(r["fps"]))
		_say("| %s | %s | %s %sHz | %s | %d |" % [p["file"], p["system"].get("gpu", "?"), p["system"].get("screen", "?"), str(p["system"].get("refresh", "?")), str(fps.min()) if fps else "?", p["crashes"]])


func _courses(people: Array[Dictionary]) -> void:
	_say("\n## 코스 (챔피언십)\n")
	_say("| 코스 | 시도 | 완주 | 시간 초과 | 그만둠 | 완주 기록 중앙값 | 판당 벽 | 판당 되돌림 | 가장 많이 멈춘 곳 |\n| --- | --- | --- | --- | --- | --- | --- | --- | --- |")
	for id: String in COURSES:
		var n := {"finish": 0, "time_up": 0, "restart": 0, "quit": 0}
		var times := []
		var stops := {}
		var walls := 0
		var rescues := 0
		for p in people:
			for r: Dictionary in p["rows"]:
				if not r["event"].begins_with(id + "_") or r["mode"] != "championship":
					continue
				var what: String = r["event"].trim_prefix(id + "_")
				n[what] += 1
				walls += int(r["walls"])
				rescues += int(r["rescues"])
				if what == "finish":
					times.append(float(r["seconds"]))
				else:
					var zone := int(r["meters"]) / 200 * 200
					stops[zone] = stops.get(zone, 0) + 1
		var total: int = n.values().reduce(func(a: int, b: int) -> int: return a + b)
		if total == 0:
			_say("| %s | 0 | | | | | | | |" % COURSES[id])
			continue
		times.sort()
		var worst := "없음"
		if not stops.is_empty():
			var zone: int = stops.keys().reduce(func(a: int, b: int) -> int: return a if stops[a] >= stops[b] else b)
			worst = "%d~%dm (%d번)" % [zone, zone + 200, stops[zone]]
		_say("| %s | %d | %d%% | %d%% | %d%% | %s | %.1f | %.1f | %s |" % [COURSES[id], total, 100 * n["finish"] / total, 100 * n["time_up"] / total,
			100 * (n["restart"] + n["quit"]) / total, "%.1f초" % times[times.size() / 2] if times else "-", walls / float(total), rescues / float(total), worst])


func _answers(people: Array[Dictionary]) -> void:
	_say("\n## 답\n")
	for q: Array in load("res://scripts/playtest.gd").QUESTIONS:
		var parts := []
		for i in q[2].size():
			var count := people.filter(func(p: Dictionary) -> bool: return p["answers"].has(q[0]) and int(p["answers"][q[0]]) == i).size()
			parts.append("%s %d" % [q[2][i], count])
		_say("- **%s** %s" % [q[1], ", ".join(parts)])


func _say(line: String) -> void:
	_out.append(line)
