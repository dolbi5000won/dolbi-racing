class_name CourseScenery
extends RefCounted
## 코스 풍경의 공통 부분: 갓길, 가드레일, 관문, 표지판, 관중. 코스별 풍경이 이것을 물려받는다.

const CHUNK := 200.0
const CONCRETE := Color("dcd9cf")
const RED := Color("d9402f")
const WHITE := Color("dfe2e0")

## 놓인 랜드마크의 [이름, 코스 거리]. 시험과 화면 확인에 쓴다.
var placed: Array = []

var _grass := Color("779444")
var _earth := Color("b98f58")
var _banner := Color("1f8f8a")
var _cell_size := 8.0

var _luck := RandomNumberGenerator.new()
var _course: Course
var _parent: Node3D
var _rng := RandomNumberGenerator.new()
var _solid := {}
var _flat := {}

var _origin := Vector2.ZERO
var _columns := 0
var _rows := 0


## luck_seed는 랜드마크 배치만 정한다. 나머지 풍경은 언제나 같다.
static func create(parent: Node3D, course: Course, luck_seed: int) -> CourseScenery:
	var s: CourseScenery = CoastScenery.new() if course.scenery == "coast" else MountainScenery.new()
	s._parent = parent
	s._course = course
	s._rng.seed = 20270215
	s._luck.seed = luck_seed
	s._build()
	for batch: MeshBatch in s._solid.values():
		batch.commit(parent, MeshBatch.paint())
	for batch: MeshBatch in s._flat.values():
		batch.commit(parent, SurfaceArt.billboards())
	return s


func _build() -> void:
	pass


## 격자 칸의 땅 높이.
func _height(_k: int) -> float:
	return 0.0


## 도로를 둘러싼 격자의 크기를 정한다.
func _lay_grid(cell: float, margin: float) -> void:
	_cell_size = cell
	var low := Vector2(INF, INF)
	var high := -low
	for p in _course.points:
		low = low.min(Vector2(p.x, p.z))
		high = high.max(Vector2(p.x, p.z))
	_origin = low - Vector2(margin, margin)
	var size := high - low + Vector2(margin, margin) * 2.0
	_columns = ceili(size.x / cell) + 1
	_rows = ceili(size.y / cell) + 1


func _spectators() -> void:
	var c := _course
	for note in PaceNotes.build(c):
		if note.side == 0 or note.sharpness < 2:
			continue
		# 코너 바깥에 화살 표지판과 관중
		var outer := -float(note.side)
		var count := clampi(int((note.end - note.start) / 14.0), 3, 7)
		for n in count:
			var at := c.place(note.start + 10.0 + n * 14.0, outer * (c.wall_offset + 1.0))
			_chevron(_batch(_solid, note.start), at, note.side)
		_crowd(note.start + 20.0, outer, 16)
	_crowd(c.start_distance + 12.0, 1.0, 26)
	_crowd(c.start_distance + 12.0, -1.0, 26)
	_crowd(c.finish - 30.0, 1.0, 34)
	_crowd(c.finish - 30.0, -1.0, 34)


func _clouds() -> void:
	var middle := _origin + Vector2(_columns, _rows) * _cell_size / 2.0
	var sky := MeshBatch.new()
	for i in 22:
		var angle := TAU * i / 22.0 + _rng.randf_range(-0.1, 0.1)
		var center := Vector3(middle.x + cos(angle) * 1500.0, _rng.randf_range(190, 420), middle.y + sin(angle) * 1500.0)
		for n in 4:
			var r := _rng.randf_range(50, 100)
			var at := center + Vector3(-sin(angle), 0, cos(angle)) * (n - 1.5) * 75.0
			sky.cone(at, r, r * 0.42, 9, Color("ffffff"), 0.45)
			sky.cone(at, r, -r * 0.12, 9, Color("d5e6f2"), 0.7)
	var white := MeshBatch.paint(true)
	white.disable_fog = true
	sky.commit(_parent, white)


## 기와집과 어촌 집이 섞인 마을. 돌담, 장독대, 어귀의 장승과 솟대가 따라온다.
func _village(from: float, to: float) -> void:
	var roofs := [Color("c9573a"), Color("3a78a8"), Color("4f9a86"), Color("b5493a")]
	var s: float = from
	var n := 0
	while s < to:
		var b := _batch(_solid, s)
		for row in 2:
			var at := _beside(s + row * 8.0, -29.0 - row * 17.0, _rng.randf_range(-0.12, 0.12))
			if not _far_from_road(at.origin, 23.0):
				continue
			if (n + row) % 2 == 0:
				KoreaProps.hanok(b, at, Vector3(_rng.randf_range(9.0, 11.5), 2.7, 5.4))
			else:
				KoreaProps.village_house(b, at, Vector3(8.0, 2.8, 5.6), roofs[_rng.randi() % roofs.size()])
		var front := _beside(s, -21.0)
		if _far_from_road(front.origin, 17.0):
			KoreaProps.stone_wall(b, front, 11.0)
			if n % 2 == 0:
				KoreaProps.jars(b, _beside(s + 7.5, -24.5))
		s += 17.0
		n += 1
	KoreaProps.village_guardians(_batch(_solid, from), _beside(from - 14.0, -15.5, -0.6))


