extends RefCounted
# Ranger hut, rehabilitation pen, bridge, signposts and lanterns. Built from boxes/lofts/blobs into a
# few merged meshes (Clay material) plus one emissive "glow" mesh per structure.
const Kit := preload("res://scripts/world/kit.gd")
const Flora := preload("res://scripts/world/flora.gd")

const STONE := Color("8E8576")
const PLASTER := Color("EFE0C2")
const TIMBER := Color("5B4030")
const SHINGLE := Color("A8593E")
const STRAW := Color("D9B66A")

var clay_mat: Material
var glow_mat: StandardMaterial3D
var lanterns: Array = []       # OmniLight3D nodes
var rng := RandomNumberGenerator.new()

func _init(seed_val: int) -> void:
	rng.seed = seed_val * 31 + 7
	clay_mat = Clay.mat(Color.WHITE, 0.95, 0.35, 1.2)
	glow_mat = StandardMaterial3D.new()
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.vertex_color_is_srgb = true
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("FFB45A")
	glow_mat.emission_energy_multiplier = 0.0
	glow_mat.roughness = 0.25

static func xf(p: Vector3, yaw: float = 0.0, pitch: float = 0.0, roll: float = 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)), p)

func _vary(c: Color, a: float = 0.06) -> Color:
	var k := rng.randf_range(-a, a)
	return Color(c.r * (1.0 + k + rng.randf_range(-a, a) * 0.4), c.g * (1.0 + k), c.b * (1.0 + k - rng.randf_range(-a, a) * 0.4))

