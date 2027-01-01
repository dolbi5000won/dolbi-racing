class_name WorldScenery
extends NeonScenery
## 세계 월드투어의 밤거리. 네온 밤거리의 뼈대에 도시마다 다른 간판 글자, 외벽과 지붕, 가로등, 가로수, 길 위의 불빛, 명소를 입힌다.
## 길은 2km마다 다음 도시로 넘어가고, 아홉 도시를 돌아 마지막에 서울로 돌아온다. 명소는 그 도시 안에서만 자리를 바꾼다.

const SPAN := 2000.0  # 도시 하나의 길이

## 도시의 모습. walls는 [외벽의 종류, 빛깔들], boards와 blades는 위층 간판을 남길 비율, high는 먼 건물의 [낮은 키, 높은 키, 채 수].
const CITIES := [
	{"id": "seoul", "gate": "다시 서울  Seoul", "color": "1f8f8a", "lamp": Color(1.0, 0.70, 0.38), "leaf": Color(0.62, 0.27, 0.022), "tree": "round",
		"walls": [["brick", "7a3b2a 8c4a34 9a6a4c"], ["tile", "b9b2a2 a7aaa6 c4b69c"], ["panel", "6f757a 8a8680"], ["glass", "3c4247 2f3a40"], ["plaster", "c0b8a6 a89c88"]],
		"floors": [3, 4, 4, 5, 5, 6, 7], "boards": 1.0, "blades": 1.0, "string": "silk", "roof": "flat", "high": [34.0, 92.0, 46]},
	{"id": "shanghai", "gate": "상하이  上海", "color": "d8342a", "lamp": Color(1.0, 0.66, 0.36), "leaf": Color(0.22, 0.34, 0.05), "tree": "round",
		"walls": [["brick", "8a3a2a 6a3a34"], ["plaster", "c8b48c b09a78 a08a80"], ["tile", "b8a888 9aa0a0"], ["glass", "2f3a48 3a3440"]],
		"floors": [3, 3, 4, 5, 6, 7], "boards": 1.0, "blades": 1.0, "string": "lantern", "roof": "lantern", "high": [45.0, 135.0, 64]},
	{"id": "moscow", "gate": "모스크바  Москва", "color": "2f6fd8", "lamp": Color(0.74, 0.84, 1.0), "leaf": Color(0.34, 0.50, 0.95), "tree": "round",
		"walls": [["plaster", "d8c48a b8c4a8 d0a890 9ab0bc c8b8b0"], ["panel", "b0a898 9a9488"]],
		"floors": [4, 4, 5, 5, 6], "boards": 0.22, "blades": 0.45, "string": "ice", "roof": "cornice", "high": [24.0, 58.0, 34]},
	{"id": "rome", "gate": "로마  Roma", "color": "c8702a", "lamp": Color(1.0, 0.62, 0.28), "leaf": Color(0.15, 0.24, 0.045), "tree": "pine",
		"walls": [["plaster", "d89a5a c87a4a e0b878 b86a48 d8a888 c89060"]],
		"floors": [3, 4, 4, 5], "boards": 0.16, "blades": 0.34, "string": "warm", "roof": "terracotta", "high": [14.0, 24.0, 26]},
	{"id": "paris", "gate": "파리  Paris", "color": "3a5ad8", "lamp": Color(1.0, 0.76, 0.46), "leaf": Color(0.95, 0.55, 0.16), "tree": "round",
		"walls": [["plaster", "dccfae d0c2a0 e0d6bc c8bc9c"]],
		"floors": [5, 5, 5, 6], "boards": 0.14, "blades": 0.42, "string": "gold", "roof": "mansard", "high": [18.0, 30.0, 30]},
	{"id": "london", "gate": "런던  London", "color": "d02030", "lamp": Color(1.0, 0.80, 0.54), "leaf": Color(0.24, 0.32, 0.055), "tree": "round",
		"walls": [["brick", "7a3428 8a4a34 6a3a30 94684a"], ["plaster", "e0dccc d8d2c2"]],
		"floors": [3, 4, 4, 5], "boards": 0.16, "blades": 0.46, "string": "angel", "roof": "chimney", "high": [20.0, 74.0, 40]},
	{"id": "newyork", "gate": "뉴욕  New York", "color": "ffb020", "lamp": Color(1.0, 0.72, 0.42), "leaf": Color(0.42, 0.30, 0.04), "tree": "round",
		"walls": [["brick", "7a3a2a 5a2e28 8a5a40 6e4436"], ["glass", "343c48 2c3440"], ["panel", "8a8074 6a6660"]],
		"floors": [5, 6, 6, 7, 8], "boards": 0.72, "blades": 0.92, "string": "", "roof": "tank", "high": [55.0, 155.0, 84]},
	{"id": "la", "gate": "로스앤젤레스  Los Angeles", "color": "ff6a3a", "lamp": Color(1.0, 0.64, 0.34), "leaf": Color(0.18, 0.30, 0.06), "tree": "palm",
		"walls": [["plaster", "e0c8b0 c8d4c8 e8b8a0 b8ccd8 e8dcc0"], ["tile", "c8b8a8 a8b8b8"]],
		"floors": [2, 2, 3, 3], "boards": 0.9, "blades": 0.9, "string": "", "roof": "billboard", "high": [18.0, 96.0, 34]},
	{"id": "tokyo", "gate": "도쿄  東京", "color": "e0408a", "lamp": Color(0.84, 0.93, 1.0), "leaf": Color(1.0, 0.40, 0.58), "tree": "round",
		"walls": [["tile", "a8a8a4 b8b0a4 8c9498"], ["panel", "7a7c80 94908a"], ["glass", "363c44 2c343c"]],
		"floors": [4, 5, 6, 6, 7, 8], "boards": 1.0, "blades": 1.0, "string": "paper", "roof": "crown", "high": [34.0, 104.0, 60]},
]
## 도시마다 명소가 서는 빈터 셋 [도시에 들어와 달린 거리, 왼쪽이면 1]. 끝의 하나는 돌아온 서울이다.
const SPOTS := [
	[[240.0, -1], [684.0, 1], [1360.0, -1]], [[340.0, 1], [1140.0, -1], [1540.0, 1]], [[400.0, -1], [1120.0, 1], [1550.0, -1]], [[540.0, 1], [1160.0, -1], [1610.0, 1]],
	[[430.0, -1], [1290.0, 1], [1750.0, -1]], [[360.0, 1], [880.0, -1], [1590.0, 1]], [[240.0, -1], [900.0, 1], [1190.0, -1]], [[500.0, 1], [1290.0, -1], [1720.0, 1]],
	[[400.0, -1], [1010.0, 1], [1440.0, -1]], [[180.0, 1]],
]
## 커다란 전광판으로 벽을 덮은 번화가 [시작, 끝, 이름].
const SQUARES := [[2809.0, 2959.0, ""], [13330.0, 13630.0, "타임스스퀘어"], [16690.0, 16880.0, "시부야 교차로"]]