func _batch(store: Dictionary, distance: float) -> MeshBatch:
	var key := int(distance / CHUNK)
	if not store.has(key):
		store[key] = MeshBatch.new()
	return store[key]


func _cell(p: Vector3) -> int:
	var x := clampi(roundi((p.x - _origin.x) / _cell_size), 0, _columns - 1)
	var z := clampi(roundi((p.z - _origin.y) / _cell_size), 0, _rows - 1)
	return z * _columns + x


func _shoulders() -> void:
	var c := _course
	var outer := c.wall_offset + 3.5
	var faces := PackedVector3Array()
	for i in c.span_count():
		var b := _batch(_solid, i * c.spacing)
		var salty := c.surfaces[i] == "salt"
		for side: float in [-1.0, 1.0]:
			var drop := Vector3.DOWN * 0.06
			var a0 := c.edge(i, side * c.half_width) - Vector3.UP * 0.01
			var a1 := c.edge(i + 1, side * c.half_width) - Vector3.UP * 0.01
			var m0 := c.edge(i, side * c.wall_offset) + drop
			var m1 := c.edge(i + 1, side * c.wall_offset) + drop
			var o0 := c.edge(i, side * outer) + drop * 2.0
			var o1 := c.edge(i + 1, side * outer) + drop * 2.0
			var tint := Color("d8cfb4") if salty else (_earth if (i / 2) % 2 else _earth.lightened(0.05))
			b.quad(a0, a1, m1, m0, tint)
			b.quad(m0, m1, o1, o0, _grass if not salty else Color("cdb680"))
			b.quad(o0, o1, o1 + Vector3.DOWN * 2.0, o0 + Vector3.DOWN * 2.0, _earth.darkened(0.15))
			faces.append_array([a0, a1, m1, a0, m1, m0, m0, m1, o1, m0, o1, o0])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	WorldBuilder._body(_parent, "mud", shape)


## 눈에 보이는 가드레일. 충돌은 WorldBuilder의 벽이 맡는다.
func _barriers() -> void:
	var c := _course
	for i in c.span_count():
		var b := _batch(_solid, i * c.spacing)
		var k := c.curvature[i]
		for side: float in [-1.0, 1.0]:
			var outside := k * side < -1.0 / 105.0
			var color := CONCRETE if (i / 4) % 2 else CONCRETE.darkened(0.06)
			var height := 0.55
			if outside:
				color = RED if (i / 2) % 2 else WHITE
				height = 0.85
			var near0 := c.edge(i, side * c.wall_offset)
			var near1 := c.edge(i + 1, side * c.wall_offset)
			var far0 := c.edge(i, side * (c.wall_offset + 0.4))
			var far1 := c.edge(i + 1, side * (c.wall_offset + 0.4))
			var up := Vector3.UP * height
			var foot := Vector3.DOWN * 0.2
			b.quad(near0 + foot, near1 + foot, near1 + up, near0 + up, color)
			b.quad(near0 + up, near1 + up, far1 + up, far0 + up, color.lightened(0.15))
			b.quad(far0 + up, far1 + up, far1 + foot, far0 + foot, color.darkened(0.2))


func _far_from_road(p: Vector3, limit: float) -> bool:
	var i := _course.nearest(p)
	return Vector2(p.x - _course.points[i].x, p.z - _course.points[i].z).length() > limit


func _crowd(distance: float, side: float, count: int) -> void:
	var b := _batch(_flat, distance)
	for n in count:
		var s := distance + _rng.randf_range(0.0, 28.0)
		var xf := _course.place(s, side * _rng.randf_range(10.0, 12.2))
		if _far_from_road(xf.origin, 9.8):
			b.sprite(xf.origin + Vector3.DOWN * 0.08, xf.basis.x, Vector2(1.15, 1.85), SurfaceArt.spectator(_rng.randi()), _rng.randf() < 0.5)


