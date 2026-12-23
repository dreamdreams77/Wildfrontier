class_name RescueSystem
extends RefCounted
# Reduced port of src/rescue.js for one injured fawn:
# reported -> tracking (3 clues) -> found -> assessed -> handled -> transport -> rehab -> released (or lost).
# Positions are Vector2 (x, z). Time is in game minutes. State is JSON-serialisable.

const PHASES := ["reported", "tracking", "found", "assessed", "handled", "transport", "rehab", "released", "lost"]
const VISIT_RADIUS := 2.2
const ASSESS_RANGE := 7.0
const HANDLE_RANGE := 4.5
const PICKUP_RANGE := 4.0
const PEN_RANGE := 4.0
const CLUE_KINDS := ["tracks", "blood drops", "fur"]
const APPROACHES := {
	"quiet": {"label": "Quiet approach", "base": 0.5, "stress": 4.0, "time": 25.0, "health": 0.0,
		"blurb": "Slow and patient. Gentlest on the fawn, but she must stay calm."},
	"net": {"label": "Net capture", "base": 0.72, "stress": 16.0, "time": 8.0, "health": 0.0,
		"blurb": "Fast and reliable, but frightening."},
	"sedate": {"label": "Sedation", "base": 0.9, "stress": 7.0, "time": 10.0, "health": 6.0,
		"blurb": "Very reliable. Small medical risk to a weak animal."},
}
const REHAB_MINUTES := 120.0
const RELEASE_HEALTH := 70.0

var rng := RandomNumberGenerator.new()
var seed_value := 1
var phase := "reported"
var minutes := 0.0
var reported_at := 0.0
var deadline := 600.0
var clues: Array = []          # [{pos:Vector2, found:bool, kind:String}]
var animal := {}               # name, health, hydration, stress, trust, calm, pos, hidden
var approach := ""
var rehab_left := REHAB_MINUTES
var attempts := 0
var stress_total := 0.0
var score := 0
var reputation := 10
var funds := 0
var outcome := ""
var last_roll := 0.0
var feeds := 0
var treats := 0
var log: Array = []
var bounds := Rect2(-60, -60, 120, 120)

func _init(p_seed: int = 1) -> void:
	seed_value = p_seed
	rng.seed = p_seed
	animal = {"name": "Aponi", "health": 35.0, "hydration": 40.0, "stress": 65.0, "trust": 0.0, "calm": 0.5,
		"pos": Vector2.ZERO, "hidden": true}

static func _num(v: Variant, def: float, lo: float, hi: float) -> float:
	if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
		return def
	var f := float(v)
	if is_nan(f) or is_inf(f):
		return def
	return clampf(f, lo, hi)

static func _vec(v: Variant, def: Vector2) -> Vector2:
	if v is Array and v.size() == 2:
		return Vector2(_num(v[0], def.x, -1000.0, 1000.0), _num(v[1], def.y, -1000.0, 1000.0))
	return def

func note(text: String) -> void:
	log.push_front(text)
	if log.size() > 30:
		log.resize(30)

func setup(clue_positions: Array, animal_pos: Vector2) -> void:
	clues.clear()
	for i in clue_positions.size():
		var q: Variant = clue_positions[i]
		var p2 := Vector2(q.x, q.z) if q is Vector3 else Vector2(q.x, q.y)
		clues.append({"pos": p2, "found": false, "kind": CLUE_KINDS[i % 3]})
	animal.pos = animal_pos
	animal.health = float(roundi(28.0 + rng.randf() * 17.0))
	animal.hydration = float(roundi(34.0 + rng.randf() * 20.0))
	animal.stress = float(roundi(58.0 + rng.randf() * 18.0))
	animal.calm = 0.3 + rng.randf() * 0.4
	animal.trust = 0.0
	animal.hidden = true
	phase = "reported"
	note("Radio: injured fawn reported. Deep laceration on the rear leg, separated from its mother.")

func accept() -> Dictionary:
	if phase != "reported":
		return {"ok": false, "message": "Already under way."}
	phase = "tracking"
	return {"ok": true, "message": "Search area marked. Follow the trail."}

func clues_found() -> int:
	var n := 0
	for c in clues:
		if c.found:
			n += 1
	return n

func next_clue() -> Variant:
	for c in clues:
		if not c.found:
			return c
	return null

