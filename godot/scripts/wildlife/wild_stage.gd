class_name WildStage
# Warm, hazy presentation stage for the wildlife gallery / close-up scenes.
# Note: Godot 4.3 GL Compatibility on Mesa llvmpipe (software GL used for screenshots) over-brightens lit
# surfaces by roughly 4-5x whenever a WorldEnvironment is present, so light energies are scaled down there.
const S = preload("res://scripts/wildlife/wild_sculpt.gd")

static func light_scale() -> float:
	var a := RenderingServer.get_video_adapter_name().to_lower()
	return 0.2 if a.contains("llvmpipe") or a.contains("softpipe") else 1.0

static func build(root: Node3D, ground_r: float = 9.0, sun_rot: Vector3 = Vector3(-38, 35, 0)) -> void:
	var ls := light_scale()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("8FA9D0")
	sm.sky_horizon_color = Pal.HAZE
	sm.ground_horizon_color = Pal.HAZE
	sm.ground_bottom_color = Color("7C8A5A")
	sm.sun_angle_max = 20.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Pal.AMBIENT
	env.ambient_light_energy = 0.8 * ls
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Pal.HAZE
	env.fog_density = 0.01
	env.fog_sky_affect = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Pal.SUN
	sun.light_energy = 1.3 * ls
	sun.rotation_degrees = sun_rot
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.85
	sun.directional_shadow_max_distance = 30.0
	root.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("B9C4E6")
	fill.light_energy = 0.3 * ls
	fill.rotation_degrees = Vector3(-20, sun_rot.y + 160, 0)
	root.add_child(fill)
	# ground: a soft mossy mound
	var g := S.blob(Vector3(ground_r, 0.35, ground_r), Pal.MOSS, 0.04, 24, 3, Pal.FERN)
	g = S.paint(g, func(p, _n, _c):
		var k: float = clamp(1.0 - Vector2(p.x, p.z).length() / ground_r, 0.0, 1.0)
		return Pal.MOSS.lerp(Pal.FERN, k * 0.7).lerp(Color("A9A866"), max(0.0, sin(p.x * 1.3) * sin(p.z * 1.1)) * 0.25))
	var gm := S.mi(S.merge([g]), Clay.mat(Color.WHITE, 0.95, 0.5, 12.0), root, Vector3(0, -0.35, 0))
	gm.name = "ground"
