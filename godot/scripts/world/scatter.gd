extends RefCounted
# Deterministic placement of trees and ground cover as MultiMeshes with per-instance tint/scale/phase.
const Flora := preload("res://scripts/world/flora.gd")

var T
var rng := RandomNumberGenerator.new()
var parent: Node3D
var mats := {}
var keepout: Array = []     # [Vector2 centre, radius]
var occupied := {}          # tree spacing hash
var stats := {}

func _init(terrain, p: Node3D, seed_val: int) -> void:
	T = terrain; parent = p; rng.seed = seed_val * 977 + 3

func mat(name: String, sway: float, sway_h: float, transl: float = 0.25, tip: float = 0.12) -> ShaderMaterial:
	if mats.has(name): return mats[name]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/foliage.gdshader")
	m.set_shader_parameter("sway", sway); m.set_shader_parameter("sway_height", sway_h)
	m.set_shader_parameter("translucency", transl); m.set_shader_parameter("tip_light", tip)
	mats[name] = m
	return m

func blocked(p: Vector2, extra: float = 0.0) -> bool:
	for ko in keepout:
		if p.distance_to(ko[0]) < ko[1] + extra: return true
	return false

func _tint(var_amt: float, warm: float = 0.0) -> Color:
	var k := rng.randf_range(-var_amt, var_amt)
	return Color(0.5 * (1.0 + k + rng.randf_range(-var_amt, var_amt) * 0.5 + warm), 0.5 * (1.0 + k + rng.randf_range(-var_amt, var_amt) * 0.4), 0.5 * (1.0 + k * 0.8 - warm * 0.6), rng.randf())

func emit(meshes: Array, items: Array, m: Material, shadows: bool, label: String, chunk: float = 40.0, vis_end: float = 0.0) -> void:
	# items: [mesh_index, Transform3D, Color custom]. Split into spatial chunks so frustum culling works.
	var groups := {}
	for it in items:
		var o: Vector3 = it[1].origin
		var key := Vector3i(it[0], int(floor((o.x + 60.0) / chunk)), int(floor((o.z + 60.0) / chunk)))
		if not groups.has(key): groups[key] = []
		groups[key].append(it)
	for key in groups.keys():
		var sel: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = meshes[key.x]
		mm.instance_count = sel.size()
		for i in sel.size():
			mm.set_instance_transform(i, sel[i][1])
			mm.set_instance_custom_data(i, sel[i][2])
			mm.set_instance_color(i, Color.WHITE)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm; mmi.material_override = m; mmi.name = "%s_%d_%d_%d" % [label, key.x, key.y, key.z]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if vis_end > 0.0:
			mmi.visibility_range_end = vis_end
			mmi.visibility_range_end_margin = 6.0
		parent.add_child(mmi)
	stats[label] = items.size()

func _xf(x: float, z: float, s: Vector3, align: float = 0.0, sink: float = 0.05) -> Transform3D:
	var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(s)
	if align > 0.0:
		var n: Vector3 = T.normal_at(x, z)
		var up := Vector3.UP.lerp(n, align).normalized()
		var axis := Vector3.UP.cross(up)
		if axis.length() > 0.001:
			b = Basis(axis.normalized(), Vector3.UP.angle_to(up)) * b
	return Transform3D(b, Vector3(x, T.height_at(x, z) - sink, z))

func _space_ok(p: Vector2, r: float) -> bool:
	var c := Vector2i(floor(p.x / 2.0), floor(p.y / 2.0))
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var key := c + Vector2i(dx, dz)
			if occupied.has(key):
				for q in occupied[key]:
					if p.distance_to(q[0]) < maxf(r, q[1]): return false
	return true

func _occupy(p: Vector2, r: float) -> void:
	var c := Vector2i(floor(p.x / 2.0), floor(p.y / 2.0))
	if not occupied.has(c): occupied[c] = []
	occupied[c].append([p, r])