func _instance(parent: Node3D, m: ArrayMesh, mat: Material, t: Transform3D, nm: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m; mi.material_override = mat; mi.transform = t; mi.name = nm
	parent.add_child(mi)
	return mi

# ---------------------------------------------------------------------------------------- HUT
func hut(parent: Node3D, t: Transform3D) -> Node3D:
	var root := Node3D.new(); root.name = "RangerHut"; root.transform = t; parent.add_child(root)
	var k := Kit.new(rng.randi())
	var g := Kit.new(rng.randi())
	var W := 5.2; var D := 4.2; var F := 0.55; var WH := 2.45; var RH := 1.9
	var top := F + WH
	# stone footing + cobbles
	k.box(xf(Vector3(0, F * 0.5 - 0.25, 0)), Vector3(W + 0.35, F + 0.5, D + 0.35), STONE.darkened(0.08), 0.04)
	var per := [[Vector3(-W / 2 - 0.2, 0, -D / 2 - 0.2), Vector3(W / 2 + 0.2, 0, -D / 2 - 0.2)], [Vector3(W / 2 + 0.2, 0, -D / 2 - 0.2), Vector3(W / 2 + 0.2, 0, D / 2 + 0.2)],
		[Vector3(W / 2 + 0.2, 0, D / 2 + 0.2), Vector3(-W / 2 - 0.2, 0, D / 2 + 0.2)], [Vector3(-W / 2 - 0.2, 0, D / 2 + 0.2), Vector3(-W / 2 - 0.2, 0, -D / 2 - 0.2)]]
	for e in per:
		var n := int(e[0].distance_to(e[1]) / 0.42)
		for i in n:
			for row in 2:
				var p: Vector3 = e[0].lerp(e[1], (i + 0.5 + row * 0.5) / n)
				var s := rng.randf_range(0.17, 0.24)
				var sc := _vary(STONE.darkened(0.12), 0.12).lerp(Pal.CLAY, 0.15 + rng.randf() * 0.25)
				k.add(Loft.blob(s * 1.15, s * 0.8, s * 0.6, sc.darkened(0.15), sc.lightened(0.06), 0.18, i * 3 + row, 4),
					Transform3D(Basis(Vector3.UP, atan2(e[1].z - e[0].z, e[1].x - e[0].x) * -1.0), p + Vector3(0, 0.12 + row * 0.27, 0)))
	# plaster walls
	k.box(xf(Vector3(0, F + WH * 0.5, 0)), Vector3(W, WH, D), PLASTER, 0.025)
	# timber frame
	var tb := 0.2
	for cx: float in [-1, 1]:
		for cz: float in [-1, 1]:
			k.box(xf(Vector3(cx * (W / 2 - 0.02), F + WH * 0.5, cz * (D / 2 - 0.02))), Vector3(tb + 0.04, WH + 0.1, tb + 0.04), _vary(TIMBER), 0.02)
	for side in [[Vector3(0, 0, D / 2 + 0.01), W, 0.0], [Vector3(0, 0, -D / 2 - 0.01), W, 0.0], [Vector3(W / 2 + 0.01, 0, 0), D, PI / 2], [Vector3(-W / 2 - 0.01, 0, 0), D, PI / 2]]:
		var c: Vector3 = side[0]
		for y in [F + 0.1, top - 0.08]:
			k.box(xf(c + Vector3(0, y, 0), side[2]), Vector3(side[1] + 0.25, 0.18, 0.14), _vary(TIMBER), 0.015)
		k.box(xf(c + Vector3(0, F + 1.15, 0), side[2]), Vector3(side[1], 0.13, 0.12), _vary(TIMBER), 0.015)
	# side braces + studs
	for sx: float in [-1, 1]:
		for bz: float in [-1, 1]:
			var p := Vector3(sx * (W / 2 + 0.03), F + 1.8, bz * 1.3)
			k.box(Transform3D(Basis(Vector3.RIGHT, bz * 0.75), p), Vector3(0.12, 1.25, 0.12), _vary(TIMBER), 0.01)
	for bx: float in [-1.2, 1.2]:
		k.box(xf(Vector3(bx, F + WH * 0.5, -D / 2 - 0.03)), Vector3(0.14, WH, 0.12), _vary(TIMBER), 0.01)
	# door (teal planks) + frame + handle
	var dz := D / 2 + 0.04
	var dx := -0.9
	for i in 4:
		k.box(xf(Vector3(dx - 0.36 + i * 0.24, F + 0.98, dz)), Vector3(0.23, 1.9, 0.07), _vary(Pal.TEAL, 0.08), 0.008)
	k.box(xf(Vector3(dx, F + 0.6, dz + 0.04)), Vector3(0.9, 0.12, 0.05), Pal.TEAL.darkened(0.25), 0.0)
	k.box(xf(Vector3(dx, F + 1.4, dz + 0.04)), Vector3(0.9, 0.12, 0.05), Pal.TEAL.darkened(0.25), 0.0)
	for fx: float in [-0.55, 0.55]:
		k.box(xf(Vector3(dx + fx, F + 1.02, dz + 0.02)), Vector3(0.14, 2.05, 0.12), _vary(TIMBER), 0.01)
	k.box(xf(Vector3(dx, F + 2.04, dz + 0.02)), Vector3(1.3, 0.16, 0.14), _vary(TIMBER), 0.01)
	k.add(Loft.blob(0.05, 0.05, 0.05, Color("C79A4A"), Color("F2D27A"), 0.0, 1, 4), xf(Vector3(dx + 0.3, F + 1.0, dz + 0.08)))
	# windows: front right + both sides + back
	_window(k, g, Transform3D(Basis.IDENTITY, Vector3(1.2, F + 1.45, D / 2 + 0.03)), 1.0, 0.9)
	_window(k, g, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(W / 2 + 0.03, F + 1.45, 0.0)), 0.9, 0.85)
	_window(k, g, Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-W / 2 - 0.03, F + 1.45, 0.0)), 0.9, 0.85)
	_window(k, g, Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, F + 1.45, -D / 2 - 0.03)), 0.8, 0.7)
	# gable ends: vertical boards
	for sx: float in [-1, 1]:
		var nb := 14
		for i in nb:
			var zz := -D / 2 + (i + 0.5) * D / nb
			var hh := RH * (1.0 - absf(zz) / (D / 2 + 0.6)) - 0.05
			k.box(xf(Vector3(sx * (W / 2 + 0.02), top + hh * 0.5, zz)), Vector3(0.06, hh, D / nb - 0.02), _vary(TIMBER.lerp(Pal.CLAY, 0.35), 0.1), 0.01)
		# round attic vent
		k.add(Loft.build([{"p": Vector3(sx * (W / 2 + 0.03), top + 0.75, 0), "rx": 0.24, "ry": 0.24, "c": TIMBER}, {"p": Vector3(sx * (W / 2 + 0.09), top + 0.75, 0), "rx": 0.24, "ry": 0.24, "c": TIMBER}], 10, Vector3.UP, true, true))
		g.add(Loft.build([{"p": Vector3(sx * (W / 2 + 0.06), top + 0.75, 0), "rx": 0.16, "ry": 0.16, "c": Color("6A5038")}, {"p": Vector3(sx * (W / 2 + 0.1), top + 0.75, 0), "rx": 0.16, "ry": 0.16, "c": Color("6A5038")}], 10, Vector3.UP, true, true))
	# roof: shingle rows on both slopes (with overhang), ridge beam
	var ov := 0.55
	var half := D / 2 + ov
	var slope_len := sqrt(half * half + RH * RH) + 0.1
	var ang := atan2(RH, half)
	for sz: float in [-1, 1]:
		var rows := int(slope_len / 0.34)
		for r in rows:
			var tt := (r + 0.5) / rows
			var z := sz * half * (1.0 - tt)
			var y := top - 0.12 + RH * tt + 0.12
			var x0 := -W / 2 - 0.45
			var x := x0 + (0.0 if r % 2 == 0 else -0.22)
			while x < W / 2 + 0.45:
				var tw := rng.randf_range(0.36, 0.48)
				var cx := clampf(x + tw * 0.5, x0, W / 2 + 0.45)
				var col := _vary(SHINGLE, 0.1).lerp(Pal.PLUM, rng.randf() * 0.25).lerp(Pal.CLAY, rng.randf() * 0.25)
				k.box(Transform3D(Basis(Vector3.RIGHT, sz * ang) * Basis(Vector3.RIGHT, sz * rng.randf_range(0.0, 0.06)), Vector3(cx, y, z)), Vector3(tw - 0.03, 0.07, 0.48), col, 0.012)
				x += tw
	k.rod(Vector3(-W / 2 - 0.55, top + RH + 0.12, 0), Vector3(W / 2 + 0.55, top + RH + 0.12, 0), 0.13, TIMBER, 0.0, 7)
	# barge boards along gable edges
	for sx: float in [-1, 1]:
		for sz: float in [-1, 1]:
			k.rod(Vector3(sx * (W / 2 + 0.47), top + RH + 0.1, 0), Vector3(sx * (W / 2 + 0.47), top - 0.1, sz * half), 0.07, TIMBER.lightened(0.05), 0.0, 5)
	# chimney: stacked stones, cap, rising from back slope
	var chx := W / 2 - 1.0; var chz := -1.0
	var y0 := top - 0.3
	var cy := y0
	while cy < top + RH + 0.9:
		var hh := rng.randf_range(0.26, 0.34)
		k.box(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.06, 0.06)), Vector3(chx + rng.randf_range(-0.03, 0.03), cy + hh * 0.5, chz)), Vector3(0.72, hh, 0.72), _vary(STONE, 0.12).lerp(Pal.CLAY, rng.randf() * 0.25), 0.03)
		cy += hh
	k.box(xf(Vector3(chx, cy + 0.06, chz)), Vector3(0.88, 0.12, 0.88), STONE.darkened(0.15), 0.02)
	k.box(xf(Vector3(chx, cy + 0.14, chz)), Vector3(0.42, 0.06, 0.42), Color("3E3530"), 0.0)
	# porch deck, steps, posts, lean-to roof
	var PW := 3.6; var PD := 1.7
	var pz0 := D / 2 + 0.2
	k.box(xf(Vector3(-0.3, F * 0.5 - 0.1, pz0 + PD * 0.5)), Vector3(PW, F + 0.2 - 0.12, PD), TIMBER.darkened(0.2), 0.02)
	var np := int(PD / 0.2)
	for i in np:
		k.box(xf(Vector3(-0.3, F - 0.02, pz0 + (i + 0.5) * PD / np)), Vector3(PW + rng.randf_range(-0.05, 0.08), 0.06, PD / np - 0.025), _vary(TIMBER.lerp(Pal.CLAY, 0.4), 0.1), 0.01)
	for s in 2:
		k.box(xf(Vector3(dx, F * (0.5 - s * 0.5) * 0.5 + 0.06 - 0.1 * s, pz0 + PD + 0.2 + s * 0.3)), Vector3(1.3, 0.16, 0.34), _vary(STONE, 0.08), 0.02)
	for px in [-0.3 - PW / 2 + 0.12, -0.3 + PW / 2 - 0.12]:
		k.box(xf(Vector3(px, F + 1.1, pz0 + PD - 0.12)), Vector3(0.16, 2.2, 0.16), _vary(TIMBER), 0.015)
		k.box(Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(px, F + 1.9, pz0 + PD - 0.42)), Vector3(0.1, 0.7, 0.1), _vary(TIMBER), 0.01)
	k.box(xf(Vector3(-0.3, F + 2.25, pz0 + PD - 0.12)), Vector3(PW, 0.16, 0.18), _vary(TIMBER), 0.01)
	var pang := atan2(0.55, PD + 0.4)
	for r in 6:
		var tt := (r + 0.5) / 6.0
		var z := pz0 + PD + 0.25 - (PD + 0.45) * (1.0 - tt) - 0.0
		z = pz0 - 0.2 + (PD + 0.45) * (1.0 - tt)
		var y := F + 2.38 + 0.55 * tt
		var x := -0.3 - PW / 2 - 0.25 + (0.0 if r % 2 == 0 else -0.2)
		while x < -0.3 + PW / 2 + 0.25:
			var tw := rng.randf_range(0.36, 0.46)
			var col := _vary(SHINGLE, 0.1).lerp(Pal.PLUM, rng.randf() * 0.2)
			k.box(Transform3D(Basis(Vector3.RIGHT, pang), Vector3(clampf(x + tw * 0.5, -0.3 - PW / 2 - 0.25, -0.3 + PW / 2 + 0.25), y, z)), Vector3(tw - 0.03, 0.06, 0.42), col, 0.01)
			x += tw
	# porch props: barrel, crate, bench, flower pots
	_barrel(k, Vector3(0.9, F, pz0 + 0.4))
	k.box(xf(Vector3(1.45, F + 0.23, pz0 + 1.05), 0.3), Vector3(0.5, 0.46, 0.5), TIMBER.lerp(Pal.CLAY, 0.5), 0.02)
	k.box(xf(Vector3(1.45, F + 0.23, pz0 + 1.05), 0.3), Vector3(0.53, 0.08, 0.53), TIMBER.lerp(Pal.CLAY, 0.3), 0.0)
	k.box(xf(Vector3(-1.7, F + 0.45, pz0 + 0.3)), Vector3(1.0, 0.07, 0.34), TIMBER.lerp(Pal.CLAY, 0.45), 0.01)
	for bx: float in [-2.1, -1.3]:
		k.box(xf(Vector3(bx, F + 0.22, pz0 + 0.3)), Vector3(0.08, 0.44, 0.3), TIMBER, 0.0)
	for i in 2:
		var pp := Vector3(dx + (-0.8 if i == 0 else 0.8), F, pz0 + PD + 0.05) if false else Vector3(-1.75 + i * 3.0, 0.0, pz0 + PD + 0.55)
		k.add(Loft.build([{"p": pp, "rx": 0.16, "ry": 0.16, "c": Pal.CLAY.darkened(0.1)}, {"p": pp + Vector3(0, 0.32, 0), "rx": 0.22, "ry": 0.22, "c": Pal.CLAY}], 9, Vector3.FORWARD, true, true))
		k.add(Flora.flowers(i + 3, [Pal.EMBER, Pal.CREAM][i], Color("F2D27A")), Transform3D(Basis.IDENTITY.scaled(Vector3(1.4, 1.4, 1.4)), pp + Vector3(0, 0.3, 0)))
	# woodpile against the side wall
	for row in 3:
		for i in 6 - row:
			var a := Vector3(W / 2 + 0.35 + row * 0.0, 0.17 + row * 0.27, -1.6 + i * 0.3 + row * 0.15)
			k.rod(a - Vector3(0.0, 0, 0) + Vector3(0.0, 0, 0), a + Vector3(0.75, 0, 0), 0.13, TIMBER.lerp(Pal.CLAY, rng.randf() * 0.3), 0.0, 6, 0.1)
	# porch lantern (hanging from the roof beam)
	_lantern_head(k, g, Vector3(0.6, F + 1.95, pz0 + PD - 0.12))
	_instance(root, k.commit(), clay_mat, Transform3D.IDENTITY, "HutMesh")
	_instance(root, g.commit(), glow_mat, Transform3D.IDENTITY, "HutGlow")
	_add_light(root, Vector3(0.6, F + 1.6, pz0 + PD + 0.2), 7.0)
	# window glow spill (one light inside-ish, in front of the house)
	_add_light(root, Vector3(1.2, F + 1.4, D / 2 + 1.0), 4.5, 0.6)
	# chimney smoke
	var smoke := CPUParticles3D.new()
	smoke.position = Vector3(chx, cy + 0.3, chz)
	smoke.amount = 14; smoke.lifetime = 5.0; smoke.preprocess = 5.0
	smoke.direction = Vector3(0.3, 1, 0.1); smoke.spread = 12.0
	smoke.initial_velocity_min = 0.4; smoke.initial_velocity_max = 0.6; smoke.gravity = Vector3(0.12, 0.05, 0.02)
	smoke.scale_amount_min = 0.5; smoke.scale_amount_max = 1.0
	var curve := Curve.new(); curve.add_point(Vector2(0, 0.3)); curve.add_point(Vector2(1, 1.6)); smoke.scale_amount_curve = curve
	var grad := Gradient.new(); grad.set_color(0, Color(1, 0.97, 0.92, 0.45)); grad.set_color(1, Color(0.9, 0.9, 0.95, 0.0)); smoke.color_ramp = grad
	var sm := SphereMesh.new(); sm.radius = 0.35; sm.height = 0.6; sm.radial_segments = 8; sm.rings = 4
	var smat := StandardMaterial3D.new(); smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.vertex_color_use_as_albedo = true; smat.albedo_color = Color(1, 1, 1, 1)
	sm.material = smat; smoke.mesh = sm
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(smoke)
	# signboard on two posts in front of the yard
	return root

