class_name StreetKit
extends CourseScenery
## 밤거리를 만드는 연장: 가게와 간판이 달린 건물, 거리의 빛, 가로등과 신호등, 구경꾼, 빛나는 문.
## 네온 밤거리(NeonScenery)는 이것을 물려받고, 한강 도심길의 밤(CityNight)은 하나 만들어 시내에 쓴다.
## 차례: 건물 자리(_fill) → 가게와 간판 고르기(_furnish) → 거리의 빛 셈하기(_gather_light) → 면 만들기(_house) → _commit_street.

const BASE := 4.25  # 1층의 높이
const BLOCK := 100.0  # 한 묶음으로 그리는 길이
const CELL := 2.0  # 거리의 빛을 담는 칸

const POWER := {"board": 2.1, "box": 1.5, "glow": 4.6, "neon": 6.5}
const SKINS := {
	"brick": [StreetArt.Wall.BRICK, ["7a3b2a", "8c4a34", "6a3428", "9a6a4c"]],
	"tile": [StreetArt.Wall.TILE, ["b9b2a2", "a7aaa6", "c4b69c", "8f9896"]],
	"panel": [StreetArt.Wall.PANEL, ["6f757a", "8a8680", "4e5458", "9b9184"]],
	"glass": [StreetArt.Wall.PANEL, ["3c4247", "2f3a40", "4a4a4c"]],
	"plaster": [StreetArt.Wall.PLASTER, ["c0b8a6", "a89c88", "b4a9a0", "8d9a94"]],
}
const ROOM_LIGHT: Array[Color] = [Color("ffd2a0"), Color("ffe6c8"), Color("eaf4ff"), Color("fff2dc"), Color("dfeeff")]
const PARTY_LIGHT: Array[Color] = [Color("ff8ac4"), Color("8fa4ff"), Color("c896ff"), Color("ffbe86"), Color("86dcd6")]
const TUBES: Array[Color] = [Color("ff3f8e"), Color("3fd8ff"), Color("ffb23f"), Color("7f6bff")]
const LAMP_LIGHT := Color(1.0, 0.70, 0.38)
const AMBIENT := Color(0.012, 0.009, 0.015)
const LEAF := Color(0.62, 0.27, 0.022)

## 길마다 다른 치수. 거리는 모두 길 가운데에서 잰다.
var front := 14.2  # 건물 앞면
var kerb := 0.15  # 보도의 높이
var yard := 28.0  # 빈터의 깊이. 빈터 옆 건물은 옆면이 이만큼 드러난다
var sight := 560.0  # 이보다 먼 것은 그리지 않는다
var horizon := 700.0  # 젖은 길에 비칠 가장 먼 거리
var sunk := 0.0  # 벽을 땅 밑으로 내리는 깊이. 비탈에서 밑이 뜨지 않게 한다
var boxed := false  # 뒷벽과 지붕도 만드는지. 굽은 길에서는 빈터 너머로 건물 뒤가 보인다
var gloom := 1.6  # 거리의 빛이 닿지 않는 옆벽과 뒷벽의 밝기
var lanes := {}  # 노면 표시의 자리(StreetArt.ground)
var lamp_from := 9.0  # 첫 가로등의 거리와 간격
var lamp_gap := 23.0
var lamp_x := 7.4  # 등의 자리와 높이, 기둥의 자리
var lamp_y := 8.3
var lamp_post := 9.5
var signal_post := 9.3
var walk := Vector2(9.6, 12.8)  # 구경꾼이 서는 자리
var crosswalks: Array[float] = []
var signs: Array[float] = []  # 오른쪽 길가에 선 길 안내판
var bus_stops: Array = []  # [거리, 왼쪽이면 1]
var glows: Array = []  # 가게 말고 빛을 내는 것 [왼쪽이면 1, 시작, 끝, 빛깔(Vector3)]
var quiet := false  # 가게가 없는 길도 지나는지. 그런 곳에서는 차체에 가게가 비치지 않는다


## 건물 한 채나 골목, 빈터.
class Lot:
	var kind := "house"  # house, alley, screen, plaza
	var side := 1
	var from := 0.0  # 길을 따라간 거리
	var to := 0.0
	var at := Transform3D.IDENTITY  # x는 읽는 방향, z는 길 쪽
	var width := 0.0
	var floors := 0
	var floor := 3.4
	var height := 0.0
	var limit := 0  # 가장 높은 층수. 0이면 정하지 않는다
	var deep := 10.0  # 옆면의 깊이
	var skin := ""
	var tone := Color.WHITE
	var luck := 0.0
	var bays: Array[Dictionary] = []
	var tenants: Array[int] = []  # 위층에 세 든 가게. 없으면 -1
	var boards: Array[Dictionary] = []
	var blades: Array[Dictionary] = []
	var site := -1
	var open: Array[float] = [0.0, 0.0]  # 왼쪽과 오른쪽 옆면이 드러나기 시작하는 높이. 빈터 옆이면 -1

	func distance(x: float) -> float:
		return lerpf(from, to, x / width) if side > 0 else lerpf(to, from, x / width)


var _lots: Array[Lot] = []
var _parts := {}  # [재질, 구간] -> StreetBatch
var _shops: Array = []
var _recent := {}
var _low: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]  # 왼쪽과 오른쪽 가게의 빛
var _high: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]  # 위층 간판의 빛
var _wide: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]  # 길까지 번진 빛
var _busy := PackedVector3Array()  # x가 둘레에 늘어선 가게의 몫. 양쪽에 다 있으면 1
var _street_lamps: Array[Vector3] = []  # [거리, 왼쪽으로 잰 자리, 높이]
var _leaves := {}  # 구간 -> [[자리, 빛깔], ...]


## 다른 풍경(scenery) 옆에서 함께 쓸 연장을 하나 만든다.
static func beside(scenery: CourseScenery, seed_value: int) -> StreetKit:
	var kit := StreetKit.new()
	kit._parent = scenery._parent
	kit._course = scenery._course
	kit._rng.seed = seed_value
	kit._shops = StreetArt.book()["shops"]
	return kit


## 모은 면을 재질과 구간마다 한 덩어리로 세우고 나무를 심는다.
func _commit_street(mirror: StreetMirror) -> void:
	for key: Array in _parts:
		_commit_part(key[0], _parts[key], mirror)
	for key: int in _leaves:
		var node := _stand(_many(StreetArt.tree_mesh(key % 3), _leaves[key]))
		node.layers = 1 | StreetMirror.SEEN
		node.visibility_range_end = sight


func _commit_part(kind: String, batch: StreetBatch, mirror: StreetMirror) -> void:
	var both := 1 | StreetMirror.SEEN
	match kind:
		"wall": batch.commit(_parent, StreetArt.wall(), both, sight).add_to_group("street_front")
		"window": batch.commit(_parent, StreetArt.window(), both, sight)
		"room": batch.commit(_parent, StreetArt.room(), both, sight)
		"sign": batch.commit(_parent, StreetArt.sign_board(), both, sight)
		"screen": batch.commit(_parent, StreetArt.screen(), both, sight)
		"bulb": batch.commit(_parent, StreetArt.bulb(), both, sight)
		"halo": batch.commit(_parent, StreetArt.halo(), both, 240.0)
		"tower": batch.commit(_parent, StreetArt.wall(), both)
		"fence": batch.commit(_parent, StreetArt.fence(), 1, 150.0)
		"ground": batch.commit(_parent, StreetArt.ground(mirror, lanes), 1, sight).add_to_group("street_floor")


func _part(kind: String, distance: float) -> StreetBatch:
	var key := [kind, 0 if kind == "tower" else int(distance / BLOCK)]
	if not _parts.has(key):
		_parts[key] = StreetBatch.new()
	return _parts[key]


