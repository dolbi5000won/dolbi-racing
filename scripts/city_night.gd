class_name CityNight
extends CityScenery
## 한강 도심길의 밤. 건물과 명소의 자리, 길의 모양과 충돌은 낮(CityScenery)과 똑같다.
## 시내 양옆에는 네온 간판을 단 가게를 이어 세우고, 젖은 길과 강물에는 거리와 강 건너의 불빛이 비친다.
## 가게, 가로등, 거리의 빛은 네온 밤거리에서 쓰는 연장(StreetKit)으로 만든다. 빛을 다 모은 뒤에야 바닥을 깔 수 있어 _finish에서 마무리한다.

const FRONT := 17.0  # 가게 앞면
const PAVED := 17.5  # 가게 앞 보도의 바깥쪽 끝. 굽은 길에서도 건물 밑으로 들어간다
const NARROW := 11.8  # 가게가 없는 곳의 보도
## 가게가 늘어서는 구간: [시작, 끝, 왼쪽에도 서는지, 가장 높은 층수, 낮의 고층 빌딩을 뒤에 그대로 세우는지].
const SHOPS := [
	[880.0, 1370.0, false, 5, false], [1735.0, 2230.0, false, 5, false], [4478.0, 6390.0, true, 5, false], [6400.0, 8110.0, true, 5, false],
	[9335.0, 9600.0, true, 6, false], [9610.0, 10640.0, true, 3, true], [10650.0, 11230.0, true, 5, false],
]
## 뒤에 선 빌딩의 전광판이 보이게 가게를 2층까지만 짓는 곳: [시작, 끝, 쪽]. 동대문 시장과 강남역 앞이다.
const LOW := [[6870.0, 6950.0, 1], [9335.0, 9400.0, 1], [9335.0, 9400.0, -1]]
const CROSSWALKS: Array[float] = [1010.0, 1255.0, 1905.0, 2105.0, 4655.0, 5035.0, 6125.0, 6455.0, 6885.0, 7265.0, 7645.0, 7985.0, 9705.0, 10005.0, 10305.0, 10755.0, 11055.0]
const BUS_STOPS := [[1120.0, -1], [1990.0, -1], [4720.0, 1], [5180.0, -1], [6090.0, -1], [6300.0, 1], [6780.0, 1], [7420.0, -1], [7800.0, 1],
	[9560.0, -1], [9870.0, 1], [10180.0, -1], [10480.0, 1], [10860.0, -1], [11120.0, 1]]
const ROAD: Array[float] = [-9.1, -5.4, -1.8, 1.8, 5.4, 9.1]  # 차도를 나누어 칠하는 자리
const TUNNEL_LIGHT := Color(1.0, 0.87, 0.68)

var _kit: StreetKit
var _mirror: StreetMirror
var _saplings: Array = []  # 심을 나무 [자리, 키, 빛깔]
var _later: Array[Callable] = []  # 빛을 다 모은 뒤에 깔 바닥


func _build() -> void:
	_kit = StreetKit.beside(self, 20270216)
	_kit.front = FRONT
	_kit.yard = 12.0
	_kit.sight = 1000.0
	_kit.horizon = 1400.0
	_kit.sunk = 1.5
	_kit.boxed = true
	_kit.quiet = true
	_kit.gloom = 3.4
	_kit.lanes = {"dash": 99.0, "rim": 5.64, "block": 10.9, "country": 1.0}
	_kit.lamp_from = 12.5
	_kit.lamp_gap = 25.0
	_kit.lamp_x = 7.7
	_kit.lamp_post = 9.9
	_kit.signal_post = 9.9
	_kit.walk = Vector2(10.2, 13.0)
	_kit.crosswalks.assign(CROSSWALKS)
	_kit.bus_stops = BUS_STOPS
	_mirror = StreetMirror.create(_parent, _kit)
	_panel = Vector2(6, 0)
	_cloth_out = 4.6
	super()
	_finish()


func _finish() -> void:
	_lay_floor()
	for lay in _later:
		lay.call()
	_kit._lamp_posts()
	_kit._signals()
	_kit._bus_stops()
	_plant_trees()
	_walkers()
	_kit._commit_plants()
	_kit._commit_street(_mirror)


## 건물과 소품은 밤의 재질로 그리고, 길과 강에 비치게 한다.
func _commit(b: MeshBatch, _shadows := false) -> MeshInstance3D:
	var node := b.commit(_parent, StreetArt.mass())
	node.layers = 1 | StreetMirror.SEEN
	return node


