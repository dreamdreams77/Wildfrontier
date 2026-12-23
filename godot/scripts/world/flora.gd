extends RefCounted
# Procedural plant/rock/log meshes. Every mesh: vertex colour (sRGB), origin at the base, +Y up.
const Kit := preload("res://scripts/world/kit.gd")

static func _c(c: Color, rng: RandomNumberGenerator, a: float = 0.06) -> Color:
	return Color(c.r * (1.0 + rng.randf_range(-a, a)), c.g * (1.0 + rng.randf_range(-a, a)), c.b * (1.0 + rng.randf_range(-a, a)))

static func _bark_rough(m: ArrayMesh, seed_val: int, base: Color) -> ArrayMesh:
	var n := FastNoiseLite.new(); n.seed = seed_val; n.frequency = 2.2
	return Kit.recolor(m, func(p: Vector3, _nr: Vector3, c: Color) -> Color:
		var k := n.get_noise_3dv(p * Vector3(1, 0.35, 1))
		return c.darkened(clampf(k, 0.0, 1.0) * 0.35).lightened(clampf(-k, 0.0, 1.0) * 0.12))

# --- OAK: flared trunk, spreading lofted limbs, clustered leaf blobs -------------------------------
static func oak(seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	var kit := Kit.new(seed_val)
	var th := rng.randf_range(2.0, 2.8)
	var lean := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
	var bark := Pal.BARK
	var sts := []
	var prof := [[0.0, 0.62], [0.25, 0.42], [0.7, 0.33], [1.4, 0.3], [th, 0.27]]
	for pr in prof:
		var t: float = pr[0] / th
		sts.append({"p": Vector3(0, pr[0], 0) + lean * t * t, "rx": pr[1], "ry": pr[1] * 0.92, "c": bark.lerp(Pal.CLAY, 0.08 * t).darkened(0.12 * (1.0 - t))})
	var trunk_top: Vector3 = sts[sts.size() - 1].p
	var trunk := Kit.new(seed_val + 5)
	trunk.add(Loft.build(sts, 10, Vector3.FORWARD, false, false, 0.14, seed_val))
	# limbs
	var ends := []
	var nb := rng.randi_range(4, 6)
	var a0 := rng.randf() * TAU
	for b in nb:
		var ang := a0 + TAU * b / nb + rng.randf_range(-0.35, 0.35)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var start := trunk_top + Vector3(0, -rng.randf_range(0.0, 0.7), 0)
		var ln := rng.randf_range(1.8, 2.8)
		var rise := rng.randf_range(0.5, 0.95)
		var bs := []
		for k in 5:
			var t := k / 4.0
			var p := start + dir * ln * t + Vector3.UP * (ln * rise * t - 0.35 * ln * t * t * (1.0 - rise))
			p += Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12)) * t
			var r := lerpf(0.2, 0.05, t)
			bs.append({"p": p, "rx": r, "ry": r, "c": bark.lerp(Pal.CLAY, 0.1)})
		trunk.add(Loft.build(bs, 6, Vector3.UP, false, true, 0.1, seed_val + b))
		ends.append(bs[4].p)
	# central leader
	ends.append(trunk_top + Vector3(rng.randf_range(-0.4, 0.4), 2.0, rng.randf_range(-0.4, 0.4)))
	kit.add(_bark_rough(trunk.commit(), seed_val, bark))
	# canopy: a blob per limb end + top + fillers, darker undersides, warm sunlit tops
	var lo := Pal.MOSS.darkened(0.28).lerp(Pal.TEAL, 0.08)
	var hi := Pal.FERN.lightened(0.12).lerp(Color("D8C66A"), 0.12)
	var centers := ends.duplicate()
	for k in 3:
		centers.append(trunk_top + Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(1.2, 2.4), rng.randf_range(-1.6, 1.6)))
	for i in centers.size():
		var c: Vector3 = centers[i]
		var r := rng.randf_range(1.05, 1.55) * (1.25 if i == nb else 1.0)
		var bl := Loft.blob(r, r * rng.randf_range(0.7, 0.85), r * rng.randf_range(0.9, 1.1), _c(lo, rng), _c(hi, rng, 0.08), 0.24, seed_val * 13 + i, 5)
		kit.add(bl, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), c + Vector3(0, r * 0.25, 0)))
	return kit.commit()