func _chevron(b: MeshBatch, at: Transform3D, turn: int) -> void:
	b.box(at.translated_local(Vector3(0, 1.45, 0)), Vector3(1.7, 1.3, 0.08), RED)
	b.box(at.translated_local(Vector3(0, 0.4, 0)), Vector3(0.12, 1.0, 0.08), CONCRETE)
	var z := 0.05
	var d := -float(turn)
	for y: float in [1.0, -1.0]:
		b.quad(at * Vector3(d * 0.45, 1.45, z), at * Vector3(d * 0.05, 1.45, z), at * Vector3(-d * 0.45, 1.45 + y * 0.5, z), at * Vector3(-d * 0.05, 1.45 + y * 0.5, z), WHITE)


func _gates() -> void:
	var c := _course
	_gate(c.start_distance + 16.0, c.title, _banner)
	for s in c.checkpoints:
		_gate(s, "체크포인트", Color("e9a820"))
	_gate(c.finish, "결승", RED)


func _gate(distance: float, text: String, color: Color) -> void:
	var b := _batch(_solid, distance)
	var xf := _course.place(distance, 0.0)
	var w := _course.wall_offset
	for x: float in [-1.0, 1.0]:
		b.box(xf.translated_local(Vector3(x * (w + 0.5), 3.0, 0)), Vector3(0.8, 6.4, 0.8), WHITE)
	b.box(xf.translated_local(Vector3(0, 5.9, 0)), Vector3(w * 2.0 + 1.8, 1.6, 0.5), color)
	b.box(xf.translated_local(Vector3(0, 0.0, 0)), Vector3(_course.half_width * 2.0, 0.03, 0.8), WHITE)
	var label := Label3D.new()
	label.text = text
	label.font_size = 160
	label.pixel_size = 0.0075
	label.outline_size = 0
	label.transform = xf.translated_local(Vector3(0, 5.9, 0.3))
	_parent.add_child(label)


## 도로 옆 땅 위의 자리. 앞면(+Z)이 도로를 본다.
func _beside(distance: float, offset: float, turn := 0.0) -> Transform3D:
	var xf := _course.place(distance, offset)
	var out := Course.direction(_course.headings[_course.index_at(distance)] - signf(offset) * -PI / 2.0)
	var facing := atan2(-out.x, -out.z)
	var y := _height(_cell(xf.origin)) - 0.05
	return Transform3D(Basis(Vector3.UP, facing + turn), Vector3(xf.origin.x, y, xf.origin.z))


## 국내 도로처럼 초록 바탕에 흰 글씨인 길 안내판. 지명은 모두 지어낸 것이다.
func _road_sign(distance: float, text: String, color := Color("14734e")) -> void:
	var b := _batch(_solid, distance)
	var at := _course.place(distance, -_course.wall_offset - 3.2)
	b.box(at.translated_local(Vector3(0, 2.2, 0)), Vector3(0.18, 4.6, 0.18), CONCRETE)
	b.box(at.translated_local(Vector3(0, 4.4, 0.05)), Vector3(5.2, 2.3, 0.1), Color("e2e2dc"))
	b.box(at.translated_local(Vector3(0, 4.4, 0.08)), Vector3(5.0, 2.1, 0.1), color)
	_text(at.translated_local(Vector3(0, 4.4, 0.16)), text, 0.0058)


func _cloth(distance: float, text: String, color: Color) -> void:
	var b := _batch(_solid, distance)
	var at := _course.place(distance, -_course.wall_offset - 1.6)
	at.basis = at.basis * Basis(Vector3.UP, -0.35)
	for x: float in [-3.4, 3.4]:
		b.box(at.translated_local(Vector3(x, 1.6, 0)), Vector3(0.1, 3.4, 0.1), CONCRETE)
	b.box(at.translated_local(Vector3(0, 2.6, 0)), Vector3(6.8, 1.1, 0.04), Color("e8e6dc"))
	b.box(at.translated_local(Vector3(0, 2.12, 0.02)), Vector3(6.8, 0.14, 0.04), color)
	_text(at.translated_local(Vector3(0, 2.66, 0.06)), text, 0.0058, color)


func _text(at: Transform3D, text: String, pixel: float, color := Color.WHITE) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 128
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = color
	label.visibility_range_end = 260.0
	label.transform = at
	_parent.add_child(label)


func _shuffled(list: Array) -> Array:
	var result := list.duplicate()
	for i in range(result.size() - 1, 0, -1):
		var j := _luck.randi_range(0, i)
		var swap: Variant = result[i]
		result[i] = result[j]
		result[j] = swap
	return result


## 국내 관광지 안내판처럼 갈색 바탕에 흰 글씨.
func _tourist_sign(distance: float, title: String) -> void:
	_road_sign(maxf(distance, 70.0), title, Color("7a4a25"))
