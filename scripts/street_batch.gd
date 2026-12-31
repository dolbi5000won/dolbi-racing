class_name StreetBatch
extends RefCounted
## 밤거리의 네모난 면을 모은다. MeshBatch와 달리 면마다 그림에서의 자리와 셰이더에 넘길 네 값을 담고, 모서리마다 빛깔을 따로 준다.
## 빛깔은 1보다 밝을 수 있어 BRIGHT로 나눈 제곱근으로 담는다. 되돌리는 일은 StreetArt의 셰이더가 한다.

const BRIGHT := 8.0
const WHOLE := Vector4(0, 0, 1, 1)

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var extras := PackedFloat32Array()
var index := PackedInt32Array()


## 점은 보는 쪽에서 왼쪽 아래, 오른쪽 아래, 오른쪽 위, 왼쪽 위 차례다. uv는 [왼쪽, 위, 오른쪽, 아래].
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv: Vector4, light: Color, extra := Vector4.ZERO) -> void:
	var ink := pack(light)
	wash(a, b, c, d, uv, ink, ink, ink, ink, extra)


## 모서리마다 빛깔이 다른 면. 빛깔은 pack()을 거친 값이고 차례는 점과 같다.
func wash(a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv: Vector4, ia: Color, ib: Color, ic: Color, id: Color, extra := Vector4.ZERO) -> void:
	var first := verts.size()
	var n := (b - a).cross(d - a).normalized()
	verts.append_array([a, b, c, d])
	normals.append_array([n, n, n, n])
	colors.append_array([ia, ib, ic, id])
	uvs.append_array([Vector2(uv.x, uv.w), Vector2(uv.z, uv.w), Vector2(uv.z, uv.y), Vector2(uv.x, uv.y)])
	extras.append_array([extra.x, extra.y, extra.z, extra.w, extra.x, extra.y, extra.z, extra.w,
		extra.x, extra.y, extra.z, extra.w, extra.x, extra.y, extra.z, extra.w])
	index.append_array([first, first + 3, first + 2, first, first + 2, first + 1])


## 벽 앞의 네모. at의 x는 읽는 방향, y는 위, z는 벽에서 길 쪽이다. r은 [왼쪽, 아래, 오른쪽, 위] (m).
func pane(at: Transform3D, r: Vector4, z: float, uv: Vector4, light: Color, extra := Vector4.ZERO) -> void:
	quad(at * Vector3(r.x, r.y, z), at * Vector3(r.z, r.y, z), at * Vector3(r.z, r.w, z), at * Vector3(r.x, r.w, z), uv, light, extra)


## 여섯 면 가운데 바닥을 뺀 다섯 면. uv는 면마다 미터 단위로 준다.
func block(at: Transform3D, low: Vector3, high: Vector3, light: Color, extra := Vector4.ZERO) -> void:
	var s := high - low
	var p := func(x: float, y: float, z: float) -> Vector3: return at * Vector3(high.x if x else low.x, high.y if y else low.y, high.z if z else low.z)
	quad(p.call(0, 0, 1), p.call(1, 0, 1), p.call(1, 1, 1), p.call(0, 1, 1), Vector4(0, s.y, s.x, 0), light, extra)
	quad(p.call(1, 0, 0), p.call(0, 0, 0), p.call(0, 1, 0), p.call(1, 1, 0), Vector4(0, s.y, s.x, 0), light, extra)
	quad(p.call(0, 0, 0), p.call(0, 0, 1), p.call(0, 1, 1), p.call(0, 1, 0), Vector4(0, s.y, s.z, 0), light, extra)
	quad(p.call(1, 0, 1), p.call(1, 0, 0), p.call(1, 1, 0), p.call(1, 1, 1), Vector4(0, s.y, s.z, 0), light, extra)
	quad(p.call(0, 1, 1), p.call(1, 1, 1), p.call(1, 1, 0), p.call(0, 1, 0), Vector4(0, s.z, s.x, 0), light, extra)


static func pack(light: Color) -> Color:
	return Color(sqrt(maxf(light.r, 0.0) / BRIGHT), sqrt(maxf(light.g, 0.0) / BRIGHT), sqrt(maxf(light.b, 0.0) / BRIGHT), light.a)


static func unpack(ink: Color) -> Color:
	return Color(ink.r * ink.r, ink.g * ink.g, ink.b * ink.b) * BRIGHT


func commit(parent: Node3D, material: Material, layers: int, seen_from := 0.0) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_CUSTOM0] = extras
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.surface_set_material(0, material)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.layers = layers
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = seen_from
	parent.add_child(node)
	return node
