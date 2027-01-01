class_name RaceSound
extends Node
## 신호음, 파도 소리, 코드라이버. 코드라이버는 녹음 전까지 tools/make_temp_voice.ps1로 만든 임시 음성이다.

const RATE := 22050
const VOICE_DIR := "res://assets/voice/%s/"
const CLIPS: Array[String] = ["left_1", "left_2", "left_3", "left_4", "right_1", "right_2", "right_3", "right_4", "salt", "mud", "gravel", "ice"]

var race: Race
var _voice := AudioStreamPlayer.new()
var _clips: Dictionary[String, AudioStream] = {}
var _players: Dictionary[String, AudioStreamPlayer] = {}


func _ready() -> void:
	_add("low", _tone([440.0], 0.18), -10.0)
	_add("high", _tone([880.0], 0.5), -8.0)
	_add("gate", _tone([660.0, 880.0, 1320.0], 0.13), -9.0)
	_add("win", _tone([523.0, 659.0, 784.0, 1047.0], 0.2), -7.0)
	_add("lose", _tone([392.0, 330.0, 262.0], 0.28), -8.0)
	_add("bump", _tone([95.0], 0.12), -4.0)
	var waves := _add("waves", _waves(), -20.0 if race.course.scenery == "coast" else -29.0)  # 산에서는 바람 소리로 쓴다
	waves.play()
	if race.cruise:
		return
	race.counted.connect(func(n: int) -> void: _players["high" if n == 0 else "low"].play())
	race.checkpoint_passed.connect(func(_i: int, _b: float) -> void: _players["gate"].play())
	race.ended.connect(func(finished: bool) -> void: _players["win" if finished else "lose"].play())
	race.rivals.bumped.connect(func(_s: float) -> void:
		if not _players["bump"].playing:
			_players["bump"].play())
	_voice.volume_db = -3.0
	add_child(_voice)
	for clip in CLIPS:
		_clips[clip] = load(VOICE_DIR % SaveData.settings["voice"] + clip + ".wav")


## 코드라이버 안내. 앞 안내가 남아 있으면 끊고 새 안내를 한다. 노면 안내는 코너 안내를 끊지 않는다.
func say(clip: String, is_corner := true) -> void:
	if not is_corner and _voice.playing:
		return
	_voice.stream = _clips[clip]
	_voice.play()


func _add(id: String, stream: AudioStreamWAV, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	_players[id] = p
	return p


func _tone(notes: Array, seconds: float) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	for hz: float in notes:
		var n := int(seconds * RATE)
		for i in n:
			var t := i / float(RATE)
			var shape := minf(i / 80.0, 1.0) * pow(1.0 - i / float(n), 0.7)
			samples.append((0.6 * sin(TAU * hz * t) + 0.25 * signf(sin(TAU * hz * t))) * shape)
	return CarAudio.wave(samples, false)


func _waves() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	var n := RATE * 6
	var low := 0.0
	for i in n:
		low = lerpf(randf_range(-1, 1), low, 0.93)
		samples.append(low * 1.6 * (0.35 + 0.65 * pow(sin(PI * i / n), 2.0)))
	return CarAudio.wave(samples, true)