## 사람은 카메라를 따라다니는 가로등 빛을 받는다.
func _stand(many: MultiMesh) -> MultiMeshInstance3D:
	var node := super(many)
	node.layers |= StreetMirror.LAMPLIT
	return node


## 길이 비탈져도 똑바로 선 자리.
func _upright(distance: float, offset: float) -> Transform3D:
	var at := _course.place(distance, offset)
	var x := at.basis.x
	return Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), at.origin)


## 노랗게 물든 나무 한 그루.
func _yellow_tree(distance: float, foot: Vector3, height: float, light: Color) -> void:
	var key := int(distance / BLOCK)
	if not _leaves.has(key):
		_leaves[key] = []
	_leaves[key].append([Transform3D(Basis(Vector3.UP, _rng.randf_range(0, TAU)).scaled(Vector3.ONE * height), foot), light])


## 밤에 덧붙이는 반사판과 불빛은 이 길에서 쓰지 않는다. 빛은 모두 그려 두었다.
func _light_up() -> void:
	pass


# ---- 건물 자리 ----

## 한쪽 앞면을 따라 걸은 거리. 길의 점마다 하나씩 적는다.
func _walk_along(side: int) -> PackedFloat32Array:
	var c := _course
	var run := PackedFloat32Array([0.0])
	for i in c.span_count():
		run.append(run[i] + c.edge(i, side * front).distance_to(c.edge(i + 1, side * front)))
	return run


## 길의 거리 s를 앞면을 따라 걸은 거리로 바꾼다.
func _walked(run: PackedFloat32Array, s: float) -> float:
	var i := _course.index_at(s)
	return lerpf(run[i], run[mini(i + 1, run.size() - 1)], fposmod(s / _course.spacing, 1.0))


func _fill(side: int, run: PackedFloat32Array, from: float, to: float) -> void:
	var widths: Array = []
	var total := 0.0
	while total < to - from - 4.0:
		var k := _course.curvature[clampi(run.bsearch(from + total), 0, _course.size() - 1)] * side
		var wide := _rng.randf_range(7.5, 9.0) if k > 0.02 else _rng.randf_range(9.5, 16.5)
		widths.append([wide, "house"])
		total += wide
		if _rng.randf() < 0.17 and absf(k) < 0.02 and total < to - from - 14.0:
			widths.append([_rng.randf_range(3.2, 4.4), "alley"])
			total += widths[-1][0]
	var scale := (to - from) / maxf(total, 0.001)
	var at := from
	for w: Array in widths:
		_add_lot(side, run, at, at + w[0] * scale, w[1])
		at += w[0] * scale


func _add_lot(side: int, run: PackedFloat32Array, from: float, to: float, kind: String) -> Lot:
	var lot := Lot.new()
	lot.kind = kind
	lot.side = side
	lot.from = _distance_at(run, from)
	lot.to = _distance_at(run, to)
	var a := _course.place(lot.from, side * front).origin
	var b := _course.place(lot.to, side * front).origin
	a.y = (a.y + b.y) / 2.0  # 비탈에서는 가운데 높이에 반듯하게 세운다
	b.y = a.y
	var x := (b - a).normalized() * side
	lot.at = Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), a if side > 0 else b)
	lot.width = a.distance_to(b)
	lot.luck = _rng.randf()
	_lots.append(lot)
	return lot


func _distance_at(run: PackedFloat32Array, value: float) -> float:
	var i := clampi(run.bsearch(value), 1, run.size() - 1)
	return (i - 1 + clampf((value - run[i - 1]) / maxf(run[i] - run[i - 1], 0.001), 0.0, 1.0)) * _course.spacing


## 급한 코너마다 [시작 거리, 반지름(왼쪽이면 +)].
func _tight_bends() -> Array[Vector2]:
	var list: Array[Vector2] = []
	for i in range(1, _course.size()):
		var k := _course.curvature[i]
		if absf(k) > 0.03 and not is_equal_approx(k, _course.curvature[i - 1]):
			list.append(Vector2(i * _course.spacing, 1.0 / k))
	return list


## 건물마다 양옆의 어디부터 드러나는지 적는다.
func _open_sides() -> void:
	for side: int in [1, -1]:
		var row := _lots.filter(func(l: Lot) -> bool: return l.side == side)
		for n in row.size():
			row[n].open[0 if side > 0 else 1] = _bare_from(row, n, n - 1)
			row[n].open[1 if side > 0 else 0] = _bare_from(row, n, n + 1)


## 이웃 건물이 가리는 높이. 이웃이 붙어 있지 않으면 빈터 옆으로 친다.
func _bare_from(row: Array, me: int, n: int) -> float:
	if n < 0 or n >= row.size():
		return 0.0
	if minf(absf(row[n].from - row[me].to), absf(row[me].from - row[n].to)) > 1.0:
		return -1.0
	return {"plaza": -1.0, "alley": 5.0}.get(row[n].kind, row[n].height)


# ---- 가게와 간판 고르기 ----

func _furnish(lot: Lot) -> void:
	var r := _rng
	_dress(lot)
	if lot.kind == "screen":
		lot.skin = "panel"
		lot.tone = Color("4e5458").srgb_to_linear()
		lot.floors = 5
	if lot.limit > 0:
		lot.floors = mini(lot.floors, lot.limit)
	lot.height = BASE + (lot.floors - 1) * lot.floor
	# 1층: 가게 두세 칸과 위층으로 오르는 문
	var count := 3 if lot.width > 14.0 else (2 if lot.width > 8.5 else 1)
	var door := 1.7
	var wide := (lot.width - door - 0.5) / count
	var slot := r.randi() % (count + 1)
	var at := 0.25
	for k in count + 1:
		if k == slot:
			lot.bays.append({"shop": -1, "from": at, "to": at + door})
			at += door
		if k < count:
			lot.bays.append({"shop": _draw_shop(false), "from": at, "to": at + wide, "open": r.randf() < 0.9, "awning": r.randf() < 0.24, "luck": r.randf(), "power": r.randf_range(0.9, 1.4)})
			at += wide
	for bay in lot.bays:
		if bay["shop"] >= 0:
			lot.boards.append({"shop": bay["shop"], "from": bay["from"] + 0.08, "to": bay["to"] - 0.08, "y": 3.19, "h": 0.94, "power": r.randf_range(0.85, 1.15) if bay["open"] else 0.0})
	for f in range(1, lot.floors):
		lot.tenants.append(_draw_shop(true) if r.randf() < (0.86 if f < 4 else 0.45) else -1)
	if lot.kind == "screen":
		return
	for f in lot.tenants.size():
		var y := BASE + f * lot.floor + 0.02
		if lot.tenants[f] < 0 or y > 13.5 or r.randf() > 0.78:
			continue
		var long := minf(lot.width - 0.8, r.randf_range(4.6, 7.4))
		var left := 0.4 + r.randf() * (lot.width - 0.8 - long)
		lot.boards.append({"shop": lot.tenants[f], "from": left, "to": left + long, "y": y, "h": 0.98, "power": _dim(y) * r.randf_range(0.75, 1.1) if r.randf() < 0.88 else 0.0})
	# 길 쪽으로 튀어나온 세로 간판
	var names: Array[int] = []
	names.append_array(lot.tenants.filter(func(t: int) -> bool: return t >= 0))
	for bay in lot.bays:
		if bay["shop"] >= 0 and bay["open"]:
			names.append(bay["shop"])
	var columns := [0.35]
	if lot.width > 11.0 and r.randf() < 0.6:
		columns.append(lot.width - 0.35)
	for x: float in columns:
		var y := r.randf_range(4.7, 5.2)
		for k in 4:
			var h := r.randf_range(2.5, 3.5)
			if names.is_empty() or y + h > minf(lot.height - 0.4, 14.2) or r.randf() < 0.1 + 0.12 * k:
				break
			var shop: int = names.pop_at(r.randi() % names.size())
			lot.blades.append({"shop": shop, "x": x, "y": y, "h": h, "z": 0.22, "power": _dim(y + h / 2.0) * r.randf_range(0.85, 1.1) if r.randf() < 0.92 else 0.0, "steady": r.randf() if r.randf() < 0.10 else 1.0})
			y += h + 0.16
	for bay in lot.bays:  # 가게 앞에 세워 둔 입간판
		if bay["shop"] >= 0 and bay["open"] and r.randf() < 0.42:
			lot.blades.append({"shop": bay["shop"], "x": bay["from"] + 0.4, "y": kerb + 0.12, "h": r.randf_range(1.45, 1.75), "z": r.randf_range(1.0, 1.7), "power": r.randf_range(0.7, 0.95), "steady": 1.0})


