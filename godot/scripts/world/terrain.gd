extends RefCounted
# Reserve layout + noise heightfield. Everything deterministic from the seed.
# The height grid is the single source of truth: height_at() interpolates the same triangles the mesh draws.

const SIZE := 120.0          # terrain extent (centered on origin)
const RES := 140             # quads per side
const WATER_Y := 0.0
const CELL := SIZE / RES

var hut := Vector2(-18, 14)
var hut_face := Vector2(1, -0.35)     # direction the hut door faces (towards the trail)
var pen := Vector2(-24, 2)
var clearing := Vector2(16, -18)
var pond := Vector2(22, 16)
var pond_r := 7.0
var creek_w := 1.55                   # half width
var creek: PackedVector2Array
var trail: PackedVector2Array
var pen_path: PackedVector2Array
var porch := Vector2.ZERO
var bridge := Vector2.ZERO
var bridge_dir := Vector2.RIGHT

var h: PackedFloat32Array             # (RES+1)^2 heights
var dwater: PackedFloat32Array        # signed distance to water edge (neg = in water)
var dtrail: PackedFloat32Array
var zone_h := {}
var n_hill := FastNoiseLite.new()
var n_det := FastNoiseLite.new()
var n_col := FastNoiseLite.new()
var n_forest := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()

func _init(seed_val: int) -> void:
	rng.seed = seed_val
	n_hill.seed = seed_val; n_det.seed = seed_val + 101; n_col.seed = seed_val + 202; n_forest.seed = seed_val + 303
	n_hill.frequency = 0.022; n_hill.fractal_octaves = 3
	n_det.frequency = 0.09; n_det.fractal_octaves = 2
	n_col.frequency = 0.06; n_col.fractal_octaves = 3
	n_forest.frequency = 0.035; n_forest.fractal_octaves = 2
	hut = _j(hut, 1.0); pen = _j(pen, 1.0); clearing = _j(clearing, 1.5); pond = _j(pond, 1.5)
	var cp := [Vector2(8, -66), Vector2(6, -46), _j(Vector2(3, -34), 1.2), _j(Vector2(-4, -22), 1.2), _j(Vector2(-6, -10), 1.2), _j(Vector2(-2, 0), 0.8),
		_j(Vector2(6, 6), 0.8), _j(Vector2(14, 10), 0.8), pond, pond + Vector2(6, 9), Vector2(30, 34), Vector2(34, 50), Vector2(38, 70)]
	creek = _spline(cp, 2.0)
	porch = hut + hut_face.normalized() * 4.6
	var tp := [porch, porch + Vector2(4, -2), Vector2(-6, 7), Vector2(0, 2), Vector2(4, -4), Vector2(9, -11), clearing + Vector2(-3, 2.5), clearing]
	trail = _spline(tp, 1.5)
	pen_path = _spline([porch + Vector2(-1, -1.5), (porch + pen) * 0.5 + Vector2(1, -1), pen + Vector2(3.5, 0.5)], 1.5)
	var best := 1e9
	var bi := 0
	for i in trail.size():
		var d := _pdist(trail[i], creek).x
		if d < best:
			best = d; bi = i
	bridge = trail[bi]
	bridge_dir = (trail[min(bi + 2, trail.size() - 1)] - trail[max(bi - 2, 0)]).normalized()
	zone_h["yard"] = maxf(1.0, _hill(hut.x, hut.y) + 0.2)
	zone_h["pen"] = maxf(0.9, _hill(pen.x, pen.y))
	zone_h["clearing"] = maxf(1.0, _hill(clearing.x, clearing.y))
	_build_grid()

func _j(v: Vector2, a: float) -> Vector2:
	return v + Vector2(rng.randf_range(-a, a), rng.randf_range(-a, a))

