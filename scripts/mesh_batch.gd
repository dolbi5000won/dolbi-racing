class_name MeshBatch
extends RefCounted
## 정점 색을 칠한 각진 면을 모아 메시 하나로 만든다. 그리기 횟수를 줄이려고 묶는다.

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
## 뒤이어 넣는 면의 uv. 차 재질은 이것으로 광택과 도색 자리를 구별한다(CarModel 참고).
var finish := Vector2.ZERO


func tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	verts.append_array([a, b, c])
	normals.append_array([n, n, n])
	colors.append_array([color, color, color])
	uvs.append_array([finish, finish, finish])


## a-b-c-d는 둘레 순서.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	tri(a, b, c, color)
	tri(a, c, d, color)


## 꼭짓점마다 법선을 따로 주어 둥글게 보이는 면. 감는 방향은 법선에 맞춘다.
func smooth_tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, color: Color) -> void:
	var face := (c - a).cross(b - a)
	if face.length_squared() < 1e-12:
		return
	if face.dot(na + nb + nc) >= 0.0:
		verts.append_array([a, b, c])
		normals.append_array([na, nb, nc])
	else:
		verts.append_array([a, c, b])
		normals.append_array([na, nc, nb])
	colors.append_array([color, color, color])
	uvs.append_array([finish, finish, finish])


func smooth_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, color: Color) -> void:
	smooth_tri(a, b, c, na, nb, nc, color)
	smooth_tri(a, c, d, na, nc, nd, color)


## 모서리를 r만큼 둥글린 상자.
func rounded_box(at: Transform3D, size: Vector3, r: float, color: Color) -> void:
	r = minf(r, minf(size.x, minf(size.y, size.z)) * 0.49)
	var inner := size / 2.0 - Vector3.ONE * r
	var axes: Array[Vector3] = [at.basis.x, at.basis.y, at.basis.z]
	var point := func(s: Vector3, axis: int) -> Vector3:
		var p := s * inner
		p[axis] += s[axis] * r
		return at * p
	for a in 3:
		var u := (a + 1) % 3
		var v := (a + 2) % 3
		for sa: float in [-1.0, 1.0]:
			var p: Array[Vector3] = []
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var s := Vector3.ZERO
				s[a] = sa
				s[u] = c.x
				s[v] = c.y
				p.append(point.call(s, a))
			var n := axes[a] * sa
			smooth_quad(p[0], p[1], p[2], p[3], n, n, n, n, color)
			for su: float in [-1.0, 1.0]:  # a면과 u면 사이의 모서리
				var s0 := Vector3.ZERO
				s0[a] = sa
				s0[u] = su
				s0[v] = -1.0
				var s1 := s0
				s1[v] = 1.0
				var m := axes[u] * su
				smooth_quad(point.call(s0, a), point.call(s1, a), point.call(s1, u), point.call(s0, u), n, n, m, m, color)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var s := Vector3(x, y, z)
				smooth_tri(point.call(s, 0), point.call(s, 1), point.call(s, 2), axes[0] * x, axes[1] * y, axes[2] * z, color)


## 단면을 x축 둘레로 돌려 만든 둥근 물체. profile은 (축 방향 위치, 반지름). other를 주면 두 색이 번갈아 나온다.
func lathe(at: Transform3D, profile: Array, sides: int, color: Color, other := Color.TRANSPARENT) -> void:
	for k in profile.size() - 1:
		var p: Vector2 = profile[k]
		var q: Vector2 = profile[k + 1]
		var along := (q - p).normalized()
		var n := Vector2(-along.y, along.x)
		for i in sides:
			var a := TAU * i / sides
			var c := TAU * (i + 1) / sides
			var u := Vector3(0, cos(a), sin(a))
			var v := Vector3(0, cos(c), sin(c))
			var nu := at.basis * (u * n.y + Vector3(n.x, 0, 0))
			var nv := at.basis * (v * n.y + Vector3(n.x, 0, 0))
			smooth_quad(at * (u * p.y + Vector3(p.x, 0, 0)), at * (v * p.y + Vector3(p.x, 0, 0)), at * (v * q.y + Vector3(q.x, 0, 0)), at * (u * q.y + Vector3(q.x, 0, 0)),
				nu, nv, nv, nu, color if other.a == 0.0 or i % 2 else other)


func box(at: Transform3D, size: Vector3, color: Color) -> void:
	var h := size / 2.0
	var p: Array[Vector3] = []
	for y: float in [-h.y, h.y]:
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			p.append(at * Vector3(corner.x * h.x, y, corner.y * h.z))
	quad(p[4], p[5], p[6], p[7], color)
	quad(p[3], p[2], p[1], p[0], color)
	quad(p[7], p[6], p[2], p[3], color)
	quad(p[5], p[4], p[0], p[1], color)
	quad(p[4], p[7], p[3], p[0], color)
	quad(p[6], p[5], p[1], p[2], color)


func cone(base: Vector3, radius: float, height: float, sides: int, color: Color, top := 0.0) -> void:
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var pa := Vector3(cos(a), 0, sin(a))
		var pb := Vector3(cos(b), 0, sin(b))
		var shade := color.darkened(0.08 * (i % 2))
		quad(base + pa * radius * top + Vector3.UP * height, base + pb * radius * top + Vector3.UP * height,
			base + pb * radius, base + pa * radius, shade)


## 미리 만들어 둔 묶음을 at 자리에 옮겨 찍는다. 같은 건물을 여러 번 세울 때 면을 새로 만드는 것보다 훨씬 빠르다.
## at에 크기 바꾸기가 들어 있으면 법선이 틀어지므로 돌리기와 옮기기만 쓴다.
func stamp(other: MeshBatch, at: Transform3D) -> void:
	verts.append_array(at * other.verts)
	normals.append_array(Transform3D(at.basis, Vector3.ZERO) * other.normals)
	colors.append_array(other.colors)
	uvs.append_array(other.uvs)


func triangle_count() -> int:
	return verts.size() / 3


func to_mesh(material: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if verts.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return mesh


func commit(parent: Node3D, material: Material, shadows := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = to_mesh(material)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


static func paint(unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	m.metallic_specular = 0.1
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m