## 외벽의 재질과 빛깔, 층수.
func _dress(lot: Lot) -> void:
	var r := _rng
	lot.skin = SKINS.keys()[r.randi() % SKINS.size()]
	lot.tone = Color(str(SKINS[lot.skin][1][r.randi() % SKINS[lot.skin][1].size()])).srgb_to_linear() * 0.75
	lot.floors = [3, 4, 4, 5, 5, 6, 7][r.randi() % 7]
	lot.floor = r.randf_range(3.3, 3.6)


## 그 자리에 쓸 간판 그림의 이름. 도시마다 글자가 다른 길에서 바꾼다.
func _sign_id(id: String, _distance: float) -> String:
	return id


## 그 자리의 가로등 빛깔.
func _lamp_light(_distance: float) -> Color:
	return LAMP_LIGHT


## 그 자리의 전광판이 보여 줄 첫 광고.
func _first_ad(_distance: float) -> int:
	return 0


## 최근에 고른 것은 빼고 고른다.
func _draw_shop(upstairs: bool) -> int:
	var recent: Array = _recent.get_or_add(upstairs, [])
	var pick := _rng.randi() % _shops.size()
	while _shops[pick]["upstairs"] != upstairs or pick in recent:
		pick = _rng.randi() % _shops.size()
	recent.append(pick)
	if recent.size() > (13 if upstairs else 20):
		recent.pop_front()
	return pick


## 높은 간판일수록 어둡게 해서 하늘 쪽을 비운다.
func _dim(y: float) -> float:
	return clampf(1.42 - y * 0.085, 0.2, 1.0)


# ---- 거리의 빛 ----

## 가게와 간판이 내는 빛을 길 방향으로 모아 번지게 한다. 벽, 길바닥, 나무가 이 값을 쓴다.
func _gather_light() -> void:
	var cells := ceili(_course.length / CELL) + 1
	for k in 2:
		_low[k].resize(cells)
		_high[k].resize(cells)
	for lot in _lots:
		var k := int(lot.side < 0)
		for bay in lot.bays:
			if bay["shop"] >= 0 and bay["open"]:
				_shed(_low[k], lot, bay["from"], bay["to"], StreetArt.mean("rooms", _shops[bay["shop"]]["room"]) * bay["power"] * 1.1)
		for board in lot.boards:
			var c := StreetArt.mean("signs", "fascia%d" % board["shop"]) * _power(board)
			_shed(_low[k] if board["y"] < BASE else _high[k], lot, board["from"], board["to"], c * 0.5)
		for blade in lot.blades:
			_shed(_high[k], lot, blade["x"] - 1.0, blade["x"] + 1.0, StreetArt.mean("signs", "blade%d" % blade["shop"]) * _power(blade) * blade["h"] * 0.28)
		if lot.kind == "screen":
			_shed(_high[k], lot, 0.0, lot.width, Color(1.3, 0.9, 1.5))
			_shed(_low[k], lot, 0.0, lot.width, Color(0.6, 0.4, 0.7))
		elif lot.kind == "plaza":
			_shed(_low[k], lot, 0.0, lot.width, Color(0.55, 0.42, 0.30))
	for glow: Array in glows:
		for i in range(int(glow[1] / CELL), int(glow[2] / CELL) + 1):
			_low[int(glow[0] < 0)][i] += glow[3]
	if quiet:
		_busy.resize(cells)
		for lot in _lots:
			_shed(_busy, lot, 0.0, lot.width, Color(0.5, 0, 0))
		_blur(_busy, 6, 2)
	for k in 2:
		_wide[k] = _low[k].duplicate()
		for i in cells:
			_wide[k][i] += _high[k][i] * 0.6
		_blur(_low[k], 1, 2)
		_blur(_high[k], 1, 2)
		_blur(_wide[k], 3, 3)


func _power(sign: Dictionary) -> float:
	return POWER[_shops[sign["shop"]]["style"]] * sign["power"]


func _shed(store: PackedVector3Array, lot: Lot, x0: float, x1: float, c: Color) -> void:
	var s0 := lot.distance(clampf(x0, 0.0, lot.width))
	var s1 := lot.distance(clampf(x1, 0.0, lot.width))
	for i in range(int(minf(s0, s1) / CELL), int(maxf(s0, s1) / CELL) + 1):
		if i < store.size():
			store[i] += Vector3(c.r, c.g, c.b)


func _blur(store: PackedVector3Array, reach: int, times: int) -> void:
	for n in times:
		var from := store.duplicate()
		for i in store.size():
			var sum := Vector3.ZERO
			for d in range(-reach, reach + 1):
				sum += from[clampi(i + d, 0, store.size() - 1)]
			store[i] = sum / (reach * 2.0 + 1.0)


## 벽의 한 점이 받는 빛. 제 가게와 간판, 길 건너편, 가로등 차례로 더한다.
func _on_wall(side: int, s: float, y: float) -> Color:
	var i := clampi(int(s / CELL), 0, _low[0].size() - 1)
	var k := int(side < 0)
	var v := _low[k][i] * 0.24 * exp(-absf(y - 3.0) * 0.55) + _high[k][i] * 0.10 * exp(-absf(y - 7.0) * 0.34) + _wide[1 - k][i] * 0.040 * exp(-y * 0.16)
	var lamp := 0.0
	for l in _lamps_near(s):
		if l.z <= 0.0:
			continue
		var d := Vector3(l.x - s, front - side * l.y, l.z - y)
		lamp += 4.0 * maxf(d.y, 0.0) / pow(d.length_squared() + 1.0, 1.5) * (1.0 if y < l.z else 0.12)
	var hue := _lamp_light(s)
	return AMBIENT + Color(v.x + lamp * hue.r, v.y + lamp * hue.g, v.z + lamp * hue.b)


## 바닥의 한 점이 받는 빛. offset은 가운데에서 왼쪽으로 잰 거리다.
func _on_floor(s: float, offset: float) -> Color:
	var i := clampi(int(s / CELL), 0, _low[0].size() - 1)
	var v := Vector3.ZERO
	for k in 2:
		var d := maxf(front - offset * (1.0 - 2.0 * k), 0.3)
		v += _low[k][i] * 0.55 / (1.0 + d * d * 0.35) + _wide[k][i] * 0.17 / (1.0 + d * 0.22)
	var lamp := 0.0
	for l in _lamps_near(s):
		if l.z <= 0.0:
			continue
		var d := Vector2(l.x - s, l.y - offset)
		lamp += 18.0 * l.z / pow(d.length_squared() + l.z * l.z, 1.5)
	var hue := _lamp_light(s)
	return AMBIENT + Color(v.x + lamp * hue.r, v.y + lamp * hue.g, v.z + lamp * hue.b)


## 큰 가로등은 양쪽에 번갈아 선다. bare의 구간 [시작, 끝]에는 세우지 않고 높이를 0으로 적어 둔다.
func _place_lamps(bare: Array = []) -> void:
	var side := 1.0
	var s := lamp_from
	while s < _course.length - 4.0:
		var none := bare.any(func(span: Array) -> bool: return s > span[0] and s < span[1])
		_street_lamps.append(Vector3(s, side * lamp_x, 0.0 if none else lamp_y))
		side = -side
		s += lamp_gap