# --- PINE: tall, tiers of jagged drooping cones ----------------------------------------------------
static func pine(seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	var kit := Kit.new(seed_val)
	var hgt := rng.randf_range(8.5, 11.5)
	var trunk := [{"p": Vector3(0, 0, 0), "rx": 0.3, "ry": 0.3, "c": Pal.BARK.darkened(0.1)}, {"p": Vector3(0, 1.5, 0), "rx": 0.2, "ry": 0.2, "c": Pal.BARK.lerp(Pal.PLUM, 0.15)},
		{"p": Vector3(0, hgt * 0.8, 0), "rx": 0.08, "ry": 0.08, "c": Pal.BARK}]
	kit.add(_bark_rough(Loft.build(trunk, 7, Vector3.FORWARD, false, true, 0.1, seed_val), seed_val, Pal.BARK))
	var tiers := rng.randi_range(5, 7)
	var base_y := rng.randf_range(1.6, 2.3)
	var dark := Pal.MOSS.darkened(0.4).lerp(Pal.TEAL, 0.35)
	var light := Pal.MOSS.lerp(Pal.TEAL, 0.2).lightened(0.12)
	for t in tiers:
		var f := float(t) / tiers
		var y0 := base_y + (hgt - base_y - 1.2) * f
		var r := lerpf(2.5, 0.75, f) * rng.randf_range(0.88, 1.08)
		var th := lerpf(2.2, 1.6, f)
		var ofs := Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1))
		var cs := [
			{"p": ofs + Vector3(0, y0 - 0.25, 0), "rx": r * 0.35, "ry": r * 0.35, "c": dark.darkened(0.15)},
			{"p": ofs + Vector3(0, y0 - 0.12, 0), "rx": r, "ry": r, "c": dark},
			{"p": ofs + Vector3(0, y0 + th * 0.35, 0), "rx": r * 0.62, "ry": r * 0.62, "c": dark.lerp(light, 0.55)},
			{"p": ofs + Vector3(0, y0 + th, 0), "rx": 0.04, "ry": 0.04, "c": light}]
		kit.add(Loft.build(cs, 9, Vector3.FORWARD, true, true, 0.32, seed_val * 7 + t))
	return kit.commit()

# --- BIRCH: slender cream trunk with dark marks, airy yellow-green canopy ---------------------------
static func birch(seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	var kit := Kit.new(seed_val)
	var hgt := rng.randf_range(5.5, 7.5)
	var sway := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
	var sts := []
	for k in 6:
		var t := k / 5.0
		sts.append({"p": Vector3(0, hgt * t, 0) + sway * sin(t * PI * 0.8), "rx": lerpf(0.2, 0.06, t), "ry": lerpf(0.2, 0.06, t), "c": Pal.CREAM.darkened(0.04)})
	var tr := Kit.new(seed_val)
	tr.add(Loft.build(sts, 8, Vector3.FORWARD, false, true, 0.06, seed_val))
	for b in 3:
		var ang := rng.randf() * TAU
		var t := rng.randf_range(0.5, 0.8)
		var s: Vector3 = Vector3(0, hgt * t, 0) + sway * sin(t * PI * 0.8)
		var e := s + Vector3(cos(ang), 1.1, sin(ang)) * rng.randf_range(0.9, 1.4)
		tr.rod(s, e, 0.05, Pal.CREAM.darkened(0.1), 0.0, 5)
	var n := FastNoiseLite.new(); n.seed = seed_val; n.frequency = 3.0
	kit.add(Kit.recolor(tr.commit(), func(p: Vector3, _nr: Vector3, c: Color) -> Color:
		var k := n.get_noise_3dv(p * Vector3(1.0, 2.6, 1.0))
		if k > 0.28: return Pal.PLUM.lerp(Pal.BARK, 0.5).darkened(0.2)
		if p.y < 0.4: return c.lerp(Pal.BARK, 0.5)
		return c))
	var lo := Pal.FERN.darkened(0.2)
	var hi := Pal.FERN.lightened(0.2).lerp(Color("E2C85E"), 0.25)
	var nb := rng.randi_range(4, 6)
	for i in nb:
		var t := rng.randf_range(0.62, 1.0)
		var c: Vector3 = Vector3(0, hgt * t, 0) + sway * sin(t * PI * 0.8) + Vector3(rng.randf_range(-1.0, 1.0), 0.4, rng.randf_range(-1.0, 1.0))
		var r := rng.randf_range(0.7, 1.1)
		kit.add(Loft.blob(r * 0.9, r * 1.15, r * 0.9, _c(lo, rng), _c(hi, rng), 0.28, seed_val * 17 + i, 6), Transform3D(Basis.IDENTITY, c))
	return kit.commit()

# --- BUSH: clustered blobs, optional berries --------------------------------------------------------
static func bush(seed_val: int, berries: Color = Color(0, 0, 0, 0)) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	var kit := Kit.new(seed_val)
	var lo := Pal.MOSS.darkened(0.3)
	var hi := Pal.FERN.lightened(0.06)
	var nb := rng.randi_range(3, 5)
	var pts := []
	for i in nb:
		var p := Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6))
		var r := rng.randf_range(0.45, 0.8)
		p.y = r * 0.55
		pts.append([p, r])
		kit.add(Loft.blob(r, r * 0.8, r, _c(lo, rng), _c(hi, rng), 0.25, seed_val * 5 + i, 5), Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))
	if berries.a > 0.0:
		for k in 8:
			var pr: Array = pts[rng.randi() % pts.size()]
			var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.0, 1.0), rng.randf_range(-1, 1)).normalized()
			kit.add(Loft.blob(0.06, 0.06, 0.06, berries.darkened(0.2), berries.lightened(0.2), 0.0, k, 3), Transform3D(Basis.IDENTITY, pr[0] + d * pr[1] * Vector3(1, 0.8, 1) * 0.98))
	return kit.commit()

