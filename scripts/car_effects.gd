class_name CarEffects
extends Node3D
## 흙먼지와 바퀴 자국. 눈길에서는 눈보라와, 트레드 무늬가 찍힌 자국을 남긴다.

const MARKS := 900
const MARK_STEP := 0.45
const DUST := {"asphalt": "d9d9d9", "dirt": "d9a565", "gravel": "c2bcae", "salt": "cfe0e8", "mud": "7d6044", "snow": "f4f7ff", "ice": "dfeaf4"}
const DUST_AMOUNT := {"asphalt": 0.0, "dirt": 1.0, "gravel": 0.9, "salt": 0.7, "mud": 0.8, "snow": 1.0, "ice": 0.25}

var car: Vehicle


## 노면에서 이는 것의 [색, 양]. 비가 오면 먼지 대신 물보라가 인다.
static func dust_look(surface: String) -> Array:
	if Daylight.is_wet():
		var spray := Color("c3ced6").lerp(Color(str(DUST[surface])), 0.0 if surface == "asphalt" else 0.35)
		spray *= Daylight.tint().lerp(Color.WHITE, 0.25 if Daylight.is_dark() else 0.0)
		spray.a = 0.38  # 옅어야 땅에 잘린 자리가 보이지 않는다
		return [spray, 0.45]
	var light := Daylight.tint()
	if Daylight.snowy and not Daylight.is_dark():  # 노을을 받은 눈가루
		light = light.lerp(Color("fff0e6"), 0.6)
	return [Color(str(DUST[surface])) * light, DUST_AMOUNT[surface]]


var _dust: Array[GPUParticles3D] = []
var _flakes: Array[GPUParticles3D] = []  # 눈길에서 바퀴가 퍼 올리는 눈 알갱이
var _rolled := [0.0, 0.0]  # 바퀴 자국의 무늬를 이을, 지금까지 굴러온 거리
var _marks := MultiMesh.new()
var _next_mark := 0
var _dust_surface: Array[String] = ["", ""]
var _last: Array[Vector3] = [Vector3.INF, Vector3.INF]


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in 2:
		_dust.append(make_dust(self, 90))
		if Daylight.snowy:
			_flakes.append(make_flakes(self, 1100))
	var quad := PlaneMesh.new()
	quad.size = Vector2(1, 1)
	var m := MeshBatch.paint(true)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = SnowArt.track() if Daylight.snowy else m
	_marks.use_custom_data = Daylight.snowy
	_marks.transform_format = MultiMesh.TRANSFORM_3D
	_marks.use_colors = true
	_marks.mesh = quad
	_marks.instance_count = MARKS
	for i in MARKS:
		_marks.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	var node := MultiMeshInstance3D.new()
	node.multimesh = _marks
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-4000, -50, -4000), Vector3(8000, 100, 8000))
	add_child(node)


## 차가 빨라 먼지가 곧장 화면 뒤로 사라지므로 차 속도의 일부를 물려받게 한다.
static func make_dust(parent: Node3D, amount: int) -> GPUParticles3D:
	var snowy := Daylight.snowy
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.8
	p.amount_ratio = 0.0
	p.local_coords = false
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0, 1, 0)
	process.spread = 40.0
	process.initial_velocity_min = 0.8
	process.initial_velocity_max = 2.6
	process.inherit_velocity_ratio = 0.7
	process.damping_min = 9.0
	process.damping_max = 16.0
	process.gravity = Vector3(0, -0.4, 0)
	process.scale_min = 0.7
	process.scale_max = 1.5
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	process.scale_curve = grow_tex
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.55 if snowy else 0.8), Color(1, 1, 1, 0.0)])
	var fade_tex := GradientTexture1D.new()
	fade_tex.gradient = fade
	process.color_ramp = fade_tex
	p.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(1.3, 1.3)
	var m := MeshBatch.paint(true)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	if snowy:  # 하얀 눈가루는 땅에 잘린 자리가 눈에 띈다. 땅 가까이에서 옅어지게 한다
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = 0.7
	var soft := GradientTexture2D.new()
	soft.width = 32
	soft.height = 32
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	var puff := Gradient.new()
	puff.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	puff.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	soft.gradient = puff
	m.albedo_texture = soft
	quad.material = m
	p.draw_pass_1 = quad
	p.visibility_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 20, 80))
	parent.add_child(p)
	return p


