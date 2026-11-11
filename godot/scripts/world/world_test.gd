extends Node3D
# Test harness: ReserveWorld + free camera from user args.
# args: --cam x,y,z  --look x,y,z  (or --at hut|pen|clearing|bridge|overview)  --time h  --weather rain  --seed n  --fov f
var world: ReserveWorld
var cam := Camera3D.new()

func _arg(name: String, def: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(name)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else def

func _v(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _ready() -> void:
	world = ReserveWorld.new()
	add_child(world)
	var t0 := Time.get_ticks_msec()
	world.set_time_of_day(float(_arg("--time", "9")))
	world.set_weather(_arg("--weather", "clear"))
	world.build(int(_arg("--seed", "7")))
	print("BUILD ms ", Time.get_ticks_msec() - t0, " stats ", world.scatter.stats)
	print("SPAWN ", world.spawn)
	if OS.get_cmdline_user_args().has("--tris"):
		var tot := 0
		var big := ""
		for c in world.get_children():
			var tr := 0
			if c is MultiMeshInstance3D:
				var m: Mesh = c.multimesh.mesh
				tr = m.surface_get_array_len(0) / 3 * c.multimesh.instance_count
			elif c is MeshInstance3D:
				tr = (c.mesh.surface_get_array_index_len(0) if c.mesh.surface_get_array_index_len(0) > 0 else c.mesh.surface_get_array_len(0)) / 3
			elif c is Node3D:
				for cc in c.get_children():
					if cc is MeshInstance3D: tr += cc.mesh.surface_get_array_len(0) / 3
			tot += tr
			if tr > 5000: big += "%s=%dk " % [c.name, tr / 1000]
		print("TOTAL TRIS ", tot, " ", big)
	cam.fov = float(_arg("--fov", "62"))
	cam.far = 600.0
	add_child(cam)
	var at := _arg("--at", "")
	var eye := _v(_arg("--cam", "0,12,30"))
	var look := _v(_arg("--look", "0,0,0"))
	if at != "":
		var s: Dictionary = world.spawn
		var tgt: Vector3 = {"hut": s.hut, "pen": s.pen, "clearing": s.clearing, "bridge": Vector3(world.terrain.bridge.x, 0.5, world.terrain.bridge.y), "overview": Vector3.ZERO, "ranger": s.ranger}[at]
		look = tgt + Vector3(0, 1.2, 0)
		eye = tgt + _v(_arg("--off", "8,4,8"))
	eye.y = maxf(eye.y, world.height_at(eye.x, eye.z) + 0.6)
	cam.position = eye
	cam.look_at(look)
	cam.current = true
	await get_tree().create_timer(1.5).timeout
	var rs := RenderingServer
	print("RENDER draw_calls=", rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" prims=", rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		" objects=", rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), " fps=", Engine.get_frames_per_second())
