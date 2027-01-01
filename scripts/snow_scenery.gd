class_name SnowScenery
extends MountainScenery
## 해 질 녘의 설원 호숫길. 잡음으로 쌓은 눈밭, 길가로 밀어낸 눈더미, 눈 덮인 전나무 숲, 길이 가로지르는 언 호수.

const THEME := {
	"grass": "e9eff8", "earth": "d5dfec", "banner": "2f5f9e", "relief": 44.0, "rock": "5b5a66",
	"trees": [["snowfir", "ffffff"], ["snowfir", "f2f6ff"], ["snowfir", "e6ecf8"], ["snowfir", "ffffff"], ["snowfir", "f8faff"], ["snowfir", "eaf0fb"], ["snowfir", "ffffff"], ["birch", "f4f7ff"]],
	"village": [140.0, 215.0], "terraces": [-1.0, -1.0, 0.0], "landmarks": 4,
}
const SNOW := Color("eaf0f9")
## 호수의 타원이 길 양옆으로 뻗은 거리.
const SHORE := 125.0
const TENTS: Array[Color] = [Color("e2553a"), Color("2f7fc0"), Color("efb32c"), Color("3f9a6c"), Color("8a55b0")]

## 눈더미의 단면: [벽에서 물러난 거리, 높이의 비율, 얇은 정도]
const BANK := [[-1.5, 0.0, 0.0], [-0.75, 0.06, 0.05], [-0.25, 0.42, 0.45], [0.10, 0.80, 0.85], [0.50, 1.0, 1.0], [1.05, 0.93, 0.8], [1.8, 0.66, 0.4], [3.0, 0.40, 0.15], [4.8, 0.20, 0.05], [7.5, -0.10, 0.0], [11.0, -1.5, 0.0]]

var _lake_from := 0.0
var _lake_to := 0.0
var _lake := Vector3.ZERO  # 호수 가운데의 얼음 높이
var _lake_long := 0.0
var _lake_way := Vector2.ZERO
var _lump := FastNoiseLite.new()


func _build() -> void:
	_theme = THEME
	_grass = Color(str(_theme["grass"]))
	_earth = Color(str(_theme["earth"]))
	_banner = Color(str(_theme["banner"]))
	_rock = Color(str(_theme["rock"]))
	_crowd_lift = 0.42
	_lump.seed = 77
	_lump.frequency = 0.23
	_lump.fractal_octaves = 3
	_lay_grid(CELL, MARGIN)
	_find_lake()
	_choose_spots()
	_measure_ground()
	_dig_lake()
	_drifts()
	_shoulders()
	_terrain()
	_ice()
	_trees()
	_famous_places()  # placed의 앞부분은 footprints()와 짝이 맞아야 한다
	placed.append(["거울 호수", (_lake_from + _lake_to) / 2.0])
	_village(_theme["village"][0], _theme["village"][1])
	placed.append(["눈꽃마을", _theme["village"][0]])
	_drying_racks(_open_spots(30.0, 22.0, 0.0, _spots))
	_fishing()
	_lamps(_theme["village"][0] - 80.0, _theme["village"][1] + 40.0)
	_lamps(_course.finish - 130.0, _course.finish + 60.0)
	_roadside()
	_banks()
	_poles()
	_spectators()
	_gates()
	_ridges()
	_shade_forest()


# --- 언 호수 ---

func _find_lake() -> void:
	var c := _course
	var first := c.surfaces.find("ice")
	var last := c.surfaces.rfind("ice")
	_lake_from = first * c.spacing
	_lake_to = last * c.spacing
	var a := c.points[first]
	var b := c.points[last]
	_lake = (a + b) / 2.0 + Vector3.DOWN * 0.04
	_lake_way = Vector2(b.x - a.x, b.z - a.z).normalized()
	_lake_long = a.distance_to(b) / 2.0
	SnowArt.ground().set_shader_parameter("lake_level", _lake.y - 0.02)
	SnowArt.ice().set_shader_parameter("ends", Vector2(_lake_from, _lake_to + c.spacing) / 12.0)