# --- GRASS TUFT: curved tapering blades, dark base -> sunlit tip ------------------------------------
static func grass(seed_val: int, tall: float = 0.55, tip: Color = Pal.FERN.lightened(0.2), blades: int = 0, segs: int = 3) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nbl := blades if blades > 0 else rng.randi_range(6, 8)
	var base := Pal.MOSS.darkened(0.25)
	for b in nbl:
		var ang := rng.randf() * TAU
		var out := Vector3(cos(ang), 0, sin(ang))
		var side := Vector3(-out.z, 0, out.x)
		var h := tall * rng.randf_range(0.6, 1.2)
		var bend := rng.randf_range(0.15, 0.45) * h
		var w := rng.randf_range(0.035, 0.06)
		var o := out * rng.randf_range(0.0, 0.12)
		var prev_l := Vector3.ZERO; var prev_r := Vector3.ZERO; var prev_c := base
		for s in segs + 1:
			var t := float(s) / segs
			var p := o + out * bend * t * t + Vector3.UP * h * t
			var ww := w * (1.0 - t)
			var l := p - side * ww; var r := p + side * ww
			var c := base.lerp(_c(tip, rng, 0.05), t)
			if s > 0:
				var nrm := out.lerp(Vector3.UP, 0.7).normalized()
				for v in [[prev_l, prev_c], [r, c], [prev_r, prev_c], [prev_l, prev_c], [l, c], [r, c]]:
					st.set_color(v[1]); st.set_normal(nrm); st.set_uv(Vector2(v[0].x, v[0].y)); st.add_vertex(v[0])
			prev_l = l; prev_r = r; prev_c = c
	return st.commit()

# --- FERN: arching fronds with alternating leaflets -------------------------------------------------
static func fern(seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nf := rng.randi_range(6, 9)
	var dark := Pal.MOSS.darkened(0.15)
	var light := Pal.FERN.lightened(0.1)
	for f in nf:
		var ang := TAU * f / nf + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(ang), 0, sin(ang))
		var side := Vector3(-out.z, 0, out.x)
		var ln := rng.randf_range(0.6, 0.95)
		var lift := rng.randf_range(0.5, 0.8)
		var segs := 8
		var pts := []
		for s in segs + 1:
			var t := float(s) / segs
			pts.append(out * ln * t + Vector3.UP * (lift * sin(t * PI * 0.62) - 0.15 * t * t))
		for s in segs:
			var t := float(s) / segs
			var a: Vector3 = pts[s]; var b: Vector3 = pts[s + 1]
			var lw := 0.17 * sin(PI * (t * 0.85 + 0.12))
			var c := dark.lerp(light, t)
			var nrm := Vector3.UP.lerp(out, 0.2).normalized()
			for sd in [-1.0, 1.0]:
				var tipp: Vector3 = a.lerp(b, 0.3) + side * lw * sd + out * 0.04 + Vector3.DOWN * 0.03
				for v in [[a, c], [b, c.lightened(0.05)], [tipp, c.lightened(0.12)]]:
					st.set_color(v[1]); st.set_normal(nrm); st.set_uv(Vector2(v[0].x, v[0].y)); st.add_vertex(v[0])
	return st.commit()

# --- FLOWERS: small clump of stems with round heads -------------------------------------------------
static func flowers(seed_val: int, head: Color, centre: Color) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	var kit := Kit.new(seed_val)
	kit.add(grass(seed_val, 0.26, Pal.FERN, 3, 2))
	for k in rng.randi_range(3, 5):
		var p := Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15))
		var hh := rng.randf_range(0.25, 0.48)
		var top := p + Vector3(rng.randf_range(-0.06, 0.06), hh, rng.randf_range(-0.06, 0.06))
		kit.rod(p, top, 0.012, Pal.MOSS, 0.0, 3, 0.0)
		var r := rng.randf_range(0.045, 0.07)
		kit.add(Loft.blob(r * 1.25, r * 0.55, r * 1.25, head.darkened(0.15), head.lightened(0.15), 0.25, k + seed_val, 3), Transform3D(Basis.IDENTITY, top))
		kit.add(Loft.blob(r * 0.4, r * 0.35, r * 0.4, centre, centre, 0.0, k, 2), Transform3D(Basis.IDENTITY, top + Vector3(0, r * 0.4, 0)))
	return kit.commit()