## 차를 비출 빛 [자리, 빛깔, 세기]: 가까운 가로등 다섯과 양옆 가게.
func lights_near(at: Vector3) -> Array:
	var s := _course.nearest(at) * _course.spacing
	var list: Array = []
	var first := clampi(roundi((s - lamp_from) / lamp_gap) - 2, 0, _street_lamps.size() - 5)
	for l in _street_lamps.slice(first, first + 5):
		list.append([_course.place(l.x, l.y).origin + Vector3.UP * l.z, _lamp_light(l.x).lerp(Color.WHITE, 0.3), 5.0 * smoothstep(58.0, 34.0, absf(l.x - s)) * float(l.z > 0.0)])
	for k in 2:
		var v := _wide[k][clampi(int(s / CELL), 0, _wide[k].size() - 1)]
		var bright := maxf(v.x, maxf(v.y, v.z))
		list.append([_course.place(s, 9.5 - 19.0 * k).origin + Vector3.UP * 2.6, Color(v.x, v.y, v.z) / maxf(bright, 0.01), minf(bright * 3.0, 7.0)])
	return list


## 그 둘레에 가게가 얼마나 늘어서 있는지. 0에서 1까지.
func busy_at(at: Vector3) -> float:
	return clampf(_busy[clampi(int(_course.nearest(at) * _course.spacing / CELL), 0, _busy.size() - 1)].x * 1.15, 0.0, 1.0) if quiet else 1.0


## 카메라 앞 길바닥에 가장 잘 맞는 평면. 오르막에서도 비친 것이 길에 닿은 자리와 맞게 한다.
func floor_at(at: Transform3D) -> Plane:
	var c := _course
	var i := c.nearest(at.origin)
	var s := c.locate(at.origin, i).x
	var ahead: Array[float] = [2.0, 8.0, 14.0, 20.0, 26.0]
	var tall := ahead.map(func(d: float) -> float: return c.place(clampf(s + d, 0.0, c.length - c.spacing * 2.0), 0.0).origin.y)
	var mean: float = tall.reduce(func(sum: float, y: float) -> float: return sum + y, 0.0) / 5.0
	var rise := 0.0
	for n in 5:  # 간격이 고른 다섯 점의 최소제곱 기울기
		rise += (ahead[n] - 14.0) * (tall[n] - mean) / 360.0
	var way := Course.direction(c.headings[c.index_at(minf(s + 14.0, c.length - c.spacing * 2.0))])
	var foot := c.place(clampf(s + 14.0, 0.0, c.length - c.spacing * 2.0), 0.0).origin
	return Plane((Vector3.UP - way * rise).normalized(), Vector3(foot.x, mean, foot.z))


func _lamps_near(s: float) -> Array[Vector3]:
	var n := roundi((s - lamp_from) / lamp_gap)
	return _street_lamps.slice(maxi(n - 1, 0), n + 2)


# ---- 건물 ----

func _shade(lot: Lot, x: float, y: float) -> Color:
	return StreetBatch.pack(lot.tone * _on_wall(lot.side, lot.distance(x), y))


func _house(lot: Lot) -> void:
	var walls := _part("wall", lot.from)
	var w := lot.width
	var skin := Vector4(SKINS[lot.skin][0], lot.luck, 0, 0)
	var at := lot.at
	var y0 := 0.0 - sunk
	var left := _shade(lot, 0.0, 0.0)
	var right := _shade(lot, w, 0.0)
	for f in lot.floors:
		var y1 := BASE + f * lot.floor
		var left_up := _shade(lot, 0.0, y1)
		var right_up := _shade(lot, w, y1)
		walls.wash(at * Vector3(0, y0, 0), at * Vector3(w, y0, 0), at * Vector3(w, y1, 0), at * Vector3(0, y1, 0), Vector4(0, y1, w, y0), left, right, right_up, left_up, skin)
		y0 = y1
		left = left_up
		right = right_up
	var h := lot.height
	_side_wall(lot, 0)
	_side_wall(lot, 1)
	walls.block(at, Vector3(0, h, -0.3), Vector3(w, h + 0.55, 0.16), lot.tone * _on_wall(lot.side, lot.distance(w / 2.0), h) * 0.8, Vector4(StreetArt.Wall.PLASTER, lot.luck, 0, 0))
	if lot.kind == "screen":
		_big_screen(lot)
	else:
		_windows(lot)
	for bay in lot.bays:
		_bay(lot, bay)
	for board in lot.boards:
		_board(lot, board)
	for blade in lot.blades:
		_blade(lot, blade)
	_roof(lot)
	if boxed:
		var back := Transform3D(Basis(-at.basis.x, Vector3.UP, -at.basis.z), at * Vector3(w, 0, -lot.deep))
		walls.pane(back, Vector4(0, -sunk, w, h), 0.0, Vector4(0, h, w, 0), lot.tone * AMBIENT * gloom, Vector4(StreetArt.Wall.FAR, lot.luck, 0, 0))
		walls.quad(at * Vector3(0, h, 0), at * Vector3(w, h, 0), at * Vector3(w, h, -lot.deep), at * Vector3(0, h, -lot.deep), Vector4(0, lot.deep, w, 0), lot.tone * AMBIENT, Vector4(StreetArt.Wall.PLASTER, lot.luck, 0, 0))


## 건물 옆면. 이웃보다 높아서 드러난 벽에 작은 창과 커다란 세로 간판을 단다. 빈터 옆에서는 아래쪽에 빈터의 불빛이 비친다.
func _side_wall(lot: Lot, end: int) -> void:
	var low := maxf(lot.open[end], 0.0)
	if low == 0.0:
		low = 0.0 - sunk
	var high := lot.height
	if high < low + 0.1:
		return
	var by_plaza := lot.open[end] < 0.0
	var deep := maxf(yard, lot.deep) if by_plaza else lot.deep
	var z := lot.at.basis.z
	var x := lot.at.basis.x
	# 밖에서 볼 때 왼쪽 아래가 원점인 벽
	var at := Transform3D(Basis(z, Vector3.UP, -x), lot.at * Vector3(0, 0, -deep)) if end == 0 else Transform3D(Basis(-z, Vector3.UP, x), lot.at * Vector3(lot.width, 0, 0))
	var walls := _part("wall", lot.from)
	var skin := Vector4(SKINS[lot.skin][0], lot.luck + 0.4, 0, 0)
	var dusk := StreetBatch.pack(lot.tone * (AMBIENT * gloom))
	var lit := StreetBatch.pack(lot.tone * Color(0.30, 0.19, 0.11)) if by_plaza else dusk
	var middle := minf(low + 9.0, high)
	walls.wash(at * Vector3(0, low, 0), at * Vector3(deep, low, 0), at * Vector3(deep, middle, 0), at * Vector3(0, middle, 0), Vector4(0, middle, deep, low), lit, lit, dusk, dusk, skin)
	if high > middle:
		walls.wash(at * Vector3(0, middle, 0), at * Vector3(deep, middle, 0), at * Vector3(deep, high, 0), at * Vector3(0, high, 0), Vector4(0, high, deep, middle), dusk, dusk, dusk, dusk, skin)
	var tall := clampf(high - low - 2.2, 0.0, 9.0)
	var wide := tall * 0.275
	var named: Array = lot.tenants.filter(func(t: int) -> bool: return t >= 0)
	if tall > 4.5 and not named.is_empty() and _rng.randf() < 0.7:
		var id := "blade%d" % named[_rng.randi() % named.size()]
		var r := StreetArt.spot("signs", id)
		var from := deep - wide - 0.8 if end == 0 else 0.8
		var y := maxf(low + 1.0, 3.4 if by_plaza else 0.0)
		var p: float = POWER[_shops[int(id)]["style"]] * 0.7
		_part("sign", lot.from).pane(at, Vector4(from, y, from + wide, y + tall), 0.22, r, Color(p, p, p), r)
		walls.block(at, Vector3(from, y, 0), Vector3(from + wide, y + tall, 0.21), Color(0.015, 0.015, 0.017))
		_halo(at.translated_local(Vector3(from + wide / 2.0, y + tall / 2.0, 0.08)), Vector2(wide, tall) / 2.0, 1.8, StreetArt.mean("signs", id) * p * 0.35, lot.from)
	else:
		wide = 0.0
	var count := int((deep - wide - 1.0) / 3.0)
	for f in range(1, lot.floors):
		var y := BASE + (f - 1) * lot.floor + 1.1
		if y < low + 0.3:
			continue
		for n in count:
			var middle_x := (0.9 if end == 0 else wide + 1.6) + 3.0 * n + 0.6
			var on := _rng.randf() < 0.3
			var light: Color = ROOM_LIGHT[_rng.randi() % 5].srgb_to_linear() * _rng.randf_range(0.25, 0.6) if on else Color(0.008, 0.008, 0.011)
			_part("window", lot.from).pane(at, Vector4(middle_x - 0.55, y, middle_x + 0.55, y + 1.25), 0.05, Vector4(0, 1.25, 1.1, 0), light, Vector4(1.1, 1.25, _rng.randf(), 0))