## 물가에서 안쪽이면 음수(대략 m). 물가는 잡음으로 들쭉날쭉하다.
func _from_lake(p: Vector3) -> float:
	var to := Vector2(p.x - _lake.x, p.z - _lake.z)
	var q := Vector2(to.dot(_lake_way) / (_lake_long + 8.0), to.dot(_lake_way.orthogonal()) / SHORE)
	return (q.length() - 1.0 + _lump.get_noise_2d(p.x * 0.07, p.z * 0.07) * 0.22) * SHORE * 0.8


func _dig_lake() -> void:
	for z in _rows:
		for x in _columns:
			var k := z * _columns + x
			var away := _from_lake(Vector3(_origin.x + x * CELL, 0, _origin.y + z * CELL))
			if away < 60.0:
				var shore := _lake.y - 1.6 + 2.1 * smoothstep(-6.0, 16.0, away)
				_heights[k] = lerpf(shore, _heights[k], smoothstep(8.0, 60.0, away))


func _ice() -> void:
	var b := MeshBatch.new()
	var step := 20.0
	var reach := int((maxf(_lake_long, SHORE) + 60.0) / step)
	for z in range(-reach, reach):
		for x in range(-reach, reach):
			var a := _lake + Vector3(x, 0, z) * step
			if _from_lake(a + Vector3(step, 0, step) * 0.5) < 45.0:
				b.quad(a, a + Vector3.RIGHT * step, a + Vector3(step, 0, step), a + Vector3.BACK * step, Color.WHITE)
	b.commit(_parent, SnowArt.ice()).layers = SnowArt.ICE
	LakeMirror.create(_parent, _lake, maxf(_lake_long, SHORE))


func _on_lake(s: float) -> bool:
	return s > _lake_from - 4.0 and s < _lake_to + 4.0


## 길 옆의 호수 자리를 랜드마크가 차지하지 않게 한다.
func _reserved(s: float, _side: float, _offset: float) -> bool:
	return s > _lake_from - 70.0 and s < _lake_to + 70.0


# --- 눈 ---

func _choose_spots() -> void:
	var village: Array = _theme["village"]
	var s: float = village[0] - 10.0
	while s <= village[1] + 20.0:
		_level(Vector2(s, -40.0), 25.0)
		s += 20.0
	var used: Array = []
	for spot: Vector2 in _shuffled(_open_spots(38.0, 31.0, 0.0, [])):
		if _spots.size() == int(_theme["landmarks"]):
			break
		var here := _course.place(spot.x, spot.y).origin
		if used.all(func(u: Vector2) -> bool: return _course.place(u.x, u.y).origin.distance_to(here) > 130.0):
			_spots.append(spot)
			used.append(spot)
			_level(spot, 17.0)


## 바람이 쌓은 언덕. 넓은 잡음 위에, 능선이 뾰족한 잡음(1 - |n|)을 얹어 눈 처마처럼 만든다.
func _drifts() -> void:
	var ridge := FastNoiseLite.new()
	ridge.seed = 31
	ridge.frequency = 1.0 / 46.0
	ridge.fractal_octaves = 2
	for z in _rows:
		for x in _columns:
			var k := z * _columns + x
			var d := minf(_distance[k], 200.0)
			if d < 14.0:
				continue
			var p := Vector3(_origin.x + x * CELL, 0, _origin.y + z * CELL)
			var crest := 1.0 - absf(ridge.get_noise_2d(p.x, p.z * 1.7)) * 2.4
			var open := 1.0  # 명소와 마을을 세우려고 다져 둔 터에는 쌓지 않는다
			for pad in _pads:
				open = minf(open, smoothstep(pad.radius, pad.radius * 1.7, Vector2(p.x - pad.center.x, p.z - pad.center.z).length()))
			_heights[k] += open * crest * 2.4 * smoothstep(14.0, 40.0, d) * smoothstep(0.0, 40.0, _from_lake(p))


