extends RefCounted
# Red fox: russet coat, white bib/cheeks/tail tip, black socks and ear backs, pointed face, sly amber eyes, huge brush tail.
const S = preload("res://scripts/wildlife/wild_sculpt.gd")
const K = preload("res://scripts/wildlife/wild_kit.gd")

static func build(a: Animal, rng: RandomNumberGenerator, opts: Dictionary) -> void:
	var rus := Color("CF6A2C")
	var back := Color("A9481E")
	var white := Color("F6EEDF")
	var black := Color("2A1E1B")
	var v := rng.randf_range(-0.03, 0.03)
	rus = Color(rus.r + v, rus.g + v * 0.5, rus.b)
	a.prof.merge({
		"body_h": 0.30, "lie_h": 0.1, "eye_h": 0.44, "radius": 0.45,
		"walk_speed": 0.9, "run_speed": 4.5, "stride_walk": 0.5, "stride_run": 1.3, "run_at": 1.6,
		"run_gait": "gallop", "swing_walk": 0.42, "swing_run": 0.85, "bend": 1.1,
		"neck_rest": 0.25, "neck_graze": 1.0, "head_graze": 0.4, "neck_alert": -0.35, "neck_lie": 0.7, "head_lie": 0.25,
		"neck_lie_hurt": 0.2, "lid_open": 0.7, "lid_tilt": -0.32, "tail_wag": 0.18, "tail_alert": 0.5, "tail_run": 0.5,
		"ear_alert": Vector3(-0.2, 0, 0.1), "ear_droop": Vector3(0.5, 0, 0.9), "look": 0.8,
	}, true)
	a.body = S.pivot(a, Vector3(0, 0.30, 0), "body")
	a.torso = S.pivot(a.body, Vector3.ZERO, "torso")
	var pts := [Vector3(0, 0.0, -0.25), Vector3(0, 0.012, -0.19), Vector3(0, 0.005, -0.09), Vector3(0, 0.0, 0.02), Vector3(0, 0.015, 0.12), Vector3(0, 0.02, 0.2)]
	var rad := [Vector2(0.07, 0.075), Vector2(0.09, 0.095), Vector2(0.083, 0.09), Vector2(0.078, 0.088), Vector2(0.088, 0.1), Vector2(0.075, 0.09)]
	var tm := S.tube(pts, rad, rus, 14, Vector3.UP, 0.9, 0.8, 3)
	tm = S.paint(tm, func(p, _n, _c):
		var c := K.coat(p, back, rus, white, 0.0, 2.25, 0.2, 0.5)
		if p.z > 0.15 and p.y < 0.01:
			c = white  # bib
		return c)
	S.mi(S.merge([tm]), S.fluff_mat(), a.torso)
	var fl := {"up_len": 0.12, "lo_len": 0.113, "foot_h": 0.028, "r_top": Vector2(0.035, 0.05), "r_mid": 0.022, "r_knee": 0.019,
		"r_low": 0.015, "r_fet": 0.017, "c_top": rus, "c_low": black, "c_sock": black, "c_foot": black, "foot": "paw", "paw_len": 0.05}
	var hl := {"up_len": 0.16, "lo_len": 0.115, "foot_h": 0.028, "r_top": Vector2(0.05, 0.075), "r_mid": 0.028, "r_knee": 0.018,
		"r_low": 0.015, "r_fet": 0.017, "c_top": rus, "c_low": rus.lerp(black, 0.7), "c_sock": black, "c_foot": black, "foot": "paw", "paw_len": 0.055, "hock_back": 0.05}
	for side in [1.0, -1.0]:
		a.legs.append(K.leg(a, Vector3(side * 0.048, -0.045, 0.14), true, side, fl))
	for side in [1.0, -1.0]:
		a.legs.append(K.leg(a, Vector3(side * 0.055, -0.0, -0.17), false, side, hl))
	# brush tail: three chained segments, fluffy, white tip
	var tl := K.tail_chain(a, a.body, Vector3(0, 0.04, -0.25), [Vector3(-0.55, 0, 0), Vector3(0.2, 0, 0), Vector3(0.25, 0, 0)], [Vector3(0, 0, -0.13), Vector3(0, 0, -0.13)])
	var tr := [[0.025, 0.05, 0.06], [0.058, 0.066, 0.064], [0.062, 0.05, 0.016]]
	for i in 3:
		var r0: Array = tr[i]
		var cols: Array = [rus, rus, rus] if i < 2 else [rus.lerp(back, 0.3), white, white]
		var dome_a := 0.0 if i > 0 else 0.6
		var seg := S.tube([Vector3(0, 0, 0.03 if i == 0 else 0.02), Vector3(0, 0.0, -0.06), Vector3(0, 0, -0.135)], [r0[0], r0[1], r0[2]], cols, 12, Vector3.UP, dome_a, 1.0 if i == 2 else 0.7, 2)
		seg = S.deform(seg, func(q): return q * (1.0 + 0.06 * sin(q.z * 90.0 + q.x * 60.0)))
		seg = S.paint(seg, func(q, n, c):
			if i < 2 and n.y > 0.5:
				return c.lerp(back.darkened(0.15), 0.5)
			return c)
		S.mi(S.merge([seg]), S.fluff_mat(), tl[i])
	# neck
	a.neck = S.pivot(a.body, Vector3(0, 0.04, 0.17), "neck")
	var nm := S.tube([Vector3(0, -0.05, -0.04), Vector3(0, 0.03, 0.01), Vector3(0, 0.1, 0.05), Vector3(0, 0.14, 0.07)],
		[Vector2(0.07, 0.08), Vector2(0.06, 0.065), Vector2(0.052, 0.055), Vector2(0.05, 0.052)], rus, 12, Vector3.FORWARD, 0.4, 0.5, 2)
	nm = S.paint(nm, func(_p, n, _c): return rus.lerp(white, smoothstep(0.3, 0.6, n.z - n.y * 0.3)))
	S.mi(S.merge([nm]), S.fluff_mat(), a.neck)
	# head: rounded skull, cheek ruffs, long pointed muzzle
	a.head = S.pivot(a.neck, Vector3(0, 0.14, 0.075), "head")
	var skull := S.blob(Vector3(0.066, 0.058, 0.068), rus, 0.0, 10)
	var mz := S.tube([Vector3(0, 0.0, 0.03), Vector3(0, -0.008, 0.08), Vector3(0, -0.016, 0.125), Vector3(0, -0.02, 0.15)],
		[Vector2(0.042, 0.04), Vector2(0.03, 0.028), Vector2(0.018, 0.017), Vector2(0.012, 0.011)], rus, 10, Vector3.UP, 0.0, 0.8, 2)
	var cheekL := S.blob(Vector3(0.035, 0.03, 0.035), white, 0.15, 6, 5)
	var eyes_at := [Vector3(0.036, 0.022, 0.05), Vector3(-0.036, 0.022, 0.05)]
	var hm := S.merge([[skull, S.T(Vector3(0, 0.02, 0))], mz, [cheekL, S.T(Vector3(0.052, -0.012, 0.012), Vector3(0, 0, -25))], [cheekL, S.T(Vector3(-0.052, -0.012, 0.012), Vector3(0, 0, 25), Vector3(-1, 1, 1))]])
	hm = S.paint(hm, func(p, n, c):
		if c.is_equal_approx(white):
			return white
		var col := rus
		if p.y > 0.05:
			col = rus.lerp(back, 0.4)
		if p.y < -0.002 and n.y < 0.15:
			col = white  # white lower jaw / muzzle sides
		if p.z > 0.06 and abs(p.x) > 0.012 and p.y < 0.0 and n.y < 0.4:
			col = white
		# dark tear line from eye toward nose
		if p.z > 0.04 and p.z < 0.12 and abs(abs(p.x) - (0.034 - (p.z - 0.04) * 0.2)) < 0.006 and p.y > -0.01 and p.y < 0.02:
			col = back.darkened(0.35)
		return col)
	S.mi(hm, S.fluff_mat(), a.head)
	a.nose = S.pivot(a.head, Vector3(0, -0.018, 0.158), "nose")
	S.mi(S.merge([S.blob(Vector3(0.014, 0.011, 0.01), black, 0.0, 6)]), S.gloss_mat(), a.nose)
	a.jaw = S.pivot(a.head, Vector3(0, -0.025, 0.04), "jaw")
	var jm := S.tube([Vector3(0, 0, 0.0), Vector3(0, -0.004, 0.06), Vector3(0, -0.002, 0.1)], [Vector2(0.024, 0.012), Vector2(0.018, 0.01), Vector2(0.01, 0.006)], white, 8, Vector3.UP, 0.5, 0.6, 2)
	S.mi(S.merge([jm]), S.fluff_mat(), a.jaw)
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var e := S.eye(a.head, eyes_at[i], sd * 34.0, 0.019, rus.lerp(back, 0.3), Color("D98C1C"), -4.0)
		K.add_eye(a, e, sd)
		K.add_brow(a, K.brow(a.head, eyes_at[i] + Vector3(sd * 0.002, 0.022, -0.004), Vector3(0, sd * 34.0, sd * 20.0), 0.03, 0.006, back.darkened(0.2)), sd)
		var er := K.ear(a.head, Vector3(sd * 0.04, 0.062, -0.012), Vector3(-0.1, sd * 0.2, -sd * 0.38), 0.095, 0.05, 0.008, back, Color("F1DCC8"), 0.5, black, black, [0.55, 0.9, 0.6, 0.06])
		K.add_ear(a, er, sd)
	var _u = opts