func _window(k, g, t: Transform3D, w: float, hh: float) -> void:
	g.box(t * xf(Vector3(0, 0, 0.0)), Vector3(w, hh, 0.05), Color("FFE2A8"), 0.0, false)
	for fx: float in [-1, 1]:
		k.box(t * xf(Vector3(fx * (w / 2 + 0.04), 0, 0.03)), Vector3(0.1, hh + 0.16, 0.1), _vary(TIMBER), 0.008)
	k.box(t * xf(Vector3(0, hh / 2 + 0.06, 0.04)), Vector3(w + 0.3, 0.12, 0.12), _vary(TIMBER), 0.008)
	k.box(t * xf(Vector3(0, -hh / 2 - 0.06, 0.06)), Vector3(w + 0.3, 0.1, 0.18), _vary(TIMBER), 0.008)
	k.box(t * xf(Vector3(0, 0, 0.04)), Vector3(0.05, hh, 0.05), TIMBER, 0.0)
	k.box(t * xf(Vector3(0, 0.05, 0.04)), Vector3(w, 0.05, 0.05), TIMBER, 0.0)
	# open teal shutters
	for fx: float in [-1, 1]:
		var sh := t * Transform3D(Basis(Vector3.UP, fx * 0.35), Vector3(fx * (w / 2 + 0.33), 0, 0.12))
		k.box(sh, Vector3(w * 0.5, hh + 0.05, 0.05), _vary(Pal.TEAL, 0.05), 0.01)
		k.box(sh * xf(Vector3(0, hh * 0.25, 0.03)), Vector3(w * 0.42, 0.05, 0.03), Pal.TEAL.darkened(0.2), 0.0)
		k.box(sh * xf(Vector3(0, -hh * 0.25, 0.03)), Vector3(w * 0.42, 0.05, 0.03), Pal.TEAL.darkened(0.2), 0.0)
	# flower box
	k.box(t * xf(Vector3(0, -hh / 2 - 0.22, 0.16)), Vector3(w + 0.1, 0.22, 0.24), TIMBER.lerp(Pal.CLAY, 0.4), 0.01)
	for i in 4:
		var col: Color = [Pal.EMBER, Pal.CREAM, Pal.PLUM.lightened(0.35), Color("E8C35A")][(i + int(t.origin.x * 3.0)) % 4]
		k.add(Flora.flowers(i + 11, col, Color("F2D27A")), t * Transform3D(Basis.IDENTITY.scaled(Vector3(0.9, 0.7, 0.9)), Vector3(-w / 2 + 0.15 + i * (w - 0.3) / 3.0, -hh / 2 - 0.12, 0.16)))