func _stand(many: MultiMesh) -> MultiMeshInstance3D:
	var node := super(many)
	node.layers |= StreetMirror.LAMPLIT
	return node


## 낮에 쓰는 가로등 불빛과 반사판은 그리지 않는다. 빛은 모두 그려 두었다.
func _light_up() -> void:
	pass


func _lamps(_from: float, _to: float, _step := 42.0) -> void:
	pass


# ---- 가게 ----

func _blocks() -> void:
	_line_shops()
	_kit._lots.sort_custom(func(a: StreetKit.Lot, b: StreetKit.Lot) -> bool: return a.from < b.from)  # 마주 보는 가게가 서로 다르게
	for lot in _kit._lots:
		if lot.kind != "alley":
			_kit._furnish(lot)
	_kit._open_sides()
	_kit._place_lamps([[TUNNEL[0] - 6.0, TUNNEL[1] + 6.0]])
	_kit._gather_light()
	for lot in _kit._lots:
		if lot.kind == "alley":
			_kit._alley(lot)
		else:
			_kit._house(lot)
	super()


## 구간마다 가게를 이어 세운다. 명소와 네거리, 버스가 선 자리는 비우고 마당을 깐다. 가게가 선 자리에는 낮의 앞줄 건물을 세우지 않는다.
func _line_shops() -> void:
	for zone: Array in SHOPS:
		for side: int in ([-1, 1] if zone[2] else [-1]):
			var run := _kit._walk_along(side)
			var spans: Array = []  # [시작, 끝, 비었는지]
			var s: float = zone[0]
			while s < zone[1]:
				var free := _is_free(_course.place(s, side * (FRONT + 5.0)).origin, 5.0)
				if spans.is_empty() or spans[-1][2] != free:
					spans.append([s, s, free])
				spans[-1][1] = minf(s + 2.0, zone[1])
				s += 2.0
			for span: Array in spans:
				if not span[2] or span[1] - span[0] < 11.0:
					_later.append(_yard.bind(float(side), span[0], span[1], 34.0, _behind_site(float(side), span[0], span[1])))
					continue
				var first := _kit._lots.size()
				_kit._fill(side, run, _kit._walked(run, span[0]), _kit._walked(run, span[1]))
				for lot: StreetKit.Lot in _kit._lots.slice(first):
					lot.limit = 2 if LOW.any(func(low: Array) -> bool: return side == low[2] and lot.to > low[0] and lot.from < low[1]) else zone[3]
					lot.deep = 12.0
					if lot.kind == "house" and lot.limit > 4 and lot.width > 13.0 and _kit._rng.randf() < 0.09:
						lot.kind = "screen"
					if not zone[4]:
						_occupy(_course.place((lot.from + lot.to) / 2.0, side * (FRONT + 6.0)).origin, 7.0)


## 길 옆 [from, to]에 명소가 섰으면 길에서 그 뒤까지의 거리, 없으면 0. 너무 멀리 선 것은 빼 놓는다.
func _behind_site(side: float, from: float, to: float) -> float:
	var back := 0.0
	for site in _sites:
		var on := _course.locate(site.at.origin, _course.nearest(site.at.origin))
		if on.x > from and on.x < to and on.y * side > 0.0 and absf(on.y) < 60.0:
			back = maxf(back, absf(on.y) + site.radius + 4.0)
	return back


## 다리 상판 밑의 교각. 거울은 길 밑에서 올려다보므로, 교각이 거기 있으면 비칠 것을 다 가린다.
func _pier(_s: float, at: Transform3D) -> void:
	var b := MeshBatch.new()
	b.box(at, Vector3(17.0, 8.0, 3.0), Color("b9bcbd"))
	_commit(b).layers = 1


func _in_shops(s: float, side: float) -> bool:
	return SHOPS.any(func(zone: Array) -> bool: return s >= zone[0] and s < zone[1] and (side < 0.0 or zone[2]))