func _bay(lot: Lot, bay: Dictionary) -> void:
	var a: float = bay["from"] + 0.12
	var b: float = bay["to"] - 0.12
	var middle := lot.distance((a + b) / 2.0)
	if bay["shop"] < 0:  # 위층으로 오르는 문
		_part("window", lot.from).pane(lot.at, Vector4(a, 0.17, b, 2.75), 0.05, Vector4(0, 2.58, b - a, 0), Color(1.0, 0.66, 0.36) * 0.9, Vector4(b - a, 2.58, lot.luck, 0))
		if _rng.randf() < 0.3:  # 문 옆의 자판기
			var x := b + 0.75 if b + 1.5 < lot.width else a - 0.75
			_part("wall", lot.from).block(lot.at, Vector3(x - 0.6, 0, 0.1), Vector3(x + 0.6, 1.98, 0.72), Color(0.30, 0.31, 0.33) * _on_wall(lot.side, middle, 1.0))
			_part("sign", lot.from).pane(lot.at, Vector4(x - 0.56, kerb + 0.05, x + 0.56, 1.92), 0.74, StreetArt.spot("signs", "cans"), Color(1.3, 1.3, 1.3), StreetArt.spot("signs", "cans"))
			_halo(lot.at.translated_local(Vector3(x, 1.1, 0.76)), Vector2(0.5, 0.8), 0.9, Color(0.10, 0.10, 0.10), lot.from)
		return
	var shop: Dictionary = _shops[bay["shop"]]
	var tall := 2.93
	if not bay["open"]:
		var ribs := Color("7d8184").srgb_to_linear() * _on_wall(lot.side, middle, 1.5)
		_part("wall", lot.from).pane(lot.at, Vector4(a, 0.17, b, 3.1), 0.05, Vector4(0, tall, b - a, 0), ribs, Vector4(StreetArt.Wall.RIB, bay["luck"], 0, 0))
		for n in _rng.randi_range(1, 4):  # 셔터에 붙은 벽보
			var bill := StreetArt.spot("signs", _sign_id("poster%d" % (_rng.randi() % 8), lot.from))
			var x := a + 0.3 + n * 0.62
			var y := 1.15 + 0.12 * _rng.randf()
			if x + 0.5 < b:
				_part("sign", lot.from).pane(lot.at, Vector4(x, y, x + 0.48, y + 0.64), 0.07, bill, _on_wall(lot.side, middle, 1.5) * 0.8, bill)
		return
	var kind := StreetArt.room_kinds().keys().find(shop["room"])
	var glow := Color.WHITE * float(bay["power"])
	_part("room", lot.from).pane(lot.at, Vector4(a, 0.17, b, 3.1), 0.05, Vector4(0, tall, b - a, 0), glow, Vector4(b - a, tall, bay["luck"], kind))
	if bay["awning"]:
		var cloth := Color(str(shop["colors"][0])).srgb_to_linear().lerp(Color(0.4, 0.3, 0.25), 0.25) * (_on_wall(lot.side, middle, 3.0) * 1.3)
		var walls := _part("wall", lot.from)
		var stripe := Vector4(StreetArt.Wall.STRIPE, 0, 0, 0)
		var at := lot.at
		walls.quad(at * Vector3(a, 2.62, 1.15), at * Vector3(b, 2.62, 1.15), at * Vector3(b, 3.14, 0.08), at * Vector3(a, 3.14, 0.08), Vector4(0, 1, b - a, 0), cloth, stripe)
		walls.quad(at * Vector3(b, 2.62, 1.15), at * Vector3(a, 2.62, 1.15), at * Vector3(a, 3.14, 0.08), at * Vector3(b, 3.14, 0.08), Vector4(0, 1, b - a, 0), cloth * 1.4, stripe)
		walls.quad(at * Vector3(a, 2.38, 1.17), at * Vector3(b, 2.38, 1.17), at * Vector3(b, 2.62, 1.15), at * Vector3(a, 2.62, 1.15), Vector4(0, 1, b - a, 0), cloth * 0.9, stripe)


## 가로 간판: 벽에서 0.3m 나온 판. 옆과 아래 두께에는 그림 가장자리 색을 쓴다.
func _board(lot: Lot, board: Dictionary) -> void:
	var id := "fascia%d" % board["shop"]
	var r := StreetArt.spot("signs", id)
	var a: float = board["from"]
	var b: float = board["to"]
	var y: float = board["y"]
	var h: float = board["h"]
	var room := _on_wall(lot.side, lot.distance((a + b) / 2.0), y) * 0.55
	var light := Color(_power(board), _power(board), _power(board)) + room
	var signs := _part("sign", lot.from)
	# 그림의 비율을 지키고, 남는 자리는 셰이더가 가장자리 색으로 채운다.
	var fit := Vector2((b - a) / h / (1000.0 / 176.0), 1.0)
	if fit.x < 1.0:
		fit = Vector2(1.0, 1.0 / fit.x)
	var half := Vector2(r.z - r.x, r.w - r.y) * fit / 2.0
	var middle := Vector2(r.x + r.z, r.y + r.w) / 2.0
	signs.pane(lot.at, Vector4(a, y, b, y + h), 0.30, Vector4(middle.x - half.x, middle.y - half.y, middle.x + half.x, middle.y + half.y), light, r)
	var at := lot.at
	var rim := Vector4(r.x, middle.y, r.x, middle.y)
	signs.quad(at * Vector3(a, y, 0), at * Vector3(a, y, 0.30), at * Vector3(a, y + h, 0.30), at * Vector3(a, y + h, 0), rim, Color(light * 0.6, light.a), r)
	signs.quad(at * Vector3(b, y, 0.30), at * Vector3(b, y, 0), at * Vector3(b, y + h, 0), at * Vector3(b, y + h, 0.30), rim, Color(light * 0.6, light.a), r)
	signs.quad(at * Vector3(a, y, 0), at * Vector3(b, y, 0), at * Vector3(b, y, 0.30), at * Vector3(a, y, 0.30), rim, Color(light * 0.4, light.a), r)
	if board["power"] > 0.0:
		_halo(at.translated_local(Vector3((a + b) / 2.0, y + h / 2.0, 0.08)), Vector2((b - a) / 2.0, h / 2.0), 1.1, StreetArt.mean("signs", id) * _power(board) * 0.30, lot.from)