## 바퀴가 뒤로 퍼 올려 흩뿌리는 눈 알갱이. 뭉게뭉게 이는 눈가루(make_dust)와 달리 하나하나 튀어 올랐다가 떨어진다.
static func make_flakes(parent: Node3D, amount: int) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.9
	p.amount_ratio = 0.0
	p.local_coords = false
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0, 0.75, 1)
	process.spread = 24.0
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX  # 한 장 사이에 달린 만큼 앞뒤로 흩어 덩어리지지 않게 한다
	process.emission_box_extents = Vector3(0.12, 0.04, 0.45)
	process.initial_velocity_min = 2.0
	process.initial_velocity_max = 7.5
	process.inherit_velocity_ratio = 0.55
	process.damping_min = 1.0
	process.damping_max = 4.0
	process.gravity = Vector3(0, -7.5, 0)
	process.scale_min = 0.35
	process.scale_max = 1.6
	process.color = Color("fff6ee") * Daylight.tint().lerp(Color.WHITE, 0.5)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	p.process_material = process
	var soft := GradientTexture2D.new()
	soft.width = 16
	soft.height = 16
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.gradient = Gradient.new()
	soft.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	soft.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
	var m := MeshBatch.paint(true)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = soft
	var quad := QuadMesh.new()
	quad.size = Vector2(0.036, 0.036)
	quad.material = m
	p.draw_pass_1 = quad
	p.visibility_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 20, 80))
	parent.add_child(p)
	return p


func _physics_process(_dt: float) -> void:
	var speed := car.linear_velocity.length()
	var slide := clampf((absf(car.slip_angle) - 0.08) / 0.4, 0.0, 1.0)
	for i in 2:
		var w := car.wheels[2 + i]
		var dust := _dust[i]
		if not w.grounded:
			dust.amount_ratio = 0.0
			if not _flakes.is_empty():
				_flakes[i].amount_ratio = 0.0
			_last[i] = Vector3.INF
			continue
		dust.global_position = w.contact + w.normal * 0.35
		var amount: float = dust_look(w.surface)[1] * clampf(speed / 30.0, 0.0, 1.0) * (0.35 + 0.65 * slide)
		if w.surface == "asphalt" and not Daylight.is_wet():
			amount = slide * 0.35 * clampf(speed / 20.0, 0.0, 1.0)
		dust.amount_ratio = amount
		if _dust_surface[i] != w.surface:
			_dust_surface[i] = w.surface
			(dust.process_material as ParticleProcessMaterial).color = dust_look(w.surface)[0]
		if not _flakes.is_empty():  # 바퀴가 헛돌거나 미끄러질수록 많이 튄다
			_flakes[i].global_transform = Transform3D(car.global_basis.orthonormalized(), w.contact + w.normal * 0.12)
			_flakes[i].amount_ratio = clampf(speed / 14.0, 0.0, 1.0) * (0.45 + 0.55 * maxf(slide, car.throttle * 0.6)) * (1.0 if w.surface == "snow" else 0.2)
		_leave_mark(i, w, speed, slide)


func _leave_mark(i: int, w: Vehicle.Wheel, speed: float, slide: float) -> void:
	var soft := w.surface != "asphalt"
	if speed < 2.0 or (not soft and slide < 0.15) or (w.surface == "ice" and slide < 0.05):
		_last[i] = Vector3.INF
		return
	if _last[i] == Vector3.INF:
		_last[i] = w.contact
		return
	var step := w.contact - _last[i]
	if step.length() < MARK_STEP:
		return
	if step.length() < 3.0:
		var z := step.normalized()
		var x := w.normal.cross(z).normalized()
		var width := lerpf(0.2, 0.34, slide)
		if Daylight.snowy:  # 양옆으로 밀려 올라온 눈까지
			width = lerpf(0.43, 0.62, slide)
			_marks.set_instance_custom_data(_next_mark, Color(_rolled[i], float(w.surface == "ice"), slide))
			_rolled[i] = fmod(_rolled[i] + step.length(), 200.0)
		var basis := Basis(x * width, w.normal, z * step.length() * 1.05)
		_marks.set_instance_transform(_next_mark, Transform3D(basis, _last[i] + step * 0.5 + w.normal * 0.015))
		var strength := lerpf(0.14, 0.4, slide) if soft else 0.5 * slide
		if Daylight.snowy:
			strength = 0.95 if w.surface == "snow" else slide
		_marks.set_instance_color(_next_mark, Color(0.12, 0.09, 0.07, strength))
		_next_mark = (_next_mark + 1) % MARKS
	_last[i] = w.contact
