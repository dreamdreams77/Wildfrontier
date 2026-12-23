extends RefCounted
# Barred owl: round head without ear tufts, pale facial disc with concentric rings, big dark eyes,
# barred bib, streaked belly, white-spotted brown wings, yellow beak and feathered feet with talons.
const S = preload("res://scripts/wildlife/wild_sculpt.gd")
const K = preload("res://scripts/wildlife/wild_kit.gd")

static func build(a: Animal, rng: RandomNumberGenerator, opts: Dictionary) -> void:
	var brown := Color("7A5E46")
	var dark := Color("4A3626")
	var pale := Color("E8DCC6")
	var disc := Color("D9CDB8")
	var beak := Color("E8C452")
	var v := rng.randf_range(-0.03, 0.03)
	brown = Color(brown.r + v, brown.g + v, brown.b + v)
	a.prof.merge({"body_h": 0.06, "lie_h": 0.05, "eye_h": 0.5, "radius": 0.2, "walk_speed": 0.5, "run_speed": 2.0,
		"stride_walk": 0.25, "stride_run": 0.6, "run_at": 1.2, "lid_open": 0.85, "look": 1.6}, true)
	a.body = S.pivot(a, Vector3(0, 0.06, 0), "body")
	a.torso = S.pivot(a.body, Vector3.ZERO, "torso")
	# egg body (vertical loft)
	var pts := [Vector3(0, 0.0, -0.01), Vector3(0, 0.06, 0.0), Vector3(0, 0.15, 0.005), Vector3(0, 0.24, 0.0), Vector3(0, 0.3, -0.01)]
	var rad := [Vector2(0.075, 0.07), Vector2(0.115, 0.1), Vector2(0.125, 0.11), Vector2(0.11, 0.1), Vector2(0.085, 0.08)]
	var bm := S.tube(pts, rad, pale, 16, Vector3.FORWARD, 0.8, 0.5, 3)
	var bars := func(p: Vector3, n: Vector3, _c: Color) -> Color:
		var front: float = n.z
		var c := brown.lerp(pale, smoothstep(-0.2, 0.35, front))
		if front > 0.0:
			if p.y > 0.2:
				# horizontal bars on the bib
				if fmod(p.y * 1000.0, 22.0) < 8.0:
					c = c.lerp(dark, 0.75)
			else:
				# vertical streaks on the belly
				if abs(fmod(p.x * 1000.0 + 200.0, 34.0) - 17.0) < 4.0 and p.y > 0.03:
					c = c.lerp(dark, 0.8)
		return c
	bm = S.paint(bm, bars)
	S.mi(S.merge([bm]), S.fluff_mat(), a.torso)
	# feathered legs + talons (gripping whatever is under the origin)
	for sd in [-1.0, 1.0]:
		var leg := S.pivot(a.body, Vector3(sd * 0.04, 0.02, 0.03), "leg")
		var parts: Array = [[S.blob(Vector3(0.028, 0.035, 0.028), pale, 0.2, 6, 4), S.T(Vector3(0, -0.02, 0))]]
		for tz in [[0.0, 0.035], [25.0, 0.032], [-25.0, 0.032], [180.0, 0.022]]:
			var toe := S.tube([Vector3(0, 0, 0), Vector3(0, -0.006, tz[1] * 0.6), Vector3(0, -0.014, tz[1]), Vector3(0, -0.026, tz[1] + 0.004)],
				[0.008, 0.007, 0.005, 0.0025], [Color("C8B07A"), Color("C8B07A"), Color("2A2220"), Color("2A2220")], 6, Vector3.UP, 0.6, 0.3, 1)
			parts.append([toe, S.T(Vector3(0, -0.045, 0), Vector3(0, tz[0], 0))])
		S.mi(S.merge(parts), S.coat_mat(), leg)
		a.legs.append({"hip": leg, "knee": leg, "foot": leg, "front": true, "side": sd})
	# wings
	for sd in [1.0, -1.0]:
		var w := S.pivot(a.body, Vector3(sd * 0.1, 0.25, -0.01), "wing")
		var wm := S.tube([Vector3(0, 0.02, 0.0), Vector3(0, -0.06, -0.01), Vector3(0, -0.16, -0.035), Vector3(0, -0.24, -0.07)],
			[Vector2(0.03, 0.06), Vector2(0.032, 0.085), Vector2(0.026, 0.075), Vector2(0.012, 0.035)], brown, 10, Vector3.FORWARD, 0.6, 0.8, 2)
		wm = S.paint(wm, func(p, _n, _c):
			var c := brown
			if fmod(p.y * 1000.0 + 500.0, 40.0) < 11.0:
				c = pale.lerp(brown, 0.35)  # light bars across flight feathers
			if p.y > -0.08 and fmod(p.z * 1000.0 + 500.0, 30.0) < 9.0 and fmod(p.y * 1000.0 + 500.0, 30.0) < 12.0:
				c = pale  # spotted coverts
			return c)
		S.mi(S.merge([wm]), S.fluff_mat(), w)
		w.rotation = Vector3(0.12, 0, sd * 0.08)
		w.set_meta("rest", w.rotation)
		w.set_meta("side", sd)
		a.extras["wing_%s" % ("L" if sd > 0 else "R")] = w
	# tail fan
	var tl := K.tail_chain(a, a.body, Vector3(0, 0.03, -0.08), [Vector3(0.5, 0, 0)], [])
	var tmm := S.tube([Vector3(0, 0, 0), Vector3(0, 0, -0.05), Vector3(0, 0, -0.1)], [Vector2(0.04, 0.012), Vector2(0.055, 0.012), Vector2(0.05, 0.01)], brown, 8, Vector3.UP, 0.5, 0.6, 2)
	tmm = S.paint(tmm, func(p, _n, _c): return pale.lerp(brown, 0.4) if fmod(-p.z * 1000.0, 30.0) < 10.0 else brown)
	S.mi(S.merge([tmm]), S.fluff_mat(), tl[0], Vector3(0, -0.06, 0))
	# head: big round head (no neck node; head pivots on the body)
	a.head = S.pivot(a.body, Vector3(0, 0.31, 0.0), "head")
	var hs := S.blob(Vector3(0.11, 0.098, 0.1), brown, 0.0, 12)
	hs = S.paint(hs, func(p, n, _c):
		var c := brown
		if n.z < 0.4 and fmod(p.y * 1000.0 + 500.0, 20.0) < 6.0:
			c = c.lerp(dark, 0.7)  # barred crown
		return c)
	var eyes_at := [Vector3(0.038, 0.012, 0.094), Vector3(-0.038, 0.012, 0.094)]
	var dsc := S.blob(Vector3(0.092, 0.084, 0.04), disc, 0.0, 12)
	dsc = S.deform(dsc, func(q): return Vector3(q.x, q.y - 0.02 * pow(abs(q.x) / 0.092, 2.0), q.z - 0.012 * (1.0 - abs(q.x) / 0.092) * (1.0 if q.z > 0 else 0.0)))
	dsc = S.paint(dsc, func(p, _n, _c):
		var c := disc
		var dl := Vector2(p.x - 0.038, p.y - 0.012).length()
		var dr := Vector2(p.x + 0.038, p.y - 0.012).length()
		var d: float = min(dl, dr)
		if fmod(d * 1000.0, 13.0) < 3.5 and d > 0.03:
			c = disc.lerp(dark, 0.45)  # concentric rings
		if Vector2(p.x, p.y).length() > 0.078:
			c = dark  # dark rim of the disc
		if abs(p.x) < 0.012 and p.y > -0.01:
			c = pale  # pale brow ridge between the eyes
		return c)
	var hm := S.merge([hs, [dsc, S.T(Vector3(0, -0.005, 0.066))]])
	S.mi(hm, S.fluff_mat(), a.head)
	a.nose = S.pivot(a.head, Vector3(0, -0.012, 0.11), "beak")
	var bk := S.tube([Vector3(0, 0.012, -0.012), Vector3(0, 0.0, 0.006), Vector3(0, -0.022, 0.012)], [Vector2(0.012, 0.01), Vector2(0.01, 0.009), Vector2(0.003, 0.003)], beak, 8, Vector3.FORWARD, 0.5, 0.3, 1)
	S.mi(S.merge([bk]), S.gloss_mat(), a.nose)
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var e := S.eye(a.head, eyes_at[i], sd * 10.0, 0.027, disc, Color("2A1810"), 0.0, Color("3A2A20"))
		K.add_eye(a, e, sd)
		K.add_brow(a, K.brow(a.head, eyes_at[i] + Vector3(sd * 0.004, 0.03, 0.012), Vector3(0, sd * 10.0, -sd * 8.0), 0.04, 0.006, pale), sd)
	var _u = opts
