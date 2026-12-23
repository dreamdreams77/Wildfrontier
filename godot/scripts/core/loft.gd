class_name Loft
# Lofted organic meshes: stations along a path with elliptical cross-sections, smooth normals, vertex colours.
# Station: {p: Vector3, rx: float, ry: float, c: Color (optional)}. `up` orients the ellipse's ry axis.
static func build(stations: Array, radial: int = 14, up: Vector3 = Vector3.UP, cap_start: bool = true, cap_end: bool = true, wobble: float = 0.0, seed_val: int = 1) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for i in stations.size():
		var s: Dictionary = stations[i]
		var p: Vector3 = s.p
		var a: Vector3 = stations[min(i + 1, stations.size() - 1)].p - stations[max(i - 1, 0)].p
		if a.length() < 0.0001:
			a = Vector3.FORWARD
		a = a.normalized()
		var side: Vector3 = a.cross(up)
		if side.length() < 0.001:
			side = a.cross(Vector3.RIGHT)
		side = side.normalized()
		var vert: Vector3 = side.cross(a).normalized()
		var ring: Array = []
		for j in radial:
			var t: float = TAU * float(j) / radial
			var w: float = 1.0 + (rng.randf() - 0.5) * wobble
			var pos: Vector3 = p + side * cos(t) * float(s.rx) * w + vert * sin(t) * float(s.ry) * w
			ring.append({"pos": pos, "col": s.get("c", Color.WHITE), "uv": Vector2(float(j) / radial, float(i) / max(1, stations.size() - 1))})
		rings.append(ring)
	for i in range(rings.size() - 1):
		for j in radial:
			var j2 := (j + 1) % radial
			var q := [rings[i][j], rings[i + 1][j], rings[i + 1][j2], rings[i][j2]]
			for idx in [0, 2, 1, 0, 3, 2]:
				_v(st, q[idx])
	if cap_start:
		_cap(st, rings[0], stations[0].p, false)
	if cap_end:
		_cap(st, rings[rings.size() - 1], stations[stations.size() - 1].p, true)
	st.generate_normals()
	return st.commit()

static func _v(st: SurfaceTool, v: Dictionary) -> void:
	st.set_color(v.col)
	st.set_uv(v.uv)
	st.add_vertex(v.pos)

static func _cap(st: SurfaceTool, ring: Array, center: Vector3, flip: bool) -> void:
	var c := {"pos": center, "col": ring[0].col, "uv": Vector2(0.5, 0.5)}
	for j in ring.size():
		var j2 := (j + 1) % ring.size()
		if flip:
			_v(st, c); _v(st, ring[j]); _v(st, ring[j2])
		else:
			_v(st, c); _v(st, ring[j2]); _v(st, ring[j])

# A lumpy blob (displaced icosphere-ish via lat/long) for rocks, canopies, haunches, heads.
static func blob(rx: float, ry: float, rz: float, col_low: Color, col_high: Color, lumps: float = 0.12, seed_val: int = 1, seg: int = 16) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.frequency = 1.4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := seg
	var cols := seg * 2
	var grid: Array = []
	for i in range(rows + 1):
		var v := PI * float(i) / rows
		var row: Array = []
		for j in range(cols):
			var u := TAU * float(j) / cols
			var d := Vector3(sin(v) * cos(u), cos(v), sin(v) * sin(u))
			var k := 1.0 + noise.get_noise_3dv(d * 2.0) * lumps * 2.0
			var h := d.y * 0.5 + 0.5
			row.append({"pos": Vector3(d.x * rx, d.y * ry, d.z * rz) * k, "col": col_low.lerp(col_high, h), "uv": Vector2(float(j) / cols, float(i) / rows)})
		grid.append(row)
	for i in rows:
		for j in cols:
			var j2 := (j + 1) % cols
			var q := [grid[i][j], grid[i + 1][j], grid[i + 1][j2], grid[i][j2]]
			for idx in [0, 1, 2, 0, 2, 3]:
				_v(st, q[idx])
	st.generate_normals()
	return st.commit()
