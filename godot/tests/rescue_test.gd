extends SceneTree
# godot --headless --path godot -s tests/rescue_test.gd   (exit code 1 on failure)
const GOLDEN := "[\"reported\", 30, \"found\", true, 0.417, 0.385, 0.353, \"handled\", \"rehab\", 68, \"released\"]"
var fails := 0

func check(c: bool, msg: String) -> void:
	if c:
		print("ok   ", msg)
	else:
		print("FAIL ", msg)
		fails += 1

func run_case(seed_v: int) -> Dictionary:
	var r := RescueSystem.new(seed_v)
	r.setup([Vector3(-2, 0, 0), Vector3(5, 0, -7), Vector3(10, 0, -11)], Vector2(14, -14))
	var trace: Array = [r.phase, snappedf(r.animal.health, 0.1)]
	r.accept()
	for c in r.clues:
		r.visit(c.pos)
	trace.append(r.phase)
	trace.append(r.assess(r.animal.pos + Vector2(3, 0)).ok)
	var tries := 0
	while r.phase == "assessed" and tries < 20:
		tries += 1
		var res := r.handle("quiet", r.animal.pos)
		trace.append(snappedf(res.get("chance", 0.0), 0.001))
		if res.get("escaped", false):
			for c in r.clues:
				r.visit(c.pos)
			r.assess(r.animal.pos)
	trace.append(r.phase)
	r.pickup(r.animal.pos)
	r.deliver(Vector2(-12, 2), Vector2(-12, 2))
	trace.append(r.phase)
	var n := 0
	while not r.can_release() and n < 200:
		n += 1
		r.feed()
		r.treat()
		r.tick(5.0)
	trace.append(r.release().get("score", -1))
	trace.append(r.phase)
	return {"r": r, "trace": trace}

func _init() -> void:
	var a := run_case(42)
	var b := run_case(42)
	check(a.trace == b.trace, "deterministic for fixed seed")
	print("trace(42) = ", a.trace)
	var ra: RescueSystem = a.r
	check(ra.phase == "released", "full rescue reaches released")
	check(ra.score >= 40 and ra.score <= 100, "score in range")
	check(ra.reputation > 10 and ra.funds > 0, "rewards granted")
	check(a.trace[0] == "reported" and a.trace[2] == "found", "phase sequence reported -> found")
	check(str(a.trace) == GOLDEN, "golden trace matches")
	var r := RescueSystem.new(1)
	r.setup([Vector3(0, 0, 0)], Vector2(30, 30))
	r.accept()
	check(not r.assess(Vector2.ZERO).ok, "assess blocked before found")
	check(r.visit(Vector2(1, 0)).size() >= 1 and r.phase == "found", "visit finds clue then fawn")
	check(not r.assess(Vector2(-50, 0)).ok, "assess needs proximity")
	r.tick(10000.0)
	check(r.phase == "lost", "deadline expiry loses the case")
	var s := RescueSystem.new(7)
	s.setup([Vector3(1, 0, 1), Vector3(2, 0, 2), Vector3(3, 0, 3)], Vector2(9, 9))
	s.accept()
	s.visit(Vector2(1, 1))
	var js := JSON.stringify(s.serialize())
	var t := RescueSystem.new(0)
	t.restore(JSON.parse_string(js))
	check(JSON.stringify(t.serialize()) == js, "serialize/restore round trip")
	check(t.rng.randf() == s.rng.randf(), "rng state restored")
	var bad := {"seed": "x", "phase": "banana", "minutes": NAN, "deadline": -5, "rehab_left": 1e99, "clues": [1, {"pos": ["a", null], "kind": 7, "found": "yes"}],
		"animal": {"health": 9999, "stress": "high", "pos": [INF, 3], "hidden": "no"}, "log": [1, "ok"], "reputation": -4}
	var d := RescueSystem.new(0)
	d.restore(bad)
	check(RescueSystem.PHASES.has(d.phase), "bad phase falls back")
	check(is_finite(d.minutes) and d.deadline >= 1.0 and d.rehab_left <= 1000.0, "numbers validated")
	check(d.animal.health == 100.0 and d.animal.stress == 60.0 and is_finite(d.animal.pos.x), "animal clamped")
	check(d.clues.size() == 1 and d.clues[0].found == false and d.clues[0].kind == "tracks", "clues sanitised")
	check(d.log == ["ok"] and d.reputation == 0, "log and reputation sanitised")
	d.tick(10.0)
	check(is_finite(d.minutes), "damaged state still ticks")
	quit(1 if fails > 0 else 0)