var _here := 0  # 지금 짓고 있는 도시
var _shelves: Array = []  # 도시마다 [1층 가게들, 위층 가게들]
var _turns: Array[float] = []  # 문을 세운 거리
var _heroes: Array = []  # 길 끝에 보이는 큰 명소 [가운데, 반지름, 그것이 보이는 직선의 끝]


func _build() -> void:
	plaza = Vector2(60, 42)
	yard = plaza.y
	front = 14.2
	sites = []
	for k in SPOTS.size():
		for spot: Array in SPOTS[k]:
			sites.append([k * SPAN + spot[0], spot[1]])
	_turns = [_course.start_distance + 16.0, _course.finish]
	_turns.append_array(_course.checkpoints)
	_place_crossings()
	for city: Dictionary in CITIES:
		var pool: Array = [[], []]
		var shops: Array = StreetArt.book()["shops"]
		for i in shops.size():
			if shops[i].get("city", "seoul") == city["id"]:
				pool[int(shops[i]["upstairs"])].append(i)
		_shelves.append(pool)
	_raise_heroes()
	super()
	for hero: Array in _heroes:
		_sites.append([hero[0], hero[1]])
		placed.append([hero[3], hero[2] - 70.0])
	for square: Array in SQUARES:
		if square[2] != "":
			placed.append([square[2], (square[0] + square[1]) / 2.0])


static func city_at(distance: float) -> int:
	return mini(int(maxf(distance, 0.0) / SPAN), 9) % 9


func _look(distance: float) -> Dictionary:
	return CITIES[city_at(distance)]


# ---- 자리 정하기 ----

## 굽은 곳, 빈터, 문에서 떨어진 자리인지.
func _clear(s: float, room: float) -> bool:
	for d: float in [-room, 0.0, room]:
		if s + d < 20.0 or s + d > _course.length - 20.0 or _course.curvature[_course.index_at(s + d)] != 0.0:
			return false
	return not sites.any(func(p: Array) -> bool: return absf(p[0] - s) < plaza.x / 2.0 + room) and not _turns.any(func(t: float) -> bool: return absf(t - s) < room + 10.0)


func _place_crossings() -> void:
	crosswalks.clear()
	bus_stops = []
	var s := 60.0
	var side := 1
	while s < _course.length - 60.0:
		if _clear(s, 14.0) and (crosswalks.is_empty() or s - crosswalks[-1] > 190.0):
			crosswalks.append(s)
		elif _clear(s, 11.0) and (crosswalks.is_empty() or s - crosswalks[-1] > 30.0) and (bus_stops.is_empty() or s - bus_stops[-1][0] > 260.0):
			bus_stops.append([s, side])
			side = -side
		s += 6.0


func _part(kind: String, distance: float) -> StreetBatch:
	if kind != "tower":
		return super(kind, distance)
	var key := [kind, int(distance / 500.0)]
	if not _parts.has(key):
		_parts[key] = StreetBatch.new()
	return _parts[key]


func _commit_part(kind: String, batch: StreetBatch, mirror: StreetMirror) -> void:
	if kind == "tower":
		batch.commit(_parent, StreetArt.wall(), 1 | StreetMirror.SEEN, 1100.0)
	else:
		super(kind, batch, mirror)


# ---- 도시마다 바뀌는 것 ----

func _lamp_light(distance: float) -> Color:
	return CITIES[city_at(distance)]["lamp"]


func _first_ad(distance: float) -> int:
	return city_at(distance) * 3


func _sign_id(id: String, distance: float) -> String:
	var city: String = _look(distance)["id"]
	if id.begins_with("poster"):
		return id if city == "seoul" else "ad-" + city
	return "%s-%s" % [id, city]


func _draw_shop(upstairs: bool) -> int:
	var pool: Array = _shelves[_here][int(upstairs)]
	var recent: Array = _recent.get_or_add([_here, upstairs], [])
	var pick: int = pool[_rng.randi() % pool.size()]
	while pick in recent:
		pick = pool[_rng.randi() % pool.size()]
	recent.append(pick)
	if recent.size() > pool.size() * 2 / 3:
		recent.pop_front()
	return pick


func _dress(lot: Lot) -> void:
	var city := _look(lot.from)
	var wall: Array = city["walls"][_rng.randi() % city["walls"].size()]
	var tones: PackedStringArray = wall[1].split(" ")
	lot.skin = wall[0]
	lot.tone = Color(tones[_rng.randi() % tones.size()]).srgb_to_linear() * 0.75
	lot.floors = city["floors"][_rng.randi() % city["floors"].size()]
	lot.floor = _rng.randf_range(3.3, 3.6)


func _furnish(lot: Lot) -> void:
	_here = city_at(lot.from)
	super(lot)
	var city := _look(lot.from)
	lot.boards = lot.boards.filter(func(b: Dictionary) -> bool: return b["y"] < BASE or _rng.randf() < city["boards"])
	lot.blades = lot.blades.filter(func(b: Dictionary) -> bool: return b["z"] > 0.5 or _rng.randf() < city["blades"])
	if _in_square(lot):  # 전광판이 덮을 자리
		lot.boards = lot.boards.filter(func(b: Dictionary) -> bool: return b["y"] < BASE)
		if lot.floors < 6:
			lot.height += (6 - lot.floors) * lot.floor
			for n in 6 - lot.floors:
				lot.tenants.append(-1)
			lot.floors = 6


func _in_square(lot: Lot) -> bool:
	return lot.kind == "house" and SQUARES.any(func(q: Array) -> bool: return lot.from > q[0] and lot.to < q[1])