## 세로 간판: 벽에서 길 쪽으로 튀어나온 판. 오는 차와 가는 차가 모두 읽을 수 있게 양면이다.
func _blade(lot: Lot, blade: Dictionary) -> void:
	var id := "blade%d" % blade["shop"]
	var r := StreetArt.spot("signs", id)
	var at := lot.at
	var x: float = blade["x"]
	var y0: float = blade["y"]
	var y1: float = y0 + blade["h"]
	var z0: float = blade["z"]
	var z1: float = z0 + blade["h"] * 0.275
	var p := _power(blade)
	var light := Color(p, p, p, blade["steady"]) + Color(0.06, 0.05, 0.06, 0)
	var signs := _part("sign", lot.from)
	signs.quad(at * Vector3(x - 0.07, y0, z0), at * Vector3(x - 0.07, y0, z1), at * Vector3(x - 0.07, y1, z1), at * Vector3(x - 0.07, y1, z0), r, light, r)
	signs.quad(at * Vector3(x + 0.07, y0, z1), at * Vector3(x + 0.07, y0, z0), at * Vector3(x + 0.07, y1, z0), at * Vector3(x + 0.07, y1, z1), r, light, r)
	signs.quad(at * Vector3(x - 0.07, y0, z1), at * Vector3(x + 0.07, y0, z1), at * Vector3(x + 0.07, y1, z1), at * Vector3(x - 0.07, y1, z1), Vector4(r.x, r.y, r.x, r.w), Color(light * 0.5, light.a), r)
	if z0 > 0.5:  # 땅에 세운 것
		_part("wall", lot.from).block(at, Vector3(x - 0.16, 0, z0 - 0.02), Vector3(x + 0.16, y0, z1 + 0.02), Color(0.01, 0.01, 0.012))
	for y: float in [y0 + 0.3, y1 - 0.3] if z0 < 0.5 else []:  # 벽에 붙든 쇠
		_part("wall", lot.from).quad(at * Vector3(x, y, 0), at * Vector3(x, y, z0), at * Vector3(x, y + 0.06, z0), at * Vector3(x, y + 0.06, 0), StreetBatch.WHOLE, Color(0.01, 0.01, 0.012))
	if blade["power"] > 0.0:
		var c := StreetArt.mean("signs", id) * p
		var turn := Transform3D(Basis(at.basis.z, Vector3.UP, -at.basis.x), at * Vector3(x, (y0 + y1) / 2.0, (z0 + z1) / 2.0))
		_halo(turn, Vector2((z1 - z0) / 2.0, blade["h"] / 2.0), 0.9, c * 0.16, lot.from)
		if z0 < 0.5:
			_halo(at.translated_local(Vector3(x, (y0 + y1) / 2.0, 0.07)), Vector2(0.05, blade["h"] / 2.0), 1.8, c * 0.24, lot.from)


func _halo(at: Transform3D, half: Vector2, reach: float, light: Color, distance: float) -> void:
	var e := half + Vector2(reach, reach)
	_part("halo", distance).pane(at, Vector4(-e.x, -e.y, e.x, e.y), 0.0, Vector4(-e.x, e.y, e.x, -e.y), light, Vector4(half.x, half.y, reach, 0))


func _windows(lot: Lot) -> void:
	var glassy := lot.skin == "glass"
	var panes := _part("window", lot.from)
	var ledges := _part("wall", lot.from)
	var inner := lot.width - 0.7
	var count := maxi(roundi(inner / 3.9) if lot.skin in ["glass", "panel"] else int(inner / 2.75), 1)
	var each := inner / count
	var half := each / 2.0 - 0.05 if glassy else (each * 0.40 if lot.skin == "panel" else minf(each * 0.36, 0.95))
	for f in range(1, lot.floors):
		var y := BASE + (f - 1) * lot.floor
		var tenant: int = lot.tenants[f - 1]
		var party: bool = tenant >= 0 and _shops[tenant]["room"] in ["arcade", "bar"]
		var hue: Color = (PARTY_LIGHT if party else ROOM_LIGHT)[_rng.randi() % 5].srgb_to_linear()
		var fade := clampf(1.15 - 0.075 * y, 0.16, 0.8)
		var low := y + (0.82 if glassy else 1.05)
		var top := y + lot.floor - (0.06 if glassy else 0.42)
		for n in count:
			var x := 0.35 + each * (n + 0.5)
			var lit := _rng.randf() < (0.84 if tenant >= 0 else 0.16)
			var light := hue * (fade * _rng.randf_range(0.55, 1.15)) if lit else Color(0.012, 0.012, 0.016)
			panes.pane(lot.at, Vector4(x - half, low, x + half, top), 0.07, Vector4(0, top - low, half * 2.0, 0), light, Vector4(half * 2.0, top - low, _rng.randf(), 0))
		if not glassy:  # 층 사이의 띠
			var tone := lot.tone * _on_wall(lot.side, lot.distance(lot.width / 2.0), y) * 1.15
			ledges.pane(lot.at, Vector4(0, y - 0.09, lot.width, y + 0.09), 0.10, StreetBatch.WHOLE, tone)
			ledges.quad(lot.at * Vector3(0, y - 0.09, 0), lot.at * Vector3(lot.width, y - 0.09, 0), lot.at * Vector3(lot.width, y - 0.09, 0.10), lot.at * Vector3(0, y - 0.09, 0.10), StreetBatch.WHOLE, tone * 0.7)


## 옥상의 물탱크, 냉각기, 모서리의 네온관.
func _roof(lot: Lot) -> void:
	var r := _rng
	var walls := _part("wall", lot.from)
	var dark := Color(0.006, 0.006, 0.009)
	if r.randf() < 0.5:
		var x := r.randf_range(1.5, lot.width - 3.5)
		walls.block(lot.at, Vector3(x, lot.height, -4.5), Vector3(x + 2.4, lot.height + r.randf_range(1.6, 2.6), -2.0), dark, Vector4(StreetArt.Wall.PLASTER, 0, 0, 0))
	if r.randf() < 0.16 and lot.kind != "screen":
		var c: Color = TUBES[r.randi() % TUBES.size()].srgb_to_linear()
		for x: float in [0.10, lot.width - 0.10]:
			_part("bulb", lot.from).pane(lot.at, Vector4(x - 0.045, BASE + 0.2, x + 0.045, lot.height - 0.2), 0.17, StreetBatch.WHOLE, c * 5.0)
			_halo(lot.at.translated_local(Vector3(x, (BASE + lot.height) / 2.0, 0.09)), Vector2(0.02, (lot.height - BASE) / 2.0 - 0.3), 0.9, c * 0.5, lot.from)


## 급한 코너 정면의 큰 전광판.
func _big_screen(lot: Lot) -> void:
	var w := lot.width - 2.0
	var h := w * 296.0 / 512.0
	var y := BASE + 0.9
	_part("screen", lot.from).pane(lot.at, Vector4(1.0, y, 1.0 + w, y + h), 0.45, Vector4(0, h, w, 0), Color(2.3, 2.3, 2.3), Vector4(w, h, lot.luck * 6.0, _first_ad(lot.from)))
	_part("wall", lot.from).block(lot.at, Vector3(0.8, y - 0.2, 0), Vector3(1.2 + w, y + h + 0.2, 0.40), Color(0.010, 0.010, 0.013), Vector4(StreetArt.Wall.PLAIN, 0, 0, 0))
	_halo(lot.at.translated_local(Vector3(lot.width / 2.0, y + h / 2.0, 0.10)), Vector2(w / 2.0, h / 2.0), 2.4, Color(0.42, 0.26, 0.46), lot.from)


