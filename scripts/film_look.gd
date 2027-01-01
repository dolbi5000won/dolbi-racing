class_name FilmLook
extends RefCounted
## 화면 전체의 색보정과 빛 번짐. 하늘(Daylight)마다 색을 달리한다.
## 색은 미리 셈한 표(LUT) 한 장으로 바꾸므로 화면 처리에 시간이 거의 들지 않는다.
## 네온 밤거리는 재질이 이미 필름 곡선을 거치므로(StreetArt.FILM) 색은 거의 그대로 두고 번짐만 더한다.

const SIZE := 33

## curve: 어두운 곳은 누르고 밝은 곳은 올리는 정도, color: 색의 짙기, low와 high: 어두운 곳과 밝은 곳에 섞는 빛깔,
## glow: 빛 번짐의 세기, from: 번지기 시작하는 밝기.
const LOOKS := {
	"day": {"curve": 0.16, "color": 1.04, "low": Color(0.97, 1.00, 1.05), "high": Color(1.03, 1.00, 0.95), "glow": 0.16, "from": 0.93},
	"night": {"curve": 0.06, "color": 1.05, "low": Color(0.94, 0.99, 1.10), "high": Color(1.05, 1.00, 0.93), "glow": 0.65, "from": 0.60},
	"rain": {"curve": 0.10, "color": 0.98, "low": Color(0.95, 1.01, 1.05), "high": Color(1.02, 1.00, 0.97), "glow": 0.35, "from": 0.74},
	"rain_night": {"curve": 0.06, "color": 1.04, "low": Color(0.94, 0.99, 1.10), "high": Color(1.05, 1.00, 0.93), "glow": 0.70, "from": 0.58},
	"dusk": {"curve": 0.12, "color": 1.06, "low": Color(0.95, 0.98, 1.09), "high": Color(1.04, 1.00, 0.95), "glow": 0.34, "from": 0.86},
	"street": {"curve": 0.05, "color": 1.0, "low": Color(0.99, 1.00, 1.02), "high": Color(1.01, 1.00, 0.99), "glow": 0.50, "from": 0.70},
}

## 움직임 번짐과 둘레 풍경까지 그릴 틈이 있는지. 4K 60Hz 화면에서는 내장 그래픽이 60fps를 넘지 못해 끈다(Menu.limit_render_size).
static var roomy := true

static var _tables: Dictionary[String, ImageTexture3D] = {}
static var _env: Environment


static func apply(env: Environment, id: String) -> void:
	var look: Dictionary = LOOKS[id]
	env.adjustment_enabled = true
	env.adjustment_color_correction = table(id)
	env.glow_intensity = look["glow"]
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = look["from"]
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	_env = env
	refresh()


## 그래픽 설정이 바뀌면 부른다. "보통"에서는 번짐을 끈다.
static func refresh() -> void:
	if _env:
		_env.glow_enabled = SaveData.settings["rich"]


## 반사에 쓸 그림을 찍는 카메라의 환경. 본 화면에서 한 번 더 거치므로 색보정과 번짐을 뺀다.
static func plain(env: Environment) -> Environment:
	if env == null:  # 하늘 없이 거리만 세운 시험
		return null
	var bare: Environment = env.duplicate()
	bare.adjustment_enabled = false
	bare.glow_enabled = false
	return bare


static func grade(c: Color, look: Dictionary) -> Color:
	var v := Vector3(c.r, c.g, c.b)
	var smooth := v * v * (Vector3.ONE * 3.0 - v * 2.0)
	v = v.lerp(smooth, look["curve"])
	var grey := v.dot(Vector3(0.2126, 0.7152, 0.0722))
	v = Vector3.ONE * grey + (v - Vector3.ONE * grey) * float(look["color"])
	var low: Color = look["low"]
	var high: Color = look["high"]
	var tint := low.lerp(high, smoothstep(0.05, 0.85, grey))
	# 새까만 곳과 새하얀 곳에는 빛깔을 섞지 않는다.
	tint = Color.WHITE.lerp(tint, 1.0 - smoothstep(0.85, 1.0, grey))
	return Color(clampf(v.x * tint.r, 0, 1), clampf(v.y * tint.g, 0, 1), clampf(v.z * tint.b, 0, 1))


## 표의 i번째 칸이 맡는 화면 밝기. 칸 가운데는 (i + 0.5) / SIZE이고, 엔진(호환 렌더러)은 어두운 색을 그보다 더 어두운 자리에서 읽는다.
## 재어 보니 0.26 아래에서는 1.1배 하고 0.026을 뺀 자리였다. 거꾸로 셈해 두지 않으면 밤의 그늘과 실내가 새까맣게 뭉개진다.
static func _step(i: int) -> float:
	if i == 0:
		return 0.016  # 이 칸 하나가 0부터 0.035까지를 모두 맡는다
	if i == SIZE - 1:
		return 1.0
	var at := (i + 0.5) / SIZE
	return (at + 0.026) / 1.1 if at < 0.26 else at


static func table(id: String) -> ImageTexture3D:
	if not _tables.has(id):
		var slices: Array[Image] = []
		for b in SIZE:
			var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
			for g in SIZE:
				for r in SIZE:
					image.set_pixel(r, g, grade(Color(_step(r), _step(g), _step(b)), LOOKS[id]))
			slices.append(image)
		var made := ImageTexture3D.new()
		made.create(Image.FORMAT_RGB8, SIZE, SIZE, SIZE, false, slices)
		_tables[id] = made
	return _tables[id]