func _alley(lot: Lot) -> void:
	_here = city_at(lot.from)
	super(lot)


func _house(lot: Lot) -> void:
	super(lot)
	if _in_square(lot):
		_ad_wall(lot)


## 번화가의 벽을 덮은 전광판.
func _ad_wall(lot: Lot) -> void:
	var w := lot.width - 1.4
	var y := BASE + 1.2
	var stack := 0
	while y < lot.height - 3.0 and stack < 2:
		var h := minf(w * 0.58, lot.height - 0.6 - y)
		var z := 0.5 + 0.15 * stack
		_part("wall", lot.from).block(lot.at, Vector3(0.6, y - 0.15, 0), Vector3(0.8 + w, y + h + 0.15, z - 0.05), Color(0.010, 0.010, 0.013), Vector4(StreetArt.Wall.PLAIN, 0, 0, 0))
		_part("screen", lot.from).pane(lot.at, Vector4(0.7, y, 0.7 + w, y + h), z, Vector4(0, h, w, 0), Color(1.9, 1.9, 1.9), Vector4(w, h, lot.luck * 9.0 + stack, _first_ad(lot.from)))
		_halo(lot.at.translated_local(Vector3(lot.width / 2.0, y + h / 2.0, 0.1)), Vector2(w / 2.0, h / 2.0), 2.0, Color(0.36, 0.24, 0.40), lot.from)
		y += h + 0.9
		stack += 1


func _gates() -> void:
	_gate(_turns[0], _course.title, _banner)
	for n in _course.checkpoints.size():
		var city: Dictionary = CITIES[(n + 1) % 9]
		_gate(_course.checkpoints[n], city["gate"], Color(city["color"]))
	_gate(_course.finish, "결승", RED)
	_hang_strings()
	_street_props()


## 유럽의 도시에는 둥근 등 셋을 단 낮은 가로등이 선다.
func _lamp_post(lamp: Vector3) -> void:
	if not city_at(lamp.x) in [2, 3, 4, 5]:
		super(lamp)
		return
	var hue := _lamp_light(lamp.x)
	var foot := _upright(lamp.x, signf(lamp.y) * lamp_post)
	var walls := _part("wall", lamp.x)
	var steel := Color(0.022, 0.024, 0.026)
	walls.block(foot, Vector3(-0.22, 0, -0.22), Vector3(0.22, 0.9, 0.22), steel)
	walls.block(foot, Vector3(-0.08, 0.9, -0.08), Vector3(0.08, 5.5, 0.08), steel)
	walls.block(foot, Vector3(-0.72, 4.75, -0.04), Vector3(0.72, 4.84, 0.04), steel)
	for globe: Vector2 in [Vector2(0, 5.8), Vector2(-0.72, 5.14), Vector2(0.72, 5.14)]:
		for turn: float in [0.0, PI]:
			_part("bulb", lamp.x).pane(foot * Transform3D(Basis(Vector3.UP, turn), Vector3(globe.x, globe.y, 0)), Vector4(-0.27, -0.27, 0.27, 0.27), 0.0, StreetBatch.WHOLE, hue * 5.0, Vector4(1, 0, 0, 0))
	_halo(foot.translated_local(Vector3(0, 5.35, 0.1)), Vector2(0.5, 0.3), 1.5, hue * 0.9, lamp.x)


# ---- 가로수 ----

func _yellow_tree(distance: float, foot: Vector3, height: float, light: Color) -> void:
	var city := _look(distance)
	var leaf: Color = city["leaf"]
	var shine := Color(light.r / LEAF.r, light.g / LEAF.g, light.b / LEAF.b)
	match city["tree"]:
		"palm": _palm(distance, foot, height * 1.9, leaf * shine)
		"pine":
			super(distance, foot, height * 1.15, leaf * shine)
			var me: Array = _leaves[int(distance / BLOCK)][-1]
			me[0].basis = me[0].basis * Basis.from_scale(Vector3(1.35, 1.0, 1.35))  # 우산처럼 옆으로 퍼진 소나무
		_: super(distance, foot, height, leaf * shine)


## 야자수: 가늘고 높은 줄기 끝에 늘어진 잎.
func _palm(distance: float, foot: Vector3, height: float, light: Color) -> void:
	var b := _part("wall", distance)
	var turn := _rng.randf_range(0, TAU)
	var lean := Vector3(cos(turn), 0, sin(turn)) * height * 0.07
	var bark := Color(0.10, 0.065, 0.04) * (light.get_luminance() * 2.2 + 0.15)
	for k in 5:
		var t0 := k / 5.0
		var t1 := (k + 1) / 5.0
		var p := foot + Vector3.UP * height * t0 + lean * t0 * t0
		var q := foot + Vector3.UP * height * t1 + lean * t1 * t1
		for side in 4:
			var a := side * PI / 2.0
			var u := Vector3(cos(a), 0, sin(a)) * lerpf(0.21, 0.13, t0)
			var v := Vector3(cos(a + PI / 2.0), 0, sin(a + PI / 2.0)) * lerpf(0.21, 0.13, t0)
			b.quad(p + v, p + u, q + u, q + v, StreetBatch.WHOLE, bark * (1.25 if side % 2 else 0.8))
	var top := foot + Vector3.UP * height + lean
	for n in 13:
		var a := TAU * n / 13.0 + turn
		var way := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a))
		var lift := _rng.randf_range(0.15, 1.1)
		var last := top
		var wide := 0.10
		for k in range(1, 5):
			var t := k / 4.0
			var p := top + way * 2.7 * t + Vector3.UP * (lift * t * 1.6 - 2.5 * t * t)
			var next := 0.42 * sin(PI * minf(t * 0.8 + 0.15, 1.0))
			var tone := light * lerpf(1.3, 0.75, t) * (1.0 if n % 2 else 0.72)
			for s: float in [1.0, -1.0]:  # 잎은 가운데가 솟은 지붕꼴이고 양쪽에서 보인다
				var drop := Vector3.DOWN * 0.24
				b.quad(last, last + side * s * wide + drop * wide * 2.0, p + side * s * next + drop * next * 2.0, p, StreetBatch.WHOLE, tone)
				b.quad(last + side * s * wide + drop * wide * 2.0, last, p, p + side * s * next + drop * next * 2.0, StreetBatch.WHOLE, tone)
			last = p
			wide = next


