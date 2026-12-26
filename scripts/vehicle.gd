class_name Vehicle
extends RigidBody3D
## 강체 하나와 광선 바퀴 4개로 된 주행 모델.
## steer_input(+가 오른쪽), throttle, brake만 받고 화면과 소리는 전혀 모른다.
## slip_angle은 차 앞쪽이 진행 방향보다 왼쪽을 볼 때 +이다.

signal wall_hit(strength: float)

enum State { GRIP, DRIFT, ALIGN }

const LAYER_ROAD := 1
const LAYER_WALL := 2
const LAYER_CAR := 4

const WHEEL_RADIUS := 0.33
const REST_LENGTH := 0.35
const HALF_TRACK := 0.78
const HALF_BASE := 1.25
const HARDPOINT_Y := 0.05
## 서스펜션이 눌린 정지 높이보다 조금 위. 재출발할 때 덜컹거리지 않는다.
const SPAWN_HEIGHT := 0.53
const GRAVITY := 9.8
const TRIGGER_BUFFER := 0.25
const MAX_FRONT_ANGLE := deg_to_rad(45.0)
const MAX_YAW_ACCEL := 45.0
const WALL_COOLDOWN := 0.2
## 벽에 대고 달려도 이보다 느려지지는 않는다.
const WALL_MIN_SPEED := 5.0
## 단마다 낼 수 있는 속도. 최고 속도에 대한 비율이다.
const GEARS: Array[float] = [0.28, 0.46, 0.65, 0.85, 1.13]
const SHIFT_TIME := 0.12


class Wheel:
	var hardpoint: Vector3
	var is_front: bool
	var grounded := false
	var surface := ""
	var length := REST_LENGTH
	var load_n := 0.0
	var contact := Vector3.ZERO
	var normal := Vector3.UP


var steer_input := 0.0
var throttle := 0.0
var brake := 0.0
## 수동 변속. 알맞은 단을 쓰면 자동보다 조금 빠르고, 틀리면 느리다.
var manual := false
var gear := 0
## 드라이브 모드. 가속을 떼거나 제동해도 드리프트에 들어가지 않고, 자동 변속이 일찍 단을 올린다.
var relaxed := false

var wheels: Array[Wheel] = []
var state := State.GRIP
var slip_angle := 0.0
var forward_speed := 0.0
var front_angle := 0.0
var steer := 0.0

var _state_time := 0.0
var _trigger_time := 0.0
var _throttle_memory := 0.0
var _prev_brake := 0.0
var _prev_velocity := Vector3.ZERO
var _path_rate := 0.0
var _wall_timer := 0.0
var _shift_timer := 0.0
var _pending_spawn: Variant = null


func _init() -> void:
	for front: bool in [true, false]:
		for side: float in [-1.0, 1.0]:
			var w := Wheel.new()
			w.is_front = front
			w.hardpoint = Vector3(side * HALF_TRACK, HARDPOINT_Y, -HALF_BASE if front else HALF_BASE)
			wheels.append(w)


func _ready() -> void:
	mass = Tuning.car["mass"]
	collision_layer = LAYER_CAR
	collision_mask = LAYER_ROAD | LAYER_WALL
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.1, 0)
	inertia = Vector3(1900, 2000, 700)
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 8
	linear_damp_mode = DAMP_MODE_REPLACE
	angular_damp_mode = DAMP_MODE_REPLACE
	angular_damp = 0.5
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.0
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.7, 0.7, 3.9)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.25
	add_child(col)


## 차를 지정한 위치에 멈춘 상태로 놓는다.
func respawn(at: Transform3D) -> void:
	_pending_spawn = at
	global_transform = at
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	state = State.GRIP
	steer = 0.0
	gear = 0
	slip_angle = 0.0
	forward_speed = 0.0
	_trigger_time = 0.0
	_throttle_memory = 0.0
	_prev_velocity = Vector3.ZERO
	_path_rate = 0.0
	for w in wheels:
		w.grounded = false
	reset_physics_interpolation()


func is_drifting() -> bool:
	return state == State.DRIFT


func grounded_count() -> int:
	return wheels.reduce(func(n: int, w: Wheel) -> int: return n + int(w.grounded), 0)


## 닿아 있는 바퀴들의 노면 값 평균.
func surface_average(key: String) -> float:
	var total := 0.0
	var count := 0
	for w in wheels:
		if w.grounded:
			total += Tuning.surfaces[w.surface][key]
			count += 1
	return total / count if count > 0 else 0.0


