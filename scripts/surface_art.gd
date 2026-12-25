class_name SurfaceArt
extends RefCounted
## 노면 무늬와 풍경 그림을 코드로 그린다. 외부 이미지를 쓰지 않아 권리 문제가 없다.

const SIZE := 128
## 그림 한 장(256x256) 안에서 각 그림의 자리.
const PINE := Rect2(0, 0, 0.375, 0.375)
const REED := Rect2(0.375, 0, 0.125, 0.125)
const MAPLE := Rect2(0, 0.5, 0.375, 0.375)
const BIRCH := Rect2(0.375, 0.5, 0.25, 0.375)
const SPRUCE := Rect2(0.625, 0.5, 0.25, 0.375)

static var _roads: Dictionary[String, Material] = {}
static var _billboards: Material


## 도로용 재질. u는 도로를 가로지르고 v는 길이 방향으로 12m마다 반복한다.
static func road(surface: String) -> Material:
	if _roads.has(surface):
		return _roads[surface]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(surface)
	var base := Color(str(Tuning.surfaces[surface]["color"]))
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var u := x / float(SIZE)
			var c := base.lightened(rng.randf_range(0.0, 0.07)) if rng.randf() < 0.5 else base.darkened(rng.randf_range(0.0, 0.09))
			match surface:
				"asphalt":
					if absf(u - 0.03) < 0.012 or absf(u - 0.97) < 0.012:
						c = Color("e9e7dc")
					elif absf(u - 0.5) < 0.012 and y < SIZE / 2:
						c = Color("f0bb35")
				"dirt", "mud":
					var rut := minf(absf(u - 0.33), absf(u - 0.67))
					c = c.darkened(0.2 * clampf(1.0 - rut / 0.07, 0.0, 1.0))
					c = c.lightened(0.12 * clampf((absf(u - 0.5) - 0.38) / 0.12, 0.0, 1.0))
				"gravel":
					if rng.randf() < 0.12:
						c = c.darkened(0.3)
			image.set_pixel(x, y, c)
	if surface == "salt":
		_cracks(image, rng)
	elif surface == "dirt":
		for i in 26:
			_blob(image, Vector2(rng.randf(), rng.randf()) * SIZE, Vector2(1.5, 2.0), base.darkened(0.3))
	image.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(image)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_roads[surface] = m
	return m


## 소금 결정이 만든 다각형 무늬. 가장 가까운 두 점까지의 거리가 비슷한 곳이 금이다.
static func _cracks(image: Image, rng: RandomNumberGenerator) -> void:
	var seeds: Array[Vector2] = []
	for i in 22:
		seeds.append(Vector2(rng.randf(), rng.randf()) * SIZE)
	for y in SIZE:
		for x in SIZE:
			var near := INF
			var second := INF
			for s in seeds:
				var d := Vector2(x, y) - s
				d.x = absf(d.x)
				d.y = absf(d.y)
				d.x = minf(d.x, SIZE - d.x)
				d.y = minf(d.y, SIZE - d.y)
				var l := d.length()
				if l < near:
					second = near
					near = l
				elif l < second:
					second = l
			if second - near < 1.6:
				image.set_pixel(x, y, Color("9db9c6"))


