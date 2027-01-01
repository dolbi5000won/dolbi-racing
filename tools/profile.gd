extends SceneTree
## 개발용: 한 장면을 멈춰 세우고 요소를 하나씩 끄며 프레임 시간을 잰다.
## sh tools/godot.sh --path . --windowed --resolution 1920x1080 --disable-vsync -s tools/profile.gd -- --autopilot --map=coal --stop=12

var _world: Node


func _initialize() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	_run.call_deferred(game)


func _run(game: Node) -> void:
	var stop := 12.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stop="):
			stop = float(arg.get_slice("=", 1))
	await create_timer(stop).timeout
	paused = true
	game._surround.process_mode = Node.PROCESS_MODE_ALWAYS  # 멈춘 동안에도 달릴 때처럼 찍는다
	_world = game._world
	print("창 %s, 3D 배율 %.2f, MSAA %d, 0ms" % [root.size, root.scaling_3d_scale, root.msaa_3d])
	var suns := _world.find_children("*", "DirectionalLight3D", true, false)  # 네온 밤거리에는 해도 달도 없다
	var trees := _plants(["maple", "pine", "spruce", "birch", "snowfir"])
	await _measure("전체")
	if not suns.is_empty():
		await _measure("그림자 끔", func(on: bool) -> void: suns[0].shadow_enabled = on)
	for mirror: StreetMirror in _world.find_children("StreetMirror", "SubViewport", true, false):
		await _measure("젖은 길 거울 끔", func(on: bool) -> void: mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED)
	for mirror: LakeMirror in _world.find_children("LakeMirror", "SubViewport", true, false):
		var mode := mirror.render_target_update_mode  # 호수에서 멀면 이미 꺼져 있다
		await _measure("호수 거울 끔", func(on: bool) -> void: mirror.render_target_update_mode = mode if on else SubViewport.UPDATE_DISABLED)
	await _measure("전조등 빛줄기 끔", func(on: bool) -> void:
		for n: Node3D in root.find_children("Beam", "MeshInstance3D", true, false):
			n.visible = on)
	await _measure("움직임 번짐 끔", func(on: bool) -> void: game._blur.visible = on)
	await _measure("둘레 풍경 끔", func(on: bool) -> void: game._surround.process_mode = Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_DISABLED)
	await _measure("빛 번짐 끔", func(on: bool) -> void: FilmLook._env.glow_enabled = on)
	await _measure("색보정 끔", func(on: bool) -> void: FilmLook._env.adjustment_enabled = on)
	await _without("가까운 나무", trees)
	await _without("풀과 갈대", _plants(["grass", "reed"]))
	await _without("관중", _plants(["person"]))
	await _without("먼 나무", _world.find_children("*", "MultiMeshInstance3D", true, false).filter(func(n: MultiMeshInstance3D) -> bool: return n.multimesh.mesh == SurfaceArt.far_tree_quad()))
	await _without("건물과 소품", _using(SurfaceArt.solid()))
	await _without("땅", _world.find_children("*", "MeshInstance3D", true, false).filter(func(n: MeshInstance3D) -> bool:
		var m := n.mesh.surface_get_material(0) if n.mesh and n.mesh.get_surface_count() else null
		return m is ShaderMaterial and (m as ShaderMaterial).get_shader_parameter("rock") != null))
	await _without("상대 차량", game._race.rivals.list.map(func(r: Rivals.Rival) -> Node3D: return r.node))
	var had_msaa := root.msaa_3d == Viewport.MSAA_DISABLED
	await _measure("MSAA 반대로", func(on: bool) -> void: root.msaa_3d = Viewport.MSAA_DISABLED if on == had_msaa else Viewport.MSAA_2X)
	var scale := root.scaling_3d_scale
	await _measure("3D 해상도 75%", func(on: bool) -> void: root.scaling_3d_scale = scale if on else scale * 0.75)
	await _measure("계기판 빼고", func(on: bool) -> void:
		for layer: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
			layer.visible = on)
	await _measure("전체 다시")
	quit()


func _plants(kinds: Array) -> Array:
	var meshes := []
	for k: String in kinds:
		for v in Flora.PEOPLE if k == "person" else Flora.VARIANTS:
			meshes.append(Flora.mesh(k, v))
			meshes.append(Flora.mesh(k, v, true))
	return _world.find_children("*", "MultiMeshInstance3D", true, false).filter(func(n: MultiMeshInstance3D) -> bool: return n.multimesh.mesh in meshes)


func _using(material: Material) -> Array:
	return _world.find_children("*", "MeshInstance3D", true, false).filter(func(n: MeshInstance3D) -> bool:
		return n.mesh and n.mesh.get_surface_count() and n.mesh.surface_get_material(0) == material)


func _without(title: String, nodes: Array) -> void:
	await _measure(title + " 빼고", func(on: bool) -> void:
		for n: Node3D in nodes:
			n.visible = on)


func _measure(title: String, toggle := Callable()) -> void:
	if toggle.is_valid():
		toggle.call(false)
	for i in 20:
		await process_frame
	var start := Time.get_ticks_usec()
	for i in 60:
		await process_frame
	var ms := (Time.get_ticks_usec() - start) / 60000.0
	print("%s: %.1fms, 삼각형 %dk, 그리기 %d" % [title, ms, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	if toggle.is_valid():
		toggle.call(true)