## 건물 사이의 좁은 골목. 안쪽은 막혀 있고 등 하나가 켜져 있다.
func _alley(lot: Lot) -> void:
	var walls := _part("wall", lot.from)
	var at := lot.at
	var w := lot.width
	var deep := 9.0
	var tone := Color("6f6258").srgb_to_linear()
	var glow := Color(1.0, 0.62, 0.30)
	walls.wash(at * Vector3(0, 0, -deep), at * Vector3(w, 0, -deep), at * Vector3(w, 11, -deep), at * Vector3(0, 11, -deep), Vector4(0, 11, w, 0),
		StreetBatch.pack(tone * glow * 0.9), StreetBatch.pack(tone * glow * 0.7), StreetBatch.pack(tone * AMBIENT), StreetBatch.pack(tone * AMBIENT), Vector4(StreetArt.Wall.BRICK, lot.luck, 0, 0))
	for end in 2:  # 이웃 건물의 옆벽에 등불이 비친다
		var x := 0.02 if end == 0 else w - 0.02
		var a := at * Vector3(x, 0, 0.0 if end == 0 else -deep)
		var b := at * Vector3(x, 0, -deep if end == 0 else 0.0)
		walls.quad(a, b, b + Vector3.UP * 5.0, a + Vector3.UP * 5.0, Vector4(0, 5, deep, 0), tone * glow * 0.35, Vector4(StreetArt.Wall.BRICK, lot.luck + 0.3, 0, 0))
	_part("bulb", lot.from).pane(at, Vector4(w / 2.0 - 0.14, 3.0, w / 2.0 + 0.14, 3.24), -deep + 0.2, StreetBatch.WHOLE, glow * 6.0)
	_halo(at.translated_local(Vector3(w / 2.0, 3.1, -deep + 0.25)), Vector2(0.1, 0.1), 2.6, glow * 0.8, lot.from)
	_part("ground", lot.from).wash(at * Vector3(0, kerb, 0), at * Vector3(w, kerb, 0), at * Vector3(w, kerb, -deep), at * Vector3(0, kerb, -deep), Vector4(0, deep, w, 0),
		StreetBatch.pack(glow * 0.25), StreetBatch.pack(glow * 0.25), StreetBatch.pack(glow), StreetBatch.pack(glow), Vector4(10000, StreetArt.Floor.PAVING, 0, 0))
	if _rng.randf() < 0.7:
		var shop := _draw_shop(true)
		_blade(lot, {"shop": shop, "x": w / 2.0, "y": 5.0, "h": 3.0, "z": 0.22, "power": 1.0, "steady": 1.0})


## 명소 이름을 적은, 안에서 불이 켜지는 안내판.
func _name_board(at: Transform3D, text: String, distance: float) -> void:
	var solid := _part("wall", distance)
	solid.block(at, Vector3(-1.75, 0.6, -0.10), Vector3(1.75, 1.75, 0.10), Color(0.02, 0.02, 0.022))
	for x: float in [-1.5, 1.5]:
		solid.block(at, Vector3(x - 0.05, 0, -0.05), Vector3(x + 0.05, 0.6, 0.05), Color(0.02, 0.02, 0.022))
	_part("bulb", distance).pane(at, Vector4(-1.65, 0.7, 1.65, 1.65), 0.11, StreetBatch.WHOLE, Color("7a4a25").srgb_to_linear() * 1.6)
	_text(at.translated_local(Vector3(0, 1.17, 0.13)), text, 0.0036 * minf(1.0, 6.6 / _text_width(text))).add_to_group("lit")


# ---- 길가 ----

## 가로등 기둥과 거기 단 대회 깃발.
func _lamp_posts() -> void:
	for lamp in _street_lamps:
		if lamp.z > 0.0:
			_lamp_post(lamp)
			_flag(lamp)


func _lamp_post(lamp: Vector3) -> void:
	var steel := Color(0.030, 0.031, 0.034)
	var hue := _lamp_light(lamp.x)
	var side := signf(lamp.y)
	var foot := _upright(lamp.x, side * lamp_post)
	var walls := _part("wall", lamp.x)
	var plain := Vector4(StreetArt.Wall.PLAIN, 0, 0, 0)
	walls.block(foot, Vector3(-0.09, 0, -0.09), Vector3(0.09, lamp.z + 0.12, 0.09), steel, plain)
	walls.block(foot, Vector3(-0.17, 0, -0.17), Vector3(0.17, 0.8, 0.17), steel, plain)
	var reach := side * (lamp_post - lamp_x)  # 왼쪽 등은 오른쪽(+x)으로 뻗는다
	walls.block(foot, Vector3(minf(0, reach), lamp.z + 0.02, -0.045), Vector3(maxf(0, reach), lamp.z + 0.11, 0.045), steel, plain)
	walls.block(foot, Vector3(reach - 0.45, lamp.z + 0.02, -0.16), Vector3(reach + 0.45, lamp.z + 0.16, 0.16), steel, plain)
	var head := foot.translated_local(Vector3(reach, lamp.z, 0))
	_part("bulb", lamp.x).quad(head * Vector3(-0.38, 0, -0.13), head * Vector3(0.38, 0, -0.13), head * Vector3(0.38, 0, 0.13), head * Vector3(-0.38, 0, 0.13), StreetBatch.WHOLE, hue * 8.0)
	_part("bulb", lamp.x).pane(head, Vector4(-0.38, -0.05, 0.38, 0.02), 0.16, StreetBatch.WHOLE, hue * 8.0)
	_halo(head.translated_local(Vector3(0, -0.05, 0.2)), Vector2(0.3, 0.02), 2.0, Color(1.0, 0.60, 0.26) * 0.8 if hue == LAMP_LIGHT else hue * 0.8, lamp.x)


## 기둥에 단 대회 깃발.
func _flag(lamp: Vector3) -> void:
	var side := signf(lamp.y)
	var foot := _upright(lamp.x, side * lamp_post)
	if side < 0.0 and signs.any(func(s: float) -> bool: return lamp.x > s - 22.0 and lamp.x < s + 1.0):
		return  # 깃발이 바로 뒤의 안내판을 가린다
	var flag := StreetArt.spot("signs", _sign_id("flag", lamp.x))
	for turn: float in [0.0, PI]:
		var cloth := foot * Transform3D(Basis(Vector3.UP, turn), Vector3(-side * 0.48, 0, 0))
		_part("sign", lamp.x).pane(cloth, Vector4(-0.34, 3.5, 0.34, 5.38), 0.01, flag, _on_floor(lamp.x, side * lamp_post) * 0.9, flag)


## 건널목의 가로형 신호등. 경기 날이라 양쪽 모두 푸른불이다.
func _signals() -> void:
	var steel := Color(0.030, 0.031, 0.034)
	for s in crosswalks:
		for way: float in [1.0, -1.0]:
			var at := _upright(s + way * 3.6, -way * signal_post)
			if way < 0.0:
				at.basis = at.basis * Basis(Vector3.UP, PI)
			var walls := _part("wall", s)
			walls.block(at, Vector3(-0.10, 0, -0.10), Vector3(0.10, 6.3, 0.10), steel)
			walls.block(at, Vector3(-6.4, 6.05, -0.06), Vector3(0, 6.17, 0.06), steel)
			walls.block(at, Vector3(-6.3, 5.58, -0.10), Vector3(-4.6, 6.05, 0.16), Color(0.012, 0.012, 0.014))
			var lamps := [Color(0.05, 0.004, 0.003), Color(0.05, 0.03, 0.002), Color(0.003, 0.03, 0.015), Color(0.05, 1.0, 0.45) * 5.0]
			for n in 4:
				var x := -6.09 + n * 0.41
				_part("bulb", s).pane(at, Vector4(x - 0.16, 5.655, x + 0.16, 5.975), 0.18, StreetBatch.WHOLE, lamps[n], Vector4(1, 0, 0, 0))
			_halo(at.translated_local(Vector3(-4.86, 5.81, 0.2)), Vector2(0.1, 0.1), 1.05, Color(0.02, 0.48, 0.23), s)


