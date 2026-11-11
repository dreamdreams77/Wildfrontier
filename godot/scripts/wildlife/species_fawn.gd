extends RefCounted
# White-tailed deer fawn: leggy, big ears, extra-big eyes, white spots in rows along the back.
const S = preload("res://scripts/wildlife/wild_sculpt.gd")
const K = preload("res://scripts/wildlife/wild_kit.gd")

static func build(a: Animal, rng: RandomNumberGenerator, opts: Dictionary) -> void:
	var back := Color("8E5636")
	var coat := Color("B97A4E")
	var belly := Pal.CREAM
	var spot := Color("FBF3E2")
	var dark := Color("3A2620")
	var hoof := Color("2E2320")
	var hue := rng.randf_range(-0.04, 0.04)
	coat = Color.from_hsv(coat.h + hue * 0.2, coat.s, coat.v + hue)
	a.prof.merge({
		"body_h": 0.52, "lie_h": 0.17, "eye_h": 0.86, "radius": 0.42,
		"walk_speed": 0.8, "run_speed": 4.0, "stride_walk": 0.62, "stride_run": 1.9, "run_at": 1.8,
		"run_gait": "gallop", "swing_walk": 0.36, "swing_run": 0.8, "bend": 1.0,
		"neck_rest": -0.05, "neck_graze": 1.55, "head_graze": 0.45, "neck_alert": -0.25, "neck_lie": 0.15,
		"neck_lie_hurt": 0.75, "head_lie": 0.1, "lid_open": 0.92, "tail_wag": 0.15, "tail_alert": 1.6,
		"ear_alert": Vector3(-0.35, 0, 0.25), "ear_droop": Vector3(0.7, 0, 0.6), "look": 0.7,
	}, true)
	a.body = S.pivot(a, Vector3(0, 0.52, 0), "body")
	a.torso = S.pivot(a.body, Vector3.ZERO, "torso")
	# spots in (ring angle, z) space
	var spots: Array = []
	for row in [[0.3, -0.21, 0.2, 0.075], [0.72, -0.19, 0.2, 0.085], [1.12, -0.14, 0.12, 0.11]]:
		var z: float = row[1]
		while z < row[2]:
			for sd in [-1.0, 1.0]:
				spots.append(Vector3(sd * (row[0] + rng.randf_range(-0.08, 0.08)), z + rng.randf_range(-0.012, 0.012), rng.randf_range(0.011, 0.016)))
			z += row[3]
	var pts := [Vector3(0, 0.0, -0.29), Vector3(0, 0.02, -0.23), Vector3(0, 0.02, -0.13), Vector3(0, 0.0, -0.03), Vector3(0, 0.01, 0.07), Vector3(0, 0.03, 0.16), Vector3(0, 0.025, 0.23)]
	var rad := [Vector2(0.095, 0.1), Vector2(0.13, 0.14), Vector2(0.14, 0.15), Vector2(0.118, 0.13), Vector2(0.122, 0.138), Vector2(0.13, 0.15), Vector2(0.105, 0.128)]
	var tm := S.tube(pts, rad, coat, 14, Vector3.UP, 0.9, 0.8, 3)
	tm = S.paint(tm, func(p, _n, _c):
		var c := K.coat(p, back, coat, belly, 0.01, 2.15, 0.16, 0.5)
		if p.z > 0.19 and p.y < 0.0:
			c = c.lerp(belly, 0.8)  # chest bib
		return c)
	# spots: small flattened clay dabs pressed into the coat surface
	var parts: Array = [tm]
	var spm := S.blob(Vector3(1.0, 0.28, 1.0), spot, 0.0, 3)
	for s in spots:
		var z: float = s.y
		var fz: float = 0.0
		var ii := 0
		while ii < pts.size() - 2 and pts[ii + 1].z < z:
			ii += 1
		fz = clamp((z - pts[ii].z) / (pts[ii + 1].z - pts[ii].z), 0.0, 1.0)
		var rr: Vector2 = rad[ii].lerp(rad[ii + 1], fz)
		var yc: float = lerp(pts[ii].y, pts[ii + 1].y, fz)
		var th: float = s.x
		var pos := Vector3(rr.x * sin(th), yc + rr.y * cos(th), z) * 0.985
		var nrm := Vector3(sin(th) / rr.x, cos(th) / rr.y, 0).normalized()
		var bas := Basis(Quaternion(Vector3.UP, nrm)).scaled(Vector3(s.z, s.z, s.z * 1.25))
		parts.append([spm, Transform3D(bas, pos)])
	S.mi(S.merge(parts), S.coat_mat(), a.torso)
	# legs
	var fl := {"up_len": 0.21, "lo_len": 0.235, "foot_h": 0.034, "r_top": Vector2(0.045, 0.065), "r_mid": 0.03, "r_knee": 0.025,
		"r_low": 0.017, "r_fet": 0.021, "c_top": coat, "c_low": coat.lerp(back, 0.3), "c_foot": hoof, "foot": "hoof", "knee_fwd": 0.012}
	var hl := {"up_len": 0.265, "lo_len": 0.215, "foot_h": 0.034, "r_top": Vector2(0.06, 0.095), "r_mid": 0.036, "r_knee": 0.024,
		"r_low": 0.017, "r_fet": 0.021, "c_top": coat, "c_low": coat.lerp(back, 0.3), "c_foot": hoof, "foot": "hoof", "hock_back": 0.06}
	for side in [1.0, -1.0]:
		a.legs.append(K.leg(a, Vector3(side * 0.07, -0.05, 0.155), true, side, fl))
	for side in [1.0, -1.0]:
		a.legs.append(K.leg(a, Vector3(side * 0.078, -0.0, -0.185), false, side, hl))
	for l in a.legs:
		l.splay = 0.02
	# bandage on the left hind cannon
	var band := S.pivot(a.legs[2].knee, Vector3.ZERO, "bandage")
	var bm := S.tube([Vector3(0, -0.03, 0), Vector3(0, -0.07, 0.001), Vector3(0, -0.11, 0.002)], [Vector2(0.025, 0.027), Vector2(0.027, 0.029), Vector2(0.024, 0.026)], Color("F7F1E6"), 10, Vector3.FORWARD, 0.3, 0.3, 2)
	bm = S.paint(bm, func(p, n, c):
		var w: Color = c
		if abs(fmod(p.y + 0.2, 0.02)) < 0.0035:
			w = c.darkened(0.12)
		if n.z > 0.5 and abs(p.y + 0.065) < 0.014:
			w = Color("D9A0A0")
		return w)
	S.mi(S.merge([bm]), S.cloth_mat(), band)
	band.visible = opts.get("injured", false)
	a.extras["bandage"] = band
	# tail (flag: white underside)
	var tl := K.tail_chain(a, a.body, Vector3(0, 0.075, -0.3), [Vector3(-0.7, 0, 0)], [])
	var tmesh := S.tube([Vector3(0, 0, 0.02), Vector3(0, 0.0, -0.04), Vector3(0, 0.0, -0.085)], [Vector2(0.03, 0.02), Vector2(0.036, 0.022), Vector2(0.022, 0.015)], back, 10, Vector3.UP, 0.6, 0.9, 2)
	tmesh = S.paint(tmesh, func(_p, n, _c): return spot if n.y < 0.1 else back.darkened(0.1))
	S.mi(S.merge([tmesh]), S.coat_mat(), tl[0])
	# neck
	a.neck = S.pivot(a.body, Vector3(0, 0.06, 0.18), "neck")
	var nm := S.tube([Vector3(0, -0.06, -0.05), Vector3(0, 0.04, 0.0), Vector3(0, 0.14, 0.045), Vector3(0, 0.22, 0.07)],
		[Vector2(0.085, 0.1), Vector2(0.065, 0.075), Vector2(0.052, 0.06), Vector2(0.05, 0.058)], coat, 12, Vector3.FORWARD, 0.5, 0.5, 2)
	nm = S.paint(nm, func(p, n, _c):
		var fr: float = n.z * 0.8 + n.y * -0.2
		return coat.lerp(back, 0.25).lerp(belly, smoothstep(0.35, 0.65, fr)))
	S.mi(S.merge([nm]), S.coat_mat(), a.neck)
	# head
	a.head = S.pivot(a.neck, Vector3(0, 0.22, 0.07), "head")
	var hs := S.blob(Vector3(0.088, 0.083, 0.1), coat, 0.0, 10)
	var mz := S.tube([Vector3(0, 0.005, 0.02), Vector3(0, -0.005, 0.085), Vector3(0, -0.018, 0.14)], [Vector2(0.06, 0.058), Vector2(0.046, 0.044), Vector2(0.034, 0.032)], coat, 12, Vector3.UP, 0.0, 0.9, 3)
	var eyes_at := [Vector3(0.062, 0.035, 0.05), Vector3(-0.062, 0.035, 0.05)]
	var hm := S.merge([[hs, S.T(Vector3(0, 0.03, 0))], [mz, S.T(Vector3(0, 0.0, 0.0))]])
	hm = S.paint(hm, func(p, n, _c):
		var c := coat
		if p.y > 0.06:
			c = coat.lerp(back, 0.45)  # darker forehead
		if p.y < -0.0 and n.y < -0.1:
			c = belly  # chin / throat
		if p.z > 0.12:
			c = c.lerp(dark, smoothstep(0.125, 0.15, p.z))  # dark muzzle tip
		if p.z > 0.09 and p.z < 0.12 and abs(p.x) > 0.025 and p.y < 0.0:
			c = belly  # white muzzle band
		for e in eyes_at:
			var dd: float = (p - e).length()
			if dd < 0.042 and dd > 0.03:
				c = c.lerp(belly, 0.85)  # pale eye ring
		return c)
	S.mi(hm, S.coat_mat(), a.head)
	a.nose = S.pivot(a.head, Vector3(0, -0.012, 0.162), "nose")
	S.mi(S.merge([S.blob(Vector3(0.024, 0.017, 0.014), Color("1E1714"), 0.0, 8)]), S.gloss_mat(), a.nose)
	a.jaw = S.pivot(a.head, Vector3(0, -0.03, 0.04), "jaw")
	S.mi(S.merge([[S.blob(Vector3(0.034, 0.018, 0.06), belly, 0.0, 8), S.T(Vector3(0, -0.008, 0.05))]]), S.coat_mat(), a.jaw)
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var e := S.eye(a.head, eyes_at[i], sd * 58.0, 0.03, coat.lerp(back, 0.3), Color("3B2416"), -6.0)
		K.add_eye(a, e, sd)
		K.add_brow(a, K.brow(a.head, eyes_at[i] + Vector3(-sd * 0.006, 0.034, 0.0), Vector3(0, sd * 55.0, sd * 12.0), 0.04, 0.007, back.darkened(0.15)), sd)
		var er := K.ear(a.head, Vector3(sd * 0.055, 0.09, -0.025), Vector3(-0.15, sd * 0.35, -sd * 0.95), 0.14, 0.058, 0.009, coat.lerp(back, 0.2), Color("F2D6C4"), 0.45, null, back.darkened(0.25))
		K.add_ear(a, er, sd)