func _ground_paint() -> Material:
	return SnowArt.ground()


## 움푹한 곳은 하늘이 덜 보여 어둡다. 둘레와의 높이 차이로 어림해 정점 색에 담는다.
func _terrain() -> void:
	var colors := PackedColorArray()
	colors.resize(_columns * _rows)
	colors.fill(SNOW)
	for z in range(2, _rows - 2):
		for x in range(2, _columns - 2):
			var k := z * _columns + x
			var around := (_heights[k - 2] + _heights[k + 2] + _heights[k - 2 * _columns] + _heights[k + 2 * _columns]) / 4.0
			colors[k] = SNOW * clampf(1.0 - (around - _heights[k]) * 0.030, 0.74, 1.05)
	_commit_ground(_heights, colors)


## 길과 눈더미 사이. 눈길에서는 눈이, 호수 위에서는 얼음이 눈더미 밑까지 이어진다.
func _shoulders() -> void:
	var c := _course
	var faces := PackedVector3Array()
	var beside := {}
	var frozen := {}
	var outer := c.wall_offset + 1.0
	for i in c.span_count():
		var icy := c.surfaces[i] == "ice"
		for side: float in [-1.0, 1.0]:
			var a0 := c.edge(i, side * c.half_width) - Vector3.UP * 0.01
			var a1 := c.edge(i + 1, side * c.half_width) - Vector3.UP * 0.01
			var o0 := c.edge(i, side * outer) + Vector3.DOWN * 0.05
			var o1 := c.edge(i + 1, side * outer) + Vector3.DOWN * 0.05
			_lay_verge(_batch(frozen if icy else beside, i * c.spacing), i, a0, a1, o1, o0)
			faces.append_array([a0, a1, o1, a0, o1, o0])
	for batch: MeshBatch in beside.values():
		batch.commit(_parent, SnowArt.road("snow"))
	for batch: MeshBatch in frozen.values():
		batch.commit(_parent, SnowArt.road("ice")).layers = SnowArt.ICE
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	WorldBuilder._body(_parent, "snow", shape)


## 길의 무늬를 갓길까지 이어 깐다. 무늬는 옆으로도 이어지므로 경계가 보이지 않는다.
func _lay_verge(b: MeshBatch, i: int, a: Vector3, a_next: Vector3, out_next: Vector3, out: Vector3) -> void:
	var first := b.verts.size()
	b.quad(a, a_next, out_next, out, Color.WHITE)
	var v0 := i * _course.spacing / 12.0
	var v1 := (i + 1) * _course.spacing / 12.0
	var wide := (_course.wall_offset + 1.0 - _course.half_width) / (_course.half_width * 2.0)
	var left := a.distance_squared_to(_course.edge(i, _course.half_width)) < a.distance_squared_to(_course.edge(i, -_course.half_width))
	var u0 := 0.0 if left else 1.0
	var u1 := u0 - wide if left else u0 + wide
	var uv := [Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), Vector2(u0, v0), Vector2(u1, v1), Vector2(u1, v0)]
	for k in 6:
		b.uvs[first + k] = uv[k]


## 제설차가 밀어낸 눈더미. 1m마다 높이와 너비를 잡음으로 흔들어 덩어리지게 한다.
## 꼭대기일수록 얇다고 적어(uv.x) 해를 등지면 속으로 빛이 비쳐 나온다.
func _banks() -> void:
	var c := _course
	var chunk := 60.0
	var s := 0.0
	while s < c.length - 2.0:
		for side: float in [-1.0, 1.0]:
			_bank(s, minf(s + chunk, c.length - 2.0), side)
		s += chunk


