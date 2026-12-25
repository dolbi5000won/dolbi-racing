extends SceneTree
## 개발용: 다섯 차의 실내를 앞·왼쪽·오른쪽·아래로 찍어 한 장으로 잇는다. sh tools/godot.sh --path . -s tools/cockpit.gd -- 저장폴더 [차 ...]


func _initialize() -> void:
	_shoot.call_deferred()


func _shoot() -> void:
	var args := OS.get_cmdline_user_args()
	Tuning.load_all()
	root.size = Vector2i(1280, 720)
	var world := Node3D.new()
	root.add_child(world)
	var course := Course.load_file(Session.COURSES[0]["path"])
	Daylight.build(world, course.scenery)
	WorldBuilder.course(world, course)
	CourseScenery.create(world, course, 8)
	var camera := Camera3D.new()
	camera.fov = 60.0
	camera.far = 2600.0
	world.add_child(camera)
	camera.make_current()
	for id: String in args.slice(1) if args.size() > 1 else Tuning.cars.keys():
		Tuning.select_car(id)
		var car := Vehicle.new()
		car.freeze = true
		var visual := CarVisual.new()
		visual.car = car
		car.add_child(visual)
		world.add_child(car)
		car.global_transform = course.place(150.0, -2.4).translated(Vector3.UP * 0.5)
		visual.inside = true
		var eye := CarInterior.eye(Tuning.spec()["style"])
		var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
		var spot := 0
		for view: Array in [[0.0, -0.06], [1.3, -0.1], [-1.2, -0.25], [-0.35, -0.55]]:
			camera.global_transform = car.global_transform * Transform3D(Basis(Vector3.UP, view[0]) * Basis(Vector3.RIGHT, view[1]), eye)
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			shot.resize(960, 540, Image.INTERPOLATE_LANCZOS)
			shot.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(shot, Rect2i(0, 0, 960, 540), Vector2i(spot % 2 * 960, spot / 2 * 540))
			spot += 1
		sheet.save_png("%s/inside_%s.png" % [args[0], id])
		car.free()
	quit()