## 밤에 저마다 다르게 빛나는 명소. DDP의 은빛 외벽에는 점 불빛이 물결치고, 63빌딩과 롯데월드타워는 사무실마다 불이 켜지고,
## 서울타워는 푸른 조명을 받는다.
func _site(title: String, s: float, offset: float, face: float, radius: float, clear: float, build: Callable, passing := 0.0) -> void:
	var dress := Callable()
	if "DDP" in title:
		dress = _sparkle
	elif "롯데월드타워" in title:
		dress = func(b: MeshBatch, foot: Vector3) -> void:
			for i in b.verts.size():
				b.uvs[i] = Vector2(3.0 if b.verts[i].y - foot.y < 178.5 else 7.0, 0)
				if b.colors[i].is_equal_approx(Color("e4eaea")):  # 몸통을 가르는 이음새
					b.uvs[i] = Vector2(6, 0)
					b.colors[i] = Color("93b4e6")
	elif "63" in title:
		dress = func(b: MeshBatch, _foot: Vector3) -> void: b.uvs.fill(Vector2(8, 0))
	elif title == "남산타워":
		dress = func(b: MeshBatch, foot: Vector3) -> void:
			for i in b.verts.size():
				if b.verts[i].y - foot.y < 124.0:
					b.uvs[i] = Vector2(7, 0)
	super(title, s, offset, face, radius, clear, build if dress.is_null() else func(b: MeshBatch, at: Transform3D) -> void:
		build.call(b, at)
		dress.call(b, at.origin), passing)


## 매끈한 금속판(finish 5)에 점 불빛을 촘촘히 박는다. 물결무늬를 따라 밝고 어둡다.
func _sparkle(b: MeshBatch, _foot: Vector3) -> void:
	var placed_dots := {}
	var count := b.verts.size()
	b.finish = Vector2(6, 0)
	for i in range(0, count, 3):
		if is_equal_approx(b.uvs[i].x, 1.0):  # 유리 입구. 면마다 법선을 고르게 해야 창문이 그려진다
			var flat := (b.verts[i + 2] - b.verts[i]).cross(b.verts[i + 1] - b.verts[i]).normalized()
			for k in 3:
				b.normals[i + k] = flat
				b.uvs[i + k] = Vector2(3, 0)
		if b.uvs[i].x < 4.5:
			continue
		for k in 3:
			for part: float in [0.0, 0.5]:
				var m := i + (k + 1) % 3
				var p := b.verts[i + k].lerp(b.verts[m], part)
				var key := Vector3i((p * 4.0).round())
				var wave := 0.5 + 0.5 * sin(p.x * 0.10 + p.y * 0.42 + 1.4 * sin(p.z * 0.08))
				if placed_dots.has(key) or wave < 0.30:
					continue
				placed_dots[key] = true
				var n := b.normals[i + k].lerp(b.normals[m], part).normalized()
				if n.y > 0.85:
					continue
				var right := Vector3.UP.cross(n).normalized() * 0.13
				var up := n.cross(right)
				p += n * 0.10
				b.quad(p - right - up, p + right - up, p + right + up, p - right + up, Color("4f6bff").lerp(Color("eaf2ff"), wave).darkened(0.75 * (1.0 - wave)))
	b.finish = Vector2.ZERO


## 빌딩에 단 전광판. 광고가 몇 초마다 바뀐다.
func _screen(at: Transform3D, size: Vector2, seed_value: float, _title: String) -> void:
	var half := Vector2(size.x, size.x * 296.0 / 512.0) / 2.0
	var frame := MeshBatch.new()
	frame.box(at.translated_local(Vector3(0, 0, -0.12)), Vector3(half.x * 2.0 + 0.8, half.y * 2.0 + 0.8, 0.3), Color("15161a"))
	_commit(frame)
	var i := _course.nearest(at.origin)
	var s := i * _course.spacing
	_kit._part("screen", s).pane(at, Vector4(-half.x, -half.y, half.x, half.y), 0.08, Vector4(0, half.y * 2.0, half.x * 2.0, 0), Color(2.3, 2.3, 2.3),
		Vector4(half.x * 2.0, half.y * 2.0, fmod(seed_value * 0.37, 7.0), 0))
	_kit._halo(at.translated_local(Vector3(0, 0, 0.06)), half, 3.2, Color(0.42, 0.26, 0.46), s)
	_kit.glows.append([int(signf(_course.locate(at.origin, i).y)), s - 14.0, s + 14.0, Vector3(1.5, 1.1, 1.8)])


# ---- 바닥 ----

## 도로와 갓길의 충돌체만 낮과 똑같이 만들고, 보이는 바닥은 _lay_floor에서 깐다.
func _shoulders() -> void:
	super()
	_soil.clear()
	_paving.clear()


