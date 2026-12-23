class_name RangerModel
extends Node3D
# Friendly sculpted wildlife ranger (~1.75 m with hat). Faces local +Z, origin at the feet.
# API: set_speed(v), set_carrying(b), kneel(b), process_anim(delta). Extra: advance(seconds), cycle_time().
const S = preload("res://scripts/wildlife/wild_sculpt.gd")

const SKIN := Color("E5AE8A")
const HAIR := Color("4E3324")
const JACKET := Color("6E8446")
const JACKET_DK := Color("55693A")
const TROUSER := Color("B29468")
const BOOT := Color("5B4030")
const HAT := Color("C49A62")
const SCARF := Color("F29A4A")
const PACK := Color("3F8F8A")
const STRAP := Color("5B4030")

var speed := 0.0
var carrying := false
var kneeling := false
var self_animate := true
var _external := false
var t := 0.0
var phase := 0.0
var _w := {"walk": 0.0, "run": 0.0, "kneel": 0.0, "carry": 0.0}
var _look := 0.0
var _look_target := 0.0
var _look_timer := 1.5
var _blink := 0.0
var _blink_timer := 2.0
var _rng := RandomNumberGenerator.new()

var hips: Node3D
var spine: Node3D
var chest: Node3D
var neck: Node3D
var head: Node3D
var thighs: Array = []
var shins: Array = []
var feet: Array = []
var shoulders: Array = []
var elbows: Array = []
var hands: Array = []
var lids: Array = []
var brows: Array = []

func _init() -> void:
	_rng.seed = 5
	_build()
	_tick(0.0)

func set_speed(v: float) -> void:
	speed = max(0.0, v)

func set_carrying(b: bool) -> void:
	carrying = b

func kneel(b: bool) -> void:
	kneeling = b

func process_anim(delta: float) -> void:
	_external = true
	_tick(delta)

func _process(delta: float) -> void:
	if self_animate and not _external:
		_tick(delta)

func advance(seconds: float, step: float = 1.0 / 30.0) -> void:
	var left := seconds
	while left > 0.0:
		_tick(min(step, left))
		left -= step

func cycle_time() -> float:
	var v: float = max(speed, 0.3)
	return _stride(v) / v

func _stride(v: float) -> float:
	return lerp(1.25, 2.4, clamp((v - 1.6) / 2.5, 0.0, 1.0))

