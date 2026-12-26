class_name Rivals
extends Node3D
## 상대 차량 14대. 물리 없이 중심선을 따라 움직이고, 플레이어와 닿으면 서로 살짝 밀린다.
## 앞에 있는 차일수록 빨라서 자기들끼리는 부딪히지 않는다.

signal bumped(strength: float)

const COUNT := 14
const FIRST_GAP := 24.0
const GAP := 17.0
const BACK_GAP := 8.5
const SLOWEST := 0.74
const FASTEST := 0.93
## 보통 길에서 출발선부터 결승선까지의 거리.
const USUAL_RUN := 2400.0
const LANE_LIMIT := 4.0
const LENGTH := 4.0
const WIDTH := 1.8
const PAINTS: Array[Color] = [Color("d9432f"), Color("2f6fd0"), Color("f0b323"), Color("2f9e63"), Color("e8e8e4"), Color("7a4bb0"), Color("e06a9a")]


class Rival:
	var distance := 0.0
	var speed := 0.0
	var lane := 0.0
	var lane_target := 0.0
	var pace := 1.0
	var avoiding := 0.0
	var node: Node3D
	var dust: GPUParticles3D
	var dust_surface := ""


var course: Course
var car: Vehicle
var list: Array[Rival] = []
var running := false
## 0이면 타임어택처럼 혼자 달린다.
var count := COUNT
## 출발 순위. 앞선 코스의 결과가 다음 코스로 이어진다.
var start_place := COUNT + 1
var player := Vector2.ZERO  # (거리, 왼쪽 offset)

var _index := -1
var _profile := PackedFloat32Array()


func _ready() -> void:
	_profile = course.speed_profile(7.0)
	var styles := CarModel.STYLES.keys()
	for i in count:
		var r := Rival.new()
		r.node = CarModel.build_static(PAINTS[i % PAINTS.size()], Color.WHITE if i % 2 == 0 else Color("25282e"), styles[(i * 2) % styles.size()])
		add_child(r.node)
		r.dust = CarEffects.make_dust(r.node, 26)
		r.dust.position = Vector3(0, 0.2, 1.6)
		r.dust.emitting = false
		list.append(r)
	reset()


func reset() -> void:
	running = false
	_index = course.nearest(car.global_position)
	_locate_player()
	var behind := COUNT + 1 - start_place
	for i in count:
		var r := list[i]
		if i < behind:
			r.distance = maxf(course.start_distance - BACK_GAP * (behind - i), 4.0)
		else:
			r.distance = course.start_distance + FIRST_GAP + GAP * (i - behind)
		r.speed = 0.0
		r.lane = 2.4 if i % 2 == 0 else -2.4
		r.lane_target = r.lane
		r.avoiding = 0.0
		r.pace = lerpf(SLOWEST, FASTEST, i / float(COUNT - 1)) * _long_road_pace(FIRST_GAP + GAP * i)
		_place(r)
		r.node.reset_physics_interpolation()


## 긴 길에서는 앞차와의 처음 간격이 금세 줄어 모두 따라잡게 된다. 앞에 선 차일수록 그만큼 더 빨리 달리게 해서
## 같은 실력이면 길이가 달라도 비슷한 순위로 들어오게 한다. 보통 길에서는 1이다.
func _long_road_pace(gap: float) -> float:
	var run := maxf(course.finish - course.start_distance, USUAL_RUN)
	return (1.0 - gap / run) / (1.0 - gap / USUAL_RUN)


## 플레이어의 현재 순위. 1이 선두.
func player_position() -> int:
	var ahead := 0
	for r in list:
		ahead += int(r.distance > player.x)
	return ahead + 1


func _physics_process(dt: float) -> void:
	_locate_player()
	if not running:
		return
	for i in list.size():
		var r := list[i]
		if r.distance >= course.length - 6.0:
			continue
		var target := _profile[course.index_at(r.distance)] * r.pace
		var gap := r.distance - player.x
		var side_gap := r.lane - player.y
		var in_line := absf(side_gap) < WIDTH + 0.5
		if in_line and gap > 0.0 and gap < 22.0 and car.forward_speed > r.speed:
			_make_room(r)
		elif in_line and gap < 0.0 and gap > -20.0 and r.speed > car.forward_speed:
			_make_room(r)
			if gap > -LENGTH - 2.0:
				target = minf(target, maxf(car.forward_speed, 3.0))
		r.avoiding -= dt
		if r.avoiding <= 0.0:
			r.lane_target = 2.4 * sin(r.distance * 0.008 + i * 2.1)
		r.speed = move_toward(r.speed, target, (8.0 if target > r.speed else 11.0) * dt)
		r.lane = move_toward(r.lane, r.lane_target, 3.2 * dt)
		r.distance += r.speed * dt
		_touch(r)
		_place(r)


func _locate_player() -> void:
	_index = course.nearest(car.global_position, _index)
	player = course.locate(car.global_position, _index)


## 플레이어에게서 먼 쪽 차선으로 비켜 준다.
func _make_room(r: Rival) -> void:
	r.avoiding = 1.2
	r.lane_target = -LANE_LIMIT if player.y > 0.0 else LANE_LIMIT


func _touch(r: Rival) -> void:
	var along := r.distance - player.x
	var across := r.lane - player.y
	if absf(along) >= LENGTH or absf(across) >= WIDTH:
		return
	var away := signf(across) if absf(across) > 0.05 else (1.0 if r.lane <= 0.0 else -1.0)
	var left := Course.direction(course.headings[_index] + PI / 2.0)
	var forward := Course.direction(course.headings[_index])
	r.lane = clampf(r.lane + away * 0.06, -LANE_LIMIT, LANE_LIMIT)
	r.lane_target = away * LANE_LIMIT
	r.avoiding = 1.2
	# 옆으로는 약하게 밀고, 뒤에서 받으면 앞차 속도 근처까지만 늦춘다. 멈춰 서는 일은 없다.
	var side_speed := car.linear_velocity.dot(left) * away
	if side_speed > -1.5:
		car.linear_velocity -= left * away * minf(side_speed + 1.5, 0.35)
	var closing := car.linear_velocity.dot(forward) - r.speed
	if along > LENGTH * 0.55 and closing > 0.0:
		car.linear_velocity -= forward * closing * 0.25
		r.speed += closing * 0.2
	bumped.emit(clampf(absf(closing) / 15.0, 0.1, 1.0))


func _place(r: Rival) -> void:
	var xf := course.place(r.distance, r.lane)
	var bend := course.curvature[course.index_at(r.distance + 6.0)] * r.speed * r.speed
	var loose := 0.0 if course.surfaces[course.index_at(r.distance)] == "asphalt" else 1.0
	var slide := clampf(bend * 0.035, -0.4, 0.4) * loose
	var previous := r.node.rotation.y
	xf.basis = xf.basis * Basis(Vector3.UP, slide)
	r.node.transform = xf
	_raise_dust(r)
	r.node.rotation.y = lerp_angle(previous, r.node.rotation.y, 0.08) if running else r.node.rotation.y


func _raise_dust(r: Rival) -> void:
	var surface := course.surfaces[course.index_at(r.distance)]
	r.dust.emitting = (surface != "asphalt" or Daylight.is_wet()) and r.speed > 8.0 and absf(r.distance - player.x) < 130.0
	if surface != r.dust_surface:
		r.dust_surface = surface
		r.dust.amount_ratio = CarEffects.dust_look(surface)[1]
		(r.dust.process_material as ParticleProcessMaterial).color = CarEffects.dust_look(surface)[0]
