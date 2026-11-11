extends RefCounted
# Sky, sun/moon, ambient, fog and weather, keyed by time of day.

var env := Environment.new()
var sky_mat := ShaderMaterial.new()
var sun := DirectionalLight3D.new()
var we := WorldEnvironment.new()
var rain: CPUParticles3D
var hours := 9.0
var weather := "clear"
var glow_amount := 0.0     # 0 day .. 1 night (lanterns/windows)
var night := 0.0
var horizon := Color.WHITE
var zenith := Color.WHITE

# hour, zenith, horizon, glow, light colour, light energy, ambient, ambient energy, fog colour, cloud lit, cloud shade, night
const KEYS := [
	[0.0, "141B36", "33395E", "4B4A7A", "9FB4E8", 0.32, "5A68A0", 0.55, "2C3456", "565E86", "262B48", 1.0],
	[4.6, "1E2648", "5A5378", "C07A70", "9FB4E8", 0.2, "62679E", 0.55, "4A4568", "7A6A88", "3A3858", 0.85],
	[6.0, "5E7AB8", "F0BFA0", "FFA870", "FFB27A", 0.85, "9A98C8", 0.62, "E6BEA8", "FFE0C8", "B08AA0", 0.15],
	[7.5, "6A98D2", "F0D6BC", "FFC890", "FFD3A0", 1.15, "8FA3C8", 0.7, "E8D2BC", "FFF2E0", "B8B0C8", 0.0],
	[9.0, "6C9DD6", "EADCC6", "FFD9A0", "FFD9A0", 1.3, "8FA3C8", 0.75, "E6D8C2", "FFF6E8", "BFC0D4", 0.0],
	[13.0, "5E94D4", "E6E2D4", "FFE6C0", "FFEBD0", 1.4, "8FA3C8", 0.8, "E2DCCC", "FFFFF8", "C4C8DA", 0.0],
	[16.5, "6696D0", "ECD8BC", "FFCC90", "FFD49C", 1.3, "8FA3C8", 0.75, "E8D4BA", "FFF0DC", "C2B8CC", 0.0],
	[18.6, "5664A0", "F4AE82", "FF9A60", "FFA066", 0.95, "8E86B6", 0.62, "E2AE92", "FFD0A8", "A8809A", 0.05],
	[19.8, "323C78", "C0788A", "F08060", "FF8A5A", 0.35, "7A72A8", 0.55, "8C6A84", "D08C90", "6A5478", 0.35],
	[21.0, "1C2444", "463E66", "6A5A8A", "9FB4E8", 0.28, "5A68A0", 0.55, "343A5E", "5E6088", "2A2E4C", 0.9],
	[24.0, "141B36", "33395E", "4B4A7A", "9FB4E8", 0.32, "5A68A0", 0.55, "2C3456", "565E86", "262B48", 1.0]]

