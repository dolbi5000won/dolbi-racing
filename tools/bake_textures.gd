extends SceneTree
## 노면, 땅, 구름, 먼 나무 그림을 만들어 assets/textures/에 저장한다. 외부 그림은 쓰지 않는다.
## 모양이나 색을 바꿨을 때만 다시 돌린다. sh tools/godot.sh --path . -s tools/bake_textures.gd

const SIZE := 512
const OUT := "res://assets/textures/"


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	Tuning.load_all()
	_grain()
	_clouds()
	for surface: String in ["asphalt", "dirt", "gravel", "salt", "mud"]:
		_road(surface)
	await _trees()
	quit()


func _noise(size: int, frequency: float, seed_value: int, octaves := 3, cell := -1) -> Image:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = frequency
	n.fractal_octaves = octaves
	if cell >= 0:
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
		n.cellular_return_type = cell as FastNoiseLite.CellularReturnType
	return n.get_seamless_image(size, size)


## 빨강: 고운 알갱이, 초록: 넓은 얼룩, 파랑: 풀과 잎 뭉치.
func _grain() -> void:
	var size := 256
	var fine := _noise(size, 0.16, 1, 2)
	var broad := _noise(size, 0.016, 2, 4)
	var leaf := _noise(size, 0.075, 3, 1, FastNoiseLite.RETURN_DISTANCE)
	var blade := _noise(size, 0.11, 4, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var image := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			image.set_pixel(x, y, Color(
				clampf(fine.get_pixel(x, y).r * 0.75 + rng.randf() * 0.25, 0, 1), broad.get_pixel(x, y).r,
				clampf((1.0 - leaf.get_pixel(x, y).r) * 0.72 + blade.get_pixel(x, y).r * 0.42 - 0.08, 0, 1)))
	image.save_png(OUT + "grain.png")


func _clouds() -> void:
	var big := _noise(SIZE, 0.006, 21, 5)
	var small := _noise(SIZE, 0.03, 22, 4)
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_L8)
	for y in SIZE:
		for x in SIZE:
			var v := big.get_pixel(x, y).r * 0.78 + small.get_pixel(x, y).r * 0.22
			image.set_pixel(x, y, Color(v, v, v))
	image.save_png(OUT + "clouds.png")


