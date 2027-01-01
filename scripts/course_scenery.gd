class_name CourseScenery
extends RefCounted
## 코스 풍경의 공통 부분: 갓길, 가드레일, 관문, 표지판, 관중. 코스별 풍경이 이것을 물려받는다.

const CHUNK := 200.0
## 작아서 멀리서는 그리지 않는 것과 그 거리.
const SMALL := {"grass": 85.0, "reed": 130.0, "person": 170.0}
## 이보다 먼 나무 묶음은 간단한 모양으로 그린다.
const TREE_DETAIL := 45.0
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
var _checkpoints := true
var _paved := false  # 벽까지 아스팔트로 포장한 길
var _paving := {}  # 포장한 갓길
var _signs: Array[float] = []  # 길 안내판을 세운 거리. 모두 길 오른쪽이다
## 이보다 멀면 그리지 않는 거리. 0이면 끝까지 그린다. 길이 긴 시가지에서 쓴다.
var _solid_range := 0.0
var _tree_range := 0.0
var _course: Course
var _parent: Node3D
var _rng := RandomNumberGenerator.new()
var _solid := {}  # 건물과 소품
var _soil := {}  # 갓길 흙
var _far := {}  # 먼 나무 그림: 구간 -> [[자리, 색, 그림 칸], ...]
var _plants := {}  # [종류, 변형, 구간] -> [[자리, 색], ...]
var _rock := Color("8d867a")
## 비를 피하는 구간 [시작, 끝].
var roofs: Array = []
var _panel := Vector2.ZERO  # 안내판과 현수막의 finish(MeshBatch). 밤거리에서는 스스로 빛나게 한다
var _crowd_lift := -0.12  # 관중이 선 땅이 길보다 높은 정도
var _cloth_out := 1.6  # 현수막 가운데가 벽에서 물러난 거리
var _shine := {}  # 밤에 스스로 빛나는 등과 반사판
var _pools := MeshBatch.new()  # 가로등이 길에 비춘 빛
var _bulbs: Array[Vector3] = []

var _origin := Vector2.ZERO
var _columns := 0
var _rows := 0


## luck_seed는 랜드마크 배치만 정한다. 나머지 풍경은 언제나 같다.
## checkpoints를 끄면 길에 체크포인트 문을 세우지 않는다. 드라이브에서 쓴다.
static func create(parent: Node3D, course: Course, luck_seed: int, checkpoints := true) -> CourseScenery:
	var s: CourseScenery
	StreetArt.edition = "world" if course.scenery == "world" else "neon"
	match course.scenery:
		"coast": s = CoastScenery.new()
		"hangang": s = CityNight.new() if Daylight.is_dark() else CityScenery.new()
		"neon": s = NeonScenery.new()
		"snow": s = SnowScenery.new()
		"world": s = WorldScenery.new()
		_: s = MountainScenery.new()
	s._parent = parent
	s._course = course
	s._rng.seed = 20270215
	s._luck.seed = luck_seed
	s._checkpoints = checkpoints
	s._build()
	for batch: MeshBatch in s._solid.values():
		s._commit(batch).visibility_range_end = s._solid_range
	for batch: MeshBatch in s._soil.values():
		batch.commit(parent, SnowArt.ground() if course.scenery == "snow" else SurfaceArt.ground(s._rock, 0.21))
	for batch: MeshBatch in s._paving.values():
		batch.commit(parent, SurfaceArt.road("asphalt"))
	s._commit_plants()
	if Daylight.is_dark():
		s._light_up()
	return s


## 길을 따라 지나치는 랜드마크만 가까운 차례로. 먼 산처럼 자리가 없는 것은 뺀다.
func stops() -> Array:
	var list := placed.filter(func(p: Array) -> bool: return p[1] > 0.0 and p[0] != "한라산")
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	return list


## 놓인 랜드마크마다 [가운데, 반지름]. 도로를 침범하지 않는지 시험할 때 쓴다.
func footprints() -> Array:
	return []


func _build() -> void:
	pass


## 건물과 소품의 묶음 하나를 세운다. 밤거리에서는 다른 재질을 쓴다.
func _commit(b: MeshBatch, shadows := false) -> MeshInstance3D:
	return b.commit(_parent, SurfaceArt.solid(), shadows)


