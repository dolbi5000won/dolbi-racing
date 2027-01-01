class_name WorldBuilder
extends RefCounted
## 중심선이나 직사각형 구역에서 노면, 벽, 바닥을 만든다. 노면 종류는 충돌체의 meta에 둔다.

static var _speckle_texture: Texture2D


static func ground(parent: Node3D, surface := "mud", size := 2400.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(size, 2.0, size)
	var body := _body(parent, surface, shape)
	body.position.y = -1.01
	var h := size / 2.0
	var y := -0.06
	_mesh(parent, PackedVector3Array([Vector3(-h, y, -h), Vector3(h, y, -h), Vector3(h, y, h),
		Vector3(-h, y, -h), Vector3(h, y, h), Vector3(-h, y, h)]),
		_surface_color(surface).lerp(Color("6f8a4a"), 0.65), true)


static func patch(parent: Node3D, surface: String, center: Vector3, size: Vector2) -> void:
	var h := size / 2.0
	var a := center + Vector3(-h.x, 0, -h.y)
	var b := center + Vector3(h.x, 0, -h.y)
	var c := center + Vector3(h.x, 0, h.y)
	var d := center + Vector3(-h.x, 0, h.y)
	_surface_body(parent, surface, PackedVector3Array([a, b, c, a, c, d]))


static func course(parent: Node3D, c: Course) -> void:
	# 노면 종류와 길이 구간별로 나눠, 화면 밖 구간은 그리지 않게 한다.
	var chunks := {}
	for i in c.span_count():
		var key := "%s:%d" % [c.surfaces[i], i / 100]
		if not chunks.has(key):
			chunks[key] = MeshBatch.new()
		_road_piece(chunks[key], c, i, c.half_width, -c.half_width, 0.0)
	for key: String in chunks:
		var surface: String = key.get_slice(":", 0)
		var batch: MeshBatch = chunks[key]
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(batch.verts)
		_body(parent, surface, shape)
		if not c.scenery in ["neon", "world"] and not Daylight.is_street(c.scenery):  # 밤거리의 길바닥은 풍경이 그린다
			var road := batch.commit(parent, SurfaceArt.road(surface))
			if surface == "ice":  # 호수에 비친 풍경을 찍을 때 길이 가리지 않게 한다
				road.layers = SnowArt.ICE
	_walls(parent, c)
	if c.closed:
		_finish_line(parent, c)


static func _road_piece(batch: MeshBatch, c: Course, i: int, left: float, right: float, drop: float) -> void:
	var down := Vector3.DOWN * drop
	var first := batch.verts.size()
	batch.quad(c.edge(i, left) + down, c.edge(i, right) + down, c.edge(i + 1, right) + down, c.edge(i + 1, left) + down, Color.WHITE)
	var v0 := i * c.spacing / 12.0
	var v1 := (i + 1) * c.spacing / 12.0
	var uv := [Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v0), Vector2(1, v1), Vector2(0, v1)]
	for k in 6:
		batch.uvs[first + k] = uv[k]


static func _surface_body(parent: Node3D, surface: String, tris: PackedVector3Array) -> void:
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(tris)
	_body(parent, surface, shape)
	_mesh(parent, tris, _surface_color(surface), true)


static func _walls(parent: Node3D, c: Course) -> void:
	var faces := PackedVector3Array()
	var light := PackedVector3Array()
	var dark := PackedVector3Array()
	var visible_up := Vector3.UP * 0.9
	if not c.closed:
		for i: int in [0, c.size() - 1]:
			faces.append_array(_quad(c.edge(i, c.wall_offset) - Vector3.UP, c.edge(i, -c.wall_offset) - Vector3.UP, Vector3.UP * 5.0))
	for side: float in [-1.0, 1.0]:
		for i in c.span_count():
			var a := c.edge(i, side * c.wall_offset)
			var b := c.edge(i + 1, side * c.wall_offset)
			# 충돌 벽은 보이는 것보다 높게 세워 차가 넘어가지 않게 한다.
			faces.append_array(_quad(a - Vector3.UP, b - Vector3.UP, Vector3.UP * 5.0))
			if (i / 3) % 2 == 0:
				light.append_array(_quad(a, b, visible_up))
			else:
				dark.append_array(_quad(a, b, visible_up))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	body.collision_layer = Vehicle.LAYER_WALL
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	if c.scenery != "":
		return
	_mesh(parent, light, Color("f2f2ee"))
	_mesh(parent, dark, Color("d2483c"))


static func _finish_line(parent: Node3D, c: Course) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(c.half_width * 2.0, 0.02, 1.0)
	box.material = _material(Color.WHITE)
	var line := MeshInstance3D.new()
	line.mesh = box
	line.transform = Transform3D(Basis(Vector3.UP, c.headings[0]), c.points[0])
	parent.add_child(line)


static func _quad(a: Vector3, b: Vector3, up: Vector3) -> PackedVector3Array:
	return PackedVector3Array([a, b, b + up, a, b + up, a + up])


static func _body(parent: Node3D, surface: String, shape: Shape3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Vehicle.LAYER_ROAD
	body.collision_mask = 0
	body.set_meta("surface", surface)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


static func _mesh(parent: Node3D, tris: PackedVector3Array, color: Color, speckled := false) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in tris:
		st.set_uv(Vector2(v.x, v.z) / 12.0)
		st.add_vertex(v)
	st.generate_normals()
	var material := _material(color)
	if speckled:
		material.albedo_texture = _speckle()
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	st.set_material(material)
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	parent.add_child(mesh)


## 속도와 미끄러지는 방향이 눈에 보이도록 노면에 까는 얼룩무늬.
static func _speckle() -> Texture2D:
	if _speckle_texture:
		return _speckle_texture
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var image := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for x in 64:
		for y in 64:
			var v := rng.randf_range(0.86, 1.0)
			if rng.randf() < 0.04:
				v = 0.6
			image.set_pixel(x, y, Color(v, v, v))
	image.generate_mipmaps()
	_speckle_texture = ImageTexture.create_from_image(image)
	return _speckle_texture


static func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _surface_color(surface: String) -> Color:
	return Color(str(Tuning.surfaces[surface]["color"]))
