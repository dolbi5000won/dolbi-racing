class_name PaceNotes
extends RefCounted
## 중심선의 굽은 정도에서 코드라이버 안내를 만든다.


class Note:
	var start: float
	var end: float
	var side: int  # +1 왼쪽, -1 오른쪽, 0 노면 안내
	var sharpness: int  # 1 완만, 2 보통, 3 급함, 4 헤어핀
	var clip: String  # assets/voice 안의 파일 이름


static func build(course: Course) -> Array[Note]:
	var notes: Array[Note] = []
	var i := 0
	while i < course.size():
		if i > 0 and course.surfaces[i] in ["salt", "mud", "gravel", "ice"] and course.surfaces[i - 1] != course.surfaces[i]:
			notes.append(_note(i, i, course, 0, 0, course.surfaces[i]))
		var k := course.curvature[i]
		if is_zero_approx(k):
			i += 1
			continue
		var j := i
		var tightest := 0.0
		var angle := 0.0
		while j < course.size() and signf(course.curvature[j]) == signf(k):
			tightest = maxf(tightest, absf(course.curvature[j]))
			angle += absf(course.curvature[j]) * course.spacing
			j += 1
		var radius := 1.0 / tightest
		var level := 1
		if radius < 25.0 and angle > deg_to_rad(130):
			level = 4
		elif radius < 55.0:
			level = 3
		elif radius < 85.0:
			level = 2
		var side := "left" if k > 0.0 else "right"
		notes.append(_note(i, j, course, 1 if k > 0.0 else -1, level, "%s_%d" % [side, level]))
		i = j
	return notes


static func _note(i: int, j: int, course: Course, side: int, level: int, clip: String) -> Note:
	var n := Note.new()
	n.start = i * course.spacing
	n.end = j * course.spacing
	n.side = side
	n.sharpness = level
	n.clip = clip
	return n
