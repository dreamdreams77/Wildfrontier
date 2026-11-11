class_name WildKit
# Anatomy builders shared by the species sculpts: articulated legs with knees/hocks and hooves/paws,
# cupped ears, brows, tails and coat painting. Everything is lofted (WildSculpt.tube / Loft.blob).
const S = preload("res://scripts/wildlife/wild_sculpt.gd")

# Ring angle of a point around a body axis running along Z (0 = top of back, PI = belly).
static func ring_angle(p: Vector3, yc: float = 0.0) -> float:
	return abs(atan2(p.x, p.y - yc))

# Back / flank / belly three-tone blend by ring angle.
static func coat(p: Vector3, back: Color, flank: Color, belly: Color, yc: float = 0.0, split: float = 2.05, soft: float = 0.18, back_w: float = 0.55) -> Color:
	var ang := ring_angle(p, yc)
	var c := back.lerp(flank, smoothstep(back_w * 0.5, back_w + 0.35, ang))
	return c.lerp(belly, smoothstep(split - soft, split + soft, ang))

# Articulated leg. at: hip in body space. d keys:
#  up_len, lo_len, foot_h, r_top: Vector2, r_mid, r_knee, r_low, r_fet, hock_back (hind), knee_fwd (front)
#  c_top, c_low, c_sock (optional), c_foot, foot ("hoof"|"paw"), paw_len
static func leg(a: Animal, at: Vector3, front: bool, side: float, d: Dictionary) -> Dictionary:
	var hip := S.pivot(a.body, at, ("F" if front else "H") + ("L" if side > 0 else "R"))
	var L1: float = d.up_len
	var L2: float = d.lo_len
	var ct: Color = d.c_top
	var cl: Color = d.c_low
	var cs: Color = d.get("c_sock", cl)
	var rt: Vector2 = d.r_top
	var rm: float = d.r_mid
	var rk: float = d.r_knee
	var knee_pos: Vector3
	var up_pts: Array
	var up_r: Array
	if front:
		var kf: float = d.get("knee_fwd", 0.0)
		knee_pos = Vector3(0, -L1, kf)
		up_pts = [Vector3(0, 0.05, -0.005), Vector3(0, -L1 * 0.3, 0.006), Vector3(0, -L1 * 0.7, kf * 0.5), knee_pos]
		up_r = [rt, Vector2(rt.x * 0.85, rt.y * 0.8), Vector2(rm, rm * 1.1), Vector2(rk * 1.05, rk * 1.15)]
	else:
		var hb: float = d.get("hock_back", 0.05)
		knee_pos = Vector3(0, -L1, -hb)
		up_pts = [Vector3(0, 0.06, 0.01), Vector3(0, -L1 * 0.28, 0.035), Vector3(0, -L1 * 0.62, -hb * 0.35), knee_pos]
		up_r = [rt, Vector2(rt.x * 0.82, rt.y * 0.85), Vector2(rm, rm * 1.25), Vector2(rk * 0.95, rk * 1.35)]
	var upm := S.tube(up_pts, up_r, [ct, ct, ct.lerp(cl, 0.5), cl], 8, Vector3.FORWARD, 1.0, 0.6, 2)
	S.mi(S.merge([upm]), S.coat_mat(), hip)
	var knee := S.pivot(hip, knee_pos, "knee")
	var rl: float = d.r_low
	var rf: float = d.r_fet
	var lo_pts := [Vector3(0, 0.005, 0), Vector3(0, -L2 * 0.18, 0.002), Vector3(0, -L2 * 0.62, 0.0), Vector3(0, -L2 * 0.9, 0.004), Vector3(0, -L2, 0.006)]
	var lo_r := [Vector2(rk, rk * 1.05), Vector2(rl * 1.05, rl * 1.15), Vector2(rl * 0.92, rl), Vector2(rf, rf * 1.1), Vector2(rf * 0.95, rf)]
	var lo_c := [cl, cl, cl.lerp(cs, 0.6), cs, cs]
	var lom := S.tube(lo_pts, lo_r, lo_c, 7, Vector3.FORWARD, 0.6, 0.5, 2)
	S.mi(S.merge([lom]), S.coat_mat(), knee)
	var foot := S.pivot(knee, Vector3(0, -L2, 0.004), "foot")
	var fh: float = d.foot_h
	var cf: Color = d.c_foot
	if d.get("foot", "hoof") == "hoof":
		# split cloven hoof: two toes, glossy dark
		var parts: Array = []
		for sx in [-1.0, 1.0]:
			var toe := S.tube([Vector3(sx * rf * 0.42, 0.0, 0.0), Vector3(sx * rf * 0.5, -fh * 0.6, rf * 0.2), Vector3(sx * rf * 0.52, -fh, rf * 0.45)],
				[Vector2(rf * 0.55, rf * 0.75), Vector2(rf * 0.6, rf * 0.9), Vector2(rf * 0.55, rf * 0.95)], cf, 7, Vector3.FORWARD, 0.5, 0.15, 1)
			parts.append(toe)
		S.mi(S.merge(parts), S.gloss_mat(), foot)
	else:
		var pl: float = d.get("paw_len", fh * 2.0)
		var paw := S.tube([Vector3(0, -fh * 0.15, -pl * 0.15), Vector3(0, -fh * 0.55, pl * 0.3), Vector3(0, -fh * 0.7, pl * 0.75)],
			[Vector2(rf * 1.05, rf * 0.9), Vector2(rf * 1.2, fh * 0.48), Vector2(rf * 1.05, fh * 0.32)], cf, 8, Vector3.UP, 0.7, 0.9, 2)
		# toe creases
		paw = S.paint(paw, func(p, n, c):
			if p.z > pl * 0.45 and n.y > -0.2 and abs(sin(p.x / max(rf, 0.001) * 3.2)) < 0.2:
				return c.darkened(0.25)
			return c)
		S.mi(S.merge([paw]), S.coat_mat(), foot)
	return {"hip": hip, "knee": knee, "foot": foot, "front": front, "side": side}