# ---- 지붕과 벽의 장식 ----

func _roof(lot: Lot) -> void:
	var kind: String = _look(lot.from)["roof"]
	if lot.kind == "screen":
		super(lot)
		return
	var walls := _part("wall", lot.from)
	var at := lot.at
	var w := lot.width
	var h := lot.height + 0.5
	var plaster := Vector4(StreetArt.Wall.PLASTER, lot.luck, 0, 0)
	var lit := _on_wall(lot.side, lot.distance(w / 2.0), lot.height)
	match kind:
		"flat": super(lot)
		"lantern":  # 처마 밑에 줄지은 붉은 등
			super(lot)
			if lot.luck < 0.55:
				for n in int(w / 2.0):
					_lantern(at.translated_local(Vector3(1.0 + n * 2.0, BASE + 0.35, 1.2)), 0.30, Color(1.0, 0.10, 0.03) * 2.6, lot.from)
			if lot.luck > 0.6:
				_tubes(lot, [Color(1.0, 0.45, 0.10), Color(1.0, 0.10, 0.16), Color(0.15, 0.7, 1.0)][int(lot.luck * 50.0) % 3])
		"cornice":
			walls.block(at, Vector3(-0.1, h - 0.9, 0), Vector3(w + 0.1, h - 0.2, 0.75), lot.tone * lit * 1.2, plaster)
			for n in int(w / 1.5):
				walls.block(at, Vector3(0.5 + n * 1.5, h - 1.3, 0), Vector3(0.9 + n * 1.5, h - 0.9, 0.55), lot.tone * lit)
			if lot.luck > 0.66:  # 모퉁이의 뾰족탑
				var x := 2.2 if lot.luck > 0.83 else w - 2.2
				walls.block(at, Vector3(x - 1.5, h, -3.0), Vector3(x + 1.5, h + 3.0, 0.0), lot.tone * lit, plaster)
				var tip := at * Vector3(x, h + 8.0, -1.5)
				for k in 4:
					var a := at.basis * (Basis(Vector3.UP, k * PI / 2.0) * Vector3(-1.8, 0, 1.8))
					var c := at.basis * (Basis(Vector3.UP, k * PI / 2.0) * Vector3(1.8, 0, 1.8))
					var mid := at * Vector3(x, h + 3.0, -1.5)
					walls.quad(mid + a, mid + c, tip, tip, StreetBatch.WHOLE, Color(0.035, 0.085, 0.07) * (1.0 + 0.5 * (k % 2)))
				_part("bulb", lot.from).pane(at, Vector4(x - 0.22, h + 8.0, x + 0.22, h + 8.44), -1.5, StreetBatch.WHOLE, Color(1.0, 0.09, 0.04) * 5.0, Vector4(1, 0, 0, 0))
		"terracotta":
			_slope(lot, 0.9, 2.4, 5.0, Color(0.16, 0.055, 0.025) * (lit * 2.2 + Color(0.16, 0.13, 0.12)), StreetArt.Wall.RIB)
			_shutters(lot)
		"mansard":
			var slate := Color(0.052, 0.060, 0.078) * (lit * 2.6 + Color(0.42, 0.42, 0.50))
			_slope(lot, 0.15, 3.6, 1.5, slate, StreetArt.Wall.TILE)
			var count := maxi(int(w / 3.1), 1)
			for n in count:
				var x := w * (n + 0.5) / count
				walls.block(at, Vector3(x - 0.75, h + 0.3, -1.3), Vector3(x + 0.75, h + 2.5, 0.05), lot.tone * lit * 0.9, plaster)
				var on := _rng.randf() < 0.45
				_part("window", lot.from).pane(at, Vector4(x - 0.5, h + 0.5, x + 0.5, h + 2.2), 0.08, Vector4(0, 1.7, 1.0, 0), ROOM_LIGHT[n % 2].srgb_to_linear() * 0.55 if on else Color(0.012, 0.012, 0.016), Vector4(1.0, 1.7, _rng.randf(), 0))
			_chimneys(lot, h + 3.0, Color(0.20, 0.08, 0.05))
			for f: int in [1, 4]:  # 검은 쇠 난간을 두른 발코니
				if f < lot.floors:
					var y := BASE + (f - 1) * lot.floor + 0.9
					walls.block(at, Vector3(0.2, y - 0.16, 0), Vector3(w - 0.2, y, 0.62), lot.tone * _on_wall(lot.side, lot.distance(w / 2.0), y))
					_part("fence", lot.from).quad(at * Vector3(0.2, y, 0.60), at * Vector3(w - 0.2, y, 0.60), at * Vector3(w - 0.2, y + 0.85, 0.60), at * Vector3(0.2, y + 0.85, 0.60), Vector4(0, 0.95, w, 0), Color(0.012, 0.012, 0.014))
		"chimney":
			_slope(lot, 0.1, 2.2, 3.4, Color(0.040, 0.042, 0.050) * (lit * 2.4 + Color(0.4, 0.4, 0.45)), StreetArt.Wall.TILE)
			_chimneys(lot, h + 1.4, Color(0.16, 0.06, 0.04))
			walls.block(at, Vector3(0, h - 0.7, 0), Vector3(w, h - 0.3, 0.35), Color(0.55, 0.53, 0.48) * lit, plaster)
			for f in range(1, lot.floors):  # 흰 창턱
				var y := BASE + (f - 1) * lot.floor + 0.92
				walls.block(at, Vector3(0.5, y, 0), Vector3(w - 0.5, y + 0.12, 0.16), Color(0.55, 0.53, 0.48) * _on_wall(lot.side, lot.distance(w / 2.0), y))
		"tank":
			super(lot)
			walls.block(at, Vector3(-0.1, h - 0.9, 0), Vector3(w + 0.1, h, 0.85), lot.tone * lit * 1.1, plaster)
			if lot.luck > 0.55:
				_water_tank(lot, h)
			if lot.skin == "brick" and lot.luck < 0.7 and not _in_square(lot):
				_fire_escape(lot)
		"billboard":
			super(lot)
			if lot.luck > 0.5:
				_tubes(lot, TUBES[int(lot.luck * 40.0) % 4].srgb_to_linear())
			if lot.luck < 0.34 and w > 10.0:  # 지붕 위의 광고판
				var wide := minf(w - 1.0, 11.0)
				var tall := wide * 0.5
				for x: float in [1.5, wide - 0.5]:
					walls.block(at, Vector3(x - 0.12, h - 0.5, -1.4), Vector3(x + 0.12, h + 1.6, -1.16), Color(0.02, 0.02, 0.022))
				walls.block(at, Vector3(0.4, h + 1.4, -1.5), Vector3(0.6 + wide, h + 1.7 + tall, -1.1), Color(0.012, 0.012, 0.014))
				_part("screen", lot.from).pane(at, Vector4(0.5, h + 1.5, 0.5 + wide, h + 1.5 + tall), -1.05, Vector4(0, tall, wide, 0), Color(1.5, 1.5, 1.5), Vector4(wide, tall, lot.luck * 20.0, _first_ad(lot.from)))
		"crown":
			super(lot)
			if lot.luck < 0.42:  # 옥상에 세운 가로 간판
				var shop := _draw_shop(lot.luck < 0.2)
				var long := minf(w - 1.0, 9.5)
				_board(lot, {"shop": shop, "from": 0.5, "to": 0.5 + long, "y": h + 0.4, "h": long * 0.176, "power": 0.62})
				for x: float in [1.2, long - 0.4]:
					walls.block(at, Vector3(x - 0.07, h - 0.4, -0.2), Vector3(x + 0.07, h + 0.6, -0.05), Color(0.02, 0.02, 0.022))
			if lot.luck > 0.6:
				for n in int(w / 1.5):
					_lantern(at.translated_local(Vector3(0.8 + n * 1.5, BASE + 0.25, 0.8)), 0.24, [Color(1.0, 0.10, 0.03) * 2.2, Color(1.0, 0.80, 0.52) * 1.9][n % 2], lot.from)