func setup(parent: Node3D) -> void:
	sky_mat.shader = preload("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.9
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_density = 0.012
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.25
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.02
	we.environment = env
	we.name = "WorldEnvironment"
	parent.add_child(we)
	sun.name = "Sun"
	sun.shadow_enabled = not OS.get_cmdline_user_args().has("--noshadow")
	sun.shadow_blur = 2.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 38.0
	sun.directional_shadow_split_1 = 0.3
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.5
	sun.shadow_opacity = 0.78
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	parent.add_child(sun)
	rain = CPUParticles3D.new()
	rain.name = "Rain"
	rain.amount = 1400; rain.lifetime = 1.1; rain.preprocess = 1.0
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(18, 0.5, 18)
	rain.direction = Vector3(0.12, -1, 0.05); rain.spread = 3.0
	rain.initial_velocity_min = 16.0; rain.initial_velocity_max = 20.0
	rain.gravity = Vector3(0, -9.8, 0)
	rain.particle_flag_align_y = true
	var q := QuadMesh.new(); q.size = Vector2(0.025, 0.55)
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(0.85, 0.9, 1.0, 0.35); rm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	rm.billboard_keep_scale = true
	q.material = rm
	rain.mesh = q
	rain.local_coords = false
	rain.emitting = false; rain.visible = false
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(rain)

static func _lerp_key(a: Array, b: Array, t: float) -> Array:
	var out := []
	for i in a.size():
		if a[i] is String:
			out.append(Color(a[i]).lerp(Color(b[i]), t))
		else:
			out.append(lerpf(a[i], b[i], t))
	return out

func sample(h: float) -> Array:
	h = fposmod(h, 24.0)
	for i in range(KEYS.size() - 1):
		if h >= KEYS[i][0] and h <= KEYS[i + 1][0]:
			var t: float = (h - KEYS[i][0]) / maxf(0.001, KEYS[i + 1][0] - KEYS[i][0])
			return _lerp_key(KEYS[i], KEYS[i + 1], smoothstep(0.0, 1.0, t))
	return _lerp_key(KEYS[0], KEYS[0], 0.0)

func apply(h: float, w: String) -> void:
	hours = fposmod(h, 24.0); weather = w
	var k := sample(hours)
	var rainy := 1.0 if w == "rain" else 0.0
	night = k[11]
	var grey := Color("8E96A6")
	zenith = (k[1] as Color).lerp(grey.darkened(0.1), rainy * 0.75 * (1.0 - night * 0.6))
	horizon = (k[2] as Color).lerp(grey.lightened(0.2), rainy * 0.7 * (1.0 - night * 0.6))
	# sun arc: rises ~5.5, sets ~19.5, peak 50deg; moon on the opposite arc
	var sun_e := 50.0 * sin(PI * (hours - 5.5) / 14.0)
	var moon_t := fposmod(hours - 19.5, 24.0)
	var moon_e := 42.0 * sin(PI * moon_t / 10.0) if moon_t < 10.0 else -10.0
	var use_sun := sun_e > -3.0 or moon_e < 2.0
	var elev := sun_e if use_sun else moon_e
	var az := lerpf(-100.0, 100.0, clampf((hours - 5.5) / 14.0, 0.0, 1.0)) if use_sun else lerpf(-90.0, 90.0, clampf(moon_t / 10.0, 0.0, 1.0))
	az += 35.0
	sun.rotation_degrees = Vector3(-maxf(elev, 4.0), az + 180.0, 0.0)
	var vis := smoothstep(-3.0, 8.0, elev)
	sun.light_color = k[4]
	sun.light_energy = float(k[5]) * lerpf(0.25, 1.0, vis) * (1.0 - rainy * 0.6)
	sun.shadow_opacity = 0.72 * (1.0 - rainy * 0.5)
	env.ambient_light_color = (k[6] as Color).lerp(grey, rainy * 0.5)
	env.ambient_light_energy = float(k[7]) * (1.0 + rainy * 0.25)
	env.fog_light_color = (k[8] as Color).lerp(grey.lightened(0.1), rainy * 0.7)
	env.fog_light_energy = 1.0
	env.fog_density = 0.0075 + rainy * 0.01
	env.tonemap_exposure = 1.0 + night * 0.15
	sky_mat.set_shader_parameter("zenith", zenith)
	sky_mat.set_shader_parameter("horizon", horizon)
	sky_mat.set_shader_parameter("ground", horizon.darkened(0.3))
	sky_mat.set_shader_parameter("glow", (k[3] as Color).lerp(grey, rainy * 0.8))
	sky_mat.set_shader_parameter("glow_amt", (1.0 - rainy * 0.8) * (0.4 + 0.6 * (1.0 - smoothstep(10.0, 35.0, sun_e)) if use_sun else 0.35))
	sky_mat.set_shader_parameter("cloud_lit", (k[9] as Color).lerp(Color("B8BCC6"), rainy * 0.8))
	sky_mat.set_shader_parameter("cloud_shade", (k[10] as Color).lerp(Color("6E7482"), rainy * 0.8))
	sky_mat.set_shader_parameter("cover", 0.45 + rainy * 0.45)
	sky_mat.set_shader_parameter("night", night * (1.0 - rainy))
	sky_mat.set_shader_parameter("disc_col", Color("FFF0C8") if use_sun else Color("E8ECFF"))
	sky_mat.set_shader_parameter("disc_size", 0.9993 if use_sun else 0.99965)
	glow_amount = clampf(maxf(night, 1.0 - smoothstep(5.8, 7.0, hours) if hours < 12.0 else smoothstep(18.2, 19.6, hours)) + rainy * 0.35, 0.0, 1.0)
	rain.visible = rainy > 0.0
	rain.emitting = rainy > 0.0

func follow(cam: Camera3D) -> void:
	if rain.visible and cam:
		rain.global_position = cam.global_position + Vector3(0, 10, 0) - cam.global_transform.basis.z * 6.0
