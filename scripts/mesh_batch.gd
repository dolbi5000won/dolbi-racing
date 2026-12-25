class_name MeshBatch
extends RefCounted
## 정점 색을 칠한 각진 면을 모아 메시 하나로 만든다. 그리기 횟수를 줄이려고 묶는다.

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()


func tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	verts.append_array([a, b, c])
	normals.append_array([n, n, n])
	colors.append_array([color, color, color])
	uvs.append_array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


## a-b-c-d는 둘레 순서.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	tri(a, b, c, color)
	tri(a, c, d, color)


## 그림 한 장짜리 사각형. base는 아래쪽 가운데.
func sprite(base: Vector3, right: Vector3, size: Vector2, uv: Rect2, flip := false, tint := Color.WHITE) -> void:
	var r := right * size.x * 0.5
	var up := Vector3.UP * size.y
	var u0 := uv.end.x if flip else uv.position.x
	var u1 := uv.position.x if flip else uv.end.x
	var p := [base - r + up, base + r + up, base + r, base - r]
	var t := [Vector2(u0, uv.position.y), Vector2(u1, uv.position.y), Vector2(u1, uv.end.y), Vector2(u0, uv.end.y)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		verts.append(p[i])
		normals.append(Vector3.UP)
		colors.append(tint)
		uvs.append(t[i])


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
