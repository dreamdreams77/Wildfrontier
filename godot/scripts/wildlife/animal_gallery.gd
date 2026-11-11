extends Node3D
# Gallery: the ranger and every animal side by side, each in a different mood, on a warm hazy stage.
# User args: --t seconds (animation time to advance before capture), --cam wide|low|far
const S = preload("res://scripts/wildlife/wild_sculpt.gd")

func _arg(name_s: String, def: String) -> String:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--" + name_s)
	return args[i + 1] if i >= 0 and i + 1 < args.size() else def

func _ready() -> void:
	WildStage.build(self, 12.0, Vector3(-36, 28, 0))
	var tt := float(_arg("t", "1.3"))
	var subjects: Array = []
	# ranger kneeling beside the injured fawn
	var r := RangerModel.new()
	r.position = Vector3(-1.75, 0, 0.1)
	r.rotation.y = deg_to_rad(65)
	r.kneel(true)
	add_child(r)
	subjects.append(r)
	var fawn := AnimalFactory.create("fawn", {"seed": 3, "injured": true})
	fawn.position = Vector3(-0.95, 0, 0.35)
	fawn.rotation.y = deg_to_rad(-60)
	add_child(fawn)
	subjects.append(fawn)
	# a healthy fawn walking behind
	var fawn2 := AnimalFactory.create("fawn", {"seed": 8, "mood": "walk", "scale": 1.1})
	fawn2.position = Vector3(-0.2, 0, -1.6)
	fawn2.rotation.y = deg_to_rad(80)
	add_child(fawn2)
	subjects.append(fawn2)
	var fox := AnimalFactory.create("fox", {"seed": 4, "mood": "alert"})
	fox.position = Vector3(0.55, 0, 0.3)
	fox.rotation.y = deg_to_rad(-25)
	add_child(fox)
	subjects.append(fox)
	var rab := AnimalFactory.create("rabbit", {"seed": 5, "mood": "eat"})
	rab.position = Vector3(1.45, 0, 0.6)
	rab.rotation.y = deg_to_rad(-50)
	add_child(rab)
	subjects.append(rab)
	var rab2 := AnimalFactory.create("rabbit", {"seed": 9, "mood": "alert"})
	rab2.position = Vector3(1.85, 0, 0.05)
	rab2.rotation.y = deg_to_rad(-15)
	add_child(rab2)
	subjects.append(rab2)
	# owl perched on a stump
	var stump := _stump()
	stump.position = Vector3(2.6, 0, -0.2)
	add_child(stump)
	var owl := AnimalFactory.create("owl", {"seed": 6, "mood": "idle"})
	owl.position = Vector3(2.6, 0.62, -0.2)
	owl.rotation.y = deg_to_rad(-20)
	add_child(owl)
	subjects.append(owl)
	var fox2 := AnimalFactory.create("fox", {"seed": 12, "mood": "rest"})
	fox2.position = Vector3(1.0, 0, -1.3)
	fox2.rotation.y = deg_to_rad(150)
	add_child(fox2)
	subjects.append(fox2)
	for i in subjects.size():
		subjects[i].advance(tt + i * 0.37)
		subjects[i].self_animate = false
	var c := Camera3D.new()
	add_child(c)
	c.fov = 34.0
	var focus := Vector3(0.35, 0.42, -0.1)
	match _arg("cam", "wide"):
		"high":
			c.position = focus + Vector3(0.2, 1.2, 6.6)
		"far":
			c.fov = 22.0
			c.position = Vector3(0.4, 2.0, 20.0)
			focus = Vector3(0.4, 0.4, 0)
		_:
			c.position = focus + Vector3(0.0, 0.3, 5.4)
	c.look_at(focus)

func _stump() -> Node3D:
	var n := Node3D.new()
	var bark := Pal.BARK
	var m := S.tube([Vector3(0, -0.05, 0), Vector3(0, 0.15, 0.0), Vector3(0, 0.45, 0.01), Vector3(0, 0.6, 0.0)],
		[Vector2(0.24, 0.23), Vector2(0.17, 0.16), Vector2(0.15, 0.15), Vector2(0.15, 0.145)], bark, 14, Vector3.FORWARD, 0.0, 0.0)
	m = S.deform(m, func(q): return q * Vector3(1.0 + 0.06 * sin(atan2(q.z, q.x) * 7.0), 1.0, 1.0 + 0.06 * sin(atan2(q.z, q.x) * 7.0)))
	var top := S.tube([Vector3(0, 0.58, 0), Vector3(0, 0.615, 0)], [Vector2(0.145, 0.14), Vector2(0.12, 0.115)], Color("C9A472"), 14, Vector3.FORWARD, 0.0, 0.0)
	top = S.paint(top, func(p, _n, c): return c.darkened(0.15) if fmod(Vector2(p.x, p.z).length() * 1000.0, 30.0) < 8.0 else c)
	S.mi(S.merge([m, top]), S.coat_mat(), n)
	return n