func _barrel(k, p: Vector3) -> void:
	var sts := []
	for i in 5:
		var t := i / 4.0
		sts.append({"p": p + Vector3(0, 0.75 * t, 0), "rx": 0.26 + 0.05 * sin(t * PI), "ry": 0.26 + 0.05 * sin(t * PI), "c": TIMBER.lerp(Pal.CLAY, 0.45) if i % 2 == 0 else TIMBER.lerp(Pal.CLAY, 0.3)})
	k.add(Loft.build(sts, 12, Vector3.FORWARD, false, true, 0.03))
	for y in [0.12, 0.62]:
		var r := 0.26 + 0.05 * sin(y / 0.75 * PI) + 0.012
		k.add(Loft.build([{"p": p + Vector3(0, y, 0), "rx": r, "ry": r, "c": Color("4A4040")}, {"p": p + Vector3(0, y + 0.06, 0), "rx": r, "ry": r, "c": Color("4A4040")}], 12, Vector3.FORWARD, false, false))

func _lantern_head(k, g, p: Vector3) -> void:
	k.box(xf(p + Vector3(0, 0.2, 0)), Vector3(0.26, 0.05, 0.26), Color("3E3530"), 0.0)
	k.box(xf(p + Vector3(0, 0.27, 0), PI / 4), Vector3(0.16, 0.1, 0.16), Color("3E3530"), 0.0)
	k.box(xf(p + Vector3(0, -0.2, 0)), Vector3(0.24, 0.05, 0.24), Color("3E3530"), 0.0)
	for cx: float in [-1, 1]:
		for cz: float in [-1, 1]:
			k.box(xf(p + Vector3(cx * 0.1, 0, cz * 0.1)), Vector3(0.03, 0.4, 0.03), Color("3E3530"), 0.0)
	g.box(xf(p), Vector3(0.17, 0.34, 0.17), Color("FFD08A"), 0.0, false)
	g.add(Loft.blob(0.05, 0.08, 0.05, Color("FFF2C8"), Color("FFF2C8"), 0.0, 1, 4), xf(p))

