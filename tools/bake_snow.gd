extends SceneTree
## 눈길 코스의 무늬와 노을 하늘을 만들어 assets/textures/에 저장한다. 외부 그림은 쓰지 않는다.
## 모양이나 색을 바꿨을 때만 다시 돌린다. 이름을 주면 그것만 만든다(drift road ice sky tree).
## sh tools/godot.sh --path . -s tools/bake_snow.gd -- road

const OUT := "res://assets/textures/"
## 노면 그림 한 장의 실제 크기(m). 가로는 길 너비, 세로는 SurfaceArt.road와 같은 12m.
const ROAD := Vector2(10.0, 12.0)

var _rows: Array = []


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	Tuning.load_all()
	var wanted := OS.get_cmdline_user_args()
	for id: String in ["drift", "road", "ice", "sky", "tree"]:
		if wanted.is_empty() or id in wanted:
			await call("_" + id)
			print("만듦: ", id)
	quit()


func _noise(period: float, seed_value: int, octaves := 3) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 1.0 / period
	n.fractal_octaves = octaves
	return n


func _cells(period: float, seed_value: int, kind: FastNoiseLite.CellularReturnType) -> FastNoiseLite:
	var n := _noise(period, seed_value, 1)
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	n.cellular_return_type = kind
	return n


## size마다 이어지는 잡음. 네 귀퉁이에서 읽은 값을 섞어 이음매를 없앤다.
static func _tile(n: FastNoiseLite, p: Vector2, size: Vector2) -> float:
	var t := p / size
	t = Vector2(smoothstep(0.0, 1.0, t.x), smoothstep(0.0, 1.0, t.y))
	return lerpf(lerpf(n.get_noise_2d(p.x, p.y), n.get_noise_2d(p.x - size.x, p.y), t.x),
		lerpf(n.get_noise_2d(p.x, p.y - size.y), n.get_noise_2d(p.x - size.x, p.y - size.y), t.x), t.y)


## 줄마다 나누어 동시에 셈한다. make(y)는 그 줄의 값을 돌려준다.
func _each_row(count: int, make: Callable) -> Array:
	_rows.clear()
	_rows.resize(count)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(y: int) -> void: _rows[y] = make.call(y), count))
	return _rows.duplicate()


## 높이(m)에서 기울기를 구한다. 빨강과 초록이 가로, 세로로 내려가는 정도다(0.5가 평평).
static func _slope(heights: Array, x: int, y: int, texel: Vector2) -> Vector2:
	var high := heights.size()
	var row: PackedFloat32Array = heights[y]
	var wide := row.size()
	var dx := row[posmod(x + 1, wide)] - row[posmod(x - 1, wide)]
	var dy: float = (heights[posmod(y + 1, high)] as PackedFloat32Array)[x] - (heights[posmod(y - 1, high)] as PackedFloat32Array)[x]
	return Vector2(-dx / texel.x, -dy / texel.y) * 0.5


## 바람이 쓸고 간 눈 물결. 빨강과 초록은 기울기, 파랑은 높이.
func _drift() -> void:
	var size := 512
	var area := Vector2(size, size)
	var wave := _noise(92.0, 11, 3)
	var bend := _noise(150.0, 12, 2)
	var fine := _noise(11.0, 13, 2)
	var heights := _each_row(size, func(y: int) -> PackedFloat32Array:
		var row := PackedFloat32Array()
		row.resize(size)
		for x in size:
			var p := Vector2(x, y)
			var push := _tile(bend, p, area) * 60.0
			var long := _tile(wave, Vector2(fposmod(x * 1.0 + push, size), fposmod(y * 2.0 + push * 0.6, size)), area)
			# 마루는 뾰족하게 두지 않고 둥글린다. 결이 옅은 자리와 짙은 자리가 섞이게 한다
			row[x] = (1.0 - sqrt(long * long + 0.012) * 1.6) * smoothstep(-0.35, 0.40, _tile(bend, Vector2(y, x), area)) + _tile(fine, p, area) * 0.10
		return row)
	_save_rows("snow_drift", size, size, false, func(y: int) -> PackedByteArray:
		var row := PackedByteArray()
		for x in size:
			var s := _slope(heights, x, y, Vector2.ONE * 0.13)
			row.append_array([_byte(s.x * 0.5 + 0.5), _byte(s.y * 0.5 + 0.5), _byte((heights[y] as PackedFloat32Array)[x] * 0.5 + 0.2)])
		return row)