## 버스 정류장: 유리 지붕 아래의 도착 안내판과 불 켜진 광고판.
func _bus_stops() -> void:
	var steel := Color(0.030, 0.031, 0.034)
	for spot: Array in bus_stops:
		var s: float = spot[0]
		var side: float = spot[1]
		var at := _upright(s, side * 11.0)
		at.basis = at.basis * Basis(Vector3.UP, side * PI / 2.0)  # z가 길 쪽을 본다
		at.origin.y += kerb
		var walls := _part("wall", s)
		var signs := _part("sign", s)
		var ad_id := _sign_id("ad", s)
		var route := StreetArt.spot("signs", _sign_id("route", s))
		var stop := StreetArt.spot("signs", _sign_id("stop", s))
		for x: float in [-2.3, 0.0, 2.3]:
			walls.block(at, Vector3(x - 0.05, 0, -0.75), Vector3(x + 0.05, 2.55, -0.65), steel)
		walls.block(at, Vector3(-2.6, 2.55, -0.9), Vector3(2.6, 2.66, 0.9), steel)
		walls.block(at, Vector3(-1.7, 0.42, -0.6), Vector3(0.9, 0.50, -0.2), Color(0.09, 0.055, 0.03))
		_part("bulb", s).quad(at * Vector3(-2.2, 2.54, -0.2), at * Vector3(2.2, 2.54, -0.2), at * Vector3(2.2, 2.54, 0.0), at * Vector3(-2.2, 2.54, 0.0), StreetBatch.WHOLE, Color(1.0, 0.95, 0.86) * 4.0)
		for turn: float in [0.0, PI]:  # 오가는 차가 모두 보게 양면이다
			var ad := at.translated_local(Vector3(2.45, 0, 0.05)) * Transform3D(Basis(Vector3.UP, PI / 2.0 + turn), Vector3.ZERO)
			signs.pane(ad, Vector4(-0.62, 0.45, 0.62, 2.30), 0.09, StreetArt.spot("signs", ad_id), Color(1.7, 1.7, 1.7), StreetArt.spot("signs", ad_id))
			_halo(ad.translated_local(Vector3(0, 1.4, 0.10)), Vector2(0.6, 0.9), 1.0, StreetArt.mean("signs", ad_id) * 0.35, s)
		walls.block(at, Vector3(2.37, 0.35, -0.62), Vector3(2.53, 2.40, 0.72), steel)
		signs.pane(at, Vector4(-1.6, 1.75, -0.2, 2.35), -0.60, route, Color(3.0, 3.0, 3.0), route)
		signs.pane(at, Vector4(-1.4, 2.68, 1.4, 3.10), 0.80, stop, Color(1.6, 1.6, 1.6), stop)


## 스스로 빛나는 화살 표지판. turn이 +면 왼쪽을 가리킨다.
func _arrow_board(at: Transform3D, turn: float, s: float) -> void:
	_part("wall", s).block(at, Vector3(-0.95, 0.75, -0.08), Vector3(0.95, 2.15, 0.02), Color(0.012, 0.012, 0.014), Vector4(StreetArt.Wall.PLAIN, 0, 0, 0))
	for x: float in [-0.75, 0.75]:
		_part("wall", s).block(at, Vector3(x - 0.05, 0, -0.07), Vector3(x + 0.05, 0.75, 0.0), Color(0.012, 0.012, 0.014), Vector4(StreetArt.Wall.PLAIN, 0, 0, 0))
	var d := -turn  # 왼쪽 코너면 화살이 왼쪽(-x)을 가리킨다
	var amber := Color(1.0, 0.42, 0.04) * 6.0
	for n in 2:
		var x := (n - 0.5) * 0.75 + d * 0.10
		for y: float in [1.0, -1.0]:
			var tip := Vector3(x + d * 0.28, 1.45, 0.04)
			var tail := Vector3(x - d * 0.22, 1.45 + y * 0.52, 0.04)
			var thick := Vector3(d * 0.24, 0, 0)
			_arrow(_part("bulb", s), at, tail, tip, thick, amber)


## 빗금 하나. 앞면이 어느 쪽으로 감기든 보이게 두 방향으로 그린다.
func _arrow(b: StreetBatch, at: Transform3D, tail: Vector3, tip: Vector3, thick: Vector3, light: Color) -> void:
	b.quad(at * (tail - thick), at * tail, at * tip, at * (tip - thick), StreetBatch.WHOLE, light)
	b.quad(at * tail, at * (tail - thick), at * (tip - thick), at * tip, StreetBatch.WHOLE, light)


func _onlookers(distance: float, side: float, reach: float, count: int) -> void:
	for n in count:
		var s := distance + _rng.randf_range(-reach, reach)
		var at := _course.place(s, side * _rng.randf_range(walk.x, walk.y)).origin + Vector3.UP * kerb
		var bright := clampf(_on_floor(s, side * 11.5).get_luminance() * 1.6, 0.7, 1.8)
		var face := Basis(Vector3.UP, _course.headings[_course.index_at(s)] + side * PI / 2.0 + _rng.randf_range(-0.8, 0.8))
		_plant("person", s, Transform3D(face.scaled(Vector3.ONE * _rng.randf_range(1.55, 1.8)), at), Color(1.15, 0.95, 0.85) * bright, _rng.randi() % Flora.PEOPLE)


## 빛나는 문. 기둥과 보에 네온관을 두르고 현수막은 안에서 불이 켜진다.
func _gate(distance: float, text: String, color: Color) -> void:
	var at := _course.place(distance, 0.0)
	var walls := _part("wall", distance)
	var bulbs := _part("bulb", distance)
	var plain := Vector4(StreetArt.Wall.PLAIN, 0, 0, 0)
	var steel := Color(0.022, 0.022, 0.026)
	var c := color.srgb_to_linear()
	c *= 0.3 / maxf(c.r, maxf(c.g, c.b))  # 무슨 색이든 길을 다 물들이지 않을 만큼만 밝힌다
	var w := _course.wall_offset + 0.75
	for x: float in [-w, w]:
		walls.block(at, Vector3(x - 0.38, 0, -0.38), Vector3(x + 0.38, 7.4, 0.38), steel, plain)
		for edge: float in [-0.30, 0.30]:
			bulbs.pane(at, Vector4(x + edge - 0.05, 0.4, x + edge + 0.05, 7.3), 0.42, StreetBatch.WHOLE, c * 5.0)
	walls.block(at, Vector3(-w, 4.95, -0.3), Vector3(w, 7.2, 0.3), steel, plain)
	bulbs.pane(at, Vector4(-w + 0.45, 5.15, w - 0.45, 7.0), 0.33, StreetBatch.WHOLE, c * 0.9)
	for y: float in [5.05, 7.10]:
		bulbs.pane(at, Vector4(-w + 0.4, y - 0.05, w - 0.4, y + 0.05), 0.40, StreetBatch.WHOLE, c * 6.0)
	walls.quad(at * Vector3(-w, 4.95, -0.3), at * Vector3(w, 4.95, -0.3), at * Vector3(w, 4.95, 0.3), at * Vector3(-w, 4.95, 0.3), StreetBatch.WHOLE, c * 0.10, plain)
	_halo(at.translated_local(Vector3(0, 6.1, 0.45)), Vector2(w - 1.0, 0.9), 2.6, c * 0.45, distance)
	if text == "결승":  # 양 끝의 바둑판 무늬
		for n in 32:
			var x := (w - 2.29 if n >= 16 else -w + 0.45) + n % 4 * 0.46
			var y := 5.15 + n % 16 / 4 * 0.4625
			var tone := 0.34 if (n + n / 4) % 2 == 0 else 0.004
			bulbs.pane(at, Vector4(x, y, x + 0.46, y + 0.4625), 0.36, StreetBatch.WHOLE, Color(tone, tone, tone))
	_text(at.translated_local(Vector3(0, 6.08, 0.45)), text, 0.0112).add_to_group("lit")
