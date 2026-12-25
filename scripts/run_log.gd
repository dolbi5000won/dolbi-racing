class_name RunLog
extends RefCounted
## 달린 기록을 한 줄씩 남긴다. 시험 참가자가 어디서 멈추고 몇 번 다시 달렸는지 여기서 센다.

const FILE := "laps.csv"
const HEADER := "time,event,seconds,car,splits,mode,gearbox,device,place,meters,walls,drift_seconds,rescues,fps"


## extra에는 HEADER의 mode부터 뒤쪽 값을 이름으로 넣는다.
static func write(event: String, seconds := 0.0, splits: Array[float] = [], extra := {}) -> void:
	_set_aside_old()
	var exists := FileAccess.file_exists(SaveData.root + FILE)
	var file := FileAccess.open(SaveData.root + FILE, FileAccess.READ_WRITE if exists else FileAccess.WRITE)
	if file == null:
		return
	if not exists:
		file.store_line(HEADER)
	file.seek_end()
	var row := [Time.get_datetime_string_from_system(), event, "%.3f" % seconds, Tuning.selected,
		"/".join(splits.map(func(s: float) -> String: return "%.2f" % s))]
	for column in HEADER.split(",").slice(5):
		row.append(str(extra.get(column, "")))
	file.store_line(",".join(row))


## 칸 구성이 다른 옛 기록은 지우지 않고 이름을 바꿔 둔다.
static func _set_aside_old() -> void:
	var file := FileAccess.open(SaveData.root + FILE, FileAccess.READ)
	if file == null or file.get_line() == HEADER:
		return
	file.close()
	DirAccess.rename_absolute(SaveData.root + FILE, SaveData.root + "laps_old_%d.csv" % int(Time.get_unix_time_from_system()))
