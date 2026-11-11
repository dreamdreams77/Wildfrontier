extends Node3D
# Close-up / turntable / walk-cycle strip viewer for one subject.
# User args (after --): --kind fawn|fox|rabbit|owl|ranger  --mood m  --t seconds  --cam face|side|three|front|back|top
#   --strip N (N copies side by side, phases spread over one gait cycle)  --injured  --speed v  --carry  --kneel  --dist d
var subject_kind := "fawn"

func _arg(name_s: String, def: String) -> String:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--" + name_s)
	if i >= 0 and i + 1 < args.size():
		return args[i + 1]
	return def

func _flag(name_s: String) -> bool:
	return OS.get_cmdline_user_args().has("--" + name_s)

func _ready() -> void:
	WildStage.build(self, 9.0)
	subject_kind = _arg("kind", "fawn")
	var mood := _arg("mood", "idle")
	var tt := float(_arg("t", "1.0"))
	var strip := int(_arg("strip", "1"))
	var sp := float(_arg("speed", "0"))
	var subjects: Array = []
	var spacing := 1.0 if subject_kind != "ranger" else 1.0
	var tris := 0
	for i in strip:
		var n: Node3D
		if subject_kind == "ranger":
			var r := RangerModel.new()
			r.set_speed(sp if sp > 0.0 else (1.4 if mood == "walk" else (4.0 if mood == "run" else 0.0)))
			r.set_carrying(_flag("carry"))
			r.kneel(_flag("kneel"))
			n = r
		else:
			var a := AnimalFactory.create(subject_kind, {"seed": 11, "injured": _flag("injured"), "mood": mood})
			a.set_speed(sp)
			n = a
		add_child(n)
		n.position = Vector3((i - (strip - 1) * 0.5) * spacing * _size(), 0, 0)
		subjects.append(n)
		if i == 0:
			tris = WildSculpt.count_tris(n)
	# advance; for strips, offset each copy's time by a fraction of the gait cycle
	for i in subjects.size():
		var n = subjects[i]
		var cyc := 1.0
		if n is Animal:
			var v: float = n.effective_speed()
			var stride: float = n.prof.stride_run if v >= n.prof.run_at else n.prof.stride_walk
			cyc = stride / max(v, 0.25)
		else:
			cyc = n.cycle_time()
		var dt := tt + (cyc * float(i) / float(strip) if strip > 1 else 0.0)
		n.advance(dt)
		if n is Animal:
			n.self_animate = false
		else:
			n.self_animate = false
	print("TRIS ", subject_kind, " ", tris)
	_camera(_arg("cam", "three"), strip)

func _size() -> float:
	match subject_kind:
		"ranger": return 1.1
		"fawn": return 1.0
		"fox": return 0.95
		"rabbit": return 0.5
		"owl": return 0.5
	return 1.0

func _camera(view: String, strip: int) -> void:
	var c := Camera3D.new()
	add_child(c)
	var s := _size()
	var focus := Vector3(0, 0.45, 0) * s
	if subject_kind == "ranger":
		focus = Vector3(0, 0.95, 0)
	elif subject_kind == "rabbit":
		focus = Vector3(0, 0.16, 0)
	elif subject_kind == "owl":
		focus = Vector3(0, 0.26, 0)
	var dist := float(_arg("dist", str(2.2 * s if subject_kind != "ranger" else 4.2)))
	if strip > 1:
		dist = s * strip * 0.95 + 0.8
	c.fov = 35.0
	var dir := Vector3(0.7, 0.18, 1.0)
	match view:
		"side": dir = Vector3(1.0, 0.1, 0.0)
		"front": dir = Vector3(0.0, 0.12, 1.0)
		"back": dir = Vector3(-0.4, 0.3, -1.0)
		"top": dir = Vector3(0.2, 1.4, 0.4)
		"face":
			dir = Vector3(0.45, 0.12, 1.0)
			dist = 0.7 * s
			if subject_kind == "ranger":
				focus = Vector3(0, 1.5, 0)
				dist = 1.0
			elif subject_kind == "fawn":
				focus = Vector3(0, 0.82, 0.32)
			elif subject_kind == "fox":
				focus = Vector3(0, 0.44, 0.33)
			elif subject_kind == "rabbit":
				focus = Vector3(0, 0.2, 0.1)
				dist = 0.45
			elif subject_kind == "owl":
				focus = Vector3(0, 0.38, 0.06)
				dist = 0.6
	if strip > 1:
		dir = Vector3(0.0, 0.08, 1.0) if view != "side" else Vector3(0.0, 0.08, 1.0)
		for ch in get_children():
			if ch is Animal or ch is RangerModel:
				ch.rotation.y = PI * 0.5
	c.position = focus + dir.normalized() * dist
	c.look_at(focus)
