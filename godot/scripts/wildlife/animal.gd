class_name Animal
extends Node3D
# Procedurally sculpted, procedurally animated animal. Built by AnimalFactory.create(kind, opts).
# Faces local +Z. Mood: idle|walk|run|graze|rest|injured|alert|eat. Owner calls process_anim(delta)
# each frame; if nobody does, the animal animates itself from _process.
const MOODS := ["idle", "walk", "run", "graze", "rest", "injured", "alert", "eat"]

var kind := "fawn"
var mood := "idle":
	set(v):
		mood = v if v in MOODS else "idle"
var speed := 0.0
var injured := false
var self_animate := true
var anim_scale := 1.0

# Rig (filled by the species builder). legs: Array of {hip, knee, foot, front: bool, side: float, phase...}
var body: Node3D
var torso: Node3D            # breathing target (mesh holder inside body)
var neck: Node3D
var head: Node3D
var jaw: Node3D
var nose: Node3D
var ears: Array = []         # [{node, rest: Vector3}]
var tail: Array = []         # chain of Node3D, root first
var legs: Array = []
var eyes: Array = []         # eye pivots (with meta lid)
var brows: Array = []        # [{node, rest: Vector3, side}]
var extras := {}             # species specific nodes (bandage, wings, ...)

# Profile (species tuning)
var prof := {
	"body_h": 0.5, "lie_h": 0.18, "eye_h": 0.8, "radius": 0.5,
	"walk_speed": 0.9, "run_speed": 3.5, "stride_walk": 0.7, "stride_run": 1.6, "run_at": 1.8,
	"gait": "quad", "run_gait": "gallop", "swing_walk": 0.38, "swing_run": 0.75, "bend": 0.9,
	"neck_rest": 0.0, "neck_graze": 1.1, "head_graze": 0.25, "neck_alert": -0.3,
	"lid_open": 1.0, "lid_tilt": 0.0, "tail_wag": 0.25, "tail_alert": -0.9, "ear_alert": Vector3(-0.25, 0, 0),
	"ear_droop": Vector3(0.6, 0, 0.5), "look": 0.6,
}

# animated state
var t := 0.0
var phase := 0.0
var _external := false
var _rng := RandomNumberGenerator.new()
var _p := {"lie": 0.0, "graze": 0.0, "alert": 0.0, "eat": 0.0, "loco": 0.0, "run": 0.0, "limp": 0.0, "hurt": 0.0, "sit": 0.0}
var _look := Vector2.ZERO
var _look_target := Vector2.ZERO
var _look_timer := 1.0
var _blink := 0.0
var _blink_timer := 2.0
var _ear_flick: Array = [0.0, 0.0]
var _ear_timer: Array = [1.2, 2.3]
var _tail_flick := 0.0
var _tail_timer := 2.0
var _tg := {}

# Jump smoothed pose parameters straight to the current mood's targets (no blend-in).
func settle() -> void:
	if not _tg.is_empty():
		_p = _tg.duplicate()
		_pose(0.0)

func seed_rng(s: int) -> void:
	_rng.seed = s
	_blink_timer = _rng.randf_range(0.8, 3.0)
	_look_timer = _rng.randf_range(0.3, 2.0)

func set_speed(v: float) -> void:
	speed = max(0.0, v)

func face(dir: Vector3) -> void:
	if Vector2(dir.x, dir.z).length() > 0.01:
		rotation.y = atan2(dir.x, dir.z)

func eye_height() -> float:
	if _p.lie > 0.5:
		return prof.eye_h * 0.6 * anim_scale
	return prof.eye_h * anim_scale

func bounds_radius() -> float:
	return prof.radius * anim_scale

func _process(delta: float) -> void:
	if self_animate and not _external:
		_tick(delta)

func process_anim(delta: float) -> void:
	_external = true
	_tick(delta)

# Advance the animation deterministically (for screenshots / previews) without marking external drive.
func advance(seconds: float, step: float = 1.0 / 30.0) -> void:
	var left := seconds
	while left > 0.0:
		_tick(min(step, left))
		left -= step

# ---------------------------------------------------------------- core tick
func effective_speed() -> float:
	if mood == "walk" and speed < 0.05:
		return prof.walk_speed
	if mood == "run" and speed < 0.05:
		return prof.run_speed
	return speed