## 가로등을 from부터 to까지 양쪽에 번갈아 세운다. 등은 밤에만 켜진다.
func _lamps(from: float, to: float, step := 42.0) -> void:
	var side := 1.0
	var s := from
	while s < to:
		var c := _course
		var at := c.place(s, side * (c.wall_offset + 0.9))
		if _far_from_road(at.origin, c.wall_offset + 0.4):
			var b := _batch(_solid, s)
			var steel := Color("6f777d")
			b.cone(at.origin + Vector3.DOWN * 0.4, 0.13, 7.6, 7, steel, 0.6)
			var head := at.translated_local(Vector3(side * 2.2, 7.35, 0))  # 왼쪽 등은 오른쪽으로 뻗는다
			b.box(at.translated_local(Vector3(side * 1.1, 7.25, 0)), Vector3(2.3, 0.09, 0.09), steel)
			b.box(head, Vector3(0.9, 0.14, 0.34), steel.darkened(0.2))
			if Daylight.is_dark():
				_batch(_shine, s).box(head.translated_local(Vector3(0, -0.09, 0)), Vector3(0.78, 0.05, 0.28), Color("fff0c4"))
				_bulbs.append(head.origin + Vector3.DOWN * 0.15)
				_pool(s)
		side = -side
		s += step


## 길 위에 둥글게 번진 불빛. 도로 굴곡을 따라간다.
func _pool(distance: float) -> void:
	var c := _course
	var middle := c.index_at(distance)
	var half := int(15.0 / c.spacing)
	for i in range(middle - half, middle + half):
		if i < 0 or i >= c.span_count():
			continue
		var first := _pools.verts.size()
		var up := Vector3.UP * 0.035
		_pools.quad(c.edge(i, c.half_width) + up, c.edge(i, -c.half_width) + up, c.edge(i + 1, -c.half_width) + up, c.edge(i + 1, c.half_width) + up, Color.WHITE)
		var v0 := (i - middle + half) / (half * 2.0)
		var v1 := (i + 1 - middle + half) / (half * 2.0)
		var uv := [Vector2(0.1, v0), Vector2(0.9, v0), Vector2(0.9, v1), Vector2(0.1, v0), Vector2(0.9, v1), Vector2(0.1, v1)]
		for k in 6:
			_pools.uvs[first + k] = uv[k]


## 밤에만: 방호벽의 반사판, 가로등 불빛, 등 둘레의 빛무리.
func _light_up() -> void:
	var c := _course
	for i in range(0, c.span_count(), 7):
		for side: float in [-1.0, 1.0]:
			var outside := c.curvature[i] * side < -1.0 / 105.0
			_batch(_shine, i * c.spacing).box(c.place(i * c.spacing, side * (c.wall_offset + 0.10)).translated(Vector3.UP * (0.74 if outside else 0.44)),
				Vector3(0.05, 0.10, 0.12), Color("ff5a3c") if outside else Color("ffd98a"))
	var bright := MeshBatch.paint(true)
	for batch: MeshBatch in _shine.values():
		batch.commit(_parent, bright)
	for child in _parent.get_children():  # 표지판 글자는 전조등을 받은 만큼만 밝다. 스스로 빛나는 글자는 그대로 둔다
		if child is Label3D and not child.is_in_group("lit"):
			child.modulate = child.modulate * Color(0.55, 0.56, 0.60)
	if _bulbs.is_empty():
		return
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.gradient = Gradient.new()
	soft.gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	soft.gradient.colors = PackedColorArray([Color.WHITE, Color(0.36, 0.36, 0.36), Color.BLACK])
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.disable_fog = true
	glow.albedo_texture = soft
	# 젖은 길에서는 옅게 비춘다. 짙으면 아스팔트가 흙길처럼 보인다.
	glow.albedo_color = Color("ffdca6") * (0.17 if Daylight.is_wet() else 0.32)
	_pools.commit(_parent, glow)
	var halo := glow.duplicate() as StandardMaterial3D
	halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo.albedo_color = Color("ffd08a") * 0.75
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6, 2.6)
	quad.material = halo
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = quad
	many.instance_count = _bulbs.size()
	for i in _bulbs.size():
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, _bulbs[i]))
	_stand(many)


## 밤에 조명을 비추는 명소. draw는 묶음과 자리를 받아 그린다.
func _floodlit(b: MeshBatch, draw: Callable) -> void:
	b.finish = Vector2(2, 0)
	draw.call()
	b.finish = Vector2.ZERO