# ---------------------------------------------------------------- build
func _build() -> void:
	hips = S.pivot(self, Vector3(0, 0.95, 0), "hips")
	# pelvis / trousers seat + belt + radio
	var pel := S.tube([Vector3(0, -0.1, 0.0), Vector3(0, 0.0, 0.0), Vector3(0, 0.1, 0.0)], [Vector2(0.17, 0.12), Vector2(0.18, 0.13), Vector2(0.17, 0.12)], TROUSER, 14, Vector3.FORWARD, 0.6, 0.0, 2)
	var belt := S.tube([Vector3(0, 0.05, 0), Vector3(0, 0.1, 0)], [Vector2(0.182, 0.133), Vector2(0.178, 0.13)], Color("4A3326"), 14, Vector3.FORWARD, 0.0, 0.0)
	var pouch := S.tube([Vector3(0, 0.06, 0), Vector3(0, -0.04, 0), Vector3(0, -0.07, 0)], [Vector2(0.035, 0.022), Vector2(0.037, 0.024), Vector2(0.03, 0.02)], Color("3A2E36"), 8, Vector3.FORWARD, 0.4, 0.6, 1)
	var antenna := S.tube([Vector3(0, 0.0, 0), Vector3(0, 0.12, 0)], [0.006, 0.004], Color("2A2228"), 5, Vector3.FORWARD, 0.5, 1.0, 1)
	S.mi(S.merge([pel, belt]), S.cloth_mat(), hips)
	S.mi(S.merge([[pouch, S.T(Vector3(-0.17, 0.02, 0.07), Vector3(0, -30, 0))], [antenna, S.T(Vector3(-0.18, 0.08, 0.07))]]), S.gloss_mat(), hips)
	S.mi(S.merge([S.blob(Vector3(0.028, 0.022, 0.012), Color("D9B45A"), 0.0, 5)]), S.gloss_mat(), hips, Vector3(0, 0.075, 0.13))
	# legs
	for sd in [1.0, -1.0]:
		var th := S.pivot(hips, Vector3(sd * 0.095, -0.04, 0.0), "thigh")
		var tm := S.tube([Vector3(0, 0.06, 0), Vector3(0, -0.15, 0.01), Vector3(0, -0.42, 0.005)], [Vector2(0.085, 0.09), Vector2(0.078, 0.08), Vector2(0.06, 0.064)], TROUSER, 10, Vector3.FORWARD, 0.6, 0.6, 2)
		# cargo pocket
		var pk := S.blob(Vector3(0.012, 0.055, 0.045), TROUSER.darkened(0.12), 0.0, 5)
		S.mi(S.merge([tm, [pk, S.T(Vector3(sd * 0.074, -0.22, 0.0))]]), S.cloth_mat(), th)
		var kn := S.pivot(th, Vector3(0, -0.42, 0.005), "knee")
		var sm := S.tube([Vector3(0, 0.02, 0), Vector3(0, -0.2, -0.008), Vector3(0, -0.36, 0.0)], [Vector2(0.062, 0.066), Vector2(0.06, 0.064), Vector2(0.058, 0.06)], TROUSER, 10, Vector3.FORWARD, 0.5, 0.0, 2)
		S.mi(S.merge([sm]), S.cloth_mat(), kn)
		var ft := S.pivot(kn, Vector3(0, -0.4, 0.0), "ankle")
		var boot := S.tube([Vector3(0, -0.06, -0.06), Vector3(0, -0.05, 0.0), Vector3(0, -0.05, 0.08), Vector3(0, -0.06, 0.15)],
			[Vector2(0.06, 0.05), Vector2(0.064, 0.058), Vector2(0.062, 0.05), Vector2(0.055, 0.038)], BOOT, 10, Vector3.UP, 0.6, 0.9, 2)
		boot = S.paint(boot, func(p, _n, c):
			if p.y < -0.085:
				return Color("2E241E")  # sole
			if abs(p.x) < 0.012 and p.z > 0.0 and p.z < 0.09 and fmod(p.z * 1000.0, 22.0) < 7.0 and p.y > -0.03:
				return Pal.CREAM  # laces
			return c)
		var cuff := S.tube([Vector3(0, 0.05, 0.0), Vector3(0, -0.06, 0.0)], [Vector2(0.066, 0.068), Vector2(0.068, 0.07)], BOOT.lightened(0.06), 10, Vector3.FORWARD, 0.4, 0.0)
		S.mi(S.merge([boot, cuff]), S.coat_mat(), ft)
		thighs.append(th)
		shins.append(kn)
		feet.append(ft)
	# torso
	spine = S.pivot(hips, Vector3(0, 0.1, 0), "spine")
	chest = S.pivot(spine, Vector3(0, 0.12, 0), "chest")
	var jk := S.tube([Vector3(0, -0.27, 0.0), Vector3(0, -0.12, 0.01), Vector3(0, 0.05, 0.015), Vector3(0, 0.22, 0.01), Vector3(0, 0.31, 0.0)],
		[Vector2(0.19, 0.14), Vector2(0.185, 0.135), Vector2(0.2, 0.14), Vector2(0.205, 0.13), Vector2(0.15, 0.1)], JACKET, 16, Vector3.FORWARD, 0.0, 0.6, 2)
	jk = S.paint(jk, func(p, n, c):
		if abs(p.x) < 0.01 and n.z > 0.5:
			return JACKET_DK  # placket
		if p.y < -0.22:
			return JACKET_DK  # hem band
		return c)
	var parts: Array = [jk]
	for sd in [1.0, -1.0]:
		parts.append([S.blob(Vector3(0.05, 0.035, 0.012), JACKET_DK, 0.0, 5), S.T(Vector3(sd * 0.09, 0.12, 0.138), Vector3(-8, 0, 0))])  # pocket flaps
		parts.append([S.blob(Vector3(0.045, 0.06, 0.01), JACKET.lightened(0.05), 0.0, 5), S.T(Vector3(sd * 0.09, 0.07, 0.136))])
	S.mi(S.merge(parts), S.cloth_mat(), chest)
	S.mi(S.merge([S.blob(Vector3(0.02, 0.024, 0.008), Color("E6C25A"), 0.0, 5)]), S.gloss_mat(), chest, Vector3(0.09, 0.17, 0.142))  # badge
	# collar + neckerchief
	var col := S.tube([Vector3(0, 0.27, 0.0), Vector3(0, 0.33, 0.005)], [Vector2(0.1, 0.085), Vector2(0.088, 0.075)], JACKET.lightened(0.08), 12, Vector3.FORWARD, 0.0, 0.0)
	var flaps: Array = [col]
	for sd in [1.0, -1.0]:
		flaps.append([S.blob(Vector3(0.05, 0.012, 0.035), JACKET.lightened(0.08), 0.0, 5), S.T(Vector3(sd * 0.055, 0.27, 0.085), Vector3(30, sd * 30, sd * -25))])
	S.mi(S.merge(flaps), S.two_sided_mat(), chest)
	var sc := S.tube([Vector3(0, 0.31, 0.09), Vector3(0, 0.24, 0.15), Vector3(0, 0.15, 0.162)], [Vector2(0.075, 0.018), Vector2(0.05, 0.014), Vector2(0.008, 0.006)], SCARF, 8, Vector3.FORWARD, 0.4, 0.4, 1)
	var knot := S.blob(Vector3(0.03, 0.025, 0.022), SCARF.darkened(0.05), 0.0, 6)
	var ring := S.tube([Vector3(0, 0.3, 0.0), Vector3(0, 0.305, 0.0)], [Vector2(0.092, 0.08), Vector2(0.092, 0.08)], SCARF, 12, Vector3.FORWARD, 0.0, 0.0)
	S.mi(S.merge([sc, ring, [knot, S.T(Vector3(0, 0.29, 0.11))]]), S.cloth_mat(), chest)
	# backpack with bedroll and straps
	var pk := S.tube([Vector3(0, -0.18, -0.21), Vector3(0, 0.0, -0.225), Vector3(0, 0.17, -0.215)], [Vector2(0.15, 0.07), Vector2(0.16, 0.085), Vector2(0.14, 0.07)], PACK, 12, Vector3.FORWARD, 0.6, 0.7, 2)
	pk = S.paint(pk, func(p, _n, c): return PACK.darkened(0.2) if p.y > 0.12 else (PACK.lightened(0.08) if p.z < -0.29 and p.y < 0.0 and p.y > -0.12 else c))
	var roll := S.tube([Vector3(-0.15, 0.24, -0.2), Vector3(0.15, 0.24, -0.2)], [0.045, 0.045], Pal.CREAM.darkened(0.08), 10, Vector3.UP, 0.4, 0.4, 1)
	var bp: Array = [pk, roll]
	for sd in [1.0, -1.0]:
		var st := S.tube([Vector3(sd * 0.1, 0.18, -0.16), Vector3(sd * 0.12, 0.31, -0.06), Vector3(sd * 0.12, 0.3, 0.08), Vector3(sd * 0.118, 0.16, 0.152), Vector3(sd * 0.115, 0.06, 0.158)],
			[Vector2(0.025, 0.01), Vector2(0.025, 0.01), Vector2(0.025, 0.01), Vector2(0.025, 0.01), Vector2(0.025, 0.01)], STRAP, 6, Vector3.UP, 0.3, 0.3, 1)
		bp.append(st)
	S.mi(S.merge(bp), S.cloth_mat(), chest)
	# arms
	for sd in [1.0, -1.0]:
		var sh := S.pivot(chest, Vector3(sd * 0.22, 0.25, 0.0), "shoulder")
		var ua := S.tube([Vector3(0, 0.03, 0), Vector3(0, -0.12, 0.0), Vector3(0, -0.27, 0.0)], [Vector2(0.068, 0.068), Vector2(0.06, 0.062), Vector2(0.052, 0.055)], JACKET, 10, Vector3.FORWARD, 0.8, 0.5, 2)
		S.mi(S.merge([ua]), S.cloth_mat(), sh)
		var el := S.pivot(sh, Vector3(0, -0.27, 0.0), "elbow")
		var fa := S.tube([Vector3(0, 0.02, 0), Vector3(0, -0.12, 0.004), Vector3(0, -0.2, 0.004)], [Vector2(0.052, 0.054), Vector2(0.046, 0.048), Vector2(0.042, 0.042)], JACKET, 10, Vector3.FORWARD, 0.5, 0.0, 2)
		var cf := S.tube([Vector3(0, -0.16, 0.004), Vector3(0, -0.215, 0.004)], [Vector2(0.056, 0.057), Vector2(0.054, 0.055)], JACKET.lightened(0.1), 10, Vector3.FORWARD, 0.0, 0.0)
		S.mi(S.merge([fa, cf]), S.cloth_mat(), el)
		var hd := S.pivot(el, Vector3(0, -0.22, 0.004), "hand")
		var palm := S.blob(Vector3(0.036, 0.05, 0.026), SKIN, 0.0, 7)
		var thumb := S.tube([Vector3(0, 0, 0), Vector3(0, -0.03, 0.012)], [0.014, 0.012], SKIN, 6, Vector3.FORWARD, 0.5, 0.8, 1)
		var fingers := S.blob(Vector3(0.034, 0.03, 0.024), SKIN, 0.0, 6)
		S.mi(S.merge([[palm, S.T(Vector3(0, -0.045, 0))], [fingers, S.T(Vector3(0, -0.085, 0.006))], [thumb, S.T(Vector3(-sd * 0.03, -0.03, 0.02))]]), S.coat_mat(), hd)
		shoulders.append(sh)
		elbows.append(el)
		hands.append(hd)
	# neck + head
	neck = S.pivot(chest, Vector3(0, 0.31, 0.0), "neck")
	S.mi(S.merge([S.tube([Vector3(0, -0.03, 0), Vector3(0, 0.08, 0.01)], [0.055, 0.052], SKIN, 10, Vector3.FORWARD, 0.0, 0.0)]), S.coat_mat(), neck)
	head = S.pivot(neck, Vector3(0, 0.08, 0.01), "head")
	var hb := S.blob(Vector3(0.11, 0.125, 0.115), SKIN, 0.0, 12)
	hb = S.deform(hb, func(q): return Vector3(q.x * (1.0 - 0.12 * clamp(-q.y / 0.12, 0.0, 1.0)), q.y, q.z + 0.015 * clamp(-q.y / 0.12, 0.0, 1.0)))  # softer jaw
	var nose := S.blob(Vector3(0.024, 0.022, 0.022), SKIN.darkened(0.05), 0.0, 6)
	var ear := S.blob(Vector3(0.016, 0.03, 0.022), SKIN.darkened(0.04), 0.0, 6)
	var hm := S.merge([[hb, S.T(Vector3(0, 0.11, 0))], [nose, S.T(Vector3(0, 0.09, 0.12))], [ear, S.T(Vector3(0.108, 0.1, -0.005))], [ear, S.T(Vector3(-0.108, 0.1, -0.005))]])
	hm = S.paint(hm, func(p, _n, c):
		var cc: Color = c
		for sd in [1.0, -1.0]:
			var d := Vector2(p.x - sd * 0.065, p.y - 0.06).length()
			if p.z > 0.06 and d < 0.03:
				cc = cc.lerp(Color("E88B7A"), 0.55 * (1.0 - d / 0.03))  # rosy cheeks
		return cc)
	S.mi(hm, S.coat_mat(), head)
	# smile
	var smile := S.tube([Vector3(-0.035, 0.05, 0.106), Vector3(-0.015, 0.038, 0.115), Vector3(0.015, 0.038, 0.115), Vector3(0.035, 0.05, 0.106)], [0.005, 0.006, 0.006, 0.005], Color("8A3E33"), 6, Vector3.UP, 0.8, 0.8, 1)
	S.mi(S.merge([smile]), S.coat_mat(), head)
	for sd in [1.0, -1.0]:
		var e := S.eye(head, Vector3(sd * 0.042, 0.12, 0.1), sd * 14.0, 0.019, SKIN, Color("3A2416"), -4.0, SKIN.darkened(0.2))
		lids.append(e.get_meta("lid"))
		var br := S.pivot(head, Vector3(sd * 0.045, 0.158, 0.103), "brow")
		S.mi(S.merge([S.tube([Vector3(-0.022, -0.004, 0), Vector3(0, 0.004, 0.003), Vector3(0.022, -0.002, 0)], [0.006, 0.008, 0.005], HAIR, 6, Vector3.UP, 0.8, 0.8, 1)]), S.coat_mat(), br)
		br.rotation = Vector3(0, sd * 0.25, sd * -0.12)
		br.set_meta("rest", br.rotation)
		brows.append(br)
	# hair
	var hair := S.blob(Vector3(0.118, 0.1, 0.122), HAIR, 0.12, 10, 7)
	hair = S.deform(hair, func(q): return q if q.z < 0.03 or q.y > 0.03 else Vector3(q.x, q.y, 0.03 + (q.z - 0.03) * 0.2))
	S.mi(S.merge([[hair, S.T(Vector3(0, 0.16, -0.012))]]), S.fluff_mat(), head)
	# campaign hat: pinched crown + wide brim + band
	var crown := S.tube([Vector3(0, 0.17, 0), Vector3(0, 0.23, 0), Vector3(0, 0.3, 0), Vector3(0, 0.33, 0)], [Vector2(0.125, 0.13), Vector2(0.12, 0.125), Vector2(0.1, 0.105), Vector2(0.05, 0.05)], HAT, 14, Vector3.FORWARD, 0.0, 0.5, 2)
	crown = S.deform(crown, func(q):
		var ang := atan2(q.z, q.x)
		var pinch: float = (1.0 - 0.18 * pow(abs(cos(ang * 2.0)), 3.0)) if q.y > 0.24 else 1.0
		return Vector3(q.x * pinch, q.y - (0.025 if q.y > 0.31 else 0.0), q.z * pinch))
	var brim := S.tube([Vector3(0, 0.175, 0), Vector3(0, 0.17, 0)], [Vector2(0.26, 0.27), Vector2(0.26, 0.27)], HAT, 20, Vector3.FORWARD, 0.0, 0.0)
	brim = S.deform(brim, func(q):
		var r := Vector2(q.x, q.z).length()
		return Vector3(q.x, q.y + 0.012 * pow(r / 0.26, 2.0) * (1.0 + 0.5 * abs(q.x) / 0.26), q.z))
	var band := S.tube([Vector3(0, 0.178, 0), Vector3(0, 0.205, 0)], [Vector2(0.128, 0.133), Vector2(0.126, 0.131)], BOOT, 14, Vector3.FORWARD, 0.0, 0.0)
	var hat := S.pivot(head, Vector3(0, 0.0, -0.01), "hat")
	hat.rotation.x = -0.08
	S.mi(S.merge([crown, brim, band]), S.cloth_mat(), hat)