## 젖은 차도와 보도. 터널과 다리에서도 이어진다.
func _lay_floor() -> void:
	var c := _course
	var row := func(i: int) -> Array:
		return ROAD.map(func(u: float) -> Color: return StreetBatch.pack(_kit._on_floor(i * c.spacing, u)))
	var now: Array = row.call(0)
	var i := 0
	while i < c.span_count():
		var j := mini(i + (1 if absf(c.curvature[i]) > 0.02 else 2), c.span_count())
		var s0 := i * c.spacing
		var s1 := j * c.spacing
		var next: Array = row.call(j)
		var cross := _cross_near(s0)
		for k in ROAD.size() - 1:
			_tile(i, j, ROAD[k], ROAD[k + 1], 0.0, [now[k], now[k + 1], next[k], next[k + 1]], Vector4(cross, StreetArt.Floor.ROAD, 0, 0))
		for side: float in [-1.0, 1.0]:
			var out := _walk_edge((s0 + s1) / 2.0, side)
			var marks: Array = [9.4, 12.6, out] if out > 13.0 else [9.4, out]
			for k in marks.size() - 1:
				if out > 0.0:
					var u0 := minf(side * marks[k], side * marks[k + 1])
					var u1 := maxf(side * marks[k], side * marks[k + 1])
					_tile(i, j, u0, u1, _kit.kerb, [_ink(s0, u0), _ink(s0, u1), _ink(s1, u0), _ink(s1, u1)], Vector4(10000.0, StreetArt.Floor.PAVING, 0, 0))
			if out > 0.0:  # 보도 바깥쪽의 옆면
				var a := c.edge(i, side * out)
				var b := c.edge(j, side * out)
				if side > 0.0:
					var swap := a
					a = b
					b = swap
				_kit._part("wall", s0).quad(a + Vector3.DOWN * 2.0, b + Vector3.DOWN * 2.0, b + Vector3.UP * _kit.kerb, a + Vector3.UP * _kit.kerb,
					Vector4(s0, 2.15, s1, 0), Color(0.020, 0.017, 0.018), Vector4(StreetArt.Wall.PLASTER, 0, 0, 0))
		now = next
		i = j


func _ink(s: float, offset: float) -> Color:
	return StreetBatch.pack(_kit._on_floor(s, offset))


## 바닥 한 칸. 오른쪽(u0)에서 왼쪽(u1)까지, 길의 점 i부터 j까지. inks는 [i의 오른쪽, i의 왼쪽, j의 오른쪽, j의 왼쪽].
func _tile(i: int, j: int, u0: float, u1: float, lift: float, inks: Array, extra: Vector4) -> void:
	var c := _course
	var up := Vector3.UP * lift
	_kit._part("ground", i * c.spacing).wash(c.edge(i, u1) + up, c.edge(i, u0) + up, c.edge(j, u0) + up, c.edge(j, u1) + up,
		Vector4(u1, j * c.spacing, u0, i * c.spacing), inks[1], inks[0], inks[2], inks[3], extra)


func _cross_near(s: float) -> float:
	for x in _kit.crosswalks:
		if absf(x - s) < 12.0:
			return x
	return 10000.0


## 보도의 바깥쪽 끝. 보도가 없는 터널과 네거리에서는 0.
func _walk_edge(s: float, side: float) -> float:
	if s > TUNNEL[0] and s < TUNNEL[1] or absf(s - STATION) < 7.6:
		return 0.0
	if _in_shops(s, side):
		return PAVED
	return 12.5 if s > CROSSING[0] - 24.0 and s < CROSSING[1] + 24.0 else NARROW


