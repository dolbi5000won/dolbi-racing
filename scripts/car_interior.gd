class_name CarInterior
extends Node3D
## 운전석에서 본 실내. 창틀은 CarModel과 같은 점을 쓰므로 차마다 밖에서 본 모양과 맞는다.
## 핸들과 계기 바늘만 움직이고, 나머지는 한 덩어리다.

const DRIVER_X := -0.33
const FLOOR_Y := -0.16
const DIAL := 0.058
const DIAL_KMH := 200.0
## 앞바퀴가 1도 꺾일 때 핸들이 도는 정도.
const WHEEL_RATIO := 9.0

const DASH := [Color("3a3b40"), Vector2(5, 0)]
const PANEL := [Color("565860"), Vector2(5, 0)]
const LINING := [Color("b3ada0"), Vector2(5, 0)]
const PILLAR := [Color("77777a"), Vector2(5, 0)]
const CARPET := [Color("2c2c2f"), Vector2(5, 0)]
const CLOTH := [Color("62646d"), Vector2(5, 0)]
const STRIPE := [Color("e8e8e8"), Vector2(5, 2)]
const FACE := [Color("0a0b0d"), Vector2(5, 0)]
const INK := [Color("f3efe0"), Vector2(0, 3)]
const NEEDLE := [Color("ff4a2a"), Vector2(0, 3)]
const RIM := [Color("2b2826"), Vector2(5, 0)]
const STONE := [Color("8b8c8e"), Vector2(5, 0)]

static var _meshes := {}

var car: Vehicle
var style := "hatch"
var paint: Material
var _wheel: MeshInstance3D
var _speed: MeshInstance3D
var _revs: MeshInstance3D
var _wheel_at: Transform3D
var glass := Windshield.new()


## 운전자의 눈 위치.
static func eye(of: String) -> Vector3:
	var look: Dictionary = CarModel.STYLES[of]
	var low: Vector3 = look["base"][0]
	return Vector3(DRIVER_X, minf(look["roof"][1].y - 0.21, low.y + 0.33), low.z + 1.02)


func _ready() -> void:
	_part(_cached("cabin_" + style, _build.bind(style)))
	_wheel = _part(_cached("wheel", _steering_wheel))
	_speed = _part(_cached("needle", _needle))
	_revs = _part(_cached("needle", _needle))
	_wheel_at = _wheel_place(style)
	glass.paint = paint
	glass.style = style
	add_child(glass)
	_physics_process(0.0)


func _part(mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _physics_process(_dt: float) -> void:
	_wheel.transform = _wheel_at * Transform3D(Basis(Vector3.BACK, wheel_turn()), Vector3.ZERO)
	_speed.transform = _dial_place(style, -1.0) * _pointing(absf(car.forward_speed) * 3.6 / DIAL_KMH)
	_revs.transform = _dial_place(style, 1.0) * _pointing(0.1 + car.revs() * 0.75)


## 핸들이 돌아간 각도. 왼쪽이 +이다.
func wheel_turn() -> float:
	return -car.front_angle * WHEEL_RATIO


static func _pointing(t: float) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, _dial_angle(clampf(t, 0.0, 1.0))), Vector3(0, 0, 0.006))


static func _dial_angle(t: float) -> float:
	return deg_to_rad(lerpf(225.0, -45.0, t))


static func _dash_y(of: String) -> float:
	return CarModel.STYLES[of]["base"][0].y + 0.015


## 눈이 높은 차는 핸들과 계기판도 올려, 어느 차에서나 핸들 사이로 계기가 보이게 한다.
static func _lift(of: String) -> float:
	return eye(of).y - _dash_y(of) - 0.245


static func _wheel_place(of: String) -> Transform3D:
	var e := eye(of)
	return Transform3D(Basis(Vector3.RIGHT, -0.38), Vector3(DRIVER_X, _dash_y(of) - 0.036 + _lift(of), e.z - 0.46))


static func _dial_place(of: String, side: float) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -0.28), Vector3(DRIVER_X + side * 0.069, _dash_y(of) + 0.022 + _lift(of) * 0.8, eye(of).z - 0.585))