## u는 도로를 가로지르고 v는 길이 방향. 한 장이 12m다.
func _road(surface: String) -> void:
	var base := Color(str(Tuning.surfaces[surface]["color"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(surface)
	var broad := _noise(SIZE, 0.010, 31, 4)
	var fine := _noise(SIZE, 0.09, 32, 3)
	var stone_tone := _noise(SIZE, 0.17, 33, 1, FastNoiseLite.RETURN_CELL_VALUE)
	var stone_edge := _noise(SIZE, 0.17, 33, 1, FastNoiseLite.RETURN_DISTANCE2_SUB)
	var pebble_edge := _noise(SIZE, 0.13, 34, 1, FastNoiseLite.RETURN_DISTANCE)
	var pebble_tone := _noise(SIZE, 0.13, 34, 1, FastNoiseLite.RETURN_CELL_VALUE)
	var crack := _noise(SIZE, 0.013, 35, 1, FastNoiseLite.RETURN_DISTANCE2_SUB)
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var u := x / float(SIZE)
			var wide := broad.get_pixel(x, y).r - 0.5
			var grit := fine.get_pixel(x, y).r - 0.5 + rng.randf_range(-0.22, 0.22)
			# 바퀴가 자주 지나는 두 줄. 가장자리는 얼룩을 따라 흔들린다.
			var rut := minf(absf(u - 0.33 + wide * 0.05), absf(u - 0.67 + wide * 0.05))
			var track := 1.0 - smoothstep(0.02, 0.095, rut)
			var verge := smoothstep(0.38, 0.5, absf(u - 0.5) + wide * 0.06)
			var light := 1.0
			var c := base
			match surface:
				"asphalt":
					light += grit * 0.34 + wide * 0.22 + track * 0.05
					if stone_tone.get_pixel(x, y).r > 0.86:
						light += 0.10
					if crack.get_pixel(x, y).r < 0.014 and wide > 0.13:
						light *= 0.62
					var worn := grit + wide * 0.8 < 0.17
					if absf(absf(u - 0.5) - 0.47) < 0.0065 and worn:
						c = Color("dedcd2")
						light = 1.0 + grit * 0.2
					elif absf(u - 0.5) < 0.0065 and y < SIZE / 2 and worn:
						c = Color("e6ae30")
						light = 1.0 + grit * 0.2
				"dirt", "mud":
					light += grit * 0.26 + wide * 0.42 - track * (0.17 if surface == "dirt" else 0.30) + verge * 0.10
					if track > 0.35:  # 타이어 자국
						light -= 0.05 * track * (1.0 if fposmod(y + absf(fposmod(x, 26.0) - 13.0), 9.0) < 3.5 else -0.4)
					var near := pebble_edge.get_pixel(x, y).r
					if pebble_tone.get_pixel(x, y).r > (0.86 if surface == "dirt" else 0.94) and track < 0.4:
						if near < 0.24:
							c = base.lerp(Color("cdbfa6"), 0.30)
							light += 0.10 - near * 0.5
						elif near < 0.34:
							light -= 0.16
					if surface == "mud" and wide < -0.10 and track > 0.1:  # 고인 물
						c = base.lerp(Color("8fa3ab"), 0.30)
						light = 0.80
				"gravel":
					var gap := stone_edge.get_pixel(x, y).r
					light += (stone_tone.get_pixel(x, y).r - 0.5) * 0.30 * (1.0 - track * 0.7) + wide * 0.26 + grit * 0.14 - track * 0.09
					if gap < 0.13:
						light -= 0.15 * (1.0 - track * 0.7)
					if stone_tone.get_pixel(x, y).r > 0.75:
						c = base.lerp(Color("a89478"), 0.35)
				"salt":
					var edge := crack.get_pixel(x, y).r
					light += wide * 0.14 + grit * 0.09 - track * 0.06
					if edge < 0.05:  # 갈라진 소금 껍질의 솟은 테두리
						c = base.lerp(Color("8fb0bf"), 0.55 if edge < 0.022 else 0.0)
						light += 0.0 if edge < 0.022 else 0.08
			image.set_pixel(x, y, Color(clampf(c.r * light, 0, 1), clampf(c.g * light, 0, 1), clampf(c.b * light, 0, 1)))
	image.save_png(OUT + "road_%s.png" % surface)


## 입체 나무를 옆에서 찍어 한 장에 모은다. 칸 순서는 SurfaceArt.TREES와 같다.
func _trees() -> void:
	var cell := 256
	var atlas := Image.create(cell * SurfaceArt.TREES.size(), cell * Flora.VARIANTS, false, Image.FORMAT_RGBA8)
	var view := SubViewport.new()
	view.size = Vector2i(cell * 2, cell * 2)
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := Node3D.new()
	view.add_child(world)
	Daylight.build(world, "autumn")
	for child in world.get_children():
		if child is WorldEnvironment:
			(child as WorldEnvironment).environment.background_mode = Environment.BG_CLEAR_COLOR
			(child as WorldEnvironment).environment.fog_enabled = false
		elif child is DirectionalLight3D:
			(child as DirectionalLight3D).rotation_degrees = Vector3(-50, 30, 0)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.0
	world.add_child(camera)
	camera.look_at_from_position(Vector3(0, 0.5, 5), Vector3(0, 0.5, 0))
	camera.make_current()
	for k in SurfaceArt.TREES.size():
		for v in Flora.VARIANTS:
			var node := MeshInstance3D.new()
			node.mesh = Flora.mesh(SurfaceArt.TREES[k], v)
			world.add_child(node)
			for i in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			var shot := view.get_texture().get_image()
			shot.convert(Image.FORMAT_RGBA8)
			shot.fix_alpha_edges()
			shot.resize(cell, cell, Image.INTERPOLATE_LANCZOS)
			atlas.blit_rect(shot, Rect2i(0, 0, cell, cell), Vector2i(k * cell, v * cell))
			print("%s %d: %d 삼각형" % [SurfaceArt.TREES[k], v, node.mesh.surface_get_array_len(0) / 3])
			node.free()
	atlas.save_png(OUT + "trees.png")