## 다져진 눈길. road_snow: 색과 바퀴 자국 자리(투명도), road_snow_n: 기울기와 거친 정도(파랑).
func _road() -> void:
	var size := 1024
	var area := Vector2(size, size)
	var texel := ROAD / size
	var broad := _noise(260.0, 21, 4)
	var lump := _noise(38.0, 22, 3)
	var grit := _noise(5.0, 23, 2)
	var clod := _cells(26.0, 24, FastNoiseLite.RETURN_DISTANCE)
	# [가운데(m), 흔들리는 폭, 한 장에 흔들리는 횟수, 처음 자리, 깊이]. 바퀴는 1.5m 떨어진 두 줄이다.
	var lines := []
	for pair: Array in [[4.3, 0.10, 1, 0.3, 1.0], [4.15, 0.22, 1, 2.1, 0.8], [4.6, 0.30, 2, 4.0, 0.65], [3.3, 0.36, 1, 5.2, 0.5], [6.0, 0.30, 1, 1.4, 0.45], [2.2, 0.26, 2, 3.0, 0.3]]:
		for side: float in [0.0, 1.5]:
			lines.append([pair[0] + side - 0.05, pair[1], pair[2], pair[3], pair[4]])
	# 줄마다 [높이, 눌린 정도]를 번갈아 담는다.
	var both := _each_row(size, func(y: int) -> Array:
		var high := PackedFloat32Array()
		var pressed := PackedFloat32Array()
		high.resize(size)
		pressed.resize(size)
		for x in size:
			var p := Vector2(x, y)
			var at := p * texel
			var h := _tile(broad, p, area) * 0.05 + _tile(lump, p, area) * 0.022 + _tile(grit, p, area) * 0.004
			var verge := smoothstep(3.1, 4.7, absf(at.x - ROAD.x / 2.0) + _tile(broad, p, area) * 0.8)
			h += verge * (0.03 + maxf(0.35 - _tile(clod, p, area) * 0.5 - 0.55, 0.0) * 0.10)
			var press := 0.0
			for l: Array in lines:
				var c: float = l[0] + l[1] * sin(TAU * l[2] * at.y / ROAD.y + l[3])
				var u := (at.x - c) / 0.115
				if absf(u) > 2.0:
					continue
				var deep: float = l[4]
				var floor_part := smoothstep(1.06, 0.88, absf(u))
				var berm := exp(-pow((absf(u) - 1.35) / 0.28, 2.0))
				# 비스듬한 트레드 블록과 가운데 홈
				var tread := smoothstep(-0.25, 0.25, sin(TAU * (at.y * 112.0 / ROAD.y + absf(u) * 0.55 * signf(u + 0.0001))))
				var groove := smoothstep(0.05, 0.13, absf(absf(u) - 0.36))
				h = lerpf(h, -0.022 * deep + tread * groove * -0.014 * deep + h * 0.35, floor_part) + berm * 0.012 * deep
				press = maxf(press, floor_part * deep)
			high[x] = h
			pressed[x] = press
		return [high, pressed])
	var heights := both.map(func(r: Array) -> PackedFloat32Array: return r[0])
	_save_rows("road_snow", size, size, true, func(y: int) -> PackedByteArray:
		var row := PackedByteArray()
		var high: PackedFloat32Array = both[y][0]
		var pressed: PackedFloat32Array = both[y][1]
		for x in size:
			var p := Vector2(x, y)
			var wide := _tile(broad, p, area)
			var c := Color("eef3fa").lerp(Color("c9d3e2"), clampf(pressed[x] * 0.75 + maxf(wide, 0.0) * 0.35, 0, 1))
			c = c.lerp(Color("a9a6a4"), clampf(pressed[x] - 0.55, 0, 1) * 0.35 * smoothstep(-0.1, 0.3, wide))  # 흙이 조금 묻어 나온다
			c = c.darkened(clampf(-high[x] * 4.0, 0.0, 0.22))
			row.append_array([_byte(c.r), _byte(c.g), _byte(c.b), _byte(pressed[x])])
		return row)
	_save_rows("road_snow_n", size, size, false, func(y: int) -> PackedByteArray:
		var row := PackedByteArray()
		var pressed: PackedFloat32Array = both[y][1]
		for x in size:
			var s := _slope(heights, x, y, texel)
			var glaze := smoothstep(0.08, 0.30, _tile(broad, Vector2(y, x), area)) * pressed[x]
			row.append_array([_byte(s.x * 0.5 + 0.5), _byte(s.y * 0.5 + 0.5), _byte(0.96 - pressed[x] * 0.40 - glaze * 0.30)])
		return row)


