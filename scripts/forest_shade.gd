class_name ForestShade
extends SubViewport
## 숲이 드리운 긴 그림자를 위에서 내려다본 그림 한 장에 담는다. 한 번만 그린다.
## 나무 하나는 해 반대쪽으로 길게 뻗은 삼각형이고, 끝으로 갈수록 햇빛이 돌아 들어와 부드럽게 번진다.

## 그림 한 칸의 크기(m)와 한 변의 가장 큰 칸 수.
const GRAIN := 0.8
const LARGEST := 4096.0


## trees: [밑동 자리(Vector3), 키] 목록. area는 그림이 덮는 땅(x, z).
static func create(parent: Node3D, trees: Array, area: Rect2, sun: Vector3) -> ForestShade:
	var view := ForestShade.new()
	view.name = "ForestShade"
	var grain := maxf(GRAIN, maxf(area.size.x, area.size.y) / LARGEST)
	view.size = Vector2i(ceili(area.size.x / grain), ceili(area.size.y / grain))
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var white := ColorRect.new()
	white.color = Color.WHITE
	white.size = view.size
	view.add_child(white)
	var away := -Vector2(sun.x, sun.z).normalized()
	var reach := Vector2(sun.x, sun.z).length() / maxf(sun.y, 0.05)
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_2D
	many.use_custom_data = true
	many.mesh = quad
	many.instance_count = trees.size()
	for i in trees.size():
		var foot: Vector3 = trees[i][0]
		var tall: float = trees[i][1]
		var long := tall * reach * 0.96
		var wide := tall * 0.62 + long * 0.10
		var middle := (Vector2(foot.x, foot.z) + away * long * 0.5 - area.position) / grain
		many.set_instance_transform_2d(i, Transform2D(away * long / grain, away.orthogonal() * wide / grain, middle))
		many.set_instance_custom_data(i, Color(tall * 0.40 / wide, long, wide, 0))
	var node := MultiMeshInstance2D.new()
	node.multimesh = many
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = "shader_type canvas_item;
render_mode blend_mul, unshaded;
varying vec4 told;
void vertex() { told = INSTANCE_CUSTOM; }
void fragment() {
	float t = UV.x;  // 0은 밑동, 1은 나무 끝의 그림자
	float half_ = told.x * mix(1.0, 0.10, t) * smoothstep(-0.02, 0.10, t);
	float soft = (0.45 + told.y * t * 0.055) / told.z;  // 멀수록 넓게 번진다
	float side = abs(UV.y - 0.5);
	float dark = smoothstep(half_ + soft, max(half_ - soft, -soft), side) * smoothstep(1.0, 0.82, t) * smoothstep(0.0, 0.02, t);
	COLOR = vec4(vec3(1.0 - dark * mix(0.80, 0.42, t)), 1.0);
}"
	node.material = paint
	view.add_child(node)
	parent.add_child(view)
	SnowArt.share_forest(view.get_texture(), area)
	return view
