extends RefCounted
# Eastern cottontail: round loaf body, big haunches and long hind feet, tall ears, side-set eyes, fluffy white scut.
const S = preload("res://scripts/wildlife/wild_sculpt.gd")
const K = preload("res://scripts/wildlife/wild_kit.gd")

static func build(a: Animal, rng: RandomNumberGenerator, opts: Dictionary) -> void:
	var fur := Color("9C7F62")
	var back := Color("74593F")
	var belly := Color("EFE4D2")
	var nape := Color("B97A48")
	var dark := Color("3A2B22")
	var v := rng.randf_range(-0.04, 0.04)
	fur = Color(fur.r + v, fur.g + v, fur.b + v)
	a.prof.merge({
		"body_h": 0.1, "lie_h": 0.085, "eye_h": 0.22, "radius": 0.2,
		"walk_speed": 0.6, "run_speed": 3.5, "stride_walk": 0.3, "stride_run": 0.9, "run_at": 1.4,
		"gait": "hop", "run_gait": "bound", "swing_walk": 0.5, "swing_run": 0.9, "bend": 0.8,
		"neck_rest": 0.0, "neck_graze": 0.7, "head_graze": 0.4, "neck_alert": -0.2, "neck_lie": 0.1,
		"neck_lie_hurt": 0.3, "lid_open": 0.95, "lid_tilt": 0.0, "tail_wag": 0.05, "tail_alert": 0.6,
		"ear_alert": Vector3(-0.25, 0, 0.12), "ear_droop": Vector3(1.1, 0, 0.5), "look": 0.5, "rest_close": 0.6,
	}, true)
	a.body = S.pivot(a, Vector3(0, 0.1, 0), "body")
	a.torso = S.pivot(a.body, Vector3.ZERO, "torso")
	# loaf: big round rump tapering to the chest
	var pts := [Vector3(0, 0.0, -0.12), Vector3(0, 0.02, -0.08), Vector3(0, 0.025, -0.02), Vector3(0, 0.02, 0.04), Vector3(0, 0.02, 0.085)]
	var rad := [Vector2(0.075, 0.075), Vector2(0.098, 0.1), Vector2(0.092, 0.098), Vector2(0.075, 0.085), Vector2(0.06, 0.07)]
	var tm := S.tube(pts, rad, fur, 14, Vector3.UP, 1.0, 0.7, 3)
	tm = S.paint(tm, func(p, _n, _c):
		var c := K.coat(p, back, fur, belly, 0.02, 2.2, 0.2, 0.6)
		if p.z > 0.05 and p.y < 0.0:
			c = c.lerp(belly, 0.6)
		return c)
	# haunch pads either side
	var hz := S.blob(Vector3(0.04, 0.06, 0.07), fur, 0.0, 8)
	var parts: Array = [tm, [hz, S.T(Vector3(0.068, 0.0, -0.06))], [hz, S.T(Vector3(-0.068, 0.0, -0.06))]]
	S.mi(S.merge(parts), S.fluff_mat(), a.torso)
	# legs: short front legs, long hind feet
	var fl := {"up_len": 0.04, "lo_len": 0.032, "foot_h": 0.012, "r_top": Vector2(0.022, 0.028), "r_mid": 0.014, "r_knee": 0.012,
		"r_low": 0.011, "r_fet": 0.012, "c_top": fur, "c_low": fur.lerp(belly, 0.3), "c_foot": belly.darkened(0.05), "foot": "paw", "paw_len": 0.03}
	var hl := {"up_len": 0.05, "lo_len": 0.035, "foot_h": 0.015, "r_top": Vector2(0.03, 0.04), "r_mid": 0.02, "r_knee": 0.014,
		"r_low": 0.013, "r_fet": 0.016, "c_top": fur, "c_low": fur, "c_foot": belly.darkened(0.08), "foot": "paw", "paw_len": 0.085, "hock_back": 0.035}
	for side in [1.0, -1.0]:
		a.legs.append(K.leg(a, Vector3(side * 0.035, -0.02, 0.06), true, side, fl))
	for side in [1.0, -1.0]:
		a.legs.append(K.leg(a, Vector3(side * 0.06, -0.0, -0.06), false, side, hl))
	for l in a.legs:
		if not l.front:
			l.rest_up = -0.35
	# cottontail
	var tl := K.tail_chain(a, a.body, Vector3(0, 0.03, -0.125), [Vector3(0.3, 0, 0)], [])
	S.mi(S.merge([S.blob(Vector3(0.032, 0.03, 0.03), Color.WHITE, 0.25, 7, 9)]), S.fluff_mat(), tl[0], Vector3(0, 0.0, -0.012))
	# neck (short) + head
	a.neck = S.pivot(a.body, Vector3(0, 0.04, 0.07), "neck")
	var nm := S.tube([Vector3(0, -0.03, -0.03), Vector3(0, 0.02, 0.0), Vector3(0, 0.05, 0.02)], [Vector2(0.055, 0.06), Vector2(0.05, 0.05), Vector2(0.045, 0.045)], fur, 10, Vector3.FORWARD, 0.3, 0.3, 2)
	nm = S.paint(nm, func(p, n, _c): return nape if (n.z < -0.2 and p.y > 0.0) else fur.lerp(belly, smoothstep(0.3, 0.7, n.z)))
	S.mi(S.merge([nm]), S.fluff_mat(), a.neck)
	a.head = S.pivot(a.neck, Vector3(0, 0.05, 0.03), "head")
	var skull := S.blob(Vector3(0.057, 0.053, 0.064), fur, 0.0, 10)
	var snout := S.blob(Vector3(0.036, 0.032, 0.035), fur, 0.0, 8)
	var cheek := S.blob(Vector3(0.022, 0.022, 0.024), fur, 0.0, 6)
	var eyes_at := [Vector3(0.041, 0.024, 0.02), Vector3(-0.041, 0.024, 0.02)]
	var hm := S.merge([[skull, S.T(Vector3(0, 0.015, 0))], [snout, S.T(Vector3(0, -0.005, 0.045))], [cheek, S.T(Vector3(0.022, -0.01, 0.05))], [cheek, S.T(Vector3(-0.022, -0.01, 0.05))]])
	hm = S.paint(hm, func(p, n, _c):
		var c := fur
		if p.y > 0.045:
			c = back
		if p.y < -0.012 and n.y < 0.0:
			c = belly
		if p.z > 0.06 and p.y < 0.005:
			c = c.lerp(belly, 0.7)  # pale muzzle
		for e in eyes_at:
			var dd: float = (p - e).length()
			if dd < 0.03 and dd > 0.02:
				c = c.lerp(belly, 0.8)  # pale eye ring
		return c)
	S.mi(hm, S.fluff_mat(), a.head)
	a.nose = S.pivot(a.head, Vector3(0, 0.003, 0.077), "nose")
	S.mi(S.merge([S.blob(Vector3(0.009, 0.007, 0.006), Color("C98C86"), 0.0, 5)]), S.gloss_mat(), a.nose)
	a.jaw = S.pivot(a.head, Vector3(0, -0.02, 0.05), "jaw")
	S.mi(S.merge([S.blob(Vector3(0.016, 0.01, 0.015), belly, 0.0, 6)]), S.fluff_mat(), a.jaw, Vector3(0, -0.004, 0.012))
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var e := S.eye(a.head, eyes_at[i], sd * 68.0, 0.017, fur, Color("4A2A18"), -5.0)
		K.add_eye(a, e, sd)
		K.add_brow(a, K.brow(a.head, eyes_at[i] + Vector3(-sd * 0.004, 0.02, 0.0), Vector3(0, sd * 68.0, sd * 8.0), 0.022, 0.004, back), sd)
		var er := K.ear(a.head, Vector3(sd * 0.02, 0.05, -0.02), Vector3(-0.3, sd * 0.25, -sd * 0.22), 0.13, 0.036, 0.006, fur, Color("E8C3B4"), 0.55, dark, back, [0.5, 0.95, 0.9, 0.35])
		K.add_ear(a, er, sd)
	var _u = opts
