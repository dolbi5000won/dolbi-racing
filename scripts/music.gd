class_name Music
extends CanvasLayer
## 배경 음악. 곡은 tools/make_music.js로 만들었다. 메뉴와 길마다 다른 곡이 나오고, 달리면서 바꿀 수 있다.

const FOLDER := "res://assets/music/%s.ogg"
const TITLES := {
	"menu": "돌비 랠리", "coast": "소금 바람", "autumn": "단풍재 넘어", "coal": "검은골 질주", "hangang": "강변 불빛", "neon": "네온 빗길",
	"jeju": "유채꽃 길", "snow": "눈꽃 왈츠", "world": "지구 한 바퀴", "drive_day": "느린 오후", "drive_night": "달빛 운전"}
const FADE := 0.8
const SHOWN := 3.5
## 엔진과 코드라이버 음성이 묻히지 않게 경기 중에는 조금 낮춘다.
const RACE_DB := -5.0

var now := ""
## 달리며 직접 고른 곡(끄기 포함)은 길이 바뀌어도 메뉴로 돌아갈 때까지 이어진다.
var _picked := false
var _players: Array[AudioStreamPlayer] = []
var _front := 0
var _loud := 0.0
var _label := Label.new()
var _shown := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 4
	if AudioServer.get_bus_index("Music") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
	apply_volume()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_linear = 0.0
		add_child(p)
		_players.append(p)
	_label.add_theme_font_override("font", RaceHud.font())
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_color_override("font_outline_color", Color("14202b"))
	_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_label.position = Vector2(28, -64)
	_label.modulate.a = 0.0
	add_child(_label)


func _exit_tree() -> void:
	for p in _players:
		p.stop()
		p.stream = null


static func apply_volume() -> void:
	var bus := AudioServer.get_bus_index("Music")
	if bus >= 0:
		AudioServer.set_bus_volume_linear(bus, SaveData.settings["music"])


## 드라이브에서는 하늘에 맞춰 느긋한 곡을, 경기에서는 그 길의 곡을 고른다.
static func for_road(course_id: String, driving: bool) -> String:
	if driving:
		return "drive_night" if Daylight.is_dark() else "drive_day"
	return course_id if TITLES.has(course_id) else "menu"


func play_menu() -> void:
	_picked = false
	play("menu", false)


func play_road(course_id: String, driving: bool) -> void:
	if not _picked:
		play(for_road(course_id, driving))


## 같은 곡이면 이어서 틀고, 다른 곡이면 겹치며 넘어간다. 빈 글자는 끄기.
func play(id: String, racing := true) -> void:
	_loud = db_to_linear(RACE_DB) if racing else 1.0
	if id == now:
		return
	now = id
	_front = 1 - _front
	if id == "":
		return
	var stream: AudioStreamOggVorbis = load(FOLDER % id)
	stream.loop = true
	_players[_front].stream = stream
	_players[_front].play()


## 달리는 중에 다음 곡으로. 마지막 곡 다음은 끄기다.
func next() -> void:
	var ids := TITLES.keys() + [""]
	play(ids[(ids.find(now) + 1) % ids.size()])
	_picked = true
	_label.text = "♪ " + TITLES[now] if now != "" else "음악 끔"
	_shown = SHOWN


func _process(dt: float) -> void:
	for i in 2:
		var p := _players[i]
		p.volume_linear = move_toward(p.volume_linear, _loud if i == _front and now != "" else 0.0, dt / FADE)
		if p.playing and p.volume_linear <= 0.0 and i != _front:
			p.stop()
	_shown -= dt
	_label.modulate.a = clampf(_shown, 0.0, 1.0)