# Cupped leaf ear. Tip points along local +Y, inner face is +Z.
static func ear(parent: Node3D, pos: Vector3, rest: Vector3, length: float, width: float, thick: float, c_out: Color, c_in: Color, cup: float = 0.35, c_tip = null, c_rim = null, shape: Array = [0.45, 0.95, 0.82, 0.15]) -> Node3D:
	var p := S.pivot(parent, pos, "ear")
	var pts: Array = []
	var rr: Array = []
	var ku := [0.0, 0.28, 0.62, 1.0]
	for i in 8:
		var u := float(i) / 7.0
		var seg := 0
		while seg < 2 and u > ku[seg + 1]:
			seg += 1
		var f: float = (u - ku[seg]) / (ku[seg + 1] - ku[seg])
		f = f * f * (3.0 - 2.0 * f)
		var wv: float = lerp(float(shape[seg]), float(shape[seg + 1]), f)
		pts.append(Vector3(0, -0.01 + u * (length + 0.01), -length * 0.03 * sin(u * PI)))
		rr.append(Vector2(width * wv, thick * lerp(1.6, 0.7, u)))
	var m := S.tube(pts, rr, c_out, 10, Vector3.FORWARD, 0.5, 0.8, 2)
	m = S.deform(m, func(q):
		var u: float = clamp(q.y / length, 0.0, 1.0)
		var w: float = clamp(q.x / max(width, 0.0001), -1.0, 1.0)
		return q + Vector3(0, 0, -cup * width * (1.0 - w * w) * sin(PI * min(1.0, u * 1.15))))
	m = S.paint(m, func(q, n, c):
		var u: float = q.y / length
		var w: float = abs(q.x) / max(width, 0.0001)
		var col: Color = c
		if c_rim != null and w > 0.62 and u < 0.95:
			col = c_rim
		if n.z > 0.2 and w < 0.68 - 0.3 * u and u > 0.05:
			col = c_in
		if c_tip != null and u > 0.8:
			col = c_tip
		return col)
	S.mi(S.merge([m]), S.coat_mat(), p)
	p.rotation = rest
	return p

# Small brow tuft over an eye (arc along X), for expression.
static func brow(parent: Node3D, pos: Vector3, rot_deg: Vector3, w: float, r: float, col: Color) -> Node3D:
	var n := S.pivot(parent, pos, "brow")
	var m := S.tube([Vector3(-w * 0.5, -r * 0.6, 0), Vector3(-w * 0.15, r * 0.4, 0.0), Vector3(w * 0.2, r * 0.5, 0), Vector3(w * 0.5, -r * 0.3, 0)],
		[r * 0.6, r, r * 0.9, r * 0.45], col, 7, Vector3.UP, 0.8, 0.8, 2)
	S.mi(S.merge([m]), S.coat_mat(), n)
	n.rotation_degrees = rot_deg
	return n

static func add_ear(a: Animal, node: Node3D, side: float) -> void:
	a.ears.append({"node": node, "rest": node.rotation, "side": side})

static func add_brow(a: Animal, node: Node3D, side: float) -> void:
	a.brows.append({"node": node, "rest": node.rotation, "pos": node.position, "side": side})

static func add_eye(a: Animal, e: Node3D, side: float) -> void:
	e.set_meta("side", side)
	a.eyes.append(e)

static func tail_chain(a: Animal, parent: Node3D, pos: Vector3, rests: Array, offsets: Array) -> Array:
	var nodes: Array = []
	var par := parent
	for i in rests.size():
		var n := S.pivot(par, pos if i == 0 else offsets[i - 1], "tail%d" % i)
		n.rotation = rests[i]
		n.set_meta("rest", rests[i])
		nodes.append(n)
		par = n
	a.tail = nodes
	return nodes
