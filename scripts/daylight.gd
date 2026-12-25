class_name Daylight
extends RefCounted
## 코스마다 다른 하늘과 햇빛. 하늘은 모두 밝고 채도가 높다.

const SKIES := {
	"": {"top": "1f7fe0", "horizon": "bfe6f7", "ground": "7fb9cf", "sun": "ffffff", "energy": 0.6, "angle": Vector3(-55, 35, 0)},
	"autumn": {"top": "1668cf", "horizon": "d3e9f2", "ground": "b9a27a", "sun": "fff0d6", "energy": 0.66, "angle": Vector3(-48, -40, 0)},
	"coal": {"top": "2f7fc4", "horizon": "f3dfb8", "ground": "8f9a80", "sun": "ffdca8", "energy": 0.7, "angle": Vector3(-38, 50, 0)},
}


static func build(parent: Node3D, scenery: String) -> void:
	var look: Dictionary = SKIES.get(scenery, SKIES[""])
	var horizon := Color(str(look["horizon"]))
	var env := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(str(look["top"]))
	sky.sky_horizon_color = horizon
	sky.sky_curve = 0.12
	sky.ground_horizon_color = horizon
	sky.ground_bottom_color = Color(str(look["ground"]))
	sky.sun_angle_max = 6.0
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = horizon
	env.fog_density = 0.0003
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dfeaf5")
	env.ambient_light_energy = 0.38
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	parent.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = look["angle"]
	sun.light_color = Color(str(look["sun"]))
	sun.light_energy = look["energy"]
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	parent.add_child(sun)