## 산을 뚫고 지나는 짧은 터널. 그림자를 드리워 안이 어두워진다.
func _tunnel(span: Array, title: String, wall: Color) -> void:
	var c := _course
	roofs.append(span)
	var b := MeshBatch.new()
	var lamps := MeshBatch.new()
	var w := c.wall_offset + 0.5
	var ring := [Vector2(-w, -0.4), Vector2(-w, 3.4), Vector2(-w * 0.72, 5.8), Vector2(0, 6.8), Vector2(w * 0.72, 5.8), Vector2(w, 3.4), Vector2(w, -0.4)]
	var hill := [Vector2(-w - 24, -3), Vector2(-w - 9, 6.0), Vector2(0, 10.5), Vector2(w + 9, 6.0), Vector2(w + 24, -3)]
	var first := c.index_at(span[0])
	var last := c.index_at(span[1])
	var at := func(i: int, p: Vector2) -> Vector3: return c.edge(i, -p.x) + Vector3.UP * p.y
	for i in range(first, last, 2):
		var j := mini(i + 2, last)
		for k in ring.size() - 1:
			b.quad(at.call(i, ring[k]), at.call(j, ring[k]), at.call(j, ring[k + 1]), at.call(i, ring[k + 1]), wall.darkened(0.08 * ((i / 2) % 2)))
		for k in hill.size() - 1:
			b.quad(at.call(i, hill[k]), at.call(j, hill[k]), at.call(j, hill[k + 1]), at.call(i, hill[k + 1]), Color("55703f").darkened(0.06 * ((i / 2 + k) % 2)))
		if (i - first) % 6 == 0:
			for x: float in [-w * 0.7, w * 0.7]:
				lamps.box(c.place(i * c.spacing, x).translated(Vector3.UP * 5.55), Vector3(0.5, 0.14, 1.6), Color("ffe6a0"))
	# 입구의 콘크리트 벽
	for i: int in [first, last]:
		for k in ring.size() - 1:
			var t0 := k / float(ring.size() - 1) * (hill.size() - 1)
			var t1 := (k + 1) / float(ring.size() - 1) * (hill.size() - 1)
			var o0: Vector2 = (hill[int(t0)] as Vector2).lerp(hill[mini(int(t0) + 1, hill.size() - 1)], t0 - int(t0))
			var o1: Vector2 = (hill[int(t1)] as Vector2).lerp(hill[mini(int(t1) + 1, hill.size() - 1)], t1 - int(t1))
			b.quad(at.call(i, ring[k]), at.call(i, ring[k + 1]), at.call(i, o1), at.call(i, o0), CONCRETE.darkened(0.12))
	_commit(b, true)
	lamps.commit(_parent, MeshBatch.paint(true))
	var sign_at := c.place(span[0] - 0.5, 0.0)
	_text(sign_at.translated_local(Vector3(0, 8.0, 0)), title, 0.011, Color("26323c"))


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


## 입체 나무, 풀, 사람을 심는다. 같은 모양끼리 구간별로 묶어 한 번에 그린다.
func _plant(kind: String, distance: float, at: Transform3D, tint := Color.WHITE, variant := -1) -> void:
	var small := kind in SMALL
	var part := int(distance / (50.0 if small else 60.0))
	# 한 구간에는 같은 변형만 심어 그리기 횟수를 줄인다. 방향과 크기가 달라 티가 나지 않는다.
	var key := [kind, variant if variant >= 0 else part % Flora.VARIANTS, part]
	if not _plants.has(key):
		_plants[key] = []
	_plants[key].append([at, tint])


## 땅 위의 한 점에 height 크기로 심는다.
func _plant_at(kind: String, distance: float, foot: Vector3, height: float, tint := Color.WHITE) -> void:
	_plant(kind, distance, Transform3D(Basis(Vector3.UP, _rng.randf_range(0, TAU)).scaled(Vector3.ONE * height), foot), tint)


