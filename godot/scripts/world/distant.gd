extends RefCounted
# Layered hazy ridges and pine treelines beyond the reserve so the horizon is never empty.

static func build(parent: Node3D, seed_val: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/distant.gdshader")
	var n := FastNoiseLite.new(); n.seed = seed_val + 900; n.frequency = 1.0; n.fractal_octaves = 4
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var layers := [[92.0, 13.0, 9.0, Pal.MOSS.darkened(0.35).lerp(Pal.TEAL, 0.25), 0.22],
		[125.0, 20.0, 14.0, Pal.MOSS.darkened(0.3).lerp(Pal.AMBIENT, 0.35), 0.45],
		[170.0, 30.0, 22.0, Pal.AMBIENT.darkened(0.15).lerp(Pal.PLUM, 0.2), 0.62],
		[230.0, 44.0, 28.0, Pal.AMBIENT.lerp(Pal.PLUM, 0.15), 0.78]]
	var tree_pts := []
	for li in layers.size():
		var L: Array = layers[li]
		var R: float = L[0]; var base: float = L[1]; var amp: float = L[2]; var col: Color = L[3]; var hz: float = L[4]
		var segs := 160
		var prev := []
		for i in segs + 1:
			var a := TAU * i / segs
			var dir := Vector2(cos(a), sin(a))
			var nv := n.get_noise_2d(cos(a) * 2.2 + li * 10.0, sin(a) * 2.2)
			var hh := base + amp * (nv * 0.8 + 0.5) + amp * 0.25 * absf(n.get_noise_2d(a * 9.0, li * 3.0))
			var rr := R + nv * 8.0
			var top := Vector3(dir.x * rr, hh, dir.y * rr)
			var bot := Vector3(dir.x * (rr - 4.0), -12.0, dir.y * (rr - 4.0))
			var ct := Color(col.lightened(0.12).r, col.lightened(0.12).g, col.lightened(0.12).b, hz)
			var cb := Color(col.darkened(0.1).r, col.darkened(0.1).g, col.darkened(0.1).b, hz)
			if i > 0:
				for v in [[prev[0], prev[2]], [top, ct], [prev[1], prev[3]], [prev[1], prev[3]], [top, ct], [bot, cb]]:
					st.set_color(v[1]); st.add_vertex(v[0])
			prev = [top, bot, ct, cb]
			if li < 2 and i < segs:
				for k in (6 if li == 0 else 4):
					tree_pts.append([Vector3(dir.x * (rr + k * 0.7 - 2.0), hh - 0.6 - k * 0.15, dir.y * (rr + k * 0.7 - 2.0)), col, hz, li])
	# treeline: cheap two-tier cones along the near ridge crests
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val + 77
	for tp in tree_pts:
		var p: Vector3 = tp[0] + Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5))
		var s := rng.randf_range(4.0, 8.0) * (1.0 if tp[3] == 0 else 1.5)
		var c: Color = (tp[1] as Color).darkened(rng.randf_range(0.0, 0.25))
		c.a = tp[2] - 0.05
		var ct := c.lightened(0.15); ct.a = c.a
		for tier in 2:
			var y0 := p.y + s * (0.15 + tier * 0.35)
			var r := s * (0.3 - tier * 0.1)
			var tipv := Vector3(p.x, y0 + s * 0.55, p.z)
			for j in 5:
				var a0 := TAU * j / 5.0; var a1 := TAU * (j + 1) / 5.0
				var v0 := Vector3(p.x + cos(a0) * r, y0, p.z + sin(a0) * r)
				var v1 := Vector3(p.x + cos(a1) * r, y0, p.z + sin(a1) * r)
				for v in [[v0, c], [tipv, ct], [v1, c]]:
					st.set_color(v[1]); st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit(); mi.material_override = mat; mi.name = "DistantRidges"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 50.0
	parent.add_child(mi)
	return mat
