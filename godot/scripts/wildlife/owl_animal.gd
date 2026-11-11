extends Animal
# Perched owl: swivelling head (owls turn far), slow blinks, wing shuffles, fluffing, flapping when moving.
var _turn := 0.0
var _turn_target := 0.0
var _turn_timer := 1.0
var _shuffle := 0.0
var _shuffle_timer := 2.5
var _flap := 0.0

func _pose(delta: float) -> void:
	if body == null:
		return
	var moving: bool = _p.loco > 0.05
	var breath := sin(t * TAU * 0.3)
	var fluff: float = _p.lie * 0.08 + _p.hurt * 0.04
	torso.scale = Vector3(1.0 + fluff + breath * 0.015, 1.0 - fluff * 0.5, 1.0 + fluff + breath * 0.015)
	# head turns: owls snap to a new direction then hold
	_turn_timer -= delta
	if _turn_timer <= 0.0:
		_turn_timer = _rng.randf_range(1.2, 3.5) * (0.6 if _p.alert > 0.5 else 1.0)
		var r := _rng.randf()
		if r < 0.25:
			_turn_target = 0.0
		elif r < 0.45:
			_turn_target = _rng.randf_range(1.6, 2.4) * (1.0 if _rng.randf() < 0.5 else -1.0)  # over-the-shoulder look
		else:
			_turn_target = _rng.randf_range(-0.9, 0.9)
		if _p.lie > 0.5:
			_turn_target *= 0.2
	_turn = lerp(_turn, _turn_target, 1.0 - exp(-delta * 7.0))
	var bob: float = sin(t * TAU * 1.4) * 0.012 * _p.alert
	head.rotation = Vector3(-0.1 * _p.alert + 0.25 * _p.graze + 0.35 * _p.eat + 0.2 * _p.hurt + _look.y * 0.3,
		_turn, sin(t * 0.9) * 0.12 * (1.0 - _p.lie) + 0.25 * _p.alert * sin(t * 0.6) + 0.2 * _p.hurt)
	head.position.y = 0.31 + bob - _p.lie * 0.025 - _p.hurt * 0.02
	# wings: shuffle in idle, flap while moving, droop when hurt
	_shuffle_timer -= delta
	if _shuffle_timer <= 0.0:
		_shuffle = 1.0
		_shuffle_timer = _rng.randf_range(2.5, 6.0)
	_shuffle = max(0.0, _shuffle - delta * 1.6)
	var flap_rate: float = lerp(4.0, 7.0, float(_p.run))
	if moving:
		_flap += delta * flap_rate
	for key in ["wing_L", "wing_R"]:
		var w: Node3D = extras[key]
		var sd: float = w.get_meta("side")
		var rest: Vector3 = w.get_meta("rest")
		var sh: float = sin(_shuffle * PI * 2.0) * _shuffle * 0.35
		var fl: float = (0.5 + 0.5 * sin(_flap * TAU)) * _p.loco
		var droop: float = _p.hurt * (0.45 if sd < 0 else 0.1)
		w.rotation = Vector3(rest.x - fl * 0.6 + droop * 0.6, rest.y - sd * fl * 0.3, rest.z + sd * (sh * 0.4 + fl * 1.9 + droop))
	body.position.y = prof.body_h + (0.5 + 0.5 * sin(_flap * TAU + 1.5)) * 0.05 * _p.loco
	body.rotation.x = 0.15 * _p.loco + 0.12 * _p.graze + 0.08 * _p.eat
	body.rotation.z = sin(_shuffle * PI * 2.0) * _shuffle * 0.05
	for i in tail.size():
		tail[i].rotation.x = (tail[i].get_meta("rest") as Vector3).x + sin(_shuffle * PI * 4.0) * _shuffle * 0.2
	# eyes: owls blink with heavy lids; rest = sleepy slits
	var open: float = prof.lid_open
	open = lerp(open, 1.0, float(_p.alert))
	open = lerp(open, 0.12, float(_p.lie))
	open = lerp(open, 0.4, float(_p.hurt))
	open *= (1.0 - _blink)
	for e in eyes:
		var lid: Node3D = e.get_meta("lid")
		lid.rotation.x = lerp(1.55, -1.15, clamp(open, 0.0, 1.0))
		lid.rotation.z = -_p.hurt * 0.25 * e.get_meta("side", 1.0)
	for b in brows:
		var n: Node3D = b.node
		n.rotation = b.rest + Vector3(0, 0, b.side * (-0.35 * _p.hurt + 0.2 * _p.alert - 0.15 * _p.lie))
		n.position = b.pos + Vector3(0, 0.006 * _p.alert, 0)
	if nose:
		nose.rotation.x = max(0.0, sin(t * TAU * 2.2)) * 0.12 * _p.eat