func trees() -> void:
	var oaks := []; var pines := []; var birches := []
	for i in 4: oaks.append(Flora.oak(100 + i * 17 + rng.randi() % 5))
	for i in 3: pines.append(Flora.pine(300 + i * 13))
	for i in 3: birches.append(Flora.birch(500 + i * 11))
	var io := []; var ip := []; var ib := []
	var tries := 0
	var total := 0
	while tries < 7000 and total < 260:
		tries += 1
		var x := rng.randf_range(-58.0, 58.0); var z := rng.randf_range(-58.0, 58.0)
		var f: float = T.forest(x, z)
		if rng.randf() > f * f * 1.15: continue
		var p := Vector2(x, z)
		if T.wdist(x, z) < 2.2 or blocked(p, 2.5): continue
		var r := Vector2(x, z).length()
		var roll := rng.randf()
		var sp := "oak"
		if roll < (0.45 if r > 36.0 else 0.3): sp = "pine"
		elif roll > (0.82 if f > 0.6 else 0.62): sp = "birch"
		var spacing: float = {"oak": 5.2, "pine": 3.4, "birch": 2.6}[sp]
		if not _space_ok(p, spacing): continue
		_occupy(p, spacing)
		total += 1
		var s := rng.randf_range(0.8, 1.2)
		var sv := Vector3(s, s * rng.randf_range(0.88, 1.15), s)
		match sp:
			"oak":
				var warm := 0.16 if rng.randf() < 0.12 else 0.0
				io.append([rng.randi() % oaks.size(), _xf(x, z, sv, 0.0, 0.15), _tint(0.08, warm)])
			"pine":
				ip.append([rng.randi() % pines.size(), _xf(x, z, sv * Vector3(1, rng.randf_range(0.9, 1.25), 1), 0.0, 0.15), _tint(0.07)])
			"birch":
				ib.append([rng.randi() % birches.size(), _xf(x, z, sv, 0.0, 0.1), _tint(0.08, 0.05)])
	emit(oaks, io, mat("oak", 0.1, 8.0, 0.2, 0.06), true, "Oak", 26.0)
	emit(pines, ip, mat("pine", 0.12, 11.0, 0.12, 0.05), true, "Pine", 26.0)
	emit(birches, ib, mat("birch", 0.14, 7.0, 0.3, 0.06), true, "Birch", 26.0)

