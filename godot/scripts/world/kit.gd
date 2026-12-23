extends RefCounted
# Mesh merge kit: accumulate lofts/blobs/boxes (vertex colour, normal, uv) into one surface -> one draw call.

var st := SurfaceTool.new()
var rng := RandomNumberGenerator.new()
var count := 0

func _init(seed_val: int = 1) -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = seed_val

func add(m: Mesh, xf: Transform3D = Transform3D.IDENTITY) -> void:
	st.append_from(m, 0, xf)
	count += 1

func _quad(p: Array, n: Vector3, c: Color, uvs: Array) -> void:
	# p: 4 corners counter-clockwise seen from the front (normal side)
	for k in [0, 2, 1, 0, 3, 2]:
		st.set_color(c); st.set_normal(n); st.set_uv(uvs[k]); st.add_vertex(p[k])

# Box centred at xf.origin, axes from xf.basis, size in local units. `wob` jitters corners (hand-made look).
func box(xf: Transform3D, size: Vector3, col: Color, wob: float = 0.0, shade: bool = true) -> void:
	var hs := size * 0.5
	var corners := []
	for i in 8:
		var c := Vector3(hs.x * (1 if i & 1 else -1), hs.y * (1 if i & 2 else -1), hs.z * (1 if i & 4 else -1))
		if wob > 0.0:
			c += Vector3(rng.randf_range(-wob, wob), rng.randf_range(-wob, wob), rng.randf_range(-wob, wob))
		corners.append(xf * c)
	var faces := [
		[[1, 3, 7, 5], Vector3.RIGHT], [[4, 6, 2, 0], Vector3.LEFT],
		[[2, 6, 7, 3], Vector3.UP], [[0, 1, 5, 4], Vector3.DOWN],
		[[5, 7, 6, 4], Vector3.BACK], [[0, 2, 3, 1], Vector3.FORWARD]]
	for f in faces:
		var ids: Array = f[0]
		var p := [corners[ids[0]], corners[ids[1]], corners[ids[2]], corners[ids[3]]]
		var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
		var lc := col
		if shade:
			if f[1] == Vector3.DOWN: lc = col.darkened(0.25)
			elif f[1] == Vector3.UP: lc = col.lightened(0.05)
		var sx := maxf(size.x, size.z); var sy := size.y
		_quad(p, n, lc, [Vector2(0, 0), Vector2(sx, 0), Vector2(sx, sy), Vector2(0, sy)])
	count += 1

# Cylinder/rod between two points as a loft (radial segments small), optional sag.
func rod(a: Vector3, b: Vector3, r: float, col: Color, sag: float = 0.0, radial: int = 6, wob: float = 0.12) -> void:
	var sts := []
	var n := 4 if sag != 0.0 else 2
	for i in n:
		var t := float(i) / (n - 1)
		var p := a.lerp(b, t) + Vector3.DOWN * sag * sin(t * PI)
		sts.append({"p": p, "rx": r * (1.0 + rng.randf_range(-0.1, 0.1)), "ry": r, "c": col.lightened(rng.randf_range(-0.05, 0.08))})
	var up := Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT
	add(Loft.build(sts, radial, up, true, true, wob, rng.randi()))

func commit() -> ArrayMesh:
	return st.commit()

# Rewrite vertex colours of a single-surface mesh: f.call(pos: Vector3, nrm: Vector3, col: Color) -> Color
static func recolor(m: ArrayMesh, f: Callable) -> ArrayMesh:
	var arr := m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	for i in v.size():
		c[i] = f.call(v[i], nr[i], c[i])
	arr[Mesh.ARRAY_COLOR] = c
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out