## 보도 끝에서 far까지 땅으로 비스듬히 내려가게 깐 마당. 불을 밝힌 명소의 빛이 번진다. back이 더 멀면 거기까지 평평하게 이어 명소를 통째로 올려놓는다.
func _yard(side: float, from: float, to: float, far: float, back := 0.0) -> void:
	var c := _course
	var last := c.index_at(to)
	var marks := [PAVED - 0.1, (PAVED + far) / 2.0, far]
	var spill := [0.4, 1.0, 0.5]
	if back > far:
		marks.append(back)
		spill = [0.4, 1.0, 1.0, 0.3]
	for i in range(c.index_at(from), last, 4):
		var j := mini(i + 4, last)
		if absf((i + j) / 2.0 * c.spacing - STATION) < 9.0:
			continue
		for k in marks.size() - 1:
			var tone: Array[Color] = []
			for n: int in [k, k + 1]:
				tone.append(StreetBatch.pack(_kit._on_floor(i * c.spacing, side * 14.0) * [1.0, 0.7, 0.35, 0.2][n] + Color(0.17, 0.125, 0.085) * spill[n]))
			var p: Array[Vector3] = []
			for at: int in [i, j]:
				for n: int in [k, k + 1]:
					var q := c.edge(at, side * marks[n])
					q.y = lerpf(c.points[at].y + 0.02, minf(LAND_Y + 0.08, c.points[at].y), minf(n / 2.0, 1.0))
					p.append(q)
			var uv := Vector4(side * marks[k] + 100.0, j * c.spacing, side * marks[k + 1] + 100.0, i * c.spacing)
			var kind := Vector4(10000.0, StreetArt.Floor.PAVING, 0, 0)
			if side < 0.0:  # 오른쪽 마당은 안쪽 끝이 왼쪽이다
				_kit._part("ground", i * c.spacing).wash(p[0], p[1], p[3], p[2], uv, tone[0], tone[1], tone[1], tone[0], kind)
			else:
				_kit._part("ground", i * c.spacing).wash(p[1], p[0], p[2], p[3], Vector4(uv.z, uv.y, uv.x, uv.w), tone[1], tone[0], tone[0], tone[1], kind)


## 동상이 선 광장.
func _plaza(from: float, to: float, near: float, far: float, _color: Color) -> void:
	_later.append(_yard.bind(signf(near), from, to, absf(far)))


## 길을 가로지르는 옆길도 젖어 있다. 노면 표시는 옆길을 따라 긋는다.
func _side_street(s: float, width: float) -> void:
	for side: float in [-1.0, 1.0]:
		for k in 6:
			_occupy(_course.place(s, side * (24.0 + k * 20.0)).origin, 9.0)
	_later.append(func() -> void:
		var marks := [9.1, 17.0, 30.0, 55.0, 90.0, 137.0]
		for side: float in [-1.0, 1.0]:
			for k in marks.size() - 1:
				var u0: float = minf(side * marks[k], side * marks[k + 1])
				var u1: float = maxf(side * marks[k], side * marks[k + 1])
				var down := Vector3.DOWN * 0.03
				var ink := func(u: float) -> Color: return StreetBatch.pack(_kit._on_floor(s, clampf(u, -FRONT, FRONT)) * clampf(24.0 / absf(u), 0.12, 1.0))
				var near: Color = ink.call(u0)
				var away: Color = ink.call(u1)
				_kit._part("ground", s).wash(_course.place(s - width / 2.0, u0).origin + down, _course.place(s + width / 2.0, u0).origin + down,
					_course.place(s + width / 2.0, u1).origin + down, _course.place(s - width / 2.0, u1).origin + down,
					Vector4(-width / 2.0, u1, width / 2.0, u0), near, near, away, away, Vector4(10000.0, StreetArt.Floor.ROAD, 0, 0)))


func _crosswalk(s: float) -> void:
	_kit.crosswalks.append(s)


## 도로 가까이는 가로등이, 시내는 온 거리의 불빛이 땅을 밝힌다.
func _commit_ground(heights: PackedFloat32Array, colors: PackedColorArray, floor_y := -INF) -> void:
	for k in colors.size():
		var s := _row_at[k / _columns]
		var lamp := exp(-maxf(minf(_distance[k], 400.0) - 9.0, 0.0) / 11.0) * 0.14
		var glow := 0.045 if _in_town(s) else 0.012
		colors[k] = StreetBatch.pack(colors[k].srgb_to_linear() * (StreetKit.AMBIENT + Color(1.0, 0.70, 0.42) * lamp + Color(1.0, 0.76, 0.70) * glow))
	super(heights, colors, floor_y)


func _ground_paint() -> Material:
	return StreetArt.turf()


## 강 건너의 불빛이 길게 번지는 한강.
func _sea(middle := Vector2(0, -900), size := Vector2(7000, 7000)) -> void:
	var water := StreetArt.river(_mirror, Daylight.sun_direction(_course.scenery))
	_mirror.waters.append(water)
	var plane := PlaneMesh.new()
	plane.size = size
	plane.material = water
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.position = Vector3(middle.x, SEA_Y, middle.y)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parent.add_child(node)


