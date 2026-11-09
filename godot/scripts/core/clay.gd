class_name Clay
# Shared "handmade" material language: matte, vertex-coloured, felt/fingerprint bump, soft rim light.
static var _bump: NoiseTexture2D
static func bump() -> NoiseTexture2D:
	if _bump == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.frequency = 0.045
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = 2
		_bump = NoiseTexture2D.new()
		_bump.noise = n
		_bump.width = 256
		_bump.height = 256
		_bump.seamless = true
		_bump.as_normal_map = true
		_bump.bump_strength = 3.0
	return _bump

static func mat(tint: Color = Color.WHITE, rough: float = 0.92, bump_amount: float = 0.45, uv_scale: float = 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = tint
	m.roughness = rough
	m.metallic_specular = 0.25
	m.normal_enabled = true
	m.normal_texture = bump()
	m.normal_scale = bump_amount
	m.uv1_scale = Vector3(uv_scale, uv_scale, 1)
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.6
	return m

static func shiny(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.12
	m.metallic_specular = 0.9
	return m