## 앞으로 기운 지붕면. out은 처마가 나온 길이, rise는 높이, deep은 물러난 깊이.
func _slope(lot: Lot, out: float, rise: float, deep: float, tone: Color, skin: int) -> void:
	var walls := _part("wall", lot.from)
	var at := lot.at
	var w := lot.width
	var h := lot.height + 0.42
	var long := Vector2(deep + out, rise).length()
	walls.quad(at * Vector3(0, h - 0.1, out), at * Vector3(w, h - 0.1, out), at * Vector3(w, h + rise, -deep), at * Vector3(0, h + rise, -deep), Vector4(0, long, w, 0), tone, Vector4(skin, lot.luck, 0, 0))
	if out > 0.3:  # 처마 밑
		walls.quad(at * Vector3(0, h - 0.12, 0), at * Vector3(w, h - 0.12, 0), at * Vector3(w, h - 0.12, out), at * Vector3(0, h - 0.12, out), StreetBatch.WHOLE, lot.tone * _on_wall(lot.side, lot.distance(w / 2.0), h) * 0.7)
	for x: float in [0.0, w]:  # 옆의 세모
		var a := at * Vector3(x, h - 0.1, 0.0)
		var c := at * Vector3(x, h - 0.1, -deep)
		var top := at * Vector3(x, h + rise, -deep)
		walls.quad(c, a, top, top, StreetBatch.WHOLE, lot.tone * AMBIENT * gloom)
		walls.quad(a, c, top, top, StreetBatch.WHOLE, lot.tone * AMBIENT * gloom)


func _chimneys(lot: Lot, y: float, tone: Color) -> void:
	var walls := _part("wall", lot.from)
	for x: float in [0.9, lot.width - 0.9]:
		if _rng.randf() < 0.7:
			walls.block(lot.at, Vector3(x - 0.8, y - 1.0, -2.9), Vector3(x + 0.8, y + 2.0, -2.0), tone * 0.28, Vector4(StreetArt.Wall.BRICK, lot.luck, 0, 0))
			for n in 3:
				walls.block(lot.at, Vector3(x - 0.66 + n * 0.5, y + 2.0, -2.6), Vector3(x - 0.34 + n * 0.5, y + 2.6, -2.3), tone * 0.4)


## 창문 양옆의 초록 덧창. 창문의 자리는 _windows와 같게 셈한다.
func _shutters(lot: Lot) -> void:
	var inner := lot.width - 0.7
	var count := maxi(roundi(inner / 3.9) if lot.skin in ["glass", "panel"] else int(inner / 2.75), 1)
	var each := inner / count
	var half := minf(each * 0.36, 0.95)
	var green := [Color(0.030, 0.085, 0.050), Color(0.11, 0.055, 0.025), Color(0.035, 0.065, 0.085)][int(lot.luck * 30.0) % 3] as Color
	for f in range(1, lot.floors):
		var y := BASE + (f - 1) * lot.floor
		for n in count:
			var x := 0.35 + each * (n + 0.5)
			var tone := green * _on_wall(lot.side, lot.distance(x), y + 1.5) * 2.4
			for s: float in [-1.0, 1.0]:
				var a := x + s * (half + 0.24)
				_part("wall", lot.from).pane(lot.at, Vector4(a - 0.24, y + 1.0, a + 0.24, y + lot.floor - 0.38), 0.12, Vector4(0, 2.0, 0.48, 0), tone, Vector4(StreetArt.Wall.RIB, 0, 0, 0))


## 건물 모서리와 지붕 끝을 따라 켠 네온관.
func _tubes(lot: Lot, c: Color) -> void:
	var bulbs := _part("bulb", lot.from)
	bulbs.pane(lot.at, Vector4(0.1, lot.height + 0.38, lot.width - 0.1, lot.height + 0.48), 0.2, StreetBatch.WHOLE, c * 5.0)
	for x: float in [0.12, lot.width - 0.12]:
		bulbs.pane(lot.at, Vector4(x - 0.05, BASE + 0.2, x + 0.05, lot.height + 0.4), 0.2, StreetBatch.WHOLE, c * 5.0)
	_halo(lot.at.translated_local(Vector3(lot.width / 2.0, lot.height + 0.43, 0.22)), Vector2(lot.width / 2.0, 0.04), 1.0, c * 0.5, lot.from)


