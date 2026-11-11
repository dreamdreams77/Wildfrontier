class_name ReserveWorld
extends Node3D
# Procedural "storybook diorama" woodland reserve (~80x80 m playable, framed by hills and hazy ridges).
# Public API (see CONTRACT.md): build(seed), height_at, water_at, set_time_of_day, set_weather, spawn, world_ready.

signal world_ready

const Terrain := preload("res://scripts/world/terrain.gd")
const Scatter := preload("res://scripts/world/scatter.gd")
const Buildings := preload("res://scripts/world/buildings.gd")
const Distant := preload("res://scripts/world/distant.gd")
const Atmosphere := preload("res://scripts/world/atmosphere.gd")

var spawn := {
	"ranger": Vector3(0, 0, 8), "hut": Vector3(-10, 0, 6), "pen": Vector3(-12, 0, 2), "clearing": Vector3(14, 0, -14),
	"clues": [Vector3(-2, 0, 0), Vector3(5, 0, -7), Vector3(10, 0, -11)], "fox": Vector3(8, 0, 6), "rabbit": Vector3(-4, 0, 12),
	"bounds": Rect2(-40, -40, 80, 80)}

var terrain
var atmo
var builder
var scatter
var water_mat: ShaderMaterial
var distant_mat: ShaderMaterial
var hours := 9.0
var weather := "clear"
var built := false

func build(seed_val: int = 7) -> void:
	for c in get_children():
		c.queue_free()
	terrain = Terrain.new(seed_val)
	var T = terrain
	# ground
	var tmat := ShaderMaterial.new()
	tmat.shader = preload("res://shaders/terrain.gdshader")
	tmat.set_shader_parameter("brush", _noise_tex(seed_val, 0.012, false, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 4))
	add_child(T.build_mesh(tmat))
	# water
	water_mat = ShaderMaterial.new()
	water_mat.shader = preload("res://shaders/water.gdshader")
	water_mat.set_shader_parameter("ripples", _noise_tex(seed_val + 1, 0.03, true, FastNoiseLite.TYPE_SIMPLEX, 3))
	water_mat.set_shader_parameter("foam_noise", _noise_tex(seed_val + 2, 0.02, false, FastNoiseLite.TYPE_CELLULAR, 2))
	add_child(T.build_water_mesh(water_mat))
	# architecture
	builder = Buildings.new(seed_val)
	var face: Vector2 = T.hut_face.normalized()
	var hy: float = T.zone_h["yard"]
	var hut_pos := Vector3(T.hut.x, hy, T.hut.y)
	builder.hut(self, Transform3D(Basis(Vector3.UP, atan2(face.x, face.y)), hut_pos))
	var pd: Vector2 = (T.porch - T.pen).normalized()
	var pen_pos := Vector3(T.pen.x, T.height_at(T.pen.x, T.pen.y), T.pen.y)
	builder.pen(self, Transform3D(Basis(Vector3.UP, atan2(-pd.y, pd.x)), pen_pos), Callable(self, "height_at"))
	var bdir := Vector3(T.bridge_dir.x, 0, T.bridge_dir.y)
	var bc := Vector3(T.bridge.x, 0, T.bridge.y)
	builder.bridge(self, bc, bdir, T.creek_w * 2.0 + 3.0, Callable(self, "height_at"))
	var side := Vector2(-face.y, face.x)
	var sp: Vector2 = T.porch + face * 4.2 + side * 2.6
	builder.hut_sign(self, _v3(sp), atan2(face.x, face.y) + 0.35)
	# signpost at the fork + lanterns along the trail
	var tr: PackedVector2Array = T.trail
	var fork: Vector2 = tr[mini(5, tr.size() - 1)] + side * -1.6
	var to_clear: Vector2 = (tr[mini(12, tr.size() - 1)] - fork).normalized()
	var to_pen: Vector2 = (T.pen - fork).normalized()
	var to_pond: Vector2 = (T.pond - fork).normalized()
	builder.signpost(self, _v3(fork), [["Clearing", atan2(-to_clear.y, to_clear.x)], ["Rehab Pen", atan2(-to_pen.y, to_pen.x)], ["Pond", atan2(-to_pond.y, to_pond.x)]])
	var lps := []
	for f in [0.3, 0.62, 0.9]:
		var i := int(f * (tr.size() - 1))
		var d: Vector2 = (tr[mini(i + 1, tr.size() - 1)] - tr[maxi(i - 1, 0)]).normalized()
		var off := Vector2(-d.y, d.x) * (1.7 if f != 0.62 else -1.7)
		var p: Vector2 = tr[i] + off
		if p.distance_to(T.bridge) < 4.0: p += d * 4.5
		lps.append([_v3(p), atan2(-off.x, -off.y)])
	builder.trail_lanterns(self, lps)
	# wildlife homes
	var fox := _find(Vector2(26, -6), func(p: Vector2) -> bool: return T.wdist(p.x, p.y) > 3.0 and T.tdist(p.x, p.y) > 3.0 and T.forest(p.x, p.y) > 0.2)
	var rabbit := _find(Vector2(-6, 24), func(p: Vector2) -> bool: return T.wdist(p.x, p.y) > 3.0 and T.tdist(p.x, p.y) > 2.5 and p.distance_to(T.hut) > 9.0)
	builder.burrow(self, _v3(fox), true)
	builder.burrow(self, _v3(rabbit), false)
	# vegetation
	scatter = Scatter.new(T, self, seed_val)
	scatter.keepout = [[T.hut, 6.2], [T.porch, 2.6], [T.pen, 5.2], [T.bridge, 2.8], [fork, 1.2], [sp, 1.6], [fox, 2.0], [rabbit, 1.3], [T.clearing, 2.2]]
	for lp in lps: scatter.keepout.append([Vector2(lp[0].x, lp[0].z), 0.9])
	scatter.trees()
	scatter.ground()
	# distant scenery + sky
	distant_mat = Distant.build(self, seed_val)
	atmo = Atmosphere.new()
	atmo.setup(self)
	# spawn points
	var clues := []
	for f in [0.18, 0.47, 0.76]:
		var i := int(f * (tr.size() - 1))
		var p: Vector2 = tr[i]
		if p.distance_to(T.bridge) < 3.5: p = tr[mini(i + 4, tr.size() - 1)]
		clues.append(_v3(p))
	spawn = {
		"ranger": _v3(T.porch + face * 3.0 + side * 0.8),
		"hut": hut_pos,
		"pen": pen_pos,
		"clearing": _v3(T.clearing),
		"clues": clues,
		"fox": _v3(fox),
		"rabbit": _v3(rabbit),
		"bounds": Rect2(-40, -40, 80, 80)}
	built = true
	set_time_of_day(hours)
	set_weather(weather)
	world_ready.emit()