func _add_light(parent: Node3D, p: Vector3, rangev: float, energy_scale: float = 1.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p; l.omni_range = rangev; l.light_color = Color("FFB46A"); l.light_energy = 0.0
	l.omni_attenuation = 1.2; l.shadow_enabled = false; l.visible = false
	l.set_meta("scale", energy_scale)
	parent.add_child(l)
	lanterns.append(l)
	return l

# ---------------------------------------------------------------------------------------- PEN
func pen(parent: Node3D, t: Transform3D, height_fn: Callable) -> Node3D:
	var root := Node3D.new(); root.name = "RehabPen"; root.transform = t; parent.add_child(root)
	var k := Kit.new(rng.randi())
	var g := Kit.new(rng.randi())
	var PW := 7.5; var PD := 5.5
	var hl := func(x: float, z: float) -> float:
		var wp: Vector3 = t * Vector3(x, 0, z)
		return float(height_fn.call(wp.x, wp.z)) - t.origin.y
	var corners := [Vector2(-PW / 2, -PD / 2), Vector2(PW / 2, -PD / 2), Vector2(PW / 2, PD / 2), Vector2(-PW / 2, PD / 2)]
	var posts := []
	for e in 4:
		var a: Vector2 = corners[e]; var b: Vector2 = corners[(e + 1) % 4]
		var n := int(ceil(a.distance_to(b) / 1.5))
		for i in n:
			var p := a.lerp(b, float(i) / n)
			var gate := e == 1 and i == n / 2      # gate gap on the +x side (towards the hut path)
			posts.append([p, gate])
	for i in posts.size():
		var p: Vector2 = posts[i][0]
		var y := float(hl.call(p.x, p.y))
		var ph := rng.randf_range(1.05, 1.25)
		var lean := Vector3(rng.randf_range(-0.04, 0.04), 0, rng.randf_range(-0.04, 0.04))
		k.add(Loft.build([{"p": Vector3(p.x, y - 0.2, p.y), "rx": 0.09, "ry": 0.09, "c": TIMBER.darkened(0.1)}, {"p": Vector3(p.x, y + ph, p.y) + lean, "rx": 0.075, "ry": 0.075, "c": TIMBER.lerp(Pal.CLAY, 0.25)}], 6, Vector3.FORWARD, false, true, 0.15, i))
		var q: Vector2 = posts[(i + 1) % posts.size()][0]
		if posts[i][1]:
			continue
		var yq := float(hl.call(q.x, q.y))
		for ry in [0.45, 0.9]:
			k.rod(Vector3(p.x, y + ry, p.y), Vector3(q.x, yq + ry + rng.randf_range(-0.04, 0.04), q.y), 0.045, _vary(TIMBER.lerp(Pal.CLAY, 0.35), 0.1), rng.randf_range(0.01, 0.05), 5)
	# open gate panel swung outwards
	for i in posts.size():
		if posts[i][1]:
			var p: Vector2 = posts[i][0]
			var y := float(hl.call(p.x, p.y))
			var gt := Transform3D(Basis(Vector3.UP, 1.15), Vector3(p.x, y, p.y))
			for ry in [0.3, 0.65, 1.0]:
				k.box(gt * xf(Vector3(0.12, ry, 0.75)), Vector3(0.06, 0.1, 1.4), TIMBER.lerp(Pal.CLAY, 0.4), 0.01)
			k.box(gt * Transform3D(Basis(Vector3.RIGHT, 0.55), Vector3(0.12, 0.65, 0.75)), Vector3(0.05, 0.08, 1.45), TIMBER.lerp(Pal.CLAY, 0.3), 0.0)
	# shelter with straw roof in the back-left corner
	var sx := -PW / 2 + 1.5; var sz := -PD / 2 + 1.25
	var sy := float(hl.call(sx, sz))
	for c in [Vector3(-1.2, 1.75, 0.95), Vector3(1.2, 1.75, 0.95), Vector3(-1.2, 1.35, -0.95), Vector3(1.2, 1.35, -0.95)]:
		k.add(Loft.build([{"p": Vector3(sx + c.x, sy - 0.1, sz + c.z), "rx": 0.13, "ry": 0.13, "c": TIMBER}, {"p": Vector3(sx + c.x, sy + c.y, sz + c.z), "rx": 0.11, "ry": 0.11, "c": TIMBER.lerp(Pal.CLAY, 0.2)}], 6, Vector3.FORWARD, false, true, 0.1))
	# back + side walls of planks
	for i in 8:
		k.box(xf(Vector3(sx - 1.1 + i * 0.31, sy + 0.62, sz - 0.98)), Vector3(0.29, 1.3, 0.07), _vary(TIMBER.lerp(Pal.CLAY, 0.35), 0.1), 0.01)
	for i in 6:
		k.box(xf(Vector3(sx - 1.22, sy + 0.62, sz - 0.8 + i * 0.3)), Vector3(0.07, 1.3, 0.28), _vary(TIMBER.lerp(Pal.CLAY, 0.3), 0.1), 0.01)
	k.box(xf(Vector3(sx, sy + 1.62, sz + 0.95)), Vector3(2.6, 0.14, 0.14), TIMBER, 0.01)
	k.box(xf(Vector3(sx, sy + 1.25, sz - 0.95)), Vector3(2.6, 0.14, 0.14), TIMBER, 0.01)
	var rang := atan2(0.4, 2.1)
	for row in 4:
		var tt := row / 3.0
		var z := sz + 1.25 - tt * 2.5
		var y := sy + 1.78 - tt * 0.42 + 0.08
		for i in 6:
			var x := sx - 1.45 + i * 0.58 + rng.randf_range(-0.05, 0.05)
			var r := rng.randf_range(0.36, 0.44)
			var sc := _vary(STRAW, 0.08)
			k.add(Loft.blob(r, 0.22, 0.55, sc.darkened(0.35), sc.lightened(0.1), 0.3, row * 7 + i, 5), Transform3D(Basis(Vector3.RIGHT, -rang), Vector3(x, y, z)))
	# straw bedding + loose straws
	for i in 5:
		var p := Vector3(sx + rng.randf_range(-0.8, 0.8), sy + 0.02, sz + rng.randf_range(-0.5, 0.5))
		k.add(Loft.blob(rng.randf_range(0.5, 0.75), 0.12, rng.randf_range(0.4, 0.6), STRAW.darkened(0.2), STRAW.lightened(0.05), 0.35, 40 + i, 6), xf(p, rng.randf() * TAU))
	for i in 40:
		var a := Vector3(rng.randf_range(-PW / 2 + 0.5, PW / 2 - 0.5), 0, rng.randf_range(-PD / 2 + 0.5, PD / 2 - 0.5))
		a.y = float(hl.call(a.x, a.z)) + 0.02
		var d := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.15, 0.3)
		k.box(Transform3D(Basis.looking_at(d, Vector3.UP), a), Vector3(0.015, 0.015, d.length()), _vary(STRAW, 0.1), 0.0, false)
	# feeding trough (planks) with hay + water tub
	var tx := 1.2; var tz := 1.6
	var ty := float(hl.call(tx, tz))
	var tt2 := xf(Vector3(tx, ty, tz), 0.2)
	k.box(tt2 * xf(Vector3(0, 0.25, 0)), Vector3(1.4, 0.06, 0.5), TIMBER.lerp(Pal.CLAY, 0.3), 0.01)
	for sz2: float in [-1, 1]:
		k.box(tt2 * Transform3D(Basis(Vector3.RIGHT, sz2 * 0.25), Vector3(0, 0.42, sz2 * 0.27)), Vector3(1.4, 0.32, 0.05), _vary(TIMBER.lerp(Pal.CLAY, 0.35)), 0.01)
	for sx2: float in [-1, 1]:
		k.box(tt2 * xf(Vector3(sx2 * 0.72, 0.4, 0)), Vector3(0.06, 0.4, 0.62), TIMBER, 0.01)
		k.box(tt2 * xf(Vector3(sx2 * 0.6, 0.12, 0)), Vector3(0.08, 0.26, 0.5), TIMBER.darkened(0.1), 0.0)
	k.add(Loft.blob(0.62, 0.12, 0.22, STRAW.darkened(0.15), STRAW.lightened(0.1), 0.35, 77, 6), tt2 * xf(Vector3(0, 0.5, 0)))
	k.add(Loft.blob(0.12, 0.06, 0.08, Color("C9573F"), Pal.EMBER, 0.2, 5, 4), tt2 * xf(Vector3(0.3, 0.6, 0.05)))   # apples
	k.add(Loft.blob(0.11, 0.06, 0.08, Color("8FA654"), Color("C8D27A"), 0.2, 6, 4), tt2 * xf(Vector3(-0.25, 0.6, -0.04)))
	var bp := Vector3(-0.4, float(hl.call(-0.4, 1.9)), 1.9)
	k.add(Loft.build([{"p": bp, "rx": 0.32, "ry": 0.32, "c": Pal.TEAL.darkened(0.15)}, {"p": bp + Vector3(0, 0.35, 0), "rx": 0.38, "ry": 0.38, "c": Pal.TEAL}], 12, Vector3.FORWARD, true, false))
	k.add(Loft.build([{"p": bp + Vector3(0, 0.3, 0), "rx": 0.34, "ry": 0.34, "c": Color("6FA8A0")}, {"p": bp + Vector3(0, 0.31, 0), "rx": 0.34, "ry": 0.34, "c": Color("8FC8C0")}], 12, Vector3.FORWARD, false, true))
	# hay bales outside the fence
	for i in 2:
		var hp := Vector3(-PW / 2 - 0.9, 0, 1.0 + i * 1.1)
		hp.y = float(hl.call(hp.x, hp.z))
		k.box(xf(hp + Vector3(0, 0.3, 0), rng.randf_range(-0.2, 0.2)), Vector3(0.7, 0.55, 1.0), _vary(STRAW, 0.08), 0.05)
		k.box(xf(hp + Vector3(0, 0.3, 0), rng.randf_range(-0.2, 0.2)), Vector3(0.72, 0.04, 1.02), STRAW.darkened(0.3), 0.0, false)
	# gate lantern post
	var gp: Vector2 = Vector2(PW / 2 + 0.6, -1.7)
	_lantern_post(k, g, root, Vector3(gp.x, float(hl.call(gp.x, gp.y)), gp.y), PI)
	_instance(root, k.commit(), clay_mat, Transform3D.IDENTITY, "PenMesh")
	_instance(root, g.commit(), glow_mat, Transform3D.IDENTITY, "PenGlow")
	return root