## 옥상의 나무 물탱크.
func _water_tank(lot: Lot, h: float) -> void:
	var walls := _part("wall", lot.from)
	var x := 2.6 + lot.luck * maxf(lot.width - 5.2, 0.0)
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		walls.block(lot.at, Vector3(x + s.x * 1.1 - 0.1, h, -3.2 + s.y * 1.1 - 0.1), Vector3(x + s.x * 1.1 + 0.1, h + 2.2, -3.2 + s.y * 1.1 + 0.1), Color(0.010, 0.010, 0.012))
	for k in 10:
		var a := TAU * k / 10.0
		var c := TAU * (k + 1) / 10.0
		var p := lot.at * Vector3(x + cos(a) * 1.6, h + 2.2, -3.2 + sin(a) * 1.6)
		var q := lot.at * Vector3(x + cos(c) * 1.6, h + 2.2, -3.2 + sin(c) * 1.6)
		var tip := lot.at * Vector3(x, h + 6.4, -3.2)
		var tone := Color(0.050, 0.030, 0.020) * (0.4 + 0.5 * (0.5 + 0.5 * sin(a)))
		walls.quad(q, p, p + Vector3.UP * 3.0, q + Vector3.UP * 3.0, Vector4(0, 3, 1, 0), tone, Vector4(StreetArt.Wall.RIB, 0, 0, 0))
		walls.quad(q + Vector3.UP * 3.0, p + Vector3.UP * 3.0, tip, tip, StreetBatch.WHOLE, tone * 0.6)


## 벽돌 건물 앞의 지그재그 비상계단.
func _fire_escape(lot: Lot) -> void:
	var walls := _part("wall", lot.from)
	var fence := _part("fence", lot.from)
	var at := lot.at
	var x0 := lot.width * 0.5 - 2.2
	var x1 := x0 + 4.4
	for f in range(1, lot.floors):
		var y := BASE + (f - 1) * lot.floor + 0.7
		var iron := Color(0.05, 0.045, 0.045) * (_on_wall(lot.side, lot.distance(x0), y) + Color(0.04, 0.04, 0.05))
		walls.block(at, Vector3(x0, y, 0), Vector3(x1, y + 0.07, 1.1), iron)
		fence.quad(at * Vector3(x0, y, 1.1), at * Vector3(x1, y, 1.1), at * Vector3(x1, y + 0.95, 1.1), at * Vector3(x0, y + 0.95, 1.1), Vector4(0, 0.95, 4.4, 0), iron)
		if f < lot.floors - 1:
			var s := 1.0 if f % 2 else -1.0
			var low := (x0 + x1) / 2.0 - s * 1.5
			var high := (x0 + x1) / 2.0 + s * 1.5
			for z: float in [0.55, 0.95]:
				var a := at * Vector3(low, y, z)
				var c := at * Vector3(high, y + lot.floor, z)
				walls.quad(a, a + Vector3.UP * 0.22, c + Vector3.UP * 0.22, c, StreetBatch.WHOLE, iron)
				walls.quad(a + Vector3.UP * 0.22, a, c, c + Vector3.UP * 0.22, StreetBatch.WHOLE, iron)


# ---- 길 위의 불빛 ----

func _lantern(at: Transform3D, r: float, light: Color, distance: float) -> void:
	for turn: float in [0.0, PI / 2.0, PI, -PI / 2.0]:
		_part("bulb", distance).pane(at * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO), Vector4(-r, -r * 0.9, r, r * 0.9), 0.0, StreetBatch.WHOLE, light, Vector4(1, 0, 0, 0))


## 길 위를 가로지르는 불빛 줄. 도시마다 다르다: 청사초롱, 붉은 등, 얼음빛 물결, 노란 알전구, 금빛 장막, 흰 날개, 종이등.
func _hang_strings() -> void:
	var s := 40.0
	while s < _course.length - 40.0:
		var kind: String = _look(s)["string"]
		var gap: float = {"lantern": 40.0, "ice": 34.0, "gold": 38.0, "angel": 42.0}.get(kind, 46.0)
		if kind == "" or not _clear(s, 9.0) or crosswalks.any(func(x: float) -> bool: return absf(x - s) < 12.0):
			s += 6.0
			continue
		_string(s, kind)
		s += gap


func _string(s: float, kind: String) -> void:
	var at := _upright(s, 0.0)
	var bulbs := _part("bulb", s)
	var wires := _part("wall", s)
	var w := front - 0.2
	var sag := 1.5
	var high := 9.6
	var count := {"silk": 12, "lantern": 12, "ice": 44, "warm": 30, "gold": 40, "angel": 36, "paper": 14}[kind] as int
	var last := Vector3(-w, high, 0)
	for n in range(1, count + 1):
		var t := n / float(count)
		var x := lerpf(-w, w, t)
		var y := high - sag * (1.0 - pow(absf(t * 2.0 - 1.0), 2.0))
		if kind == "angel":  # 가운데가 솟은 날개
			y = high - 2.4 * absf(sin(t * TAU)) - 0.4
		var p := Vector3(x, y, 0)
		for turn: float in [1.0, -1.0]:
			wires.quad(at * (last if turn > 0.0 else p), at * (p if turn > 0.0 else last), at * ((p if turn > 0.0 else last) + Vector3.UP * 0.035), at * ((last if turn > 0.0 else p) + Vector3.UP * 0.035), StreetBatch.WHOLE, Color(0.012, 0.012, 0.014))
		last = p
		if n == count:
			break
		var me := at.translated_local(p)
		match kind:
			"silk": _orb(bulbs, me.translated_local(Vector3(0, -0.5, 0)), 0.34, 0.44, [Color(1.0, 0.09, 0.05) * 2.4, Color(0.05, 0.22, 1.0) * 2.4][n % 2])
			"lantern": _orb(bulbs, me.translated_local(Vector3(0, -0.6, 0)), 0.52, 0.46, Color(1.0, 0.085, 0.03) * 2.6)
			"paper": _orb(bulbs, me.translated_local(Vector3(0, -0.5, 0)), 0.32, 0.42, [Color(1.0, 0.62, 0.34) * 1.9, Color(1.0, 0.30, 0.46) * 2.0][n % 2])
			"warm": _orb(bulbs, me, 0.10, 0.12, Color(1.0, 0.66, 0.28) * 6.0)
			"ice":  # 물결치며 드리운 푸른 빛줄기
				var long := 0.7 + 1.3 * absf(sin(n * 0.61))
				_bar(bulbs, me, 0.03, long, (Color(0.34, 0.62, 1.0) if n % 3 else Color(0.9, 0.96, 1.0)) * 3.6)
				_orb(bulbs, me.translated_local(Vector3(0, -long, 0)), 0.09, 0.09, Color(0.9, 0.97, 1.0) * 6.0)
			"gold":
				_bar(bulbs, me, 0.028, 0.45 + 1.5 * (1.0 - absf(t * 2.0 - 1.0)), Color(1.0, 0.66, 0.26) * 3.4)
			"angel":
				_bar(bulbs, me, 0.035, 0.35 + 0.9 * absf(sin(t * TAU)), Color(0.94, 0.95, 1.0) * 3.0)
	var tint: Color = {"silk": Color(0.30, 0.10, 0.16), "lantern": Color(0.42, 0.06, 0.03), "ice": Color(0.10, 0.18, 0.32), "warm": Color(0.26, 0.16, 0.06), "gold": Color(0.30, 0.19, 0.07), "angel": Color(0.20, 0.20, 0.24), "paper": Color(0.30, 0.15, 0.13)}[kind]
	_part("halo", s).pane(at, Vector4(-w, high - 5.4, w, high + 2.4), 0.05, Vector4(-w, 3.9, w, -3.9), tint * 0.22, Vector4(w - 4.0, 0.3, 3.6, 0))