# ---- 길가 ----

## 방호벽. 낮과 같은 자리에 같은 색으로 세우고, 위에는 차를 향한 반사판을 단다.
func _barriers() -> void:
	var c := _course
	var shade := [0.30, 0.85, 0.60, 1.0]
	for i in range(0, c.span_count(), 2):
		var j := mini(i + 2, c.span_count())
		var s0 := i * c.spacing
		var s1 := j * c.spacing
		var walls := _kit._part("wall", s0)
		for side: float in [-1.0, 1.0]:
			var outside := c.curvature[i] * side < -1.0 / 105.0
			var tone := (CONCRETE if (i / 4) % 2 else CONCRETE.darkened(0.06)).srgb_to_linear()
			var height := 0.55
			if outside:
				tone = (RED if (i / 2) % 2 else WHITE).srgb_to_linear()
				height = 0.85
			var back := tone * _kit._on_floor(s0, side * 8.9)
			var fore := tone * _kit._on_floor(s1, side * 8.9)
			var profile := [Vector2(-0.02, -0.2), Vector2(-0.02, 0.10), Vector2(0.10, 0.28), Vector2(0.17, height), Vector2(0.45, height)]
			for k in 4:
				var p: Vector2 = profile[k]
				var q: Vector2 = profile[k + 1]
				var a := c.edge(i, side * (c.wall_offset + p.x)) + Vector3.UP * p.y
				var b := c.edge(j, side * (c.wall_offset + p.x)) + Vector3.UP * p.y
				var d := c.edge(i, side * (c.wall_offset + q.x)) + Vector3.UP * q.y
				var e := c.edge(j, side * (c.wall_offset + q.x)) + Vector3.UP * q.y
				var ia := StreetBatch.pack(back * shade[k])
				var ib := StreetBatch.pack(fore * shade[k])
				var kind := Vector4(StreetArt.Wall.PLASTER, 0.3, 0, 0)
				if side > 0.0:
					walls.wash(a, b, e, d, Vector4(s0, q.y + q.x, s1, p.y + p.x), ia, ib, ib, ia, kind)
				else:
					walls.wash(b, a, d, e, Vector4(s1, q.y + q.x, s0, p.y + p.x), ib, ia, ia, ib, kind)
			if i % 8 == 0:
				var post := c.place(s0, side * (c.wall_offset + 0.3))
				_kit._part("bulb", s0).pane(post, Vector4(-0.06, height, 0.06, height + 0.13), 0.0, StreetBatch.WHOLE, (Color(1.0, 0.16, 0.05) if outside else Color(1.0, 0.62, 0.20)) * 1.5)


func _chevron(_b: MeshBatch, at: Transform3D, turn: int) -> void:
	at.basis = at.basis * Basis(Vector3.UP, turn * 0.5)
	_kit._arrow_board(at, turn, _course.nearest(at.origin) * _course.spacing)


func _crowd(distance: float, side: float, count: int) -> void:
	_kit._onlookers(distance + 14.0, side, 14.0, count)


func _gate(distance: float, text: String, color: Color) -> void:
	_kit._gate(distance, text, color)


func _road_sign(distance: float, text: String, color := Color("14734e")) -> void:
	_kit.signs.append(distance)
	super(distance, text, color)


## 가게 앞을 오가는 사람들.
func _walkers() -> void:
	for zone: Array in SHOPS:
		var s: float = zone[0] + 6.0
		while s < zone[1] - 6.0:
			_kit._onlookers(s, 1.0 if zone[2] and _kit._rng.randf() < 0.5 else -1.0, 3.0, _kit._rng.randi_range(1, 4))
			s += _kit._rng.randf_range(10.0, 21.0)


## 가로수는 빛을 다 모은 뒤에 한꺼번에 심는다.
func _plant_at(kind: String, distance: float, foot: Vector3, height: float, tint := Color.WHITE) -> void:
	if kind == "maple":
		_saplings.append([foot, height, tint])
	else:
		super(kind, distance, foot, height, tint)