static func _cached(id: String, build: Callable) -> ArrayMesh:
	if not _meshes.has(id):
		var b := MeshBatch.new()
		build.call(b)
		_meshes[id] = b.to_mesh(null)
	return _meshes[id]


static func _ink(b: MeshBatch, ink: Array) -> Color:
	b.finish = ink[1]
	return ink[0]


static func _build(b: MeshBatch, of: String) -> void:
	CarModel.front_half(b, of, eye(of))
	var look: Dictionary = CarModel.STYLES[of]
	var base: Array = look["base"]
	var roof: Array = look["roof"]
	var m := Vector3(-1, 1, 1)
	_opening(b, base[0] * m, base[0], roof[0], roof[0] * m, 0.045)
	_opening(b, base[3] * m, base[3], roof[3], roof[3] * m, 0.06)
	for side: Vector3 in [Vector3.ONE, m]:
		for i in 3:
			_opening(b, base[i] * side, base[i + 1] * side, roof[i + 1] * side, roof[i] * side, 0.034)
		_door(b, base, side, look["doors"])
	_ceiling(b, roof, eye(of))
	_dashboard(b, of)
	_console(b, of)
	_seats(b, of)
	# 바닥과 뒷벽
	b.box(Transform3D(Basis.IDENTITY, Vector3(0, FLOOR_Y, 0.4)), Vector3(1.5, 0.02, 2.6), _ink(b, CARPET))
	var back: Vector3 = base[3]
	b.quad(back * m, back, Vector3(back.x, FLOOR_Y, back.z), Vector3(-back.x, FLOOR_Y, back.z), _ink(b, PANEL))


## 두께가 있는 창틀. a-b는 아래, c-d는 위. 유리는 끼우지 않아 밖이 그대로 보인다.
static func _opening(b: MeshBatch, a: Vector3, bb: Vector3, c: Vector3, d: Vector3, frame: float) -> void:
	var corners := [a, bb, c, d]
	var center := (a + bb + c + d) / 4.0
	var inward := (d - a).cross(bb - a).normalized()
	if inward.dot(Vector3(0, 0.55, 0.35) - center) < 0.0:
		inward = -inward
	var hole: Array[Vector3] = []
	for i in 4:
		var p: Vector3 = corners[i]
		hole.append(p + ((corners[(i + 1) % 4] - p).normalized() + (corners[(i + 3) % 4] - p).normalized()) * frame)
	var color := _ink(b, PILLAR)
	for i in 4:
		var j := (i + 1) % 4
		var thick := inward * 0.03
		b.quad(corners[i], corners[j], corners[j] + thick, corners[i] + thick, color)
		b.quad(corners[i] + thick, corners[j] + thick, hole[j] + thick, hole[i] + thick, color)
		b.quad(hole[i] + thick, hole[j] + thick, hole[j], hole[i], color.darkened(0.45))


static func _ceiling(b: MeshBatch, roof: Array, e: Vector3) -> void:
	var color := _ink(b, LINING)
	var down := Vector3(0, -0.012, 0)
	for i in 3:
		for k in 6:
			var u := k / 3.0 - 1.0
			var v := (k + 1) / 3.0 - 1.0
			var p: Array = []
			var n: Array = []
			for c: Vector2 in [Vector2(i, u), Vector2(i, v), Vector2(i + 1, v), Vector2(i + 1, u)]:
				var edge: Vector3 = roof[int(c.x)]
				p.append(Vector3(edge.x * c.y, edge.y + (0.025 * (1.0 - c.y * c.y) if c.x == 1.0 or c.x == 2.0 else 0.0), edge.z) + down)
				n.append(Vector3(c.y * 0.12, -1, 0).normalized())
			b.smooth_quad(p[0], p[1], p[2], p[3], n[0], n[1], n[2], n[3], color)
	# 햇빛 가리개와 룸미러
	var front: Vector3 = roof[0]
	for x: float in [-0.29, 0.29]:
		b.rounded_box(Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(x, front.y - 0.022, front.z + 0.12)), Vector3(0.40, 0.018, 0.15), 0.008, _ink(b, LINING).darkened(0.12))
	var at := Vector3(0, minf(front.y - 0.074, e.y + 0.10), front.z + 0.045)
	CarModel._rod(b, Vector3(0, front.y - 0.005, front.z + 0.02), at + Vector3(0, 0.01, -0.012), 0.008, DASH)
	var tilt := Transform3D(CarModel.mirror_basis(at, e), at)
	b.rounded_box(tilt, Vector3(0.205, 0.056, 0.022), 0.010, _ink(b, DASH))
	b.box(tilt.translated_local(Vector3(0, 0, 0.0115)), Vector3(0.190, 0.042, 0.002), _ink(b, CarModel.MIRROR))