func _commit_plants() -> void:
	for key: Array in _plants:
		var list: Array = _plants[key]
		var many := _many(Flora.mesh(key[0], key[1]), list)
		if key[0] in SMALL:
			_stand(many).visibility_range_end = SMALL[key[0]]
			continue
		# 가까우면 정교한 모양, 멀면 간단한 모양. 그림자는 언제나 간단한 모양으로 드리운다.
		var simple := _many(Flora.mesh(key[0], key[1], true), list)
		var rich: bool = SaveData.settings["rich"]
		var near := TREE_DETAIL if rich else TREE_DETAIL * 0.5
		_stand(many).visibility_range_end = near
		var distant := _stand(simple)
		distant.visibility_range_begin = near
		distant.visibility_range_end = _tree_range
		if not rich:
			continue
		var shade := _stand(simple)
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shade.visibility_range_end = 80.0
	for key: int in _far:
		_stand(_many(SurfaceArt.far_tree_quad(), _far[key]))


func _stand(many: MultiMesh) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parent.add_child(node)
	return node


## list: [자리, 색, (그림 칸)]
func _many(mesh: Mesh, list: Array) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = (list[0] as Array).size() > 2
	many.mesh = mesh
	many.instance_count = list.size()
	for i in list.size():
		many.set_instance_transform(i, list[i][0])
		many.set_instance_color(i, list[i][1])
		if many.use_custom_data:
			many.set_instance_custom_data(i, list[i][2])
	return many


## 도로에서 먼 나무. 언제나 카메라를 보는 그림으로 세운다.
func _plant_far(kind: String, distance: float, foot: Vector3, height: float, tint: Color) -> void:
	var key := int(distance / CHUNK)
	if not _far.has(key):
		_far[key] = []
	var cell := Color(SurfaceArt.TREES.find(kind), _rng.randi() % Flora.VARIANTS, float(_rng.randf() < 0.5), 0)
	_far[key].append([Transform3D(Basis.from_scale(Vector3.ONE * height), foot), tint, cell])


## 격자 높이로 부드러운 땅을 만든다. 색은 꼭짓점 사이에서 섞인다. floor_y보다 낮은 칸은 만들지 않는다.
func _commit_ground(heights: PackedFloat32Array, colors: PackedColorArray, floor_y := -INF) -> void:
	var normals := PackedVector3Array()
	normals.resize(_columns * _rows)
	for z in _rows:
		for x in _columns:
			var k := z * _columns + x
			var dx := heights[k + (1 if x < _columns - 1 else 0)] - heights[k - (1 if x > 0 else 0)]
			var dz := heights[k + (_columns if z < _rows - 1 else 0)] - heights[k - (_columns if z > 0 else 0)]
			normals[k] = Vector3(-dx, 2.0 * _cell_size, -dz).normalized()
	var material := _ground_paint()
	var size := 24
	for z0 in range(0, _rows - 1, size):
		for x0 in range(0, _columns - 1, size):
			var w := mini(size, _columns - 1 - x0) + 1
			var h := mini(size, _rows - 1 - z0) + 1
			var verts := PackedVector3Array()
			var tones := PackedColorArray()
			var ups := PackedVector3Array()
			var index := PackedInt32Array()
			for z in h:
				for x in w:
					var k := (z0 + z) * _columns + x0 + x
					verts.append(Vector3(_origin.x + (x0 + x) * _cell_size, heights[k], _origin.y + (z0 + z) * _cell_size))
					tones.append(colors[k])
					ups.append(normals[k])
			for z in h - 1:
				for x in w - 1:
					var i := z * w + x
					if maxf(maxf(verts[i].y, verts[i + 1].y), maxf(verts[i + w].y, verts[i + w + 1].y)) > floor_y:
						index.append_array([i, i + 1, i + w + 1, i, i + w + 1, i + w])
			if index.is_empty():
				continue
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = ups
			arrays[Mesh.ARRAY_COLOR] = tones
			arrays[Mesh.ARRAY_INDEX] = index
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(0, material)
			var node := MeshInstance3D.new()
			node.mesh = mesh
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_parent.add_child(node)


func _ground_paint() -> Material:
	return SurfaceArt.ground(_rock)


func _cell(p: Vector3) -> int:
	var x := clampi(roundi((p.x - _origin.x) / _cell_size), 0, _columns - 1)
	var z := clampi(roundi((p.z - _origin.y) / _cell_size), 0, _rows - 1)
	return z * _columns + x