func _tick(delta: float) -> void:
	delta = clamp(delta, 0.0, 0.1)
	t += delta
	var v: float = effective_speed() / max(anim_scale, 0.01)
	var moving: bool = v > 0.05
	var tg := {"lie": 0.0, "graze": 0.0, "alert": 0.0, "eat": 0.0, "loco": 0.0, "run": 0.0, "limp": 0.0, "hurt": 0.0, "sit": 0.0}
	match mood:
		"graze": tg.graze = 1.0
		"eat": tg.eat = 1.0
		"alert": tg.alert = 1.0
		"rest": tg.lie = 1.0
		"injured":
			tg.hurt = 1.0
			if moving: tg.limp = 1.0
			else: tg.lie = 1.0
	if injured and mood != "injured":
		tg.limp = 1.0 if moving else 0.0
		tg.hurt = 0.4
	if moving:
		tg.lie = 0.0
		tg.graze = 0.0
		tg.eat = 0.0
		tg.sit = 0.0
		tg.loco = 1.0
		tg.run = 1.0 if v >= prof.run_at and tg.limp < 0.5 else 0.0
	_species_targets(tg, moving)
	_tg = tg
	var k: float = 1.0 - exp(-delta * 4.0)
	for key in _p:
		var rate: float = k
		if key == "run" or key == "loco":
			rate = 1.0 - exp(-delta * 6.0)
		_p[key] = lerp(float(_p[key]), float(tg[key]), rate)
	# gait phase
	var stride: float = lerp(float(prof.stride_walk), float(prof.stride_run), float(_p.run))
	if tg.limp > 0.5:
		stride *= 0.7
	var freq: float = (max(v, 0.25) / stride) if moving else 1.2
	phase = fposmod(phase + freq * delta, 1.0)
	_update_timers(delta)
	_pose(delta)

func _species_targets(_tgt: Dictionary, _moving: bool) -> void:
	pass

func _update_timers(delta: float) -> void:
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink = 1.0
		_blink_timer = _rng.randf_range(1.8, 4.5) * (2.0 if _p.alert > 0.5 else 1.0)
		if _rng.randf() < 0.2:
			_blink_timer = 0.25  # double blink
	_blink = max(0.0, _blink - delta / 0.16)
	_look_timer -= delta
	if _look_timer <= 0.0:
		_look_timer = _rng.randf_range(1.5, 4.0)
		var amp: float = prof.look
		if _p.alert > 0.5:
			amp *= 0.5
			_look_timer *= 0.6
		_look_target = Vector2(_rng.randf_range(-amp, amp), _rng.randf_range(-0.25, 0.2))
		if _rng.randf() < 0.35:
			_look_target = Vector2.ZERO
	_look = _look.lerp(_look_target, 1.0 - exp(-delta * 3.0))
	for i in 2:
		_ear_timer[i] -= delta
		if _ear_timer[i] <= 0.0:
			_ear_flick[i] = 1.0
			_ear_timer[i] = _rng.randf_range(1.5, 5.0) * (0.5 if _p.alert > 0.5 else 1.0)
		_ear_flick[i] = max(0.0, _ear_flick[i] - delta * 4.5)
	_tail_timer -= delta
	if _tail_timer <= 0.0:
		_tail_flick = 1.0
		_tail_timer = _rng.randf_range(1.5, 4.0)
	_tail_flick = max(0.0, _tail_flick - delta * 2.0)

# ---------------------------------------------------------------- pose (quadruped)
func _gait_offsets(g: String) -> Array:
	# per leg order: LF, RF, LH, RH
	match g:
		"trot": return [0.0, 0.5, 0.5, 0.0]
		"gallop": return [0.0, 0.12, 0.55, 0.65]
		"bound": return [0.0, 0.06, 0.5, 0.5]
		_: return [0.25, 0.75, 0.0, 0.5]  # lateral 4-beat walk

func _leg_angles(leg: Dictionary, idx: int, offs_w: Array, offs_r: Array) -> Vector3:
	# returns (upper, lower, foot) rotation x
	var runw: float = _p.run
	var ph: float = phase + lerp(float(offs_w[idx]), float(offs_r[idx]), runw)
	var a := TAU * ph
	var swing: float = lerp(float(prof.swing_walk), float(prof.swing_run), runw) * _p.loco
	var s := sin(a)
	var lift: float = max(0.0, -cos(a))
	var bend: float = prof.bend * lift * _p.loco * (1.0 + runw * 0.6)
	var up := s * swing
	var lo := bend if leg.front else -bend * 0.9
	var ft := -lo * 0.6 - up * 0.3
	# limp: right hind (idx 3) held up and stiff
	if _p.limp > 0.01 and idx == leg_limp_index():
		up = lerp(up, -0.15 + s * swing * 0.25, _p.limp)
		lo = lerp(lo, -0.9 if not leg.front else 0.9, _p.limp)
		ft = lerp(ft, 0.6, _p.limp)
	# lying fold
	var L: float = _p.lie
	if L > 0.001:
		if injured and idx == leg_limp_index():
			up = lerp(up, 1.25, L)
			lo = lerp(lo, 0.15, L)
			ft = lerp(ft, 0.5, L)
		elif leg.front:
			up = lerp(up, 1.35, L)
			lo = lerp(lo, -2.75, L)
			ft = lerp(ft, 1.2, L)
		else:
			up = lerp(up, -1.15, L)
			lo = lerp(lo, 2.55, L)
			ft = lerp(ft, -1.3, L)
	return Vector3(up, lo, ft)

