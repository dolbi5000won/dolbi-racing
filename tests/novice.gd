class_name Novice
extends Node
## 서툰 사람 흉내. 자동 운전의 조작을 늦게 전하고, 가끔 엉뚱하게 꺾고, 막히면 후진한다.
## chaos를 켜면 아예 마구잡이로 조작한다.

var course: Course
var car: Vehicle
var race: Race
var delay := 0.2
var mistake_every := 7.0
var chaos := false
var luck := RandomNumberGenerator.new()
var walls := 0
var stuck_for := 0.0
var backing := 0.0

var _late: Array = []
var _mistake := 0.0
var _until_mistake := 5.0
var _hold := 0.0
var _keys := Vector3.ZERO


func _init() -> void:
	process_physics_priority = -9


func _ready() -> void:
	car.wall_hit.connect(func(_s: float) -> void: walls += 1)


func _physics_process(dt: float) -> void:
	if not race.can_drive():
		return
	if chaos:
		_hold -= dt
		if _hold <= 0.0:
			_hold = luck.randf_range(0.05, 1.8)
			_keys = Vector3([-1.0, 0.0, 1.0, luck.randf_range(-1, 1)][luck.randi() % 4], float(luck.randf() < 0.7), float(luck.randf() < 0.3))
			if car.manual and luck.randf() < 0.4:
				car.shift(1 if luck.randf() < 0.6 else -1)
		_press(_keys)
		return
	_late.append(Vector3(car.steer_input, car.throttle, car.brake))
	var now: Vector3 = _late.pop_front() if _late.size() > delay * 120.0 else Vector3.ZERO
	_until_mistake -= dt
	if _until_mistake <= 0.0:
		_until_mistake = luck.randf_range(0.5, 1.5) * mistake_every
		_mistake = luck.randf_range(0.2, 0.7)
	_mistake -= dt
	if _mistake > 0.0:
		now = Vector3(-signf(now.x + 0.001), 1.0, 0.0)
	# 벽을 보고 섰거나 거꾸로 섰으면 사람처럼 후진하며 돌린다.
	var i := course.nearest(car.global_position, course.index_at(race.rivals.player.x))
	var off := angle_difference(course.headings[i], car.global_rotation.y)
	stuck_for = stuck_for + dt if car.linear_velocity.length() < 1.5 else 0.0
	backing -= dt
	if stuck_for > 0.8 and backing < -1.0:
		backing = 1.3
	if backing > 0.0:
		now = Vector3(-signf(off), 0.0, 1.0)
	elif absf(off) > 1.4:
		now = Vector3(signf(off), 0.6, 0.0)
	_press(now)


func _press(keys: Vector3) -> void:
	car.steer_input = keys.x
	car.throttle = keys.y
	car.brake = keys.z