func _v3(p: Vector2) -> Vector3:
	return Vector3(p.x, height_at(p.x, p.y), p.y)

func _find(start: Vector2, ok: Callable) -> Vector2:
	for r in range(0, 30):
		for k in 12:
			var a := TAU * k / 12.0 + r * 0.7
			var p := start + Vector2(cos(a), sin(a)) * r
			if ok.call(p): return p
	return start

static func _noise_tex(s: int, freq: float, normal: bool, kind: int, oct: int) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = s; n.frequency = freq; n.noise_type = kind; n.fractal_octaves = oct
	var t := NoiseTexture2D.new()
	t.noise = n; t.width = 256; t.height = 256; t.seamless = true; t.generate_mipmaps = true
	if normal:
		t.as_normal_map = true; t.bump_strength = 6.0
	return t

func height_at(x: float, z: float) -> float:
	if terrain == null: return 0.0
	return terrain.height_at(x, z)

func water_at(x: float, z: float) -> bool:
	if terrain == null: return false
	# the plank bridge is dry land: its deck crosses the creek along the trail direction
	var bp: Vector2 = terrain.bridge
	var bd: Vector2 = terrain.bridge_dir
	var half_w: float = terrain.creek_w
	var d: Vector2 = Vector2(x, z) - bp
	var along: float = d.dot(bd)
	var across: float = absf(d.x * bd.y - d.y * bd.x)
	if absf(along) < half_w * 2.0 + 1.5 and across < 1.1:
		return false
	return terrain.is_water(x, z)

func set_time_of_day(h: float) -> void:
	hours = fposmod(h, 24.0)
	if not built: return
	atmo.apply(hours, weather)
	_sync()

func set_weather(w: String) -> void:
	weather = "rain" if w == "rain" else "clear"
	if not built: return
	atmo.apply(hours, weather)
	_sync()

func _sync() -> void:
	var g: float = atmo.glow_amount
	builder.glow_mat.emission_energy_multiplier = g * 2.6
	builder.glow_mat.albedo_color = Color(0.55, 0.6, 0.62).lerp(Color.WHITE, g)
	for l in builder.lanterns:
		l.light_energy = g * 1.7 * float(l.get_meta("scale"))
		l.visible = g > 0.02
	water_mat.set_shader_parameter("sky_tint", atmo.horizon.lerp(atmo.zenith, 0.35))
	water_mat.set_shader_parameter("night", atmo.night)
	water_mat.set_shader_parameter("rain", 1.0 if weather == "rain" else 0.0)
	distant_mat.set_shader_parameter("haze", atmo.env.fog_light_color.lerp(atmo.horizon, 0.4))
	distant_mat.set_shader_parameter("light_tint", atmo.sun.light_color.lerp(Color.WHITE, 0.4))
	distant_mat.set_shader_parameter("brightness", lerpf(1.0, 0.3, atmo.night) * (0.7 if weather == "rain" else 1.0))
	for m in scatter.mats.values():
		m.set_shader_parameter("wind", 2.2 if weather == "rain" else 1.0)

func _process(_delta: float) -> void:
	if built and atmo.rain.visible:
		atmo.follow(get_viewport().get_camera_3d())