func _orb(b: StreetBatch, at: Transform3D, rx: float, ry: float, light: Color) -> void:
	for turn: float in [0.0, PI]:
		b.pane(at * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO), Vector4(-rx, -ry, rx, ry), 0.0, StreetBatch.WHOLE, light, Vector4(1, 0, 0, 0))


func _bar(b: StreetBatch, at: Transform3D, half: float, long: float, light: Color) -> void:
	for turn: float in [0.0, PI]:
		b.pane(at * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO), Vector4(-half, -long, half, 0), 0.0, StreetBatch.WHOLE, light)


## 런던의 공중전화와 이층 버스, 뉴욕의 노란 차.
func _street_props() -> void:
	for k: int in [5, 6]:
		var s := k * SPAN + 70.0
		var side := 1.0
		while s < (k + 1) * SPAN - 30.0:
			var busy := not _clear(s, 9.0) or crosswalks.any(func(x: float) -> bool: return absf(x - s) < 9.0) or bus_stops.any(func(b: Array) -> bool: return absf(b[0] - s) < 9.0)
			if busy:
				s += 7.0
				continue
			var b := MeshBatch.new()
			var at := _upright(s, side * 11.6)
			at.origin += Vector3.UP * kerb
			if side > 0.0:  # 길 왼쪽은 마주 오는 쪽을 보고 선다
				at.basis = at.basis * Basis(Vector3.UP, PI)
			if k == 6:
				WorldLandmarks.yellow_cab(b, at)
			elif int(s / 10.0) % 2:
				WorldLandmarks.double_decker(b, at)
			else:
				for n in 3:
					WorldLandmarks.phone_box(b, _upright(s + n * 1.7, side * 12.6).translated(Vector3.UP * kerb))
			_raise(b, 320.0)
			s += 74.0
			side = -side


# ---- 명소 ----

## 명소는 그 도시의 빈터 안에서만 자리를 바꾼다.
func _deal() -> Array:
	var order: Array = []
	for spots: Array in SPOTS:
		var first := order.size()
		order.append_array(_shuffled(range(first, first + spots.size())))
	return order


func _raise(b: MeshBatch, seen_from: float) -> void:
	var node := b.commit(_parent, StreetArt.mass())
	node.layers = 1 | StreetMirror.SEEN
	node.visibility_range_end = seen_from


func _stage(draw: Callable) -> Callable:
	return func(at: Transform3D) -> void:
		var b := MeshBatch.new()
		draw.call(b, at)
		_raise(b, 620.0)


func _korean(draw: Callable) -> Callable:
	return _stage(func(b: MeshBatch, at: Transform3D) -> void: _floodlit(b, draw.bind(b, at)))


func _landmarks() -> Array:
	return [
		["숭례문 (남대문)", 18.0, _korean(func(b: MeshBatch, at: Transform3D) -> void: KoreaLandmarks.south_gate(b, at, 34.0))],
		["광화문", 16.0, _korean(func(b: MeshBatch, at: Transform3D) -> void: KoreaLandmarks.palace_gate(b, at, 38.0, 3))],
		["독립문", 9.0, _korean(KoreaLandmarks.independence_gate)],
		["예원", 13.0, _stage(WorldLandmarks.yu_garden)],
		["와이탄 시계탑", 14.0, _stage(WorldLandmarks.bund_clock)],
		["상하이 패루", 9.0, _stage(WorldLandmarks.paifang)],
		["성 바실리 대성당", 18.0, _stage(WorldLandmarks.saint_basil)],
		["볼쇼이 극장", 17.0, _stage(WorldLandmarks.bolshoi)],
		["크렘린 스파스카야 탑", 12.0, _stage(WorldLandmarks.kremlin)],
		["콜로세움", 20.5, _stage(WorldLandmarks.colosseum)],
		["판테온", 18.0, _stage(WorldLandmarks.pantheon)],
		["트레비 분수", 16.0, _stage(WorldLandmarks.trevi)],
		["에투알 개선문", 15.0, _stage(WorldLandmarks.arc_de_triomphe)],
		["루브르 피라미드", 19.0, _stage(WorldLandmarks.louvre)],
		["노트르담 대성당", 15.0, _stage(WorldLandmarks.notre_dame)],
		["타워 브리지", 18.0, _stage(WorldLandmarks.tower_bridge)],
		["런던 아이", 12.0, _stage(WorldLandmarks.london_eye)],
		["트래펄가 광장", 17.0, _stage(WorldLandmarks.trafalgar)],
		["자유의 여신상", 16.0, _stage(WorldLandmarks.liberty)],
		["브루클린 다리", 17.0, _stage(WorldLandmarks.brooklyn_bridge)],
		["플랫아이언 빌딩", 16.0, _stage(WorldLandmarks.flatiron)],
		["그리피스 천문대", 16.0, _stage(WorldLandmarks.observatory)],
		["산타모니카 부두", 13.0, _stage(WorldLandmarks.pier)],
		["할리우드 볼", 14.0, _stage(WorldLandmarks.music_bowl)],
		["센소지 가미나리몬", 11.0, _stage(WorldLandmarks.thunder_gate)],
		["센소지 오층탑", 12.0, _stage(WorldLandmarks.pagoda)],
		["도쿄역", 12.0, _stage(WorldLandmarks.tokyo_station)],
		["보름달 광장", 8.0, _moon_square],
	]