# --- REEDS: tall blades + cattail heads --------------------------------------------------------------
static func reeds(seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	var kit := Kit.new(seed_val)
	kit.add(grass(seed_val, 1.3, Pal.FERN.lerp(Pal.CREAM, 0.25), 7, 3))
	for k in rng.randi_range(2, 4):
		var p := Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15))
		var top := p + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(1.2, 1.6), rng.randf_range(-0.12, 0.12))
		kit.rod(p, top, 0.012, Pal.MOSS.lightened(0.1), 0.0, 3, 0.0)
		kit.add(Loft.blob(0.045, 0.16, 0.045, Pal.BARK.darkened(0.1), Pal.BARK.lerp(Pal.CLAY, 0.3), 0.05, k, 3), Transform3D(Basis.IDENTITY, top - Vector3(0, 0.12, 0)))
	return kit.commit()

# --- ROCK: lumpy stone, moss on top -----------------------------------------------------------------
static func rock(seed_val: int, mossy: float = 0.6) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	var stone := Color("8A8378").lerp(Pal.CLAY, 0.12).lerp(Pal.AMBIENT, 0.12)
	var m := Loft.blob(rng.randf_range(0.8, 1.2), rng.randf_range(0.45, 0.7), rng.randf_range(0.7, 1.0), stone.darkened(0.3), stone.lightened(0.08), 0.32, seed_val, 6)
	var n := FastNoiseLite.new(); n.seed = seed_val; n.frequency = 1.6
	return Kit.recolor(m, func(p: Vector3, nr: Vector3, c: Color) -> Color:
		var k := nr.y + n.get_noise_3dv(p) * 0.45
		if k > 1.0 - mossy * 0.6: return Pal.MOSS.lerp(Pal.FERN, clampf(n.get_noise_3dv(p * 3.0) + 0.3, 0.0, 1.0) * 0.5)
		if p.y < -0.1: return c.darkened(0.12)
		return c.lerp(Pal.CREAM, clampf(n.get_noise_3dv(p * 2.3), 0.0, 1.0) * 0.2))

# --- LOG: fallen trunk with pale cut ends and moss -----------------------------------------------------
static func log_mesh(seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	var ln := rng.randf_range(2.6, 4.0)
	var r := rng.randf_range(0.25, 0.38)
	var sts := []
	var cut := Pal.CREAM.lerp(Pal.CLAY, 0.45)
	for k in 6:
		var t := k / 5.0
		var c := Pal.BARK
		if k == 0 or k == 5: c = cut
		sts.append({"p": Vector3(-ln * 0.5 + ln * t, r * 0.85 + sin(t * 3.0) * 0.04, sin(t * 2.2) * 0.12), "rx": r * (1.0 - 0.15 * t), "ry": r * (1.0 - 0.15 * t), "c": c})
	var m := Loft.build(sts, 10, Vector3.UP, true, true, 0.12, seed_val)
	var n := FastNoiseLite.new(); n.seed = seed_val; n.frequency = 1.2
	return Kit.recolor(m, func(p: Vector3, nr: Vector3, c: Color) -> Color:
		if c.is_equal_approx(cut) and absf(p.x) > ln * 0.5 - 0.02: return c
		var k := nr.y + n.get_noise_3dv(p) * 0.6
		if k > 0.55: return Pal.MOSS.lerp(Pal.FERN, 0.3)
		return Pal.BARK.darkened(clampf(n.get_noise_3dv(p * 4.0), 0.0, 1.0) * 0.3))

# --- MUSHROOMS: little cluster of capped stems ------------------------------------------------------
static func mushrooms(seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	var kit := Kit.new(seed_val)
	var capc: Color = [Pal.EMBER.darkened(0.15), Pal.CLAY, Color("C9573F")][seed_val % 3]
	for k in rng.randi_range(3, 5):
		var p := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
		var hh := rng.randf_range(0.08, 0.2)
		var r := rng.randf_range(0.06, 0.12)
		kit.add(Loft.build([{"p": p, "rx": r * 0.35, "ry": r * 0.35, "c": Pal.CREAM.darkened(0.1)}, {"p": p + Vector3(0, hh, 0), "rx": r * 0.28, "ry": r * 0.28, "c": Pal.CREAM}], 6, Vector3.FORWARD, false, false, 0.0, k))
		kit.add(Loft.blob(r, r * 0.55, r, Pal.CREAM.darkened(0.05), capc, 0.1, k + seed_val, 4), Transform3D(Basis.IDENTITY, p + Vector3(0, hh, 0)))
	return kit.commit()