func leg_limp_index() -> int:
	return 2  # left hind (the bandaged leg)

func _pose(_delta: float) -> void:
	if body == null:
		return
	var ow := _gait_offsets("bound" if prof.gait == "hop" else "walk")
	var orr := _gait_offsets(prof.run_gait)
	var a := TAU * phase
	var breath := sin(t * (1.6 if _p.lie < 0.5 else 1.0) * TAU * 0.35)
	if _p.alert > 0.5:
		breath = sin(t * TAU * 0.7)
	# body height / bob
	var bob := 0.0
	var pitch := 0.0
	var runw: float = _p.run
	bob += (abs(sin(a * 2.0)) - 0.5) * 0.02 * _p.loco * (1.0 - runw)
	bob += sin(a * TAU / TAU) * 0.0
	bob += max(0.0, sin(a)) * 0.07 * runw * _p.loco
	pitch += sin(a + 0.6) * 0.12 * runw * _p.loco
	if _p.limp > 0.01:
		bob += -abs(sin(a)) * 0.035 * _p.limp
		pitch += 0.05 * _p.limp
	var h: float = lerp(float(prof.body_h), float(prof.lie_h), float(_p.lie))
	body.position.y = h + bob
	body.rotation.x = pitch + _p.graze * 0.06 + _p.eat * 0.04
	body.rotation.z = sin(a) * 0.03 * _p.loco + 0.04 * _p.limp * sin(a * 2.0)
	if torso:
		var b: float = 1.0 + breath * (0.018 + 0.012 * _p.hurt)
		torso.scale = Vector3(b, b, 1.0)
	# legs
	for i in legs.size():
		var leg: Dictionary = legs[i]
		var ang := _leg_angles(leg, i, ow, orr)
		leg.hip.rotation.x = ang.x + leg.get("rest_up", 0.0)
		leg.knee.rotation.x = ang.y
		leg.foot.rotation.x = ang.z
		var stretch: float = 0.45 * _p.lie if (injured and i == leg_limp_index()) else 0.0
		leg.hip.rotation.z = leg.side * (0.08 * _p.lie + leg.get("splay", 0.0) + stretch)
	# neck + head
	var look: Vector2 = _look * (1.0 - _p.loco * 0.7) * (1.0 - _p.graze * 0.6)
	var chew: float = sin(t * TAU * 2.6) * (_p.graze + _p.eat)
	var graze_bob: float = sin(t * TAU * 0.5) * 0.08 * _p.graze
	if neck:
		var nx: float = prof.neck_rest + _p.graze * prof.neck_graze + _p.eat * prof.neck_graze * 0.55 + _p.alert * prof.neck_alert
		nx += _p.hurt * 0.2 + sin(a * 2.0) * 0.05 * _p.loco + graze_bob
		nx += _p.lie * prof.get("neck_lie", 0.25)
		# lifting head weakly while injured and lying
		var lift := 0.0
		if _p.hurt > 0.5 and _p.lie > 0.5:
			lift = pow(max(0.0, sin(t * 0.55)), 6.0)
			nx += prof.get("neck_lie_hurt", 0.5) * (1.0 - lift)
		neck.rotation.x = nx
		neck.rotation.y = look.x * 0.45
	if head:
		head.rotation.x = -look.y + _p.graze * prof.head_graze + chew * 0.03 - _p.alert * 0.1 + _p.lie * prof.get("head_lie", 0.0)
		head.rotation.y = look.x * (0.55 if neck else 1.0)
		head.rotation.z = sin(t * 0.7) * 0.05 * (1.0 - _p.loco) + _p.hurt * 0.12 - look.x * 0.15
	if jaw:
		jaw.rotation.x = max(0.0, chew) * 0.18
	if nose:
		var tw := pow(max(0.0, sin(t * TAU * 1.7)), 8.0) * (1.0 if kind == "rabbit" else 0.3)
		nose.scale = Vector3.ONE * (1.0 + tw * 0.15)
	_pose_face()
	_pose_ears(a)
	_pose_tail(a)
	_species_pose(a)