# ---------------------------------------------------------------- animate
func _tick(delta: float) -> void:
	delta = clamp(delta, 0.0, 0.1)
	t += delta
	var v: float = speed
	var moving := v > 0.05 and not kneeling
	var tw := {"walk": 1.0 if moving else 0.0, "run": 1.0 if (moving and v > 2.6) else 0.0, "kneel": 1.0 if kneeling else 0.0, "carry": 1.0 if carrying else 0.0}
	var k := 1.0 - exp(-delta * 7.0)
	for key in _w:
		_w[key] = lerp(float(_w[key]), float(tw[key]), k if delta > 0.0 else 1.0)
	if delta == 0.0:
		_w = tw
	if moving:
		phase = fposmod(phase + v / _stride(v) * delta, 1.0)
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink = 1.0
		_blink_timer = _rng.randf_range(2.0, 4.5)
	_blink = max(0.0, _blink - delta / 0.15)
	_look_timer -= delta
	if _look_timer <= 0.0:
		_look_timer = _rng.randf_range(1.5, 4.0)
		_look_target = _rng.randf_range(-0.7, 0.7) if _rng.randf() < 0.7 else 0.0
	_look = lerp(_look, _look_target, 1.0 - exp(-delta * 3.0))
	_pose()

func _pose() -> void:
	var a := TAU * phase
	var wk: float = _w.walk
	var rn: float = _w.run
	var kn: float = _w.kneel
	var ca: float = _w.carry
	var idle: float = (1.0 - wk) * (1.0 - kn)
	var breath := sin(t * TAU * 0.28)
	# hips
	var bob: float = (abs(cos(a)) - 0.6) * lerp(0.035, 0.07, rn) * wk
	hips.position.y = 0.95 + bob - kn * 0.42 + breath * 0.003 * idle
	hips.rotation = Vector3(0, sin(a) * 0.12 * wk, sin(a) * 0.04 * wk + sin(t * 0.5) * 0.02 * idle)
	spine.rotation = Vector3(0.06 * wk + 0.18 * rn + 0.35 * kn + 0.06 * ca, -sin(a) * 0.18 * wk, -sin(a) * 0.03 * wk)
	chest.scale = Vector3(1.0 + breath * 0.012, 1.0 + breath * 0.008, 1.0 + breath * 0.012)
	# legs: 0 = left (+x), 1 = right
	var swing: float = lerp(0.42, 0.8, rn) * wk
	for i in 2:
		var ph := a + (0.0 if i == 0 else PI)
		var s := sin(ph)
		var lift: float = max(0.0, cos(ph))
		var th: float = -s * swing
		var kb: float = lift * lerp(0.9, 1.7, rn) * wk + 0.12 * wk
		var fa: float = s * 0.25 * wk - kb * 0.3
		if kn > 0.001:
			if i == 0:
				th = lerp(th, -1.5, kn)  # front leg: foot planted ahead
				kb = lerp(kb, 1.45, kn)
				fa = lerp(fa, 0.05, kn)
			else:
				th = lerp(th, 0.05, kn)  # back leg: knee on the ground
				kb = lerp(kb, 1.62, kn)
				fa = lerp(fa, -0.5, kn)
		thighs[i].rotation = Vector3(th, 0, 0)
		shins[i].rotation = Vector3(kb, 0, 0)
		feet[i].rotation = Vector3(fa, 0, 0)
	# arms: swing opposite to legs, or reach forward (kneel) / cradle (carry)
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var s2 := sin(a + (PI if i == 0 else 0.0))
		var sx: float = -s2 * lerp(0.4, 0.9, rn) * wk + 0.04 * breath * idle
		var sz: float = sd * (0.12 + 0.02 * breath * idle)
		var sy := 0.0
		var ex: float = -0.25 - lerp(0.15, 1.2, rn) * wk - 0.1 * idle
		var hx := 0.0
		# kneel: both arms reach forward and down toward the animal
		sx = lerp(sx, -0.95, kn)
		ex = lerp(ex, -0.35, kn)
		sz = lerp(sz, sd * 0.05, kn)
		# carry: forearms cradle across the body
		sx = lerp(sx, -0.55, ca)
		ex = lerp(ex, -1.35, ca)
		sz = lerp(sz, sd * 0.18, ca)
		sy = lerp(sy, sd * -0.35, ca)
		hx = lerp(hx, 0.3, ca)
		shoulders[i].rotation = Vector3(sx, sy, sz)
		elbows[i].rotation = Vector3(ex, 0, 0)
		hands[i].rotation = Vector3(hx, 0, sd * 0.1)
	# head: look around when idle, look down at the animal when kneeling or carrying
	neck.rotation = Vector3(-0.05 * rn + 0.25 * kn + 0.2 * ca, _look * 0.4 * idle, 0)
	head.rotation = Vector3(0.1 * kn + 0.15 * ca + sin(t * 0.7) * 0.03 * idle, _look * 0.5 * idle, sin(t * 0.45) * 0.04 * idle)
	var open: float = 1.0 - _blink
	for l in lids:
		l.rotation.x = lerp(1.55, -1.0, open)
	for b in brows:
		b.rotation = (b.get_meta("rest") as Vector3) + Vector3(0, 0, 0.08 * kn * sign(b.position.x))
