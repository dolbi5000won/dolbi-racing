class_name CarAudio
extends Node
## 엔진음, 노면마다 다른 소리, 패드 진동. 소리는 임시로 코드에서 합성한다.

const RATE := 22050
## 노면별 소리: [잡음의 어두운 정도 0~1, 자갈 튀는 알갱이 양, 음량 dB]
const NOISE := {
	"asphalt": [0.55, 0.0, -24.0],
	"dirt": [0.85, 0.02, -13.0],
	"gravel": [0.35, 0.25, -8.0],
	"salt": [0.1, 0.0, -18.0],
	"mud": [0.95, 0.06, -7.0],
}
const GEAR_TOPS: Array[float] = [13.0, 21.0, 30.0, 39.0, 52.0]

var car: Vehicle
var _engine: AudioStreamPlayer
var _skid: AudioStreamPlayer
var _surfaces: Dictionary[String, AudioStreamPlayer] = {}
var _rumble_timer := 0.0
var _hit := 0.0


func _ready() -> void:
	seed(1)
	_engine = _player(_engine_wave())
	_skid = _player(_noise_wave(0.7, 0.0))
	for surface: String in NOISE:
		_surfaces[surface] = _player(_noise_wave(NOISE[surface][0], NOISE[surface][1]))
	car.wall_hit.connect(func(strength: float) -> void: _hit = 0.4 + 0.6 * strength)


func _physics_process(dt: float) -> void:
	var speed := car.linear_velocity.length()
	var gear := 0
	while gear < GEAR_TOPS.size() - 1 and speed > GEAR_TOPS[gear]:
		gear += 1
	var low := GEAR_TOPS[gear - 1] * 0.6 if gear > 0 else 0.0
	var revs := clampf((speed - low) / (GEAR_TOPS[gear] - low), 0.0, 1.0)
	_engine.pitch_scale = move_toward(_engine.pitch_scale, 0.7 + revs * 1.5 + car.throttle * 0.1, 6.0 * dt)
	_engine.volume_db = lerpf(-21.0, -14.0, car.throttle)

	var moving := clampf(speed / 25.0, 0.0, 1.0)
	for surface in _surfaces:
		var touching := 0
		for w in car.wheels:
			touching += int(w.grounded and w.surface == surface)
		var player := _surfaces[surface]
		var goal: float = db_to_linear(NOISE[surface][2]) * moving * touching / 4.0
		player.volume_linear = move_toward(player.volume_linear, goal, 3.0 * dt)
		player.pitch_scale = 0.7 + 0.5 * moving
	var sliding := clampf((absf(car.slip_angle) - 0.1) / 0.5, 0.0, 1.0) * moving * car.surface_average("grip")
	_skid.volume_linear = move_toward(_skid.volume_linear, sliding * 0.22, 3.0 * dt)
	_skid.pitch_scale = 1.4

	_hit = maxf(_hit - 3.0 * dt, 0.0)
	_rumble_timer -= dt
	if _rumble_timer <= 0.0:
		_rumble_timer = 0.08
		var rough := car.surface_average("rumble") * moving
		for pad in Input.get_connected_joypads():
			Input.start_joy_vibration(pad, clampf(rough + sliding * 0.15, 0.0, 1.0), clampf(rough * 0.5 + _hit, 0.0, 1.0), 0.16)


func _player(stream: AudioStreamWAV) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_linear = 0.0
	add_child(p)
	p.play()
	return p


func _engine_wave() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	var n := 2205  # 0.1초. 80Hz와 그 배음이 정확히 맞아떨어져 이음매가 없다.
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for h: Array in [[40, 0.35], [80, 0.5], [120, 0.2], [160, 0.28], [240, 0.16], [320, 0.1], [480, 0.06]]:
			v += sin(TAU * h[0] * t) * float(h[1])
		samples.append(tanh(v * 1.4) * 0.8)
	return wave(samples, true)


func _noise_wave(dark: float, grains: float) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	var n := RATE
	var low := 0.0
	var grain := 0.0
	for i in n:
		low = lerpf(randf_range(-1, 1), low, dark)
		if randf() < grains * 0.01:
			grain = randf_range(0.5, 1.0)
		grain *= 0.985
		samples.append(low / sqrt((1.0 - dark) / (1.0 + dark)) * 0.3 * (1.0 + grain * 2.0))
	# 끝부분을 처음과 겹쳐 반복할 때 딸깍거리지 않게 한다.
	var fade := 1000
	for i in fade:
		samples[i] = lerpf(samples[n - fade + i], samples[i], float(i) / fade)
	samples.resize(n - fade)
	return wave(samples, true)


static func wave(samples: PackedFloat32Array, looped: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if looped else AudioStreamWAV.LOOP_DISABLED
	wav.loop_end = samples.size()
	return wav