func ground() -> void:
	# bushes along woodland edges
	var bushes := [Flora.bush(1), Flora.bush(2, Color("C9573F")), Flora.bush(3), Flora.bush(4, Pal.CREAM)]
	var items := []
	for i in 1400:
		if items.size() >= 120: break
		var x := rng.randf_range(-50, 50); var z := rng.randf_range(-50, 50)
		var f: float = T.forest(x, z)
		if f < 0.12 or f > 0.85 or T.tdist(x, z) < 1.8 or T.wdist(x, z) < 1.0 or blocked(Vector2(x, z), 0.8): continue
		var s := rng.randf_range(0.7, 1.35)
		items.append([rng.randi() % bushes.size(), _xf(x, z, Vector3(s, s * rng.randf_range(0.8, 1.1), s), 0.3, 0.12), _tint(0.08)])
	emit(bushes, items, mat("bush", 0.04, 1.4, 0.25, 0.1), false, "Bush", 30.0, 80.0)
	# ferns in the woods
	var ferns := [Flora.fern(1), Flora.fern(2), Flora.fern(3)]
	items = []
	for i in 3000:
		if items.size() >= 480: break
		var x := rng.randf_range(-52, 52); var z := rng.randf_range(-52, 52)
		var f: float = T.forest(x, z)
		if f < 0.3 or rng.randf() > f or T.tdist(x, z) < 1.2 or T.wdist(x, z) < 0.6 or blocked(Vector2(x, z)): continue
		var s := rng.randf_range(0.8, 1.6)
		items.append([rng.randi() % ferns.size(), _xf(x, z, Vector3(s, s, s), 0.6), _tint(0.1)])
	emit(ferns, items, mat("fern", 0.05, 0.7, 0.35, 0.15), false, "Fern", 24.0, 60.0)
	# grass tufts: open ground, banks, clearing rim
	var grasses := [Flora.grass(1, 0.5), Flora.grass(2, 0.7), Flora.grass(3, 0.45, Pal.CREAM.lerp(Pal.FERN, 0.5)), Flora.grass(4, 0.9, Pal.FERN.lightened(0.25))]
	items = []
	for i in 9000:
		if items.size() >= 2200: break
		var x := rng.randf_range(-46, 46); var z := rng.randf_range(-46, 46)
		var f: float = T.forest(x, z)
		var dt: float = T.tdist(x, z)
		if dt < 0.9 or T.wdist(x, z) < 0.25 or blocked(Vector2(x, z)): continue
		if rng.randf() < f * 0.75: continue
		var p := Vector2(x, z)
		var dc := p.distance_to(T.clearing)
		if dc < 3.0: continue
		var tall := 3 if (dc < 9.0 and dc > 5.5) or (T.wdist(x, z) < 2.5) or rng.randf() < 0.15 else rng.randi() % 3
		var s := rng.randf_range(0.75, 1.3) * (0.8 if dt < 1.6 else 1.0)
		items.append([tall, _xf(x, z, Vector3(s, s * rng.randf_range(0.8, 1.2), s), 0.7), _tint(0.09, rng.randf_range(0.0, 0.06))])
	emit(grasses, items, mat("grass", 0.07, 0.6, 0.35, 0.12), false, "Grass", 24.0, 50.0)
	# flowers: clearing, meadows, yard edges
	var flowers := [Flora.flowers(1, Pal.CREAM, Color("F2C94A")), Flora.flowers(2, Pal.EMBER, Pal.CREAM), Flora.flowers(3, Pal.PLUM.lightened(0.35), Color("F2D27A")),
		Flora.flowers(4, Color("8FA8D8"), Pal.CREAM), Flora.flowers(5, Color("F2D04A"), Pal.BARK)]
	items = []
	for i in 6000:
		if items.size() >= 340: break
		var x := rng.randf_range(-44, 44); var z := rng.randf_range(-44, 44)
		var f: float = T.forest(x, z)
		var p := Vector2(x, z)
		var near_clear := p.distance_to(T.clearing) < 10.0
		if f > (0.55 if near_clear else 0.35) or T.tdist(x, z) < 0.9 or T.wdist(x, z) < 0.6 or blocked(p): continue
		var patch: float = T.n_col.get_noise_2d(x * 2.0, z * 2.0)
		if patch < 0.05 and not near_clear: continue
		var kind := int(absf(T.n_det.get_noise_2d(x * 0.5, z * 0.5)) * 13.0 + rng.randf() * 1.5) % flowers.size()
		var s := rng.randf_range(0.85, 1.35)
		items.append([kind, _xf(x, z, Vector3(s, s, s), 0.6), _tint(0.05)])
	emit(flowers, items, mat("flower", 0.06, 0.45, 0.3, 0.05), false, "Flowers", 24.0, 50.0)
	# reeds and bank stones
	var reeds := [Flora.reeds(1), Flora.reeds(2)]
	var rocks := [Flora.rock(1), Flora.rock(2, 0.3), Flora.rock(3), Flora.rock(4, 0.8)]
	items = []
	var stones := []
	for i in 9000:
		if items.size() >= 260 and stones.size() >= 140: break
		var x := rng.randf_range(-58, 58); var z := rng.randf_range(-58, 58)
		var dw: float = T.wdist(x, z)
		if dw < -0.5 or dw > 1.4 or blocked(Vector2(x, z), -1.0): continue
		var bp: Vector2 = T.bridge
		if Vector2(x, z).distance_to(bp) < 2.4: continue
		if dw < 0.9 and items.size() < 260 and rng.randf() < 0.65:
			var s := rng.randf_range(0.7, 1.2)
			items.append([rng.randi() % 2, _xf(x, z, Vector3(s, s * rng.randf_range(0.8, 1.2), s), 0.2, 0.1), _tint(0.08)])
		elif stones.size() < 140:
			var s := rng.randf_range(0.14, 0.38)
			stones.append([rng.randi() % rocks.size(), _xf(x, z, Vector3(s, s * 0.8, s), 0.5, s * 0.2), _tint(0.06)])
	emit(reeds, items, mat("reed", 0.12, 1.5, 0.3, 0.1), false, "Reeds", 24.0, 60.0)
	# boulders in the woods
	for i in 600:
		if stones.size() >= 200: break
		var x := rng.randf_range(-55, 55); var z := rng.randf_range(-55, 55)
		var f: float = T.forest(x, z)
		if f < 0.25 or T.tdist(x, z) < 2.0 or T.wdist(x, z) < 1.5 or blocked(Vector2(x, z), 1.0): continue
		var s := rng.randf_range(0.5, 1.6)
		stones.append([rng.randi() % rocks.size(), _xf(x, z, Vector3(s, s * rng.randf_range(0.7, 1.1), s), 0.5, s * 0.25), _tint(0.06)])
	emit(rocks, stones, mat("static", 0.0, 1.0, 0.05, 0.0), true, "Rocks", 30.0, 80.0)
	# logs + mushrooms
	var logs := [Flora.log_mesh(1), Flora.log_mesh(2)]
	var mush := [Flora.mushrooms(0), Flora.mushrooms(1), Flora.mushrooms(2)]
	items = []
	var mitems := []
	for i in 800:
		if items.size() >= 12: break
		var x := rng.randf_range(-42, 42); var z := rng.randf_range(-42, 42)
		if T.forest(x, z) < 0.45 or T.tdist(x, z) < 2.5 or T.wdist(x, z) < 2.0 or blocked(Vector2(x, z), 2.0): continue
		var xf := _xf(x, z, Vector3.ONE * rng.randf_range(0.85, 1.15), 0.8, 0.12)
		items.append([rng.randi() % 2, xf, _tint(0.06)])
		for m in 2:
			var o := xf.basis.x.normalized() * rng.randf_range(-1.2, 1.2) + xf.basis.z.normalized() * 0.45 * (1 if m == 0 else -1)
			mitems.append([rng.randi() % 3, _xf(x + o.x, z + o.z, Vector3.ONE * rng.randf_range(0.9, 1.5), 0.5, 0.0), _tint(0.05)])
	for i in 2000:
		if mitems.size() >= 50: break
		var x := rng.randf_range(-45, 45); var z := rng.randf_range(-45, 45)
		if T.forest(x, z) < 0.5 or T.tdist(x, z) < 1.2 or blocked(Vector2(x, z)): continue
		mitems.append([rng.randi() % 3, _xf(x, z, Vector3.ONE * rng.randf_range(0.8, 1.6), 0.5, 0.0), _tint(0.05)])
	emit(logs, items, mat("static", 0.0, 1.0), true, "Logs")
	emit(mush, mitems, mat("static", 0.0, 1.0), false, "Mushrooms", 24.0, 40.0)
