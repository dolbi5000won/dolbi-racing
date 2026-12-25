class_name RunLog
extends RefCounted
## 달린 기록을 한 줄씩 남긴다. 시험 참가자의 재도전 횟수를 나중에 셀 수 있다.

const PATH := "user://laps.csv"


static func write(event: String, seconds: float) -> void:
	var exists := FileAccess.file_exists(PATH)
	var file := FileAccess.open(PATH, FileAccess.READ_WRITE if exists else FileAccess.WRITE)
	if file == null:
		return
	if not exists:
		file.store_line("time,event,seconds")
	file.seek_end()
	file.store_line("%s,%s,%.3f" % [Time.get_datetime_string_from_system(), event, seconds])