func _plant_trees() -> void:
	var c := _course
	for tree: Array in _saplings:
		var foot: Vector3 = tree[0]
		var on := c.locate(foot, c.nearest(foot))
		var light := Color(0.10, 0.075, 0.06)
		if absf(on.y) < 14.0:
			var crowded: bool = _kit.crosswalks.any(func(x: float) -> bool: return absf(x - on.x) < 5.0) \
				or _kit.bus_stops.any(func(b: Array) -> bool: return b[1] * on.y > 0.0 and absf(b[0] - on.x) < 6.0)
			if crowded:
				continue
			light = _kit._on_floor(on.x, on.y)
			foot.y = c.place(on.x, 0.0).origin.y + (_kit.kerb if _walk_edge(on.x, signf(on.y)) > absf(on.y) else -0.5)
		_kit._yellow_tree(on.x, foot, tree[1], (tree[2] as Color).srgb_to_linear() * 0.7 * Color(0.25, 0.25, 0.25).lerp(light, 0.65))


## 보도 바깥의 풀과 갈대.
func _verge(from: float, to: float, tint: Color, reeds: float) -> void:
	var s := from
	while s < to:
		for side: float in [-1.0, 1.0]:
			var p := _course.place(s + _rng.randf_range(-1.0, 1.0), side * _rng.randf_range(12.2, 14.6)).origin + Vector3.DOWN * 0.5
			if _walk_edge(s, side) > 12.0 or not _far_from_road(p, 12.0):
				continue
			_plant_at("grass", s, p, _rng.randf_range(0.45, 0.85), tint.lightened(_rng.randf_range(0.0, 0.18)))
			if _rng.randf() < reeds:
				_plant_at("reed", s, p, _rng.randf_range(1.2, 1.9))
		s += 2.6


# ---- 터널 ----

