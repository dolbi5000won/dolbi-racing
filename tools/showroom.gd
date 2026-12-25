extends SceneTree
## 개발용: 차 다섯 대를 여러 방향에서 찍는다. sh tools/godot.sh --path . -s tools/showroom.gd -- 저장폴더 [차종 ...]


func _initialize() -> void:
	_shoot.call_deferred()


func _shoot() -> void:
	var args := OS.get_cmdline_user_args()
	var styles: Array = args.slice(1) if args.size() > 1 else CarModel.STYLES.keys()
	Tuning.load_all()
	root.size = Vector2i(1400, 900)
	var world := Node3D.new()
	root.add_child(world)
	Daylight.build(world, "autumn")
	WorldBuilder.ground(world, "asphalt")
	var camera := Camera3D.new()
	camera.fov = 34.0
	world.add_child(camera)
	camera.make_current()
	for style: String in styles:
		var spec: Dictionary = Tuning.cars.values().filter(func(c: Dictionary) -> bool: return c["style"] == style)[0]
		var car := CarModel.build_static(Color(str(spec["paint"])), Color(str(spec["accent"])), style)
		world.add_child(car)
		var views := {"front": Vector3(-3.8, 1.9, -5.0), "rear": Vector3(3.4, 2.1, 5.2), "side": Vector3(7.0, 1.2, 0.0)}
		for view: String in views:
			camera.look_at_from_position(views[view], Vector3(0, 0.55, 0))
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [args[0], style, view])
		car.free()
		print("%s: 가까이 %d, 멀리 %d 삼각형" % [style, CarModel.whole_mesh(style, 0).surface_get_array_len(0) / 3, CarModel.whole_mesh(style, 1).surface_get_array_len(0) / 3])
	quit()