static func _door(b: MeshBatch, base: Array, side: Vector3, doors: int) -> void:
	for i in 3:
		var p: Vector3 = base[i]
		var q: Vector3 = base[i + 1]
		var sill := Vector3(-0.065, -0.012, 0)
		var low := Vector3(-0.045, 0, 0)
		b.quad(p * side, q * side, (q + sill) * side, (p + sill) * side, _ink(b, DASH))
		var drop := func(v: Vector3, y: float) -> Vector3: return Vector3(v.x + low.x, y, v.z)
		b.quad((p + sill) * side, (q + sill) * side, drop.call(q, q.y - 0.10) * side, drop.call(p, p.y - 0.10) * side, _ink(b, PANEL))
		b.quad(drop.call(p, p.y - 0.10) * side, drop.call(q, q.y - 0.10) * side, drop.call(q, q.y - 0.22) * side, drop.call(p, p.y - 0.22) * side, _ink(b, STRIPE))
		b.quad(drop.call(p, p.y - 0.22) * side, drop.call(q, q.y - 0.22) * side, drop.call(q, FLOOR_Y) * side, drop.call(p, FLOOR_Y) * side, _ink(b, PANEL))
	# 팔걸이, 손잡이, 창문 돌리개
	for k in doors / 2:
		var at: Vector3 = (base[1] as Vector3) + Vector3(-0.085, -0.17, 0.10 + k * 0.78)
		b.rounded_box(Transform3D(Basis.IDENTITY, at * side), Vector3(0.075, 0.045, 0.40), 0.018, _ink(b, DASH))
		b.rounded_box(Transform3D(Basis.IDENTITY, (at + Vector3(0.025, 0.09, -0.14)) * side), Vector3(0.02, 0.022, 0.10), 0.007, _ink(b, CarModel.CHROME))
		var pivot := (at + Vector3(0.03, -0.07, -0.02)) * side
		var knob := pivot + Vector3(-0.03 * side.x, 0.05, 0.08)
		CarModel._rod(b, pivot, knob, 0.009, CarModel.CHROME)
		b.rounded_box(Transform3D(Basis.IDENTITY, knob + Vector3(-0.012 * side.x, 0, 0)), Vector3(0.04, 0.024, 0.024), 0.01, _ink(b, DASH))