func _pose_face() -> void:
	var open: float = prof.lid_open
	open = lerp(open, 1.0, _p.alert)
	open = lerp(open, 0.35, _p.hurt)
	open = lerp(open, 0.15, _p.lie * (1.0 - _p.hurt) * prof.get("rest_close", 0.9))
	if _p.graze > 0.5:
		open = min(open, 0.75)
	open = open * (1.0 - _blink)
	for e in eyes:
		var lid: Node3D = e.get_meta("lid")
		lid.rotation.x = lerp(1.55, -1.15, clamp(open, 0.0, 1.0))
		lid.rotation.z = prof.lid_tilt * e.get_meta("side", 1.0) * (1.0 - _p.alert * 0.7) - _p.hurt * 0.25 * e.get_meta("side", 1.0)
		var ball: Node3D = e.get_meta("ball")
		ball.rotation.y = clamp(_look.x * 0.4, -0.25, 0.25)
	for b in brows:
		var n: Node3D = b.node
		n.rotation = b.rest + Vector3(0, 0, b.side * (-0.35 * _p.hurt + 0.15 * _p.alert))
		n.position = b.pos + Vector3(0, 0.012 * _p.alert * anim_scale_local() - 0.006 * _p.lie, 0)

func anim_scale_local() -> float:
	return 1.0

func _pose_ears(a: float) -> void:
	for i in ears.size():
		var e: Dictionary = ears[i]
		var n: Node3D = e.node
		var r: Vector3 = e.rest
		r += prof.ear_alert * _p.alert
		r += Vector3(prof.ear_droop.x, 0, prof.ear_droop.z * e.side) * _p.hurt
		r += Vector3(0.25, 0, 0) * _p.lie * (1.0 - _p.hurt)
		r += Vector3(0.15, 0, 0) * _p.run
		var fl: float = _ear_flick[i % 2]
		r += Vector3(-0.25, 0.0, 0.3 * e.side) * sin(fl * PI * 3.0) * fl
		r += Vector3(sin(a * 2.0) * 0.06 * _p.loco, 0, 0)
		# alert ears swivel toward the look direction
		r.y += -_look.x * 0.5 * e.side * _p.alert
		n.rotation = r

func _pose_tail(a: float) -> void:
	if tail.is_empty():
		return
	var wag: float = prof.tail_wag
	for i in tail.size():
		var n: Node3D = tail[i]
		var rest: Vector3 = n.get_meta("rest", Vector3.ZERO)
		var w := sin(t * TAU * 0.8 - i * 0.6) * wag * (0.4 + i * 0.3)
		w += sin(t * TAU * 3.0 - i * 0.8) * _tail_flick * 0.35
		var rx: float = rest.x + _p.alert * prof.tail_alert / tail.size() + _p.hurt * 0.25 / tail.size()
		rx += sin(a * 2.0 - i) * 0.15 * _p.loco
		rx += _p.run * prof.get("tail_run", 0.0) / tail.size()
		n.rotation = Vector3(rx, rest.y + w * (1.0 - _p.lie * 0.6), rest.z)

func _species_pose(a: float) -> void:
	match kind:
		"fox":
			# curl the brush around the body when lying
			for i in tail.size():
				tail[i].rotation.y += _p.lie * (1.3 if i == 0 else 1.1)
				tail[i].rotation.x += _p.lie * (0.5 if i == 0 else -0.2)
			# head turned back to rest on the brush
			if neck:
				neck.rotation.y += _p.lie * 0.9
				head.rotation.y += _p.lie * 0.5
				head.rotation.z += _p.lie * 0.3
			# alert: one front paw lifted, classic pointer pose
			if legs.size() > 0:
				legs[0].hip.rotation.x -= 0.5 * _p.alert
				legs[0].knee.rotation.x += 1.8 * _p.alert
				legs[0].foot.rotation.x += 0.7 * _p.alert
		"rabbit":
			var hop: float = max(0.0, sin(a))
			body.position.y += hop * lerp(0.03, 0.08, float(_p.run)) * _p.loco
			body.rotation.x += cos(a) * 0.22 * _p.loco
			# sit up tall when alert, front paws tucked
			body.rotation.x -= 0.8 * _p.alert
			body.position.y += 0.045 * _p.alert
			if neck:
				neck.rotation.x += 0.55 * _p.alert
				head.rotation.x += 0.3 * _p.alert
			for e in ears:
				e.node.rotation.x += 0.35 * _p.alert
			for l in legs:
				if l.front:
					l.hip.rotation.x += 0.2 * _p.alert
					l.knee.rotation.x += 0.9 * _p.alert
				else:
					l.hip.rotation.x += 0.8 * _p.alert
			# nibbling: quick head bobs
			if head:
				head.rotation.x += sin(t * TAU * 4.0) * 0.04 * (_p.eat + _p.graze)