func _bank_height(s: float, side: float) -> float:
	var h := 0.92 + 0.62 * _lump.get_noise_2d(s * 0.35, side * 50.0) + 0.30 * _lump.get_noise_2d(s * 1.6, side * 90.0)
	var icy := smoothstep(_lake_from - 14.0, _lake_from + 4.0, s) * smoothstep(_lake_to + 14.0, _lake_to - 4.0, s)
	return lerpf(maxf(h, 0.45), 0.20 + 0.10 * _lump.get_noise_2d(s, side * 9.0), icy)


func _bank(from: float, to: float, side: float) -> void:
	var c := _course
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var bare := PackedVector2Array()  # 바위가 드러나지 않는다는 표시
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	var wide := BANK.size()
	var steps := roundi(to - from)
	for i in steps + 1:
		var s := lerpf(from, to, i / float(steps))
		var tall := _bank_height(s, side)
		var icy := _on_lake(s)
		for j in wide:
			var part: Array = BANK[j]
			var bump := _lump.get_noise_3d(s * 3.1, j * 2.3, side * 40.0)
			var out: float = c.wall_offset + part[0] + (bump * 0.42 * float(part[2]) if j > 0 else 0.0)
			var y: float = part[1] * tall + bump * 0.16 * minf(tall, 1.0) * smoothstep(0.0, 0.3, part[1])
			if icy:
				y = minf(y, tall) if j < 7 else -0.35
			verts.append(c.place(s, side * out).origin + Vector3.UP * (y - 0.03))
			uvs.append(Vector2(float(part[2]) * clampf(0.75 + bump, 0.0, 1.0), 0))
			colors.append(SNOW * (1.0 if j == 0 else lerpf(0.86, 1.02, smoothstep(0.0, 0.5, part[1]))))  # 밑동은 그늘진다
	for i in steps:
		for j in wide - 1:
			var k := i * wide + j
			index.append_array([k, k + 1, k + wide + 1, k, k + wide + 1, k + wide])
	bare.resize(verts.size())
	bare.fill(Vector2.RIGHT)
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for i in steps + 1:
		for j in wide:
			var along := verts[mini(i + 1, steps) * wide + j] - verts[maxi(i - 1, 0) * wide + j]
			var over := verts[i * wide + mini(j + 1, wide - 1)] - verts[i * wide + maxi(j - 1, 0)]
			var n := along.cross(over).normalized()
			normals[i * wide + j] = n if n.y > 0.0 else -n
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = bare
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, SnowArt.ground())
	var node := MeshInstance3D.new()
	node.mesh = mesh
	_parent.add_child(node)  # 낮은 해에 길로 그림자를 드리운다


## 눈 속에서 길 가장자리를 알리는 붉고 흰 막대. 굽은 길 바깥에서는 촘촘하다.
func _poles() -> void:
	var c := _course
	var s := 6.0
	while s < c.length - 6.0:
		var bend := c.curvature[c.index_at(s)]
		for side: float in [-1.0, 1.0]:
			if absf(bend) > 1.0 / 105.0 and bend * side > 0.0:
				continue
			var at := c.place(s, side * (c.wall_offset + 0.35))
			var b := _batch(_solid, s)
			for k in 5:
				b.cone(at.origin + Vector3.UP * (0.42 * k), 0.035, 0.42, 6, RED if k % 2 else WHITE, 1.0)
		s += 9.0 if absf(bend) > 1.0 / 105.0 else 24.0


# --- 나무와 사람이 만든 것 ---

func _cleared(p: Vector3, s: float, d: float) -> bool:
	return _from_lake(p) < 14.0 or super(p, s, d)


## 숲 그림자를 드리울 만큼 길에 가까운 나무를 모두 모아 한 장에 그린다.
func _shade_forest() -> void:
	var trees: Array = []
	for key: Array in _plants:
		if key[0] in ["snowfir", "birch", "maple"]:
			for t: Array in _plants[key]:
				trees.append([t[0].origin, (t[0] as Transform3D).basis.y.length()])
	for key: int in _far:
		for t: Array in _far[key]:
			trees.append([t[0].origin, (t[0] as Transform3D).basis.y.length()])
	ForestShade.create(_parent, trees, Rect2(_origin, Vector2(_columns, _rows) * CELL), Daylight.sun_direction("snow"))