## 옆으로 길게 뽑은 대시보드와 계기판, 라디오, 송풍구, 글러브 박스.
static func _dashboard(b: MeshBatch, of: String) -> void:
	var foot: Vector3 = CarModel.STYLES[of]["base"][0]
	var y := _dash_y(of)
	var face := eye(of).z - 0.60
	var half := foot.x + 0.01
	var line: Array[Vector2] = [Vector2(foot.z - 0.02, y - 0.03), Vector2(foot.z + 0.08, y - 0.005), Vector2(face - 0.07, y), Vector2(face - 0.025, y - 0.012),
		Vector2(face, y - 0.045), Vector2(face - 0.004, y - 0.13), Vector2(face - 0.03, y - 0.20), Vector2(face - 0.13, y - 0.25), Vector2(face - 0.16, FLOOR_Y)]
	var turn: Array[Vector3] = []
	for i in line.size():
		var along := line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
		turn.append(Vector3(0, along.x, -along.y).normalized())
	for i in line.size() - 1:
		var p := line[i]
		var q := line[i + 1]
		var color := _ink(b, STRIPE if i == 5 else DASH)
		b.smooth_quad(Vector3(-half, p.y, p.x), Vector3(half, p.y, p.x), Vector3(half, q.y, q.x), Vector3(-half, q.y, q.x), turn[i], turn[i], turn[i + 1], turn[i + 1], color)
	# 계기판
	var left := _dial_place(of, -1.0)
	var right := _dial_place(of, 1.0)
	var middle := left.interpolate_with(right, 0.5)
	b.rounded_box(middle.translated_local(Vector3(0, 0.0, -0.055)), Vector3(0.305, 0.150, 0.10), 0.03, _ink(b, DASH))
	b.rounded_box(middle.translated_local(Vector3(0, 0.074, 0.0)), Vector3(0.315, 0.016, 0.12), 0.007, _ink(b, DASH))
	_dial(b, left, 10, 2, 40, 1.0)
	_dial(b, right, 8, 1, 1, 0.85)
	# 가운데: 송풍구, 라디오, 단추
	for x: float in [-0.055, 0.055, 0.56, -0.60]:
		var at := Transform3D(Basis(Vector3.RIGHT, -0.10), Vector3(x + 0.03, y - 0.075, face + 0.002))
		b.rounded_box(at, Vector3(0.095, 0.050, 0.014), 0.006, _ink(b, CarModel.SEAM))
		for k in 3:
			b.box(at.translated_local(Vector3(0, -0.014 + k * 0.014, 0.007)), Vector3(0.082, 0.004, 0.006), _ink(b, PANEL))
	var radio := Transform3D(Basis(Vector3.RIGHT, 0.06), Vector3(0.03, y - 0.150, face + 0.002))
	b.rounded_box(radio, Vector3(0.215, 0.062, 0.018), 0.006, _ink(b, FACE))
	b.box(radio.translated_local(Vector3(0, 0.008, 0.0095)), Vector3(0.105, 0.024, 0.002), _ink(b, [Color("2f6f5a"), Vector2(0, 3)]))
	b.box(radio.translated_local(Vector3(0.018, 0.008, 0.011)), Vector3(0.002, 0.022, 0.002), _ink(b, NEEDLE))
	for k in 5:
		b.box(radio.translated_local(Vector3(-0.042 + k * 0.021, -0.018, 0.011)), Vector3(0.016, 0.008, 0.005), _ink(b, CarModel.STEEL))
	for x: float in [-0.085, 0.085]:
		b.lathe(radio * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(x, 0, 0.008)), [Vector2(0, 0.017), Vector2(0.014, 0.015), Vector2(0.015, 0.0)], 14, _ink(b, CarModel.CHROME))
	b.rounded_box(Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0.40, y - 0.165, face - 0.010)), Vector3(0.36, 0.085, 0.02), 0.008, _ink(b, PANEL))
	b.rounded_box(Transform3D(Basis.IDENTITY, Vector3(0.40, y - 0.138, face + 0.006)), Vector3(0.06, 0.012, 0.010), 0.004, _ink(b, CarModel.CHROME))
	_doll(b, Vector3(0.13, y + 0.001, face - 0.12))
	# 핸들 기둥과 방향 지시 레버
	var column := _wheel_place(of)
	b.lathe(column * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO), [Vector2(-0.22, 0.045), Vector2(-0.05, 0.040), Vector2(-0.05, 0.0)], 14, _ink(b, DASH))
	for s: float in [-1.0, 1.0]:
		CarModel._rod(b, column * Vector3(0.03 * s, 0, -0.07), column * Vector3(0.165 * s, 0.035, -0.055), 0.007, DASH)


## 눈금판. 숫자는 every번째 눈금마다 step씩 커진다. red부터는 빨간 눈금이다.
static func _dial(b: MeshBatch, at: Transform3D, ticks: int, every: int, step: int, red: float) -> void:
	var out := at * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO)
	b.lathe(out, [Vector2(0.0, DIAL), Vector2(0.0, 0.0)], 32, _ink(b, FACE))
	b.lathe(out, [Vector2(0.0, DIAL + 0.004), Vector2(0.007, DIAL + 0.003), Vector2(0.007, DIAL - 0.001), Vector2(0.0, DIAL - 0.001)], 32, _ink(b, CarModel.CHROME))
	for i in ticks * 2 + 1:
		var t := i / (ticks * 2.0)
		var way := Vector2.from_angle(_dial_angle(t))
		var big := i % 2 == 0
		var color := _ink(b, NEEDLE if t > red else INK)
		b.box(at * Transform3D(Basis(Vector3.BACK, way.angle()), Vector3(way.x, way.y, 0) * (DIAL * 0.91) + Vector3(0, 0, 0.001)),
			Vector3(DIAL * (0.13 if big else 0.07), 0.0016 if big else 0.0009, 0.001), color)
		if big and (i / 2) % every == 0:
			_number(b, at.translated_local(Vector3(way.x, way.y, 0) * (DIAL * 0.67) + Vector3(0, 0, 0.0012)), str(i / 2 / every * step), 0.0098, INK)