# Called with the ranger position; returns event dictionaries.
func visit(ranger: Vector2, radius: float = VISIT_RADIUS) -> Array:
	var events: Array = []
	if phase != "tracking":
		return events
	for c in clues:
		if not c.found and c.pos.distance_to(ranger) < radius:
			c.found = true
			note("Found %s leading further in." % c.kind)
			events.append({"type": "clue", "kind": c.kind})
	var close: bool = animal.pos.distance_to(ranger) < 4.5
	if clues.size() > 0 and (clues_found() == clues.size() or close):
		phase = "found"
		animal.hidden = false
		note("Fawn located. Assess its condition before approaching.")
		events.append({"type": "found"})
	return events

func assess(ranger: Vector2) -> Dictionary:
	if phase == "reported" or phase == "tracking":
		return {"ok": false, "message": "You have not found the fawn yet."}
	if phase != "found":
		return {"ok": false, "message": "Already assessed."}
	if animal.pos.distance_to(ranger) > ASSESS_RANGE:
		return {"ok": false, "message": "Move closer (within about 7 m) to assess."}
	phase = "assessed"
	note("%s assessed: weak, dehydrated and frightened." % animal.name)
	return {"ok": true, "message": "Assessment complete. Choose how to secure %s." % animal.name}

func chance_for(ap: String) -> float:
	if not APPROACHES.has(ap):
		return 0.0
	var d: Dictionary = APPROACHES[ap]
	var p: float = d.base + (animal.calm - 0.5) * 0.3 + animal.trust * 0.002 - (animal.stress - 60.0) * 0.002
	if ap == "quiet":
		p += (animal.calm - 0.4) * 0.25
	return clampf(p, 0.12, 0.97)

func handle(ap: String, ranger: Vector2) -> Dictionary:
	if not APPROACHES.has(ap):
		return {"ok": false, "message": "Unknown approach."}
	if phase != "assessed":
		return {"ok": false, "message": "Assess the fawn first." if phase == "found" else "Not ready to secure."}
	if animal.pos.distance_to(ranger) > HANDLE_RANGE:
		return {"ok": false, "message": "Get within about 4 m of %s." % animal.name}
	var d: Dictionary = APPROACHES[ap]
	var p := chance_for(ap)
	last_roll = p
	attempts += 1
	minutes += d.time
	if rng.randf() <= p:
		animal.stress = clampf(animal.stress + d.stress, 0.0, 100.0)
		animal.health = clampf(animal.health - d.health, 0.0, 100.0)
		stress_total += d.stress
		approach = ap
		phase = "handled"
		note("%s secured (%s, %d%% chance)." % [animal.name, d.label.to_lower(), roundi(p * 100.0)])
		return {"ok": true, "message": "%s secured. Pick her up and take her to the pen." % animal.name, "chance": p}
	# Failure: the fawn bolts, is hurt, and the trail goes cold.
	animal.stress = clampf(animal.stress + d.stress + 12.0, 0.0, 100.0)
	animal.health = clampf(animal.health - 10.0, 0.0, 100.0)
	stress_total += d.stress + 12.0
	var ang := rng.randf() * TAU
	var dir := Vector2(cos(ang), sin(ang))
	var np: Vector2 = animal.pos + dir * 6.0
	np = Vector2(clampf(np.x, bounds.position.x + 2.0, bounds.end.x - 2.0), clampf(np.y, bounds.position.y + 2.0, bounds.end.y - 2.0))
	animal.pos = np
	animal.hidden = true
	phase = "tracking"
	clues = [
		{"pos": np - dir * 6.0, "found": false, "kind": "tracks"},
		{"pos": np - dir * 3.0, "found": false, "kind": "fur"},
	]
	note("%s bolted and was hurt in the scramble. Pick up the trail again." % animal.name)
	if animal.health <= 0.0:
		_lose("%s did not survive." % animal.name)
	return {"ok": false, "escaped": true, "chance": p, "message": "%s bolted (%d%% chance). She is hurt; track her again." % [animal.name, roundi(p * 100.0)]}