## 황태 덕장: 통나무 틀에 명태를 줄지어 널어 말린다.
func _drying_racks(spots: Array) -> void:
	var spot: Vector2 = Vector2(330.0, 30.0) if spots.is_empty() else spots[spots.size() / 2]
	var b := _batch(_solid, spot.x)
	var wood := Color("7a5a40")
	for row in 3:
		var at := _beside(spot.x, spot.y + signf(spot.y) * row * 5.0)
		for x in 6:
			for z: float in [-0.8, 0.8]:
				b.box(at.translated_local(Vector3(-10.0 + x * 4.0, 1.6, z)), Vector3(0.16, 4.2, 0.16), wood)
		for level: float in [1.9, 3.3]:
			for z: float in [-0.8, 0.0, 0.8]:
				b.box(at.translated_local(Vector3(0, level, z)), Vector3(21.0, 0.10, 0.10), wood.darkened(0.1))
			for i in 38:
				b.box(at.translated_local(Vector3(-9.8 + i * 0.53, level - 0.36, 0.0 if i % 2 else 0.45)), Vector3(0.12, 0.62, 0.06), Color("c9a25e").darkened(0.05 * (i % 4)))
	_tourist_sign(spot.x - 46.0, "황태 덕장")
	placed.append(["황태 덕장", spot.x])


## 얼음낚시: 호수 위의 색색 텐트, 낚시 구멍, 의자에 앉은 사람들.
func _fishing() -> void:
	var middle := lerpf(_lake_from, _lake_to, 0.42)
	for i in 11:
		var s := middle + _rng.randf_range(-105.0, 120.0)
		var side := -1.0 if i % 3 == 0 else 1.0
		var at := _course.place(s, side * _rng.randf_range(24.0, 62.0))
		if _from_lake(at.origin) > -14.0 or not _far_from_road(at.origin, 19.0):
			continue
		at = Transform3D(Basis(Vector3.UP, _rng.randf_range(0, TAU)), Vector3(at.origin.x, _lake.y, at.origin.z))
		_tent(_batch(_solid, s), at, TENTS[i % TENTS.size()])
		for k in 2:
			var foot := at * Vector3(2.6 + k * 1.5, 0.0, 1.0 - k * 2.0)
			_plant("person", s, Transform3D(at.basis.scaled(Vector3.ONE * 1.7), foot), Color.WHITE, _rng.randi() % Flora.PEOPLE)
			_batch(_solid, s).cone(foot + at.basis.x * 0.9 + Vector3.UP * 0.01, 0.22, 0.02, 10, Color("0c2230"), 0.9)
	_tourist_sign(_lake_from - 40.0, "거울 호수 얼음낚시")


## 네모난 바닥에서 둥글게 모이는 텐트.
func _tent(b: MeshBatch, at: Transform3D, color: Color) -> void:
	var rings := 4
	for j in rings:
		var t0 := j / float(rings)
		var t1 := (j + 1) / float(rings)
		var r0 := 1.5 * cos(t0 * PI / 2.0)
		var r1 := 1.5 * cos(t1 * PI / 2.0)
		var y0 := 1.9 * sin(t0 * PI / 2.0)
		var y1 := 1.9 * sin(t1 * PI / 2.0)
		for k in 4:
			var u := Vector3(cos(TAU * k / 4.0 + PI / 4.0), 0, sin(TAU * k / 4.0 + PI / 4.0)) * 1.41
			var v := Vector3(cos(TAU * (k + 1) / 4.0 + PI / 4.0), 0, sin(TAU * (k + 1) / 4.0 + PI / 4.0)) * 1.41
			b.quad(at * (u * r0 + Vector3.UP * y0), at * (v * r0 + Vector3.UP * y0), at * (v * r1 + Vector3.UP * y1), at * (u * r1 + Vector3.UP * y1), color if (k + j) % 2 else color.lightened(0.18))
	b.box(at.translated_local(Vector3(0, 0.62, 1.47)), Vector3(0.75, 1.2, 0.04), Color("1c2430"))