static func _number(b: MeshBatch, at: Transform3D, text: String, tall: float, ink: Array) -> void:
	var color := _ink(b, ink)
	var wide := tall * 0.55
	var pitch := wide * 1.5
	for i in text.length():
		var x := (i - (text.length() - 1) / 2.0) * pitch - wide / 2.0
		for stroke: Array in CarModel.DIGITS[text[i]]:
			for k in range(0, stroke.size() - 2, 2):
				var p := Vector2(x + float(stroke[k]) * wide, (float(stroke[k + 1]) - 0.5) * tall)
				var q := Vector2(x + float(stroke[k + 2]) * wide, (float(stroke[k + 3]) - 0.5) * tall)
				var half := (q - p).normalized() * tall * 0.07
				var over := half.orthogonal()
				var points := [p - half - over, q + half - over, q + half + over, p - half + over].map(func(v: Vector2) -> Vector3: return at * Vector3(v.x, v.y, 0))
				b.quad(points[0], points[1], points[2], points[3], color)


static func _needle(b: MeshBatch) -> void:
	b.box(Transform3D(Basis.IDENTITY, Vector3(DIAL * 0.36, 0, 0)), Vector3(DIAL * 0.98, 0.0026, 0.002), _ink(b, NEEDLE))
	b.lathe(Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO), [Vector2(-0.004, 0.009), Vector2(0.004, 0.008), Vector2(0.005, 0.0)], 14, _ink(b, DASH))


static func _steering_wheel(b: MeshBatch) -> void:
	var out := Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO)
	var ring: Array = []
	for i in 11:
		var a := -TAU * i / 10.0
		ring.append(Vector2(cos(a) * 0.0145, 0.172 + sin(a) * 0.0145))
	b.lathe(out, ring, 44, _ink(b, RIM))
	# 가운데를 알려 주는 띠
	b.rounded_box(Transform3D(Basis.IDENTITY, Vector3(0, 0.172, 0)), Vector3(0.022, 0.033, 0.033), 0.012, _ink(b, STRIPE))
	for a: float in [0.0, PI, -PI / 2.0]:
		var turn := Transform3D(Basis(Vector3.BACK, a), Vector3.ZERO)
		b.rounded_box(turn.translated_local(Vector3(0.10, 0, -0.012)), Vector3(0.15, 0.030, 0.007), 0.003, _ink(b, CarModel.STEEL))
	b.lathe(out, [Vector2(-0.035, 0.040), Vector2(0.002, 0.050), Vector2(0.012, 0.042), Vector2(0.016, 0.0)], 24, _ink(b, DASH))
	b.lathe(out, [Vector2(0.0135, 0.024), Vector2(0.018, 0.021), Vector2(0.019, 0.0)], 18, _ink(b, STRIPE))


## 변속 레버, 주차 브레이크, 컵 받침.
static func _console(b: MeshBatch, of: String) -> void:
	var z := eye(of).z
	b.rounded_box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.05, z - 0.12)), Vector3(0.19, 0.20, 0.95), 0.03, _ink(b, PANEL))
	var foot := Vector3(0.0, 0.05, z - 0.36)
	b.cone(foot, 0.05, 0.07, 14, _ink(b, CarModel.SEAM), 0.35)
	CarModel._rod(b, foot, foot + Vector3(0, 0.15, 0.02), 0.007, CarModel.CHROME)
	b.lathe(Transform3D(Basis(Vector3.BACK, PI / 2.0), foot + Vector3(0, 0.15, 0.02)), [Vector2(-0.024, 0.0), Vector2(-0.018, 0.017), Vector2(0.0, 0.024), Vector2(0.018, 0.017), Vector2(0.024, 0.0)], 16, _ink(b, STRIPE))
	CarModel._rod(b, Vector3(0.045, 0.05, z - 0.02), Vector3(0.045, 0.11, z - 0.22), 0.012, DASH)
	b.lathe(Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(-0.03, 0.045, z - 0.20)), [Vector2(0.0, 0.040), Vector2(0.012, 0.038), Vector2(0.012, 0.032), Vector2(0.006, 0.0)], 18, _ink(b, CarModel.SEAM))