## 길이 꺾이는 곳 너머, 달리는 차의 정면에 높이 솟은 명소. [이름, 직선의 끝, 앞으로, 왼쪽(-)이나 오른쪽(+)으로, 반지름, 만드는 함수].
func _raise_heroes() -> void:
	var list := [
		["남산서울타워", 1580.0, 180.0, -20.0, 80.0, _namsan],
		["동방명주", 2756.0, 120.0, 14.0, 32.0, WorldLandmarks.oriental_pearl],
		["상하이타워", 2756.0, 200.0, -62.0, 24.0, WorldLandmarks.twisted_tower],
		["상하이 세계금융센터", 2756.0, 230.0, 84.0, 24.0, WorldLandmarks.opener_tower],
		["모스크바 국립대학교", 4705.0, 110.0, 0.0, 50.0, WorldLandmarks.stalin_tower],
		["성 베드로 대성당", 6788.0, 110.0, 0.0, 50.0, WorldLandmarks.saint_peter],
		["에펠탑", 8748.0, 96.0, 0.0, 34.0, WorldLandmarks.eiffel],
		["빅벤", 10590.0, 78.0, -6.0, 16.0, WorldLandmarks.big_ben],
		["더 샤드", 11761.0, 120.0, 0.0, 26.0, WorldLandmarks.shard],
		["원 월드 트레이드 센터", 12420.0, 130.0, 0.0, 28.0, WorldLandmarks.prism_tower],
		["엠파이어 스테이트 빌딩", 13400.0, 105.0, 0.0, 36.0, WorldLandmarks.empire_state],
		["크라이슬러 빌딩", 13623.0, 100.0, 0.0, 24.0, WorldLandmarks.sunburst_tower],
		["할리우드 사인", 14858.0, 210.0, 0.0, 150.0, WorldLandmarks.hill_letters],
		["로스앤젤레스 시청", 15890.0, 96.0, 0.0, 34.0, WorldLandmarks.city_hall],
		["도쿄타워", 16650.0, 100.0, 0.0, 26.0, WorldLandmarks.tokyo_tower],
		["도쿄 스카이트리", 17615.0, 140.0, 0.0, 16.0, WorldLandmarks.sky_tree],
		["롯데월드타워", 18373.0, 210.0, 0.0, 36.0, _lotte],
	]
	for hero: Array in list:
		var road := _course.place(hero[1], 0.0)
		var ahead: float = hero[2]
		var at := road.translated_local(Vector3(hero[3], 0, -ahead))
		while not _far_from_road(at.origin, hero[4] + 34.0) and ahead < 480.0:
			ahead += 8.0
			at = road.translated_local(Vector3(hero[3], 0, -ahead))
		var b := MeshBatch.new()
		hero[5].call(b, at)
		_raise(b, 1500.0)
		_heroes.append([at.origin, hero[4], hero[1], hero[0]])


func _namsan(b: MeshBatch, at: Transform3D) -> void:
	b.finish = Vector2(9, 0.16)
	KoreaProps.round_hill(b, at.origin, Vector2(86, 78), 58.0, Color("46584a"), _rng)
	b.finish = Vector2(9, 1.25)
	KoreaLandmarks.namsan_tower(b, at.origin + Vector3.UP * 56.0)
	b.finish = Vector2(11, 2.2)
	for y: float in [106.0, 112.6]:
		WorldLandmarks._turn(b, Transform3D(Basis.IDENTITY, at.origin), Vector3.ZERO, [[y, 9.95], [y + 0.9, 9.95]], 20, Color("5fe0ff"))


func _lotte(b: MeshBatch, at: Transform3D) -> void:
	b.finish = Vector2(9, 0.9)
	KoreaLandmarks.lotte_tower(b, at.origin)


## 도시마다 키가 다른 먼 건물. 길 끝의 명소를 가리지 않는다.
func _skyline() -> void:
	for k in 10:
		var high: Array = CITIES[k % 9]["high"]
		var count: int = high[2] if k < 9 else 16
		for n in count:
			var s := k * SPAN + _rng.randf() * (SPAN if k < 9 else _course.length - 9.0 * SPAN)
			var half := Vector3(_rng.randf_range(9.0, 15.0), 0, _rng.randf_range(9.0, 15.0))
			var p := _course.place(s, (1.0 if n % 2 else -1.0) * (66.0 + 190.0 * pow(_rng.randf(), 1.4))).origin
			if not _far_from_road(p, 62.0) or _hides_hero(p):
				continue
			var tall := Vector3.UP * lerpf(high[0], high[1], pow(_rng.randf(), 1.7))
			var tone := Color(0.0045, 0.0042, 0.0075) * _rng.randf_range(0.8, 1.6)
			var at := Transform3D(Basis(Vector3.UP, _course.headings[_course.index_at(s)]), p)
			var towers := _part("tower", s)
			towers.block(at, -half, half + tall, tone, Vector4(StreetArt.Wall.FAR, _rng.randf(), 0, 0))
			if high[1] > 100.0 and tall.y > 60.0:  # 물러난 윗부분
				towers.block(at, -half * 0.6 + tall, half * 0.6 + tall * 1.18, tone, Vector4(StreetArt.Wall.FAR, _rng.randf(), 0, 0))


func _hides_hero(p: Vector3) -> bool:
	for hero: Array in _heroes:
		var road := _course.place(hero[2], 0.0)
		var flat := Vector2(p.x - hero[0].x, p.z - hero[0].z).length()
		var local := road.affine_inverse() * p
		if flat < hero[1] + 26.0 or (absf(local.x) < hero[1] + 30.0 and local.z < 10.0 and local.z > -hero[0].distance_to(road.origin)):
			return true
	return false