func _lantern_post(k, g, light_parent: Node3D, base: Vector3, yaw: float) -> void:
	var dir := Vector3(sin(yaw), 0, cos(yaw))
	k.add(Loft.build([{"p": base + Vector3(0, -0.2, 0), "rx": 0.08, "ry": 0.08, "c": TIMBER.darkened(0.1)}, {"p": base + Vector3(0, 2.1, 0), "rx": 0.06, "ry": 0.06, "c": TIMBER.lerp(Pal.CLAY, 0.2)}], 6, Vector3.FORWARD, false, true, 0.12))
	k.rod(base + Vector3(0, 2.0, 0), base + Vector3(0, 2.0, 0) + dir * 0.55, 0.035, TIMBER, 0.0, 5, 0.0)
	k.rod(base + Vector3(0, 1.7, 0), base + Vector3(0, 2.0, 0) + dir * 0.3, 0.025, TIMBER, 0.0, 4, 0.0)
	k.box(xf(base + Vector3(0, 0.0, 0)), Vector3(0.3, 0.16, 0.3), STONE, 0.04)
	var lp := base + Vector3(0, 1.72, 0) + dir * 0.5
	_lantern_head(k, g, lp)
	_add_light(light_parent, lp - Vector3(0, 0.1, 0), 7.5)