static func _seats(b: MeshBatch, of: String) -> void:
	var e := eye(of)
	var top := e.y - 0.13
	for x: float in [-1.0, 1.0]:
		var at := Vector3(0.36 * x, 0, e.z)
		b.rounded_box(Transform3D(Basis(Vector3.RIGHT, 0.10), at + Vector3(0, -0.06, 0.02)), Vector3(0.44, 0.14, 0.50), 0.05, _ink(b, CLOTH))
		var lean := Transform3D(Basis(Vector3.RIGHT, 0.20), at + Vector3(0, (top - 0.02) / 2.0, 0.27))
		b.rounded_box(lean, Vector3(0.44, top + 0.06, 0.11), 0.045, _ink(b, CLOTH))
		b.rounded_box(lean.translated_local(Vector3(0, 0, -0.05)), Vector3(0.24, top - 0.06, 0.03), 0.012, _ink(b, STRIPE))
		for s: float in [-0.19, 0.19]:
			b.rounded_box(lean.translated_local(Vector3(s, -0.02, -0.055)), Vector3(0.07, top - 0.02, 0.08), 0.03, _ink(b, CLOTH))
		b.rounded_box(lean.translated_local(Vector3(0, top / 2.0 + 0.09, 0.0)), Vector3(0.25, 0.13, 0.08), 0.035, _ink(b, CLOTH))
	var bench := maxf(e.z + 0.95, 1.05)
	b.rounded_box(Transform3D(Basis.IDENTITY, Vector3(0, -0.04, bench - 0.20)), Vector3(1.20, 0.16, 0.45), 0.05, _ink(b, CLOTH))
	b.rounded_box(Transform3D(Basis(Vector3.RIGHT, 0.22), Vector3(0, top / 2.0, bench + 0.06)), Vector3(1.20, top + 0.02, 0.12), 0.045, _ink(b, CLOTH))


## 대시보드에 올려 둔 작은 돌하르방.
static func _doll(b: MeshBatch, at: Vector3) -> void:
	var up := Transform3D(Basis(Vector3.UP, -0.35) * Basis(Vector3.BACK, PI / 2.0), at)
	b.lathe(up, [Vector2(0.0, 0.0), Vector2(0.0, 0.021), Vector2(0.022, 0.023), Vector2(0.038, 0.017), Vector2(0.050, 0.019), Vector2(0.062, 0.017)], 16, _ink(b, STONE))
	b.lathe(up, [Vector2(0.060, 0.024), Vector2(0.065, 0.024), Vector2(0.068, 0.016), Vector2(0.080, 0.013), Vector2(0.084, 0.0)], 16, _ink(b, STONE).darkened(0.12))
	var front := Transform3D(Basis(Vector3.UP, -0.35), at)
	for x: float in [-0.0075, 0.0075]:
		b.rounded_box(front.translated_local(Vector3(x, 0.053, 0.017)), Vector3(0.008, 0.007, 0.006), 0.0025, _ink(b, STONE).darkened(0.35))
	b.rounded_box(front.translated_local(Vector3(0, 0.047, 0.019)), Vector3(0.006, 0.011, 0.007), 0.0025, _ink(b, STONE).lightened(0.12))
	for s: Vector2 in [Vector2(-0.006, 0.026), Vector2(0.006, 0.017)]:
		b.rounded_box(front.translated_local(Vector3(s.x, s.y, 0.021)), Vector3(0.022, 0.007, 0.007), 0.003, _ink(b, STONE).lightened(0.08))