## 등불이 줄지어 켜진 터널. 안벽에는 타일을 붙였다.
func _tunnel(span: Array, title: String, _wall: Color) -> void:
	var c := _course
	roofs.append(span)
	var w := c.wall_offset + 0.5
	var ring := [Vector2(-w, -0.4), Vector2(-w, 3.4), Vector2(-w * 0.72, 5.8), Vector2(0, 6.8), Vector2(w * 0.72, 5.8), Vector2(w, 3.4), Vector2(w, -0.4)]
	var hill := [Vector2(-w - 24, -3), Vector2(-w - 9, 6.0), Vector2(0, 10.5), Vector2(w + 9, 6.0), Vector2(w + 24, -3)]
	var bright := [0.30, 0.66, 0.80, 0.52, 0.80, 0.66, 0.30]
	var first := c.index_at(span[0])
	var last := c.index_at(span[1])
	var at := func(i: int, p: Vector2) -> Vector3: return c.edge(i, -p.x) + Vector3.UP * p.y
	var b := MeshBatch.new()
	for i in range(first, last, 2):
		var j := mini(i + 2, last)
		var s := i * c.spacing
		var walls := _kit._part("wall", s)
		var round := 0.0
		for k in ring.size() - 1:
			var long: float = ring[k].distance_to(ring[k + 1])
			var tiled: bool = k == 0 or k == ring.size() - 2
			var tone := Color("cfc8b6").srgb_to_linear() if tiled else Color("74726e").srgb_to_linear()
			var low := StreetBatch.pack(tone * TUNNEL_LIGHT * bright[k])
			var high := StreetBatch.pack(tone * TUNNEL_LIGHT * bright[k + 1])
			walls.wash(at.call(i, ring[k]), at.call(j, ring[k]), at.call(j, ring[k + 1]), at.call(i, ring[k + 1]), Vector4(s, round + long, j * c.spacing, round), low, low, high, high,
				Vector4(StreetArt.Wall.TILE if tiled else StreetArt.Wall.PLAIN, 0.4, 0, 0))
			if tiled:  # 벽을 따라 길게 이은 불빛 띠
				var x: float = signf(ring[k].x + ring[k + 1].x) * (w - 0.03)
				var line := [at.call(i, Vector2(x, 1.36)), at.call(j, Vector2(x, 1.36)), at.call(j, Vector2(x, 1.44)), at.call(i, Vector2(x, 1.44))]
				if x > 0.0:
					line = [line[1], line[0], line[3], line[2]]
				_kit._part("bulb", s).quad(line[0], line[1], line[2], line[3], StreetBatch.WHOLE, Color(0.16, 0.62, 1.0) * 1.5)
			round += long
		for k in hill.size() - 1:
			b.quad(at.call(i, hill[k]), at.call(j, hill[k]), at.call(j, hill[k + 1]), at.call(i, hill[k + 1]), Color("3d5230"))
		for x: float in [-w * 0.46, w * 0.46]:
			var lamp := c.place(s + c.spacing, x).translated_local(Vector3(0, 6.02, 0))
			_kit._part("bulb", s).quad(lamp * Vector3(-0.17, 0, -1.5), lamp * Vector3(0.17, 0, -1.5), lamp * Vector3(0.17, 0, 1.5), lamp * Vector3(-0.17, 0, 1.5), StreetBatch.WHOLE, TUNNEL_LIGHT * 7.0)
			_kit._part("bulb", s).pane(lamp, Vector4(-0.17, -0.07, 0.17, 0.0), 1.5, StreetBatch.WHOLE, TUNNEL_LIGHT * 7.0)
	_commit(b)
	var arch := [Vector2(-w - 2.6, -0.6), Vector2(-w - 2.6, 4.3), Vector2(-w * 0.72 - 1.7, 7.9), Vector2(0, 9.3), Vector2(w * 0.72 + 1.7, 7.9), Vector2(w + 2.6, 4.3), Vector2(w + 2.6, -0.6)]
	for i: int in [first, last]:  # 입구의 콘크리트 테두리와 그 둘레의 풀밭. 안에서 새어 나온 빛이 번지고, 안쪽에는 등을 둘렀다
		var ahead := i == first
		var out := c.place(i * c.spacing, 0.0).basis.z * (0.06 if ahead else -0.06)
		for k in ring.size() - 1:
			var t0 := k / float(ring.size() - 1) * (hill.size() - 1)
			var t1 := (k + 1) / float(ring.size() - 1) * (hill.size() - 1)
			var o0: Vector2 = (hill[int(t0)] as Vector2).lerp(hill[mini(int(t0) + 1, hill.size() - 1)], t0 - int(t0))
			var o1: Vector2 = (hill[int(t1)] as Vector2).lerp(hill[mini(int(t1) + 1, hill.size() - 1)], t1 - int(t1))
			var bands := [[ring[k], ring[k + 1], arch[k], arch[k + 1], CONCRETE.srgb_to_linear() * TUNNEL_LIGHT, 0.46, 0.15, StreetArt.Wall.PANEL],
				[arch[k], arch[k + 1], o0, o1, Color("4d5a3a").srgb_to_linear() * TUNNEL_LIGHT, 0.10, 0.035, StreetArt.Wall.PLASTER]]
			var rim := [ring[k], ring[k + 1], (ring[k + 1] as Vector2) + (ring[k + 1] as Vector2 - Vector2(0, 2.4)).normalized() * 0.22, (ring[k] as Vector2) + (ring[k] as Vector2 - Vector2(0, 2.4)).normalized() * 0.22]
			var tube := rim.map(func(p: Vector2) -> Vector3: return at.call(i, p) + out)
			if not ahead:
				tube.reverse()
			for band: Array in bands:
				var near := StreetBatch.pack(band[4] * band[5])
				var far := StreetBatch.pack(band[4] * band[6])
				var spots: Array = [band[2], band[0], band[1], band[3]]
				var inks := [far, near, near, far]
				if not ahead:
					spots.reverse()
					inks.reverse()
				var part := _kit._part("wall", i * c.spacing)
				part.wash(at.call(i, spots[0]), at.call(i, spots[1]), at.call(i, spots[2]), at.call(i, spots[3]), StreetBatch.WHOLE, inks[0], inks[1], inks[2], inks[3], Vector4(band[7], 0.6, 0, 0))
				for n in 4:  # 줄눈이 이어지게 벽 위의 미터로 고쳐 적는다
					part.uvs[part.uvs.size() - 4 + n] = spots[n]
			_kit._part("bulb", i * c.spacing).quad(tube[0], tube[1], tube[2], tube[3], StreetBatch.WHOLE, Color(1.0, 0.80, 0.52) * 2.4)
	for k in 2:  # 등불이 차와 길바닥을 고루 비춘다
		for i in range(int(span[0] / StreetKit.CELL), int(span[1] / StreetKit.CELL) + 1):
			_kit._wide[k][i] += Vector3(TUNNEL_LIGHT.r, TUNNEL_LIGHT.g, TUNNEL_LIGHT.b) * 4.6
	_text(c.place(span[0] - 0.5, 0.0).translated_local(Vector3(0, 8.0, 0)), title, 0.011, Color("fff0d0")).add_to_group("lit")