func _physics_process(dt: float) -> void:
	var up := global_basis.y
	var fwd := -global_basis.z
	var right := global_basis.x
	forward_speed = linear_velocity.dot(fwd)
	var side_speed := linear_velocity.dot(right)
	var speed := Vector2(forward_speed, side_speed).length()
	slip_angle = atan2(side_speed, forward_speed) if speed > 3.0 and forward_speed > 0.0 else 0.0

	_measure_path_rate(dt)
	_cast_wheels(up)
	_update_gear(dt)
	steer = move_toward(steer, clampf(steer_input, -1.0, 1.0), Tuning.car["steer_response"] * dt)
	_update_drift_state(speed, dt)
	_update_front_angle(speed)
	for w in wheels:
		if w.grounded:
			_apply_wheel_forces(w, up, fwd, dt)
	if grounded_count() >= 2:
		_apply_yaw_assist(up, speed)
	_wall_timer = maxf(_wall_timer - dt, 0.0)


## 진행 방향 자체가 도는 속도. 차체 회전에서 이 값을 빼야 미끄럼각의 변화가 된다.
func _measure_path_rate(dt: float) -> void:
	var a := Vector2(_prev_velocity.x, -_prev_velocity.z)
	var b := Vector2(linear_velocity.x, -linear_velocity.z)
	var rate := 0.0
	if a.length() > 3.0 and b.length() > 3.0:
		rate = clampf(a.angle_to(b) / dt, -4.0, 4.0)
	_path_rate = lerpf(_path_rate, rate, 0.25)
	_prev_velocity = linear_velocity


## 수동일 때 한 단 올리거나(+1) 내린다(-1). 엔진이 넘치게 도는 저단으로는 내려가지 않는다.
func shift(step: int) -> void:
	var next := clampi(gear + step, 0, GEARS.size() - 1)
	if not manual or next == gear or (step < 0 and forward_speed > _gear_top(next) * 1.08):
		return
	gear = next
	_shift_timer = SHIFT_TIME


## 지금 단에서의 엔진 회전. 1이 한계다.
func revs() -> float:
	var low := _gear_top(gear - 1) * 0.6 if gear > 0 else 0.0
	return clampf((absf(forward_speed) - low) / (_gear_top(gear) - low), 0.0, 1.05)


func _gear_top(index: int) -> float:
	return GEARS[index] * Tuning.car["top_speed"]


func _update_gear(dt: float) -> void:
	_shift_timer = maxf(_shift_timer - dt, 0.0)
	if manual:
		return
	var early := 0.62 if relaxed else 1.0
	if gear < GEARS.size() - 1 and forward_speed > _gear_top(gear) * early:
		gear += 1
	elif gear > 0 and forward_speed < _gear_top(gear - 1) * 0.88 * early:
		gear -= 1


## 단에 따른 구동력 배율. 자동은 언제나 1이다.
func _gear_power() -> float:
	if not manual:
		return 1.0
	if _shift_timer > 0.0:
		return 0.0
	var use := forward_speed / _gear_top(gear)
	if use > 1.0:
		return 0.0
	if gear == 0 or use > 0.55:
		return 1.13
	return lerpf(0.25, 1.13, maxf(use, 0.0) / 0.55)