func pickup(ranger: Vector2) -> Dictionary:
	if phase != "handled":
		return {"ok": false, "message": "Secure the fawn first."}
	if animal.pos.distance_to(ranger) > PICKUP_RANGE:
		return {"ok": false, "message": "Move closer to lift her."}
	phase = "transport"
	note("%s lifted and carried toward the recovery pen." % animal.name)
	return {"ok": true, "message": "Carry %s to the rehab pen." % animal.name}

func deliver(ranger: Vector2, pen: Vector2) -> Dictionary:
	if phase != "transport":
		return {"ok": false, "message": "Nothing to deliver."}
	if pen.distance_to(ranger) > PEN_RANGE:
		return {"ok": false, "message": "Bring her closer to the pen."}
	phase = "rehab"
	animal.pos = pen
	rehab_left = REHAB_MINUTES
	note("%s settled in the recovery pen. Begin rehabilitation." % animal.name)
	return {"ok": true, "message": "%s is in the pen. Feed and treat her." % animal.name}

func feed() -> Dictionary:
	if phase != "rehab":
		return {"ok": false, "message": "Not in rehab."}
	feeds += 1
	animal.hydration = clampf(animal.hydration + 18.0, 0.0, 100.0)
	animal.trust = clampf(animal.trust + 6.0, 0.0, 100.0)
	animal.health = clampf(animal.health + 4.0, 0.0, 100.0)
	rehab_left = maxf(0.0, rehab_left - 12.0)
	return {"ok": true, "message": "%s drinks and eats." % animal.name}

func treat() -> Dictionary:
	if phase != "rehab":
		return {"ok": false, "message": "Not in rehab."}
	treats += 1
	animal.health = clampf(animal.health + 7.0, 0.0, 100.0)
	animal.stress = clampf(animal.stress - 10.0, 0.0, 100.0)
	animal.trust = clampf(animal.trust + 3.0, 0.0, 100.0)
	rehab_left = maxf(0.0, rehab_left - 16.0)
	return {"ok": true, "message": "Wound cleaned and dressed."}

func can_release() -> bool:
	return phase == "rehab" and rehab_left <= 0.0 and animal.health >= RELEASE_HEALTH

func release() -> Dictionary:
	if not can_release():
		return {"ok": false, "message": "%s is not ready yet." % animal.name}
	var elapsed := minutes - reported_at
	var win := deadline - reported_at
	var speed := maxf(0.0, 1.0 - elapsed / win)
	var gentle := maxf(0.0, 1.0 - stress_total / 40.0)
	score = roundi(40.0 + speed * 30.0 + gentle * 30.0)
	outcome = "excellent" if score >= 85 else ("good" if score >= 65 else "fair")
	funds = roundi(100.0 * (0.7 + score / 200.0))
	var rep := 6 if score >= 85 else 4
	reputation += rep
	phase = "released"
	note("Released: %s (%d). +%d funds, +%d reputation." % [outcome, score, funds, rep])
	return {"ok": true, "message": "%s is free." % animal.name, "score": score, "outcome": outcome, "funds": funds, "rep": rep}

func _lose(why: String) -> void:
	phase = "lost"
	outcome = "lost"
	reputation = maxi(0, reputation - 5)
	note("Case lost: %s" % why)

func time_left() -> float:
	return maxf(0.0, deadline - minutes)

# Advance by dm game minutes: deadline, health/stress decay, rehab progress.
func tick(dm: float) -> void:
	if dm <= 0.0 or phase == "released" or phase == "lost" or phase == "reported":
		return
	minutes += dm
	if phase == "rehab":
		animal.health = clampf(animal.health + 0.3 * (0.6 + animal.trust / 250.0) * dm, 0.0, 100.0)
		animal.stress = clampf(animal.stress - 0.06 * dm, 0.0, 100.0)
		animal.hydration = clampf(animal.hydration - 0.05 * dm, 0.0, 100.0)
		rehab_left = maxf(0.0, rehab_left - dm)
		return
	if minutes > deadline:
		_lose("the window closed before the fawn reached the pen.")
		return
	animal.health = clampf(animal.health - 0.03 * dm, 0.0, 100.0)
	if phase == "handled" or phase == "transport":
		animal.stress = clampf(animal.stress - 0.01 * dm, 0.0, 100.0)
	if animal.health <= 0.0:
		_lose("%s did not survive." % animal.name)