static func billboards() -> Material:
	if _billboards:
		return _billboards
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.2, 0.35, 0.2, 0.0))
	# 해송: 휘어진 줄기와 층층이 퍼진 잎.
	for y in range(30, 96):
		var x := 48.0 + sin(y * 0.06) * 6.0
		image.fill_rect(Rect2i(int(x) - 3, y, 6, 1), Color("6d4632"))
	for puff: Array in [[48, 16, 20, 11], [30, 30, 24, 10], [66, 34, 24, 10], [44, 46, 30, 9], [72, 54, 16, 7], [24, 54, 16, 7]]:
		for i in 7:
			var at := Vector2(puff[0] + rng.randf_range(-puff[2], puff[2]) * 0.55, puff[1] + rng.randf_range(-3, 3))
			_blob(image, at + Vector2(0, 3), Vector2(puff[2] * 0.5, puff[3] * 0.7), Color("1f5138"))
			_blob(image, at, Vector2(puff[2] * 0.45, puff[3] * 0.55), Color("3a8a50") if i % 2 else Color("2d7446"))
	# 갈대
	for i in 26:
		var foot := rng.randf_range(100, 124)
		var lean := rng.randf_range(-5, 5)
		var tall := rng.randi_range(16, 30)
		for k in tall:
			var x := clampi(int(foot + lean * k / tall), 96, 127)
			image.set_pixel(x, 31 - k, Color("cdb56b") if k < tall - 6 else Color("f0e2b4"))
	# 관중 6명
	var shirts := ["e4483a", "2c77d1", "f3c02d", "f5f3ec", "34a56b", "e8772e"]
	for i in 6:
		var x := 128 + i * 20
		image.fill_rect(Rect2i(x + 6, 22, 3, 10), Color("30343f"))
		image.fill_rect(Rect2i(x + 11, 22, 3, 10), Color("30343f"))
		image.fill_rect(Rect2i(x + 5, 10, 10, 13), Color(shirts[i]))
		image.fill_rect(Rect2i(x + 7, 3, 6, 7), Color("e9b88f"))
		image.fill_rect(Rect2i(x + 7, 2, 6, 3), Color("231d1c") if i % 3 else Color(shirts[(i + 1) % 6]))
		if i % 2:  # 팔을 든 사람
			image.fill_rect(Rect2i(x + 3, 1, 2, 12), Color("e9b88f"))
			image.fill_rect(Rect2i(x + 15, 1, 2, 12), Color("e9b88f"))
		else:
			image.fill_rect(Rect2i(x + 3, 11, 2, 9), Color("e9b88f"))
			image.fill_rect(Rect2i(x + 15, 11, 2, 9), Color("e9b88f"))
	_mountain_trees(image, rng)
	image.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(image)
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_billboards = m
	return m


## 단풍나무와 자작나무 잎은 밝은 회색으로 그려 정점 색으로 물들인다.
static func _mountain_trees(image: Image, rng: RandomNumberGenerator) -> void:
	image.fill_rect(Rect2i(44, 190, 8, 34), Color("5a3b2a"))
	for i in 46:
		var a := rng.randf_range(0, TAU)
		var r := sqrt(rng.randf())
		var at := Vector2(48 + cos(a) * r * 34.0, 166 + sin(a) * r * 26.0)
		var light := clampf(1.02 - (at.y - 140.0) / 130.0, 0.6, 1.0) * rng.randf_range(0.88, 1.0)
		_blob(image, at, Vector2(rng.randf_range(8, 12), rng.randf_range(7, 10)), Color(light, light, light))
	for x: int in [116, 128, 140]:
		var lean := (x - 128) / 3
		for y in range(140, 224):
			image.fill_rect(Rect2i(x + lean * (224 - y) / 60, y, 4, 1), Color("3a3a38") if rng.randf() < 0.14 else Color("eceae2"))
	for i in 24:
		var light := rng.randf_range(0.75, 1.0)
		_blob(image, Vector2(128 + rng.randf_range(-22, 22), rng.randf_range(136, 184)), Vector2(8, 6), Color(light, light, light))
	image.fill_rect(Rect2i(189, 212, 6, 12), Color("4b3426"))
	for y in range(130, 214):
		var t := (y - 130) / 84.0
		var half := (4.0 + 24.0 * t) * (0.72 + 0.28 * fmod(t * 6.0, 1.0))
		for x in range(int(192 - half), int(192 + half) + 1):
			image.set_pixel(x, y, Color("2b5d43").lightened(0.13 * (1.0 - fmod(t * 6.0, 1.0)) + rng.randf_range(0.0, 0.06)))


static func spectator(i: int) -> Rect2:
	return Rect2((128 + (i % 6) * 20) / 256.0, 0, 20 / 256.0, 0.125)


static func _blob(image: Image, center: Vector2, radius: Vector2, color: Color) -> void:
	for y in range(maxi(int(center.y - radius.y), 0), mini(int(center.y + radius.y) + 1, image.get_height())):
		for x in range(maxi(int(center.x - radius.x), 0), mini(int(center.x + radius.x) + 1, image.get_width())):
			var d := (Vector2(x, y) - center) / radius
			if d.length_squared() <= 1.0:
				image.set_pixel(x, y, color)