func _snowman(b: MeshBatch, at: Transform3D, scarf: Color) -> void:
	for ball: Array in [[0.0, 0.62], [0.95, 0.45], [1.62, 0.32]]:
		var r: float = ball[1]
		var profile: Array = []
		for k in 9:
			var a := PI * k / 8.0
			profile.append(Vector2(-cos(a) * r, sin(a) * r))
		b.lathe(at.translated_local(Vector3(0, ball[0] + 0.55, 0)), profile, 12, Color("f1f5fb"))
	b.box(at.translated_local(Vector3(0, 1.86, 0)), Vector3(0.62, 0.14, 0.62), scarf)
	b.cone(at * Vector3(0, 2.44, 0), 0.30, 0.34, 10, Color("2a2f3a"), 0.8)
	for x: float in [-0.11, 0.11]:
		b.box(at.translated_local(Vector3(x, 2.24, 0.29)), Vector3(0.06, 0.06, 0.05), Color("15181e"))
	b.box(at.translated_local(Vector3(0, 2.14, 0.42)), Vector3(0.06, 0.06, 0.28), Color("e8772e"))


func _roadside() -> void:
	var c := _course
	for stretch: Array in [[c.start_distance + 24.0, 70.0], [c.finish - 80.0, 75.0]]:
		for i in int(stretch[1] / 9.0):
			for side: float in [-1.0, 1.0]:
				var d: float = stretch[0] + i * 9.0
				KoreaProps.banner_flag(_batch(_solid, d), c.place(d, side * (c.wall_offset + 1.4)).translated(Vector3.UP * 0.3), i + int(side))
	for i in 4:
		var side := 1.0 if i % 2 else -1.0
		var s := 108.0 + i * 34.0
		var at := c.place(s, side * (c.wall_offset + 2.6))
		at.basis = at.basis * Basis(Vector3.UP, -side * 0.7)
		_snowman(_batch(_solid, s), at.translated(Vector3.UP * 0.35), KoreaProps.OBANG[i % 3])
	_road_sign(262.0, "전나무 숲  0.4\n거울 호수  1.1")
	_road_sign(_lake_to + 60.0, "눈마루재  0.3")
	_cloth(154.0, "눈꽃 축제 환영합니다", Color("2a62b8"))
	_cloth(c.finish - 110.0, "끝까지 밟아라!", Color("c9352b"))


## 둘러선 눈 덮인 산. 가파른 곳은 바위가 드러난다.
func _ridges() -> void:
	var hills := MeshBatch.new()
	var half := Vector2(_columns, _rows) * CELL / 2.0
	var middle := _origin + half
	var top := 0.0
	for p in _course.points:
		top = maxf(top, p.y)
	for layer in 3:
		var count := 18 + layer * 2
		for i in count:
			var angle := TAU * (i + 0.5 * (layer % 2)) / count
			var r := _rng.randf_range(170, 260) + layer * 60.0
			var reach := half + Vector2.ONE * (40.0 + layer * 230.0)
			var at := Vector3(middle.x + cos(angle) * reach.x * 1.12, -12, middle.y + sin(angle) * reach.y * 1.05)
			var out := Vector3(cos(angle), 0, sin(angle)) * 40.0
			while not _far_from_road(at, r * 1.25 + 90.0):  # 길이 땅 귀퉁이까지 뻗어 있어 산이 길을 덮지 않게 물린다
				at += out
			KoreaProps.round_hill(hills, at, Vector2(r, r), r * _rng.randf_range(0.42, 0.62) + top + layer * 40.0, SNOW.darkened(0.04 * layer), _rng)
	hills.commit(_parent, SnowArt.ground())
	placed.append(["눈 덮인 산줄기", 0.0])