func serialize() -> Dictionary:
	var cl: Array = []
	for c in clues:
		cl.append({"pos": [c.pos.x, c.pos.y], "found": c.found, "kind": c.kind})
	return {
		"seed": seed_value, "rng_state": str(rng.state), "phase": phase, "minutes": minutes, "reported_at": reported_at,
		"deadline": deadline, "clues": cl, "approach": approach, "rehab_left": rehab_left, "attempts": attempts,
		"stress_total": stress_total, "score": score, "reputation": reputation, "funds": funds, "outcome": outcome,
		"feeds": feeds, "treats": treats, "log": log.duplicate(),
		"animal": {"name": animal.name, "health": animal.health, "hydration": animal.hydration, "stress": animal.stress,
			"trust": animal.trust, "calm": animal.calm, "pos": [animal.pos.x, animal.pos.y], "hidden": animal.hidden},
	}

# Restores from untrusted/damaged data: every number is validated and clamped, unknown values fall back to safe defaults.
func restore(d: Variant) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	seed_value = int(_num(d.get("seed"), seed_value, 0.0, 2.0e9))
	rng.seed = seed_value
	var st: Variant = d.get("rng_state")
	if typeof(st) == TYPE_STRING and str(st).is_valid_int():
		rng.state = int(str(st))
	var ph: Variant = d.get("phase")
	phase = ph if typeof(ph) == TYPE_STRING and PHASES.has(ph) else "tracking"
	minutes = _num(d.get("minutes"), 0.0, 0.0, 1.0e6)
	reported_at = _num(d.get("reported_at"), 0.0, 0.0, 1.0e6)
	deadline = _num(d.get("deadline"), 600.0, 1.0, 1.0e6)
	approach = str(d.get("approach", "")) if APPROACHES.has(str(d.get("approach", ""))) else ""
	rehab_left = _num(d.get("rehab_left"), REHAB_MINUTES, 0.0, 1000.0)
	attempts = int(_num(d.get("attempts"), 0.0, 0.0, 1000.0))
	stress_total = _num(d.get("stress_total"), 0.0, 0.0, 10000.0)
	score = int(_num(d.get("score"), 0.0, 0.0, 100.0))
	reputation = int(_num(d.get("reputation"), 10.0, 0.0, 1000.0))
	funds = int(_num(d.get("funds"), 0.0, 0.0, 1.0e7))
	outcome = str(d.get("outcome", "")) if typeof(d.get("outcome")) == TYPE_STRING else ""
	feeds = int(_num(d.get("feeds"), 0.0, 0.0, 10000.0))
	treats = int(_num(d.get("treats"), 0.0, 0.0, 10000.0))
	log = []
	var lg: Variant = d.get("log")
	if lg is Array:
		for s in lg:
			if typeof(s) == TYPE_STRING and log.size() < 30:
				log.append(s)
	var cl: Array = []
	var src: Variant = d.get("clues")
	if src is Array:
		for c in src:
			if typeof(c) == TYPE_DICTIONARY and cl.size() < 8:
				var k: String = str(c.get("kind", "tracks"))
				cl.append({"pos": _vec(c.get("pos"), Vector2.ZERO), "found": typeof(c.get("found")) == TYPE_BOOL and c.get("found"), "kind": k if CLUE_KINDS.has(k) else "tracks"})
	clues = cl
	var a: Variant = d.get("animal")
	if typeof(a) != TYPE_DICTIONARY:
		a = {}
	animal = {
		"name": str(a.get("name", "Aponi")) if typeof(a.get("name")) == TYPE_STRING else "Aponi",
		"health": _num(a.get("health"), 35.0, 0.0, 100.0), "hydration": _num(a.get("hydration"), 40.0, 0.0, 100.0),
		"stress": _num(a.get("stress"), 60.0, 0.0, 100.0), "trust": _num(a.get("trust"), 0.0, 0.0, 100.0),
		"calm": _num(a.get("calm"), 0.5, 0.0, 1.0), "pos": _vec(a.get("pos"), Vector2.ZERO), "hidden": not (typeof(a.get("hidden")) == TYPE_BOOL and not a.get("hidden"))}
	# A tracking case with no clues would soft-lock, and a discovered animal cannot stay hidden.
	if phase == "tracking" and clues.is_empty():
		phase = "found"
	if phase != "tracking" and phase != "reported":
		animal.hidden = false