# ---------------------------------------------------------------------------------------- BRIDGE
func bridge(parent: Node3D, centre: Vector3, dir: Vector3, span: float, height_fn: Callable) -> Node3D:
	var root := Node3D.new(); root.name = "Bridge"; parent.add_child(root)
	var k := Kit.new(rng.randi())
	var side := dir.cross(Vector3.UP).normalized()
	var a := centre - dir * span * 0.5
	var b := centre + dir * span * 0.5
	a.y = float(height_fn.call(a.x, a.z)); b.y = float(height_fn.call(b.x, b.z))
	var deck := func(t: float) -> Vector3:
		return a.lerp(b, t) + Vector3.UP * (0.32 + 0.28 * sin(t * PI))
	var yaw := atan2(dir.x, dir.z)
	var n := int(span / 0.24)
	for i in n:
		var t := (i + 0.5) / n
		var p: Vector3 = deck.call(t)
		var t2 := (i + 1.0) / n; var t1 := float(i) / n
		var pitch := -atan2(deck.call(t2).y - deck.call(t1).y, span / n)
		k.box(Transform3D(Basis.from_euler(Vector3(pitch, yaw, rng.randf_range(-0.03, 0.03))), p + side * rng.randf_range(-0.05, 0.05)), Vector3(1.5 + rng.randf_range(-0.08, 0.1), 0.07, 0.21), _vary(TIMBER.lerp(Pal.CLAY, 0.4), 0.12), 0.012)
	for s: float in [-0.55, 0.55]:
		var pts := []
		for i in 7:
			var t := i / 6.0
			pts.append({"p": deck.call(t) + side * s - Vector3(0, 0.12, 0), "rx": 0.09, "ry": 0.11, "c": TIMBER.darkened(0.1)})
		k.add(Loft.build(pts, 6, Vector3.UP, true, true, 0.1))
	for s: float in [-0.72, 0.72]:
		var tops := []
		for t in [0.0, 0.5, 1.0]:
			var p: Vector3 = deck.call(t) + side * s
			k.add(Loft.build([{"p": p - Vector3(0, 0.5, 0), "rx": 0.07, "ry": 0.07, "c": TIMBER}, {"p": p + Vector3(0, 0.85, 0), "rx": 0.06, "ry": 0.06, "c": TIMBER.lerp(Pal.CLAY, 0.25)}], 6, Vector3.FORWARD, false, true, 0.12))
			tops.append(p + Vector3(0, 0.8, 0))
		for i in 2:
			k.rod(tops[i], tops[i + 1], 0.045, TIMBER.lerp(Pal.CLAY, 0.3), -0.04, 5)
			k.rod(tops[i] - Vector3(0, 0.35, 0), tops[i + 1] - Vector3(0, 0.35, 0), 0.035, TIMBER.lerp(Pal.CLAY, 0.25), 0.02, 5)
	# stepping stones / abutments at both ends
	for e in [a, b]:
		for i in 4:
			var p: Vector3 = e + side * rng.randf_range(-0.9, 0.9) + dir * rng.randf_range(-0.4, 0.4)
			p.y = float(height_fn.call(p.x, p.z))
			k.add(Kit.recolor(Flora.rock(rng.randi(), 0.4), func(_p: Vector3, _n: Vector3, c: Color) -> Color: return c.darkened(0.3)), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.28, 0.45)), p))
	_instance(root, k.commit(), clay_mat, Transform3D.IDENTITY, "BridgeMesh")
	return root