static func _spline(pts: Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(pts.size() - 1):
		var p0: Vector2 = pts[max(i - 1, 0)]; var p1: Vector2 = pts[i]; var p2: Vector2 = pts[i + 1]; var p3: Vector2 = pts[min(i + 2, pts.size() - 1)]
		var n := maxi(2, int(p1.distance_to(p2) / step))
		for k in n:
			var t := float(k) / n
			var t2 := t * t; var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(pts[pts.size() - 1])
	return out

# x = distance, y = param along polyline (0..1)
static func _pdist(p: Vector2, line: PackedVector2Array) -> Vector2:
	var best := 1e9; var bt := 0.0
	for i in range(line.size() - 1):
		var c := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		var d := p.distance_squared_to(c)
		if d < best:
			best = d; bt = float(i) / (line.size() - 1)
	return Vector2(sqrt(best), bt)

func _hill(x: float, z: float) -> float:
	var v := 1.3 + n_hill.get_noise_2d(x, z) * 3.4 + n_det.get_noise_2d(x, z) * 0.45
	var r := Vector2(x, z).length() * 0.55 + maxf(absf(x), absf(z)) * 0.45
	var e := smoothstep(32.0, 60.0, r)
	if v < 0.8: v = 0.8 - (0.8 - v) * 0.12
	return v + e * e * 11.0

func water_dist(x: float, z: float) -> float:
	var c := _pdist(Vector2(x, z), creek)
	var w := creek_w * (0.85 + 0.3 * sin(c.y * 40.0))
	var a := atan2(z - pond.y, x - pond.x)
	return minf(c.x - w, Vector2(x, z).distance_to(pond) - pond_r * (1.0 + 0.08 * sin(a * 3.0) + 0.05 * sin(a * 5.0 + 1.0)))

func _raw(x: float, z: float, dw: float, dt: float) -> float:
	var v := _hill(x, z)
	v = lerpf(0.45, v, smoothstep(0.0, 13.0, dw))
	var p := Vector2(x, z)
	for zn in [["yard", hut, 7.5, 13.0], ["pen", pen, 5.5, 10.0], ["clearing", clearing, 6.5, 12.0]]:
		var k := 1.0 - smoothstep(zn[2], zn[3], p.distance_to(zn[1]))
		v = lerpf(v, zone_h[zn[0]], k)
	var kt := 1.0 - smoothstep(1.0, 4.0, dt)
	v -= kt * 0.06
	if dw < 1.6:
		v = lerpf(0.07, v, smoothstep(0.0, 1.6, dw))
	if dw < 0.0:
		var in_pond := p.distance_to(pond) < pond_r + 1.0
		var depth := 1.3 if in_pond else 0.55
		v = 0.07 - (depth + 0.07) * smoothstep(0.0, 4.0 if in_pond else 1.3, -dw)
	return v

func _build_grid() -> void:
	var n := RES + 1
	h.resize(n * n); dwater.resize(n * n); dtrail.resize(n * n)
	for iz in n:
		for ix in n:
			var x := -SIZE * 0.5 + ix * CELL
			var z := -SIZE * 0.5 + iz * CELL
			var dw := water_dist(x, z)
			var dt := 99.0
			if absf(x) < 45.0 and absf(z) < 45.0:
				dt = minf(_pdist(Vector2(x, z), trail).x, _pdist(Vector2(x, z), pen_path).x + 0.4)
			var i := iz * n + ix
			dwater[i] = dw; dtrail[i] = dt
			h[i] = _raw(x, z, dw, dt)

func _gi(x: float, z: float) -> Vector2:
	return Vector2((x + SIZE * 0.5) / CELL, (z + SIZE * 0.5) / CELL)

# exact surface height of the drawn triangles (diagonal from (0,0) to (1,1) of each cell)
func height_at(x: float, z: float) -> float:
	var g := _gi(x, z)
	g.x = clampf(g.x, 0.0, RES - 0.001); g.y = clampf(g.y, 0.0, RES - 0.001)
	var ix := int(g.x); var iz := int(g.y)
	var fx := g.x - ix; var fz := g.y - iz
	var n := RES + 1
	var h00 := h[iz * n + ix]; var h10 := h[iz * n + ix + 1]; var h01 := h[(iz + 1) * n + ix]; var h11 := h[(iz + 1) * n + ix + 1]
	if fx >= fz:
		return h00 + (h10 - h00) * fx + (h11 - h10) * fz
	return h00 + (h11 - h01) * fx + (h01 - h00) * fz

func _sample(arr: PackedFloat32Array, x: float, z: float) -> float:
	var g := _gi(x, z)
	var ix := clampi(int(g.x + 0.5), 0, RES); var iz := clampi(int(g.y + 0.5), 0, RES)
	return arr[iz * (RES + 1) + ix]

func wdist(x: float, z: float) -> float: return _sample(dwater, x, z)
func tdist(x: float, z: float) -> float: return _sample(dtrail, x, z)
func is_water(x: float, z: float) -> bool: return absf(x) < SIZE * 0.5 and absf(z) < SIZE * 0.5 and wdist(x, z) < 0.0

func normal_at(x: float, z: float) -> Vector3:
	var e := CELL
	return Vector3(height_at(x - e, z) - height_at(x + e, z), 2.0 * e, height_at(x, z - e) - height_at(x, z + e)).normalized()

# 0 = open (yard/clearing/trail/water), 1 = deep woods
func forest(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var f := 0.45 + n_forest.get_noise_2d(x, z) * 0.7
	f += smoothstep(26.0, 44.0, p.length()) * 0.8
	f = minf(f, smoothstep(9.0, 17.0, p.distance_to(hut)))
	f = minf(f, smoothstep(7.0, 12.0, p.distance_to(pen)))
	f = minf(f, smoothstep(8.0, 15.0, p.distance_to(clearing)))
	f = minf(f, smoothstep(1.5, 6.0, wdist(x, z)))
	f = minf(f, smoothstep(2.0, 5.0, tdist(x, z)))
	return clampf(f, 0.0, 1.0)

func zone(p: Vector2) -> String:
	if p.distance_to(hut) < 9.0: return "yard"
	if p.distance_to(pen) < 6.5: return "pen"
	if p.distance_to(clearing) < 7.5: return "clearing"
	return ""

func build_mesh(mat: Material) -> MeshInstance3D:
	var n := RES + 1
	var verts := PackedVector3Array(); var cols := PackedColorArray(); var norms := PackedVector3Array(); var uvs := PackedVector2Array(); var uv2 := PackedVector2Array()
	verts.resize(n * n); cols.resize(n * n); norms.resize(n * n); uvs.resize(n * n); uv2.resize(n * n)
	var deep := Pal.MOSS.darkened(0.22).lerp(Pal.TEAL, 0.12)
	var litter := Pal.CLAY.lerp(Pal.BARK, 0.4)
	var soil := Pal.BARK.lightened(0.2)
	var trailc := Pal.CREAM.lerp(Pal.CLAY, 0.38)
	var sand := Pal.CREAM.lerp(Pal.CLAY, 0.3).darkened(0.08)
	var wet := Pal.BARK.lerp(Pal.MOSS, 0.35)
	for iz in n:
		for ix in n:
			var i := iz * n + ix
			var x := -SIZE * 0.5 + ix * CELL; var z := -SIZE * 0.5 + iz * CELL
			var hx := h[iz * n + mini(ix + 1, RES)] - h[iz * n + maxi(ix - 1, 0)]
			var hz := h[mini(iz + 1, RES) * n + ix] - h[maxi(iz - 1, 0) * n + ix]
			var nn := Vector3(-hx, 2.0 * CELL, -hz).normalized()
			verts[i] = Vector3(x, h[i], z); norms[i] = nn; uvs[i] = Vector2(x, z) * 0.25; uv2[i] = Vector2(minf(dtrail[i], 8.0), dwater[i])
			# painted 4-band ramp: deep moss / moss / fern / sunlit fern, soft band edges
			var t := clampf(n_col.get_noise_2d(x, z) * 0.6 + 0.5 + n_det.get_noise_2d(x * 2.0, z * 2.0) * 0.12, 0.0, 0.999)
			var fb := t * 4.0
			var band: float = (floorf(fb) + smoothstep(0.7, 1.0, fb - floor(fb))) / 4.0
			var c: Color
			if band < 0.34: c = deep.lerp(Pal.MOSS, band * 3.0)
			elif band < 0.67: c = Pal.MOSS.lerp(Pal.FERN, (band - 0.34) * 3.0)
			else: c = Pal.FERN.lerp(Pal.FERN.lightened(0.15), (band - 0.67) * 3.0)
			var f := forest(x, z)
			var lit := smoothstep(0.5, 0.85, f) * smoothstep(-0.25, 0.3, n_det.get_noise_2d(x * 0.7 + 50.0, z * 0.7))
			c = c.lerp(litter, lit * 0.7)
			c = c.lerp(deep.darkened(0.1), smoothstep(0.7, 1.0, f) * 0.35)
			var slope := 1.0 - nn.y
			c = c.lerp(soil, smoothstep(0.12, 0.32, slope) * 0.75)
			var p := Vector2(x, z)
			var zn := zone(p)
			if zn == "clearing": c = c.lerp(Pal.FERN.lightened(0.1), 0.5 * (1.0 - smoothstep(3.0, 7.5, p.distance_to(clearing))))
			if zn == "yard" or zn == "pen":
				var d := p.distance_to(hut) if zn == "yard" else p.distance_to(pen)
				c = c.lerp(trailc.lerp(soil, 0.3), 0.5 * (1.0 - smoothstep(2.5, 6.5, d)) * (0.75 + 0.25 * n_det.get_noise_2d(x * 4.0, z * 4.0)))
			c = c.lerp(trailc.lerp(soil, 0.4), (1.0 - smoothstep(0.8, 2.2, dtrail[i])) * 0.3)
			var dw := dwater[i]
			if dw < 1.8: c = c.lerp(wet, (1.0 - smoothstep(0.2, 1.8, dw)) * 0.8)
			if dw < 0.2: c = wet.lerp(sand, smoothstep(0.2, -0.9, dw))
			cols[i] = c
	var idx := PackedInt32Array()
	for iz in RES:
		for ix in RES:
			var a := iz * n + ix; var b := a + 1; var c2 := a + n; var d2 := c2 + 1
			idx.append_array([a, b, d2, a, d2, c2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = norms; arr[Mesh.ARRAY_COLOR] = cols; arr[Mesh.ARRAY_TEX_UV] = uvs; arr[Mesh.ARRAY_TEX_UV2] = uv2; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = m; mi.name = "Terrain"
	return mi

# water surface: grid cells touching water, COLOR.r = depth 0..1, UV2 = flow vector
func build_water_mesh(mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := RES + 1
	var y := WATER_Y
	for iz in RES:
		for ix in RES:
			var ids := [iz * n + ix, iz * n + ix + 1, (iz + 1) * n + ix + 1, (iz + 1) * n + ix]
			var any := false
			for k in ids:
				if h[k] < y + 0.02: any = true
			if not any: continue
			var q := []
			for k in ids:
				var kx: int = int(k) % n; var kz: int = int(k) / n
				var x := -SIZE * 0.5 + kx * CELL; var z := -SIZE * 0.5 + kz * CELL
				var depth := clampf((y - h[k]) / 0.6, 0.0, 1.0)
				var fl := _flow(x, z)
				q.append([Vector3(x, y, z), Color(depth, clampf(-dwater[k] / 3.0, 0.0, 1.0), 0, 1), fl])
			for t in [0, 1, 2, 0, 2, 3]:
				st.set_color(q[t][1]); st.set_uv(Vector2(q[t][0].x, q[t][0].z)); st.set_uv2(q[t][2]); st.set_normal(Vector3.UP)
				st.add_vertex(q[t][0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit(); mi.material_override = mat; mi.name = "Water"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _flow(x: float, z: float) -> Vector2:
	var p := Vector2(x, z)
	if p.distance_to(pond) < pond_r + 1.0:
		return (p - pond).orthogonal().normalized() * 0.05
	var best := 1e9; var bi := 0
	for i in range(creek.size() - 1):
		var d := p.distance_squared_to(creek[i])
		if d < best: best = d; bi = i
	return (creek[bi + 1] - creek[bi]).normalized() * 0.35
