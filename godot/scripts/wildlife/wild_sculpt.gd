class_name WildSculpt
# Sculpting helpers for wildlife and characters, built on the shared Loft/Clay helpers:
# domed tubes (no flat caps), vertex painting (two-tone coats, spots), merging pieces per pivot,
# eye lids, glossy eyes and triangle counting. All meshes carry tangents for the Clay bump map.

static var _mats := {}

static func coat_mat() -> StandardMaterial3D:
	if not _mats.has("coat"):
		_mats["coat"] = Clay.mat(Color.WHITE, 0.9, 0.35, 3.0)
	return _mats["coat"]

static func fluff_mat() -> StandardMaterial3D:
	if not _mats.has("fluff"):
		var m := Clay.mat(Color.WHITE, 0.97, 0.7, 6.0)
		m.rim = 0.55
		_mats["fluff"] = m
	return _mats["fluff"]

static func cloth_mat() -> StandardMaterial3D:
	if not _mats.has("cloth"):
		_mats["cloth"] = Clay.mat(Color.WHITE, 0.95, 0.6, 5.0)
	return _mats["cloth"]

static func gloss_mat() -> StandardMaterial3D:
	if not _mats.has("gloss"):
		var m := Clay.mat(Color.WHITE, 0.32, 0.15, 2.0)
		m.metallic_specular = 0.6
		_mats["gloss"] = m
	return _mats["gloss"]

static func two_sided_mat() -> StandardMaterial3D:
	if not _mats.has("two"):
		var m := Clay.mat(Color.WHITE, 0.9, 0.3, 3.0)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["two"] = m
	return _mats["two"]