func _shoulders() -> void:
	var c := _course
	var outer := c.wall_offset + 3.5
	var faces := PackedVector3Array()
	for i in c.span_count():
		var b := _batch(_soil, i * c.spacing)
		var salty := c.surfaces[i] == "salt"
		for side: float in [-1.0, 1.0]:
			var drop := Vector3.DOWN * 0.06
			var a0 := c.edge(i, side * c.half_width) - Vector3.UP * 0.01
			var a1 := c.edge(i + 1, side * c.half_width) - Vector3.UP * 0.01
			var m0 := c.edge(i, side * c.wall_offset) + drop
			var m1 := c.edge(i + 1, side * c.wall_offset) + drop
			var o0 := c.edge(i, side * outer) + drop * 2.0
			var o1 := c.edge(i + 1, side * outer) + drop * 2.0
			if _paved:
				_pave(i, a0, a1, m1, m0)
			else:
				b.quad(a0, a1, m1, m0, Color("d8cfb4") if salty else (_earth if (i / 2) % 2 else _earth.lightened(0.05)))
			b.quad(m0, m1, o1, o0, _strip(i * c.spacing) if not salty else Color("cdb680"))
			b.quad(o0, o1, o1 + Vector3.DOWN * 2.0, o0 + Vector3.DOWN * 2.0, _earth.darkened(0.15))
			faces.append_array([a0, a1, m1, a0, m1, m0, m0, m1, o1, m0, o1, o0])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	WorldBuilder._body(_parent, "asphalt" if _paved else "mud", shape)