func _cast_wheels(up: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	for w in wheels:
		var from := global_transform * w.hardpoint
		var reach := REST_LENGTH + WHEEL_RADIUS
		var query := PhysicsRayQueryParameters3D.create(from, from - up * reach, LAYER_ROAD)
		var hit := space.intersect_ray(query)
		w.grounded = not hit.is_empty()
		if not w.grounded:
			w.length = REST_LENGTH
			w.load_n = 0.0
			continue
		w.contact = hit["position"]
		w.normal = hit["normal"]
		if w.normal.dot(up) < 0.0:
			w.normal = -w.normal
		w.surface = (hit["collider"] as Node).get_meta("surface")
		w.length = from.distance_to(w.contact) - WHEEL_RADIUS
		var compress_speed := -_velocity_at(from).dot(up)
		var force: float = Tuning.car["spring"] * (REST_LENGTH - w.length) + Tuning.car["damper"] * compress_speed
		w.load_n = clampf(force, 0.0, mass * GRAVITY)


func _update_drift_state(speed: float, dt: float) -> void:
	var d := Tuning.drift
	_state_time += dt
	_trigger_time = maxf(_trigger_time - dt, 0.0)
	# 가속을 "뗀 순간"을 잡기 위해 직전 가속량을 천천히 잊는다.
	_throttle_memory = maxf(throttle, _throttle_memory - 5.0 * dt)
	var lifted := _throttle_memory > 0.5 and throttle < 0.2
	var braked := brake > 0.3 and _prev_brake <= 0.3
	_prev_brake = brake
	if lifted or braked:
		_trigger_time = TRIGGER_BUFFER

	var steering: bool = absf(steer) > d["entry_steer"]
	match state:
		State.GRIP:
			var slid_out := absf(slip_angle) > deg_to_rad(14.0) and steering
			if not relaxed and speed > d["min_speed"] and grounded_count() >= 3 and steering and (_trigger_time > 0.0 or slid_out):
				_trigger_time = 0.0
				_set_state(State.DRIFT)
		State.DRIFT:
			if speed < d["min_speed"] * 0.55:
				_set_state(State.GRIP)
			elif absf(steer_input) < 0.12:
				_set_state(State.ALIGN)
		State.ALIGN:
			if absf(steer_input) > d["entry_steer"] and absf(slip_angle) > deg_to_rad(10.0):
				_set_state(State.DRIFT)
			elif absf(slip_angle) < deg_to_rad(3.0) or _state_time > 1.0:
				_set_state(State.GRIP)


func _set_state(next: State) -> void:
	state = next
	_state_time = 0.0


func _update_front_angle(speed: float) -> void:
	if state == State.GRIP:
		front_angle = steer * steer_limit(speed)
	else:
		# 앞바퀴를 진행 방향으로 돌려 주는 자동 반대 조향 위에 플레이어 조향을 더한다.
		front_angle = slip_angle * Tuning.drift["counter_steer"] + steer * deg_to_rad(12.0)
	front_angle = clampf(front_angle, -MAX_FRONT_ANGLE, MAX_FRONT_ANGLE)


## 접지 상태에서 핸들을 끝까지 꺾었을 때의 앞바퀴 각도. 빠를수록 작다.
func steer_limit(speed: float) -> float:
	var t := clampf(speed / Tuning.car["top_speed"], 0.0, 1.0)
	return deg_to_rad(lerpf(Tuning.car["steer_low_deg"], Tuning.car["steer_high_deg"], sqrt(t)))


func _apply_wheel_forces(w: Wheel, up: Vector3, fwd: Vector3, dt: float) -> void:
	var c := Tuning.car
	var s: Dictionary = Tuning.surfaces[w.surface]
	apply_force(w.normal * w.load_n, w.contact - global_position)

	var dir := fwd.rotated(up, -front_angle) if w.is_front else fwd
	dir = dir.slide(w.normal).normalized()
	var side := dir.cross(w.normal)
	var velocity := _velocity_at(w.contact)
	var v_long := velocity.dot(dir)
	var v_side := velocity.dot(side)
	var grip := Tuning.grip(w.surface)
	var max_force := grip * w.load_n
	# 한 프레임 안에 속도를 0 너머로 뒤집지 못하게 하는 상한. 정지 상태의 떨림을 막는다.
	var stop_force := mass * 0.25 / dt * 0.5

	var share: float = c["rear_drive"] * 0.5
	if w.is_front:
		share = (1.0 - c["rear_drive"]) * 0.5
	var force := 0.0
	var vmax: float = c["top_speed"] * s["top_speed"]
	if brake > 0.0 and v_long > 0.5:
		force -= brake * c["brake"] * mass * 0.25
	elif brake > 0.0 and throttle <= 0.0:
		force -= brake * c["accel"] * 0.6 * mass * share * clampf(1.0 + v_long / c["reverse_speed"], 0.0, 1.0)
	if throttle > 0.0:
		force += throttle * _gear_power() * c["accel"] * mass * share * (1.0 - pow(clampf(v_long / vmax, 0.0, 1.0), 3.0))
	force = clampf(force, -max_force, max_force * c["traction"])
	var used := minf(absf(force) / maxf(max_force, 1.0), 1.0)
	# 구름 저항과, 노면 최고 속도를 넘었을 때의 추가 저항.
	var resist := 0.35 + maxf(absf(v_long) - vmax, 0.0) * 1.2
	force -= signf(v_long) * minf(resist * mass * 0.25, absf(v_long) * stop_force)

	if not w.is_front:
		if state == State.DRIFT:
			var t := clampf(_state_time / Tuning.drift["entry_time"], 0.0, 1.0)
			max_force *= lerpf(Tuning.drift["entry_rear_grip"], Tuning.drift["hold_rear_grip"], t * t)
	max_force *= sqrt(maxf(1.0 - pow(used * c["force_coupling"], 2.0), 0.0))
	var slip := atan2(v_side, maxf(absf(v_long), 3.0))
	var lateral := Tire.lateral_force(max_force / maxf(w.load_n, 1.0), w.load_n, slip, deg_to_rad(s["slip_limit_deg"]))
	lateral = clampf(lateral, -absf(v_side) * stop_force, absf(v_side) * stop_force)

	# 힘을 무게중심 높이 쪽으로 올려 걸어, 차체가 살짝만 기울고 뒤집히지 않게 한다.
	var com := global_transform * center_of_mass
	var lift: float = (com - w.contact).dot(up) * (1.0 - c["body_roll"])
	apply_force(dir * force + side * lateral, w.contact + up * lift - global_position)


func _apply_yaw_assist(up: Vector3, speed: float) -> void:
	var yaw_rate := angular_velocity.dot(up)
	var accel := 0.0
	if state == State.GRIP:
		if speed < 2.0:
			return
		var grip := 0.0
		for w in wheels:
			grip += Tuning.grip(w.surface) / grounded_count() if w.grounded else 0.0
		var wanted := -forward_speed * tan(front_angle) / (HALF_BASE * 2.0)
		var limit := grip * GRAVITY / speed
		accel = 5.0 * (clampf(wanted, -limit, limit) - yaw_rate)
	else:
		var target := 0.0
		var response: float = 4.7 / Tuning.drift["align_time"]
		if state == State.DRIFT:
			var power := lerpf(Tuning.drift["angle_coast_deg"], Tuning.drift["angle_power_deg"], throttle)
			target = -steer * deg_to_rad(power)
			response = Tuning.drift["hold_response"]
		accel = response * response * (target - slip_angle) - 2.0 * response * (yaw_rate - _path_rate)
	accel = clampf(accel, -MAX_YAW_ACCEL, MAX_YAW_ACCEL)
	apply_torque(up * accel * inertia.y)


func _velocity_at(point: Vector3) -> Vector3:
	return linear_velocity + angular_velocity.cross(point - global_transform * center_of_mass)


## 벽에 닿으면 멈추지 않고 벽을 따라 미끄러지며 속도만 잃는다.
func _integrate_forces(body: PhysicsDirectBodyState3D) -> void:
	if _pending_spawn != null:
		body.transform = _pending_spawn
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		_pending_spawn = null
		return
	if _wall_timer > 0.0:
		return
	for i in body.get_contact_count():
		var normal := body.get_contact_local_normal(i)
		if absf(normal.y) > 0.5:
			continue
		normal.y = 0.0
		normal = normal.normalized()
		var before := _prev_velocity
		before.y = 0.0
		var speed := before.length()
		if speed < 2.0:
			return
		if before.dot(normal) > 0.0:
			normal = -normal
		var strength := -before.dot(normal) / speed
		var nose := -global_basis.z
		nose.y = 0.0  # 앞이 조금 들린 채 정면으로 박아도 위로 튀지 않게 한다
		var along := before.slide(normal)
		if along.length() < 0.1 * speed:
			along = nose.slide(normal)
		if along.length() < 0.01:
			along = normal.cross(Vector3.UP)
		var keep := lerpf(Tuning.car["wall_keep_graze"], Tuning.car["wall_keep_head_on"], strength)
		body.linear_velocity = along.normalized() * maxf(speed * keep, minf(speed, WALL_MIN_SPEED)) + normal * 1.5
		# 앞머리를 벽을 따라가는 쪽으로 돌려, 벽에 코를 박은 채 기어가지 않게 한다.
		var turn := Vector2(nose.x, nose.z).angle_to(Vector2(along.x, along.z))
		body.angular_velocity = Vector3.UP * (clampf(-turn * 3.0, -2.0, 2.0) if absf(turn) < PI / 2.0 else 0.0)
		_prev_velocity = body.linear_velocity
		_path_rate = 0.0
		_wall_timer = WALL_COOLDOWN
		_set_state(State.ALIGN)
		wall_hit.emit(strength)
		return