## 호수의 얼음. 빨강: 갈라진 금, 초록: 서리와 쌓인 눈, 파랑: 속의 뿌연 결과 공기 방울, 투명도: 표면의 높낮이.
func _ice() -> void:
	var size := 1024
	var area := Vector2(size, size)
	var big := _cells(300.0, 41, FastNoiseLite.RETURN_DISTANCE2_SUB)
	var small := _cells(110.0, 42, FastNoiseLite.RETURN_DISTANCE2_SUB)
	var bend := _noise(120.0, 43, 4)
	var frost := _noise(240.0, 44, 5)
	var grain := _noise(7.0, 45, 2)
	var smoke := _noise(170.0, 46, 5)
	var bubble := _cells(17.0, 47, FastNoiseLite.RETURN_DISTANCE)
	_save_rows("ice", size, size, true, func(y: int) -> PackedByteArray:
		var row := PackedByteArray()
		for x in size:
			var p := Vector2(x, y)
			var w := _tile(bend, p, area)
			var q := Vector2(fposmod(x + w * 34.0, size), fposmod(y + _tile(bend, Vector2(y, x), area) * 34.0, size))
			var crack := smoothstep(0.055, 0.004, _tile(big, q, area) + 1.0) + 0.6 * smoothstep(0.070, 0.004, _tile(small, q, area) + 1.0) * smoothstep(-0.12, 0.20, w)
			var snow := smoothstep(0.10, 0.34, _tile(frost, p, area) + _tile(grain, p, area) * 0.10)
			var deep := clampf(_tile(smoke, p, area) * 0.9 + 0.35, 0, 1) * 0.7 + 0.5 * smoothstep(0.16, 0.05, _tile(bubble, p, area) + 1.0) * smoothstep(0.0, 0.3, _tile(smoke, p, area))
			row.append_array([_byte(crack), _byte(snow), _byte(deep), _byte(0.5 + _tile(frost, q, area) * 0.5 + _tile(grain, p, area) * 0.12)])
		return row)


## 해가 막 넘어가는 설원의 하늘(HDRI). 밝기를 1에서 자르지 않고 담아, 배경과 둘레에서 오는 빛에 함께 쓴다.
## 가로는 해를 가운데(0.5)에 둔 방위, 세로는 높이로 (1 - v)² = 위를 보는 정도다. 지평선 쪽을 더 촘촘히 담는다.
func _sky() -> void:
	var wide := 2048
	var high := 512
	var puff := _noise(1.0, 61, 6)
	var streak := _noise(1.0, 62, 5)
	var veil := _noise(1.0, 63, 4)
	var rows := _each_row(high, func(y: int) -> PackedColorArray:
		var row := PackedColorArray()
		row.resize(wide)
		var up := pow(1.0 - (y + 0.5) / high, 2.0)
		var flat_way := sqrt(1.0 - up * up)
		for x in wide:
			var a := ((x + 0.5) / wide - 0.5) * TAU
			row[x] = _dusk(Vector3(sin(a) * flat_way, up, cos(a) * flat_way), puff, streak, veil)
		return row)
	var image := Image.create(wide, high, false, Image.FORMAT_RGBE9995)
	for y in high:
		for x in wide:
			image.set_pixel(x, y, rows[y][x])
	image.generate_mipmaps()
	ResourceSaver.save(ImageTexture.create_from_image(image), OUT + "sky_dusk.res", ResourceSaver.FLAG_COMPRESS)
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBH)