## 도로 무늬에서 차선이 없는 자리를 써서 갓길을 덮는다. a-b는 길 쪽, d-c는 벽 쪽이다.
func _pave(i: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var batch := _batch(_paving, i * _course.spacing)
	var first := batch.verts.size()
	batch.quad(a, b, c, d, Color.WHITE)
	var v0 := i * _course.spacing / 12.0
	var v1 := (i + 1) * _course.spacing / 12.0
	var uv := [Vector2(0.10, v0), Vector2(0.10, v1), Vector2(0.35, v1), Vector2(0.10, v0), Vector2(0.35, v1), Vector2(0.35, v0)]
	for k in 6:
		batch.uvs[first + k] = uv[k]


## 벽 바로 바깥 띠의 색.
func _strip(_at: float) -> Color:
	return _grass


## 눈에 보이는 가드레일. 충돌은 WorldBuilder의 벽이 맡는다.
func _barriers() -> void:
	var c := _course
	var i := 0
	while i < c.span_count():
		var b := _batch(_solid, i * c.spacing)
		var k := c.curvature[i]
		# 곧은 길에서는 블록 하나를 통째로 그린다.
		var long := 4 if i % 4 == 0 and i + 4 <= c.span_count() and range(i, i + 4).all(func(n: int) -> bool: return absf(c.curvature[n]) < 0.0002) else 1
		for side: float in [-1.0, 1.0]:
			var outside := k * side < -1.0 / 105.0
			var color := CONCRETE if (i / 4) % 2 else CONCRETE.darkened(0.06)
			var height := 0.55
			if outside:
				color = RED if (i / 2) % 2 else WHITE
				height = 0.85
			# 아래가 앞으로 나온 콘크리트 방호벽 단면: (바깥쪽으로 물러난 거리, 높이)
			var profile: Array[Vector2] = [Vector2(-0.02, -0.2), Vector2(-0.02, 0.10), Vector2(0.10, 0.28), Vector2(0.16, height - 0.03), Vector2(0.19, height), Vector2(0.36, height), Vector2(0.40, height - 0.03), Vector2(0.46, -0.2)]
			for k_part in profile.size() - 1:
				var p := profile[k_part]
				var q := profile[k_part + 1]
				var tone := color
				if k_part == 0:
					tone = color.darkened(0.18)
				elif k_part in [3, 4, 5]:
					tone = color.lightened(0.12)
				elif k_part == 6:
					tone = color.darkened(0.2)
				b.quad(c.edge(i, side * (c.wall_offset + p.x)) + Vector3.UP * p.y, c.edge(i + long, side * (c.wall_offset + p.x)) + Vector3.UP * p.y,
					c.edge(i + long, side * (c.wall_offset + q.x)) + Vector3.UP * q.y, c.edge(i, side * (c.wall_offset + q.x)) + Vector3.UP * q.y, tone)
			if i % 4 == 0:  # 블록 이음매
				var seam := c.place(i * c.spacing, side * (c.wall_offset + 0.13))
				b.box(seam.translated_local(Vector3(0, height * 0.5, 0)), Vector3(0.10, height - 0.06, 0.035), Color("4a4a46"))
		i += long


func _far_from_road(p: Vector3, limit: float) -> bool:
	var i := _course.nearest(p)
	return Vector2(p.x - _course.points[i].x, p.z - _course.points[i].z).length() > limit


func _crowd(distance: float, side: float, count: int) -> void:
	for n in count:
		var s := distance + _rng.randf_range(0.0, 28.0)
		var at := _course.place(s, side * _rng.randf_range(10.0, 12.2)).origin
		if not _far_from_road(at, 9.8):
			continue
		var road := _course.points[_course.nearest(at)] - at
		var turn := Basis(Vector3.UP, atan2(road.x, road.z) + _rng.randf_range(-0.5, 0.5))
		_plant("person", s, Transform3D(turn.scaled(Vector3.ONE * _rng.randf_range(1.55, 1.85)), at + Vector3.UP * _crowd_lift), Color.WHITE, _rng.randi() % Flora.PEOPLE)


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
	if _checkpoints:
		for s in c.checkpoints:
			_gate(s, "체크포인트", Color("e9a820"))
	_gate(c.finish, "결승", RED)


func _gate(distance: float, text: String, color: Color) -> void:
	var b := _batch(_solid, distance)
	var xf := _course.place(distance, 0.0)
	var w := _course.wall_offset
	# 철골 기둥과 보
	for x: float in [-1.0, 1.0]:
		_truss(b, xf.translated_local(Vector3(x * (w + 0.75), -0.3, 0)), xf.basis.y, xf.basis.x, xf.basis.z, 7.4, 0.42)
		b.box(xf.translated_local(Vector3(x * (w + 0.75), 0.15, 0)), Vector3(1.5, 0.9, 1.5), CONCRETE)
	_truss(b, xf.translated_local(Vector3(-w - 0.75, 6.75, 0)), xf.basis.x, xf.basis.y, xf.basis.z, w * 2.0 + 1.5, 0.35)
	b.box(xf.translated_local(Vector3(0, 5.75, 0.42)), Vector3(w * 2.0 + 0.6, 1.7, 0.08), WHITE)
	b.box(xf.translated_local(Vector3(0, 5.75, 0.45)), Vector3(w * 2.0 + 0.36, 1.46, 0.08), color)
	for i in 24:  # 현수막 양 끝의 체크무늬
		var u := i % 4
		var v := i / 4 % 3
		if (u + v) % 2 == 0:
			var x := (-1.0 if i < 12 else 1.0) * (w - 0.15 - u * 0.36)
			b.box(xf.translated_local(Vector3(x, 5.39 + v * 0.36, 0.48)), Vector3(0.36, 0.36, 0.06), WHITE if color != WHITE else RED)
	b.box(xf.translated_local(Vector3(0, 0.0, 0)), Vector3(_course.half_width * 2.0, 0.03, 0.8), WHITE)
	var label := Label3D.new()
	label.text = text
	label.font_size = 160
	label.pixel_size = 0.0075
	label.outline_size = 0
	label.transform = xf.translated_local(Vector3(0, 5.75, 0.55))
	_parent.add_child(label)


## 네 모서리 봉과 지그재그 살로 된 철골.
func _truss(b: MeshBatch, at: Transform3D, along: Vector3, u: Vector3, v: Vector3, length: float, half: float) -> void:
	var o := at.origin
	var steel := Color("c9ced2")
	for cu: float in [-half, half]:
		for cv: float in [-half, half]:
			b.box(Transform3D(Basis(u, along, u.cross(along)), o + along * length * 0.5 + u * cu + v * cv), Vector3(0.09, length, 0.09), steel)
	var bays := int(length / (half * 2.2))
	for i in bays:
		var flip := 1.0 if i % 2 else -1.0
		for face: float in [-half, half]:
			for pair: Array in [[u, v], [v, u]]:
				var from: Vector3 = o + along * (length * i / bays) + pair[0] * half * flip + pair[1] * face
				var to: Vector3 = o + along * (length * (i + 1) / bays) - pair[0] * half * flip + pair[1] * face
				var y := (to - from).normalized()
				var x := y.cross(pair[1]).normalized()
				b.box(Transform3D(Basis(x, y, x.cross(y)), (from + to) / 2.0), Vector3(0.05, (to - from).length(), 0.05), steel.darkened(0.12))


## 길섶의 풀과 갈대. 도로를 따라 촘촘히 심는다.
func _verge(from: float, to: float, tint: Color, reeds: float) -> void:
	var c := _course
	var s := from
	while s < to:
		for side: float in [-1.0, 1.0]:
			var p := c.place(s + _rng.randf_range(-1.0, 1.0), side * (c.wall_offset + _rng.randf_range(0.9, 4.2))).origin + Vector3.DOWN * 0.16
			if c.surfaces[c.index_at(s)] == "salt" or not _far_from_road(p, c.wall_offset + 0.7):
				continue
			_plant_at("grass", s, p, _rng.randf_range(0.35, 0.75), tint.lightened(_rng.randf_range(0.0, 0.18)))
			if _rng.randf() < reeds:
				_plant_at("reed", s, p, _rng.randf_range(1.2, 1.9))
		s += 2.6


## 도로 옆 땅 위의 자리. 앞면(+Z)이 도로를 본다.
func _beside(distance: float, offset: float, turn := 0.0) -> Transform3D:
	var xf := _course.place(distance, offset)
	var out := Course.direction(_course.headings[_course.index_at(distance)] - signf(offset) * -PI / 2.0)
	var facing := atan2(-out.x, -out.z)
	var y := _height(_cell(xf.origin)) - 0.05
	return Transform3D(Basis(Vector3.UP, facing + turn), Vector3(xf.origin.x, y, xf.origin.z))


## 국내 도로처럼 초록 바탕에 흰 글씨인 길 안내판. 남은 거리는 실제 지도와 상관없다.
func _road_sign(distance: float, text: String, color := Color("14734e")) -> void:
	# 긴 이름은 띄어 쓴 자리에서 두 줄로 나누고, 그래도 넘치면 글자를 줄인다.
	if _text_width(text) > 6.2 and " " in text and not "\n" in text:
		var cut := text.rfind(" ")
		text = text.left(cut) + "\n" + text.substr(cut + 1)
	_signs.append(distance)
	var b := _batch(_solid, distance)
	var at := _course.place(distance, -_course.wall_offset - 3.2)
	b.box(at.translated_local(Vector3(0, 2.2, 0)), Vector3(0.18, 4.6, 0.18), CONCRETE)
	b.finish = _panel
	b.box(at.translated_local(Vector3(0, 4.4, 0.05)), Vector3(5.2, 2.3, 0.1), Color("e2e2dc"))
	b.box(at.translated_local(Vector3(0, 4.4, 0.08)), Vector3(5.0, 2.1, 0.1), color)
	b.finish = Vector2.ZERO
	_text(at.translated_local(Vector3(0, 4.4, 0.16)), text, 0.0058 * minf(1.0, 6.2 / _text_width(text)))


## 가장 긴 줄의 너비. 한글 한 자가 1이다.
func _text_width(text: String) -> float:
	var widest := 0.0
	for line in text.split("\n"):
		var width := 0.0
		for i in line.length():
			width += 1.0 if line.unicode_at(i) > 0x1100 else 0.5
		widest = maxf(widest, width)
	return widest


func _cloth(distance: float, text: String, color: Color) -> void:
	var b := _batch(_solid, distance)
	var at := _course.place(distance, -_course.wall_offset - _cloth_out)
	at.basis = at.basis * Basis(Vector3.UP, -0.35)
	for x: float in [-3.4, 3.4]:
		b.box(at.translated_local(Vector3(x, 1.6, 0)), Vector3(0.1, 3.4, 0.1), CONCRETE)
	b.finish = _panel
	b.box(at.translated_local(Vector3(0, 2.6, 0)), Vector3(6.8, 1.1, 0.04), Color("e8e6dc"))
	b.box(at.translated_local(Vector3(0, 2.12, 0.02)), Vector3(6.8, 0.14, 0.04), color)
	b.finish = Vector2.ZERO
	_text(at.translated_local(Vector3(0, 2.66, 0.06)), text, 0.0058, color)


func _text(at: Transform3D, text: String, pixel: float, color := Color.WHITE) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 128
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = color
	label.visibility_range_end = 260.0
	label.transform = at
	_parent.add_child(label)
	return label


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
