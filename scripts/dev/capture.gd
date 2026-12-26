class_name Capture
extends Node
## 개발용: 자동으로 달리며 화면과 프레임 시간을 남긴다. README의 '화면 확인용 인자' 참고.

var game: Node3D  # main.gd


## 정해진 시각마다 화면을 저장하고, 그동안의 프레임 시간을 요약한다.
func take_shots(path: String, times: PackedStringArray) -> void:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var clock := 0.0
	var frames: Array[float] = []
	var slow: Array[String] = []
	var gpu: Array[float] = []
	Engine.max_fps = int(game._args.get("fps", "0"))
	for n in times.size():
		while clock < float(times[n]):
			await get_tree().process_frame
			var dt := get_process_delta_time()
			clock += dt
			if clock > 1.5:
				frames.append(dt * 1000.0)
				if dt > 0.025:
					slow.append("%.1f초 %.0f(계산 %.0f+%.0f, 그리기 %.0f)" % [clock, dt * 1000.0,
						Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
						RenderingServer.viewport_get_measured_render_time_gpu(vp)])
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [path.trim_suffix(".png"), times[n]])
		await get_tree().process_frame
		await get_tree().process_frame
	if game._scenery:
		print("랜드마크: ", game._scenery.placed)
	print("25ms를 넘은 프레임 %d/%d: " % [slow.size(), frames.size()], slow.slice(0, 12))
	frames.sort()
	gpu.sort()
	print("화면 %s | 중앙값 %.1fms, 느린 1%% %.1fms, GPU 중앙값 %.1f 느린 1%% %.1fms, 그리기 %d" % [
		DisplayServer.window_get_size(),
		frames[frames.size() / 2], frames[int(frames.size() * 0.99)], gpu[gpu.size() / 2], gpu[int(gpu.size() * 0.99)],
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()


## 랜드마크마다 조금 앞에서 화면을 저장한다. 모양을 고칠 때 쓴다.
func tour(folder: String) -> void:
	while not game._scenery or not game._race:
		await get_tree().process_frame
	var stops: Array = game._scenery.stops()
	var course: Course = game._race.course
	game._camera.set_process(false)  # 달려가지 않고 카메라만 자리마다 옮긴다
	game._camera.fov = 72.0
	for i in stops.size():
		var far: float = 210.0 if "타워" in stops[i][0] else (0.0 if "한강" in stops[i][0] else 80.0)
		game._camera.global_transform = course.place(maxf(stops[i][1] - far, course.start_distance), 0.0).translated(Vector3.UP * 2.4)
		for n in 4:  # 가까이서만 보이는 모양이 바뀔 틈을 준다
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/tour_%d.png" % [folder, i])
		print(i, " ", stops[i])
	get_tree().quit()