# ---------------------------------------------------------------------------------------- SIGNS / LANTERNS
func signpost(parent: Node3D, base: Vector3, boards: Array) -> void:
	# boards: [[text, yaw], ...]
	var root := Node3D.new(); root.name = "Signpost"; root.position = base; parent.add_child(root)
	var k := Kit.new(rng.randi())
	k.add(Loft.build([{"p": Vector3(0, -0.2, 0), "rx": 0.08, "ry": 0.08, "c": TIMBER}, {"p": Vector3(0, 1.85, 0), "rx": 0.07, "ry": 0.07, "c": TIMBER.lerp(Pal.CLAY, 0.2)}], 6, Vector3.FORWARD, false, true, 0.1))
	k.add(Loft.blob(0.1, 0.06, 0.1, TIMBER, TIMBER.lerp(Pal.CLAY, 0.3), 0.0, 1, 4), xf(Vector3(0, 1.86, 0)))
	for i in boards.size():
		var yaw: float = boards[i][1]
		var y := 1.55 - i * 0.36
		var bt := Transform3D(Basis(Vector3.UP, yaw), Vector3(0, y, 0))
		var col: Color = [Pal.CREAM.darkened(0.08), Pal.TEAL.lightened(0.2), Pal.CLAY.lightened(0.2)][i % 3]
		k.box(bt * xf(Vector3(0.5, 0, 0.0)), Vector3(0.9, 0.24, 0.05), col, 0.01)
		k.box(bt * Transform3D(Basis(Vector3.FORWARD, PI / 4), Vector3(0.97, 0, 0.0)), Vector3(0.17, 0.17, 0.05), col, 0.0)
		var lb := Label3D.new()
		lb.text = boards[i][0]; lb.font_size = 40; lb.pixel_size = 0.0042; lb.modulate = Color("4A3426"); lb.outline_size = 0
		lb.transform = bt * xf(Vector3(0.5, 0, 0.032))
		lb.double_sided = false
		root.add_child(lb)
		var lb2 := lb.duplicate() as Label3D
		lb2.transform = bt * Transform3D(Basis(Vector3.UP, PI), Vector3(0.5, 0, -0.032))
		root.add_child(lb2)
	_instance(root, k.commit(), clay_mat, Transform3D.IDENTITY, "SignMesh")

func hut_sign(parent: Node3D, base: Vector3, yaw: float) -> void:
	var root := Node3D.new(); root.name = "HutSign"; root.position = base; root.rotation.y = yaw; parent.add_child(root)
	var k := Kit.new(rng.randi())
	for x in [-0.85, 0.85]:
		k.add(Loft.build([{"p": Vector3(x, -0.2, 0), "rx": 0.08, "ry": 0.08, "c": TIMBER}, {"p": Vector3(x, 1.6, 0), "rx": 0.07, "ry": 0.07, "c": TIMBER.lerp(Pal.CLAY, 0.2)}], 6, Vector3.FORWARD, false, true, 0.1))
	k.box(xf(Vector3(0, 1.25, 0)), Vector3(2.0, 0.55, 0.07), TIMBER.lerp(Pal.CLAY, 0.35), 0.015)
	k.box(xf(Vector3(0, 1.25, 0.02)), Vector3(1.84, 0.42, 0.06), Pal.CREAM.darkened(0.05), 0.01)
	k.box(xf(Vector3(0, 1.62, 0)), Vector3(2.25, 0.07, 0.25), SHINGLE, 0.01)
	var lb := Label3D.new()
	lb.text = "RANGER STATION"; lb.font_size = 48; lb.pixel_size = 0.0045; lb.modulate = Color("3F5A2E"); lb.position = Vector3(0, 1.3, 0.06)
	root.add_child(lb)
	var lb2 := Label3D.new()
	lb2.text = "Wildlife Rescue"; lb2.font_size = 30; lb2.pixel_size = 0.0045; lb2.modulate = Color("8A4E32"); lb2.position = Vector3(0, 1.13, 0.06)
	root.add_child(lb2)
	_instance(root, k.commit(), clay_mat, Transform3D.IDENTITY, "HutSignMesh")

func trail_lanterns(parent: Node3D, points: Array) -> void:
	var root := Node3D.new(); root.name = "TrailLanterns"; parent.add_child(root)
	var k := Kit.new(rng.randi())
	var g := Kit.new(rng.randi())
	for pt in points:
		_lantern_post(k, g, root, pt[0], pt[1])
	_instance(root, k.commit(), clay_mat, Transform3D.IDENTITY, "LanternPosts")
	_instance(root, g.commit(), glow_mat, Transform3D.IDENTITY, "LanternGlow")

func burrow(parent: Node3D, p: Vector3, fox: bool) -> void:
	var k := Kit.new(rng.randi())
	var soil := Pal.BARK.lightened(0.15)
	k.add(Loft.blob(1.0 if fox else 0.6, 0.35 if fox else 0.22, 0.8 if fox else 0.5, soil.darkened(0.1), Pal.MOSS, 0.3, 3, 7), xf(Vector3(0, -0.05, 0)))
	k.add(Loft.blob(0.38 if fox else 0.2, 0.28 if fox else 0.16, 0.2, Color("2E2420"), Color("3E3028"), 0.1, 4, 6), xf(Vector3(0, 0.06, 0.62 if fox else 0.38)))
	if fox:
		for i in 4:
			var a := TAU * i / 4.0 + 0.4
			k.add(Flora.rock(90 + i, 0.5), Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * rng.randf_range(0.5, 0.9)), Vector3(cos(a) * 1.3, 0, sin(a) * 1.1 - 0.3)))
	var root := _instance(parent, k.commit(), clay_mat, Transform3D(Basis.IDENTITY, p), "FoxDen" if fox else "RabbitBurrow")
	root.rotation.y = rng.randf() * TAU