static func eye_mat() -> StandardMaterial3D:
	if not _mats.has("eye"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.18
		m.metallic_specular = 0.7
		_mats["eye"] = m
	return _mats["eye"]

static func glint_mat() -> StandardMaterial3D:
	if not _mats.has("glint"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1, 1, 0.96)
		_mats["glint"] = m
	return _mats["glint"]

# ---------------------------------------------------------------- mesh building
# Tube through points with per-point radii (float or Vector2(rx, ry)) and colours; domed ends instead of flat caps.
static func tube(pts: Array, radii: Array, cols, radial: int = 12, up: Vector3 = Vector3.UP, dome_a: float = 1.0, dome_b: float = 1.0, dome_steps: int = 3) -> ArrayMesh:
	var st: Array = []
	var n := pts.size()
	for i in n:
		var c: Color = cols[i] if cols is Array else cols
		var r: Vector2 = radii[i] if radii[i] is Vector2 else Vector2(radii[i], radii[i])
		st.append({"p": pts[i], "rx": r.x, "ry": r.y, "c": c})
	if dome_a > 0.0:
		var d0: Vector3 = (pts[0] - pts[1]).normalized()
		var s0: Dictionary = st[0]
		var pre: Array = []
		for k in range(dome_steps, 0, -1):
			var th: float = float(k) / float(dome_steps) * PI * 0.5 * 0.94
			pre.append({"p": s0.p + d0 * sin(th) * min(s0.rx, s0.ry) * dome_a, "rx": s0.rx * cos(th), "ry": s0.ry * cos(th), "c": s0.c})
		st = pre + st
	if dome_b > 0.0:
		var d1: Vector3 = (pts[n - 1] - pts[n - 2]).normalized()
		var s1: Dictionary = st[st.size() - 1]
		for k in range(1, dome_steps + 1):
			var th2: float = float(k) / float(dome_steps) * PI * 0.5 * 0.94
			st.append({"p": s1.p + d1 * sin(th2) * min(s1.rx, s1.ry) * dome_b, "rx": s1.rx * cos(th2), "ry": s1.ry * cos(th2), "c": s1.c})
	return Loft.build(st, radial, up, true, true)

static func blob(r: Vector3, col: Color, lumps: float = 0.0, seg: int = 10, seed_val: int = 1, col_hi = null) -> ArrayMesh:
	var hi: Color = col if col_hi == null else col_hi
	return Loft.blob(r.x, r.y, r.z, col, hi, lumps, seed_val, seg)

# Upper half-shell (y >= 0) used as an eyelid; rotate about X to open/close.
static func shell(r: float, col: Color, seg: int = 8) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = seg / 2
	var cols: int = seg * 2
	var grid: Array = []
	for i in range(rows + 1):
		var v := PI * 0.5 * float(i) / rows
		var row: Array = []
		for j in range(cols + 1):
			var u := TAU * float(j) / cols
			row.append(Vector3(sin(v) * cos(u), cos(v), sin(v) * sin(u)) * r)
		grid.append(row)
	for i in rows:
		for j in cols:
			var q := [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_color(col)
				st.set_uv(Vector2(float(j) / cols, float(i) / rows))
				st.add_vertex(q[idx])
	st.generate_normals()
	st.generate_tangents()
	return st.commit()

# ---------------------------------------------------------------- vertex ops
static func _order(a: Array) -> Array:
	var idx = a[Mesh.ARRAY_INDEX]
	if idx == null or (idx as PackedInt32Array).is_empty():
		return range((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	return Array(idx)

# f(pos: Vector3, nrm: Vector3, col: Color) -> Color
static func paint(m: ArrayMesh, f: Callable) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	for i in v.size():
		c[i] = f.call(v[i], nr[i], c[i])
	a[Mesh.ARRAY_COLOR] = c
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out

# f(pos: Vector3) -> Vector3 ; normals are regenerated afterwards (smooth by position).
static func deform(m: ArrayMesh, f: Callable) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cache := {}
	for i in _order(a):
		st.set_color(c[i])
		st.set_uv(uv[i])
		var p: Vector3 = v[i]
		if not cache.has(p):
			cache[p] = f.call(p)
		st.add_vertex(cache[p])
	st.generate_normals()
	return st.commit()

# parts: Array of meshes or [mesh, Transform3D]. Returns one tangent-space mesh.
static func merge(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in parts:
		var m: ArrayMesh
		var t := Transform3D.IDENTITY
		if p is Array:
			m = p[0]
			t = p[1]
		else:
			m = p
		var a := m.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var nb := t.basis.inverse().transposed()
		var flip := t.basis.determinant() < 0.0
		var order := _order(a)
		for k in order.size():
			var i: int = order[k]
			if flip:
				# mirrored parts: swap winding within each triangle
				var base := k - (k % 3)
				var w := k % 3
				i = order[base + (2 - w)] if w != 1 else order[k]
			st.set_color(c[i])
			st.set_uv(uv[i])
			st.set_normal((nb * nr[i]).normalized())
			st.add_vertex(t * v[i])
	st.generate_tangents()
	return st.commit()

static func T(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Transform3D:
	var b := Basis.from_euler(rot_deg * (PI / 180.0)).scaled(scl)
	return Transform3D(b, pos)

static func mi(mesh: Mesh, mat: Material, parent: Node, pos: Vector3 = Vector3.ZERO, cast_shadow: bool = true) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	if not cast_shadow:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

static func pivot(parent: Node, pos: Vector3, name_s: String = "") -> Node3D:
	var n := Node3D.new()
	n.position = pos
	if name_s != "":
		n.name = name_s
	parent.add_child(n)
	return n

# ---------------------------------------------------------------- eye rig
# Glossy dark eye with soft iris, two glints and an upper lid. Returns the eye pivot (its +Z looks outward).
# Lid rotation.x: about -1.1 wide open, 0 half closed, +1.5 closed.
static func eye(parent: Node, pos: Vector3, yaw_deg: float, r: float, lid_col: Color, iris: Color = Color("3A2416"), pitch_deg: float = 0.0, rim_col: Color = Color("1A110D")) -> Node3D:
	var e := Node3D.new()
	e.position = pos
	e.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0)
	parent.add_child(e)
	var ball := Node3D.new()
	ball.name = "ball"
	e.add_child(ball)
	mi(blob(Vector3(r * 1.14, r * 1.14, r * 0.75), rim_col, 0.0, 6), coat_mat(), e, Vector3(0, 0, -r * 0.3))
	var ballm := blob(Vector3(r, r, r * 0.95), iris, 0.0, 7)
	ballm = paint(ballm, func(p, _n, _c):
		var d := Vector2(p.x, p.y).length() / r
		if p.z > 0.0 and d < 0.5:
			return Color("0A0605")
		return iris.lerp(Color("0A0605"), clamp(1.0 - d, 0.0, 1.0) * 0.5))
	mi(ballm, eye_mat(), ball)
	mi(blob(Vector3(r * 0.26, r * 0.26, r * 0.12), Color.WHITE, 0.0, 4), glint_mat(), ball, Vector3(r * 0.34, r * 0.38, r * 0.86), false)
	mi(blob(Vector3(r * 0.12, r * 0.12, r * 0.06), Color.WHITE, 0.0, 3), glint_mat(), ball, Vector3(-r * 0.3, -r * 0.36, r * 0.88), false)
	var lid := Node3D.new()
	lid.name = "lid"
	e.add_child(lid)
	mi(shell(r * 1.1, lid_col, 8), two_sided_mat(), lid)
	lid.rotation.x = -1.1
	e.set_meta("lid", lid)
	e.set_meta("ball", ball)
	return e

# ---------------------------------------------------------------- stats
static func count_tris(n: Node) -> int:
	var t := 0
	if n is MeshInstance3D and n.mesh != null:
		for s in n.mesh.get_surface_count():
			var a: Array = n.mesh.surface_get_arrays(s)
			var idx = a[Mesh.ARRAY_INDEX]
			if idx != null and (idx as PackedInt32Array).size() > 0:
				t += (idx as PackedInt32Array).size() / 3
			else:
				t += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	for c in n.get_children():
		t += count_tris(c)
	return t