## +Z가 해가 진 쪽이다.
static func _dusk(d: Vector3, puff: FastNoiseLite, streak: FastNoiseLite, veil: FastNoiseLite) -> Color:
	var sun := Vector3(0.0, 0.150, 0.989).normalized()
	var toward := d.z / sqrt(d.x * d.x + d.z * d.z) * 0.5 + 0.5  # 해 쪽이 1
	var near := maxf(d.dot(sun), 0.0)
	var up := d.y
	var zenith := Vector3(0.10, 0.155, 0.36)
	var middle := Vector3(0.30, 0.30, 0.52).lerp(Vector3(0.62, 0.46, 0.50), pow(toward, 2.0))
	var low := Vector3(0.58, 0.42, 0.56).lerp(Vector3(1.55, 0.74, 0.34), pow(toward, 2.4))
	var c := middle.lerp(zenith, smoothstep(0.12, 0.85, up)).lerp(low, exp(-up * 7.0))
	# 해 반대쪽 지평선: 푸른 땅 그림자와 그 위의 분홍 띠
	var away := pow(1.0 - toward, 2.0)
	c = c.lerp(Vector3(0.27, 0.31, 0.50), away * smoothstep(0.075, 0.0, up) * 0.85)
	c += Vector3(0.16, 0.05, 0.08) * away * exp(-pow((up - 0.13) / 0.06, 2.0))
	# 해 둘레의 햇무리
	c += Vector3(1.0, 0.52, 0.20) * (pow(near, 9.0) * 0.55 + pow(near, 60.0) * 0.9) + Vector3(1.0, 0.72, 0.42) * pow(near, 600.0) * 3.0
	# 구름은 아래에서 해를 받아 밑이 붉고 위는 푸르스름하다
	var flat_at := Vector2(d.x, d.z) / (up + 0.10)
	var fade := smoothstep(0.015, 0.11, up)
	var bend := veil.get_noise_2d(flat_at.x * 0.5, flat_at.y * 0.5) * 0.7
	for layer in 2:
		var p := flat_at * (0.85 if layer == 0 else 0.42) + Vector2(bend, bend * 0.4)
		var n := puff if layer == 0 else streak
		if layer == 1:
			p = Vector2(p.x * 0.55 + p.y * 0.25, p.y * 2.6 - p.x * 0.4)  # 길게 늘어진 새털구름
		var body := n.get_noise_2d(p.x * 1.7, p.y * 1.7) + 0.10 * n.get_noise_2d(p.x * 9.0, p.y * 9.0)
		var lit := n.get_noise_2d(p.x * 1.7, (p.y + 0.16) * 1.7)
		var cover := smoothstep(0.10, 0.50, body + (veil.get_noise_2d(p.x * 0.4 + 7.0, p.y * 0.4) * 0.45 if layer == 0 else 0.02)) * fade * (0.80 if layer == 0 else 0.38)
		var glow := clampf(0.55 + (body - lit) * 2.6, 0.0, 1.0)
		var warm := Vector3(0.66, 0.40, 0.50).lerp(Vector3(1.9, 0.86, 0.42), pow(toward, 2.0))
		var cool := Vector3(0.25, 0.25, 0.42).lerp(Vector3(0.50, 0.32, 0.40), toward)
		var cloud := cool.lerp(warm, glow) + Vector3(1.0, 0.6, 0.3) * pow(near, 14.0) * 0.8 * (1.0 - cover * 0.6)
		c = c.lerp(cloud, cover)
	return Color(c.x, c.y, c.z)


## 눈 덮인 전나무를 먼 나무 그림(trees.png)의 마지막 칸에 더한다. 다른 칸은 그대로 둔다.
func _tree() -> void:
	var cell := 256
	var column := SurfaceArt.TREES.find("snowfir")
	var old := Image.load_from_file(ProjectSettings.globalize_path(OUT + "trees.png"))
	var atlas := Image.create(cell * SurfaceArt.TREES.size(), cell * Flora.VARIANTS, false, Image.FORMAT_RGBA8)
	old.convert(Image.FORMAT_RGBA8)
	atlas.blit_rect(old, Rect2i(0, 0, mini(old.get_width(), cell * column), old.get_height()), Vector2i.ZERO)
	var view := SubViewport.new()
	view.size = Vector2i(cell * 2, cell * 2)
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9d6ee")
	env.ambient_light_energy = 0.62
	var holder := WorldEnvironment.new()
	holder.environment = env
	view.add_child(holder)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 30, 0)
	sun.light_energy = 0.42
	view.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.0
	view.add_child(camera)
	camera.look_at_from_position(Vector3(0, 0.5, 5), Vector3(0, 0.5, 0))
	camera.make_current()
	for v in Flora.VARIANTS:
		var node := MeshInstance3D.new()
		node.mesh = Flora.mesh("snowfir", v)
		view.add_child(node)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var shot := view.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		shot.fix_alpha_edges()
		shot.resize(cell, cell, Image.INTERPOLATE_LANCZOS)
		atlas.blit_rect(shot, Rect2i(0, 0, cell, cell), Vector2i(column * cell, v * cell))
		node.free()
	atlas.save_png(OUT + "trees.png")


static func _byte(v: float) -> int:
	return clampi(roundi(v * 255.0), 0, 255)


func _save_rows(id: String, wide: int, high: int, alpha: bool, make: Callable) -> void:
	var bytes := PackedByteArray()
	for row: PackedByteArray in _each_row(high, make):
		bytes.append_array(row)
	Image.create_from_data(wide, high, false, Image.FORMAT_RGBA8 if alpha else Image.FORMAT_RGB8, bytes).save_png(OUT + id + ".png")
