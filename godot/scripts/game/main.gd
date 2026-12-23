extends Node3D
# Gameplay root: builds the world, ranger, animals, camera, HUD and drives the rescue loop.

const WALK := 3.6
const RUN := 6.4
const HOURS_PER_SEC := 1.0 / 90.0   # one game hour per 90 real seconds
const ACTION_DUR := {"assess": 1.8, "handle": 2.2, "pickup": 1.4, "place": 1.4, "feed": 1.2, "treat": 1.5, "release": 1.5}
const ACTION_LABEL := {"assess": "Assessing", "handle": "Securing", "pickup": "Lifting", "place": "Placing", "feed": "Feeding", "treat": "Treating", "release": "Releasing"}

var args: PackedStringArray
var mobile := false
var world: ReserveWorld
var ranger: RangerModel
var fawn: Animal
var wild: Array = []          # [Wander]
var rig: CameraRig
var hud: Hud
var rescue: RescueSystem
var seed_value := 11
var hour := 7.5
var day := 1
var time_mult := 1.0
var stamina := 100.0
var sprint_lock := false
var carrying := false
var heading := 0.0
var busy := false
var busy_kind := ""
var busy_t := 0.0
var busy_data := ""
var cd_feed := 0.0
var cd_treat := 0.0
var eat_t := 0.0
var released_t := -1.0
var release_target := Vector3.ZERO
var summary_shown := false
var auto_dir := Vector3.ZERO     # set by Autoplay: world-space movement request
var auto_sprint := false
var vignette_now := 0.0
var step_acc := 0.0
var clock_acc := 0.0
var start_t := 0.0
var radio_done := false
var beacons: Array = []
var goal_beacon: Node3D
var pulse := 0.0
var pool: Array = []
var pool_i := 0
var mouse_orbit := false

func _ready() -> void:
	args = OS.get_cmdline_user_args()
	mobile = args.has("--mobile") or DisplayServer.is_touchscreen_available()
	for a in args:
		if a.begins_with("--seed="):
			seed_value = int(a.substr(7))
	_fit_ui_scale()
	get_window().size_changed.connect(_fit_ui_scale)
	world = ReserveWorld.new()
	add_child(world)
	world.build(7)
	var sp: Dictionary = world.spawn
	ranger = RangerModel.new()
	add_child(ranger)
	ranger.position = Vector3(sp.ranger.x, world.height_at(sp.ranger.x, sp.ranger.z), sp.ranger.z)
	fawn = AnimalFactory.create("fawn")
	add_child(fawn)
	fawn.position = Vector3(sp.clearing.x, world.height_at(sp.clearing.x, sp.clearing.z), sp.clearing.z)
	fawn.mood = "injured"
	fawn.visible = false
	var fox := AnimalFactory.create("fox")
	add_child(fox)
	var rabbit := AnimalFactory.create("rabbit")
	add_child(rabbit)
	var wf := Wander.new(fox, world, sp.fox, 3)
	wf.radius = 9.0
	wf.flee_dist = 7.0
	wf.run_speed = 6.0
	var wr := Wander.new(rabbit, world, sp.rabbit, 5)
	wr.radius = 5.0
	wr.flee_dist = 5.5
	wr.walk_speed = 0.8
	wr.run_speed = 5.6
	wild = [wf, wr]
	for w in wild:
		w.startled.connect(_on_startled)
	rescue = RescueSystem.new(seed_value)
	rescue.setup(sp.clues, Vector2(sp.clearing.x, sp.clearing.z))
	rescue.bounds = sp.bounds
	rig = CameraRig.new()
	add_child(rig)
	rig.world = world
	rig.target = ranger
	var first: Vector3 = sp.clues[0]
	var f := Vector3(first.x - ranger.position.x, 0, first.z - ranger.position.z).normalized()
	rig.yaw = atan2(-f.x, -f.z) + 0.55   # start off-axis and a little higher so the hut roof never fills the frame
	rig.pitch = 0.8
	rig.dist = 10.5
	rig.snap()
	_make_pool()
	_make_beacons()
	hud = Hud.new()
	add_child(hud)
	hud.setup(mobile)
	hud.primary_pressed.connect(do_primary)
	hud.secondary_pressed.connect(do_secondary)
	hud.approach_chosen.connect(choose_approach)
	hud.pause_toggled.connect(func(p): get_tree().paused = p)
	hud.restart_requested.connect(_restart)
	if hud.touch:
		hud.touch.orbit.connect(rig.orbit)
		hud.touch.zoom.connect(rig.zoom_by)
	world.set_time_of_day(hour)
	if args.has("--autoplay"):
		var ap := Autoplay.new()
		ap.main = self
		for a in args:
			if a.begins_with("--phase="):
				ap.goal = a.substr(8)
		add_child(ap)
		autoplay_node = ap
		autoplay_on = true
	_refresh_beacons()

func _fit_ui_scale() -> void:
	var win := get_window()
	var sz := Vector2(win.size)
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	if minf(sz.x, sz.y) < 600.0:
		if sz.x < sz.y:
			win.content_scale_size = Vector2i(400, int(400.0 * sz.y / sz.x))
		else:
			win.content_scale_size = Vector2i(int(460.0 * sz.x / sz.y), 460)
	else:
		win.content_scale_size = Vector2i(1280, 720)

func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

# ------------------------------------------------------------------ fx
func _make_pool() -> void:
	for i in 5:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.emitting = false
		p.amount = 7
		p.lifetime = 0.9
		p.explosiveness = 0.95
		p.direction = Vector3.UP
		p.spread = 65.0
		p.initial_velocity_min = 0.8
		p.initial_velocity_max = 2.4
		p.gravity = Vector3(0, -4.5, 0)
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.5
		var m := SphereMesh.new()
		m.radius = 0.06
		m.height = 0.12
		m.radial_segments = 6
		m.rings = 3
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		m.material = mat
		p.mesh = m
		add_child(p)
		pool.append(p)

func burst(pos: Vector3, col: Color, n: int = 7) -> void:
	var p: CPUParticles3D = pool[pool_i]
	pool_i = (pool_i + 1) % pool.size()
	p.position = pos
	p.color = col
	p.amount = n
	p.restart()
	p.emitting = true

func _on_startled(pos: Vector3) -> void:
	burst(pos + Vector3(0, 0.2, 0), Color("7E9A46"), 12)
	if ranger.position.distance_to(pos) < 12.0:
		hud.toast("Rustle in the undergrowth.", "info")

func _beacon_mat(col: Color, a: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(col.r, col.g, col.b, a)
	m.no_depth_test = false
	return m

func _new_beacon(col: Color) -> Node3D:
	var n := Node3D.new()
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.95
	tm.outer_radius = 1.2
	tm.rings = 24
	tm.ring_segments = 8
	ring.mesh = tm
	ring.material_override = _beacon_mat(col, 0.9)
	ring.position.y = 0.15
	ring.name = "ring"
	n.add_child(ring)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.7
	cm.bottom_radius = 1.0
	cm.height = 8.0
	cm.radial_segments = 16
	cm.rings = 1
	beam.mesh = cm
	beam.material_override = _beacon_mat(col, 0.13)
	beam.position.y = 4.0
	n.add_child(beam)
	var arrow := MeshInstance3D.new()
	var am := CylinderMesh.new()
	am.top_radius = 0.0
	am.bottom_radius = 0.38
	am.height = 0.8
	am.radial_segments = 8
	am.rings = 1
	arrow.mesh = am
	arrow.material_override = _beacon_mat(col.lightened(0.3), 0.95)
	arrow.rotation.x = PI
	arrow.name = "arrow"
	n.add_child(arrow)
	n.visible = false
	add_child(n)
	return n

func _make_beacons() -> void:
	for i in 3:
		beacons.append(_new_beacon(Pal.EMBER))
	goal_beacon = _new_beacon(Pal.TEAL)

func _refresh_beacons() -> void:
	var nxt: Variant = rescue.next_clue() if rescue.phase == "tracking" else null
	for i in beacons.size():
		var b: Node3D = beacons[i]
		if rescue.phase == "tracking" and i < rescue.clues.size() and not rescue.clues[i].found:
			var c: Vector2 = rescue.clues[i].pos
			b.position = Vector3(c.x, world.height_at(c.x, c.y), c.y)
			b.visible = true
			b.set_meta("main", nxt != null and is_same(nxt, rescue.clues[i]))
		else:
			b.visible = false
	var show_goal := rescue.phase == "transport"
	goal_beacon.visible = show_goal
	if show_goal:
		var pn: Vector3 = world.spawn.pen
		goal_beacon.position = Vector3(pn.x, world.height_at(pn.x, pn.z), pn.z)

func _animate_beacons(dt: float) -> void:
	pulse += dt
	var all: Array = beacons.duplicate()
	all.append(goal_beacon)
	for b: Node3D in all:
		if not b.visible:
			continue
		var main_one: bool = b.get_meta("main", true)
		var s := (1.0 + 0.08 * sin(pulse * 3.0)) * (1.0 if main_one else 0.6)
		var ring: Node3D = b.get_node("ring")
		ring.scale = Vector3(s, 1.0, s)
		var arrow: Node3D = b.get_node("arrow")
		arrow.position.y = 3.4 + 0.3 * sin(pulse * 2.4)
		arrow.rotation.y = pulse * 1.5
		arrow.visible = main_one

# ------------------------------------------------------------------ helpers
func rp() -> Vector2:
	return Vector2(ranger.position.x, ranger.position.z)

func pen2() -> Vector2:
	return Vector2(world.spawn.pen.x, world.spawn.pen.z)

func fawn_dist() -> float:
	return rescue.animal.pos.distance_to(rp())

func pen_dist() -> float:
	return pen2().distance_to(rp())

# ------------------------------------------------------------------ input
func _unhandled_input(e: InputEvent) -> void:
	if hud.modal_open:
		return
	if e is InputEventMouseMotion and (e.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)) != 0 and not mobile:
		rig.orbit(e.relative)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			rig.zoom_by(-0.9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			rig.zoom_by(0.9)
	elif e is InputEventPanGesture:
		rig.zoom_by(e.delta.y)
	elif e is InputEventMagnifyGesture:
		rig.zoom_by((1.0 - e.factor) * 6.0)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.is_action("interact"):
			do_primary()
		elif e.keycode == KEY_F:
			do_secondary()

# ------------------------------------------------------------------ main loop
var autoplay_on := false
var autoplay_node: Node = null
var _sub := false
func _process(delta: float) -> void:
	# Autoplay on slow software GL: run several fixed 0.1 s simulation steps per rendered frame.
	if autoplay_on and not _sub:
		_sub = true
		for i in 6:
			_process(0.1)
			if autoplay_node != null:
				autoplay_node._process(0.1)
		_sub = false
		return
	var dt := minf(delta, 0.1)
	var sdt := dt * time_mult
	if not radio_done:
		start_t += dt
		if start_t > 0.8:
			radio_done = true
			hud.toast("Radio: injured fawn reported near the old clearing. Deep leg wound, separated from her mother.", "info")
			rescue.accept()
			_refresh_beacons()
	hour += sdt * HOURS_PER_SEC
	if hour >= 24.0:
		hour -= 24.0
		day += 1
	rescue.tick(sdt * HOURS_PER_SEC * 60.0)
	clock_acc += dt
	if clock_acc > 0.5:
		clock_acc = 0.0
		world.set_time_of_day(hour)
	if rescue.phase == "lost" and not summary_shown:
		summary_shown = true
		hud.show_summary({"lost": true, "message": rescue.log[0] if rescue.log.size() > 0 else "The fawn could not be saved.", "rows": []})
	_update_player(dt)
	_update_busy(dt)
	_update_animals(dt)
	_check_progress()
	_update_vignette(dt)
	_animate_beacons(dt)
	rig.update(dt)
	_update_hud()

func _update_player(dt: float) -> void:
	var dir := Vector3.ZERO
	var sprint := false
	var allow := not busy and not hud.modal_open and rescue.phase != "lost" and released_t < 0.0 or (released_t >= 0.0 and not hud.modal_open)
	if busy or hud.modal_open:
		allow = false
	if allow:
		if auto_dir != Vector3.ZERO:
			dir = auto_dir
			sprint = auto_sprint
		else:
			var v := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
			if hud.touch:
				v += Vector2(hud.touch.move.x, -hud.touch.move.y)
				if hud.touch.move.length() > 0.93:
					sprint = true
			if v.length() > 1.0:
				v = v.normalized()
			var fwd := Vector3(-sin(rig.yaw), 0, -cos(rig.yaw))
			var right := Vector3(cos(rig.yaw), 0, -sin(rig.yaw))
			dir = right * v.x + fwd * v.y
			sprint = sprint or Input.is_key_pressed(KEY_SHIFT)
	var mag := minf(dir.length(), 1.0)
	var spd := 0.0
	if mag > 0.05:
		if sprint and stamina > 0.0 and not sprint_lock:
			spd = RUN
			stamina = maxf(0.0, stamina - 22.0 * dt)
			if stamina <= 0.0:
				sprint_lock = true
		else:
			spd = WALK
			stamina = minf(100.0, stamina + 10.0 * dt)
		spd *= mag * (0.85 if carrying else 1.0)
		var step := dir.normalized() * spd * dt
		var np := ranger.position + step
		var b: Rect2 = world.spawn.bounds.grow(-2.0)
		if world.water_at(np.x, np.z):
			var tx := ranger.position + Vector3(step.x, 0, 0)
			var tz := ranger.position + Vector3(0, 0, step.z)
			if not world.water_at(tx.x, tx.z):
				np = tx
			elif not world.water_at(tz.x, tz.z):
				np = tz
			else:
				np = ranger.position
		np.x = clampf(np.x, b.position.x, b.end.x)
		np.z = clampf(np.z, b.position.y, b.end.y)
		ranger.position = Vector3(np.x, world.height_at(np.x, np.z), np.z)
		heading = lerp_angle(heading, atan2(dir.x, dir.z), 1.0 - exp(-12.0 * dt))
		step_acc += spd * dt
		if step_acc > 1.6:
			step_acc = 0.0
			burst(ranger.position + Vector3(0, 0.08, 0), Color(0.66, 0.55, 0.38) if spd < RUN * 0.8 else Color(0.7, 0.6, 0.4), 4 if spd < RUN * 0.8 else 7)
	else:
		stamina = minf(100.0, stamina + 16.0 * dt)
		ranger.position.y = world.height_at(ranger.position.x, ranger.position.z)
	if sprint_lock and stamina > 25.0:
		sprint_lock = false
	if busy and rescue.phase != "transport":
		var to := Vector3(rescue.animal.pos.x - ranger.position.x, 0, rescue.animal.pos.y - ranger.position.z)
		if busy_kind in ["assess", "handle", "pickup", "feed", "treat"] and to.length() > 0.3:
			heading = lerp_angle(heading, atan2(to.x, to.z), 1.0 - exp(-8.0 * dt))
	ranger.rotation.y = heading
	ranger.set_speed(spd)
	ranger.process_anim(dt)

func _update_animals(dt: float) -> void:
	for w: Wander in wild:
		w.update(dt, ranger.position)
		w.animal.process_anim(dt)
	# fawn
	var ph := rescue.phase
	fawn.visible = not rescue.animal.hidden and ph != "reported" and ph != "tracking" or (released_t >= 0.0 and released_t < 14.0)
	if ph == "lost":
		fawn.visible = false
	if released_t >= 0.0:
		released_t += dt
		var to := Vector3(release_target.x - fawn.position.x, 0, release_target.z - fawn.position.z)
		if to.length() > 1.0 and released_t < 14.0:
			var spd := 2.6 if released_t < 1.6 else 5.2
			fawn.mood = "walk" if released_t < 1.6 else "run"
			var d := to.normalized()
			var np := fawn.position + d * spd * dt
			fawn.position = Vector3(np.x, world.height_at(np.x, np.z), np.z)
			fawn.face(d)
			fawn.set_speed(spd)
		if released_t > 3.2 and not summary_shown:
			summary_shown = true
			_show_summary()
	elif not carrying:
		var ap: Vector2 = rescue.animal.pos
		fawn.position = Vector3(ap.x, world.height_at(ap.x, ap.y), ap.y)
		match ph:
			"found", "assessed":
				fawn.mood = "alert" if fawn_dist() < 9.0 and ph == "found" else "injured"
				var to2 := ranger.position - fawn.position
				to2.y = 0
				if fawn_dist() < 12.0:
					fawn.face(to2)
			"handled":
				fawn.mood = "rest"
			"rehab":
				eat_t = maxf(0.0, eat_t - dt)
				if eat_t > 0.0:
					fawn.mood = "eat"
				elif rescue.animal.stress > 55.0:
					fawn.mood = "alert"
				elif rescue.animal.health >= 70.0:
					fawn.mood = "graze" if fmod(hour * 60.0, 3.0) < 1.5 else "idle"
				else:
					fawn.mood = "rest"
	else:
		fawn.mood = "rest"
	if fawn.visible:
		fawn.process_anim(dt)

func _check_progress() -> void:
	if rescue.phase != "tracking":
		return
	for ev in rescue.visit(rp()):
		if ev.type == "clue":
			var left := rescue.clues.size() - rescue.clues_found()
			hud.toast("Found %s. %s" % [ev.kind, "The trail leads on." if left > 0 else ""], "good")
			burst(ranger.position + Vector3(0, 0.3, 0), Pal.SUN, 10)
		elif ev.type == "found":
			hud.toast("There she is. Move in slowly and assess her.", "good")
			fawn.mood = "alert"
	_refresh_beacons()

func _update_vignette(dt: float) -> void:
	var target := 0.0
	if rescue.phase in ["found", "assessed", "handled", "transport"] and fawn.visible and fawn_dist() < 12.0:
		target = clampf((rescue.animal.stress - 45.0) / 55.0, 0.0, 1.0) * 0.55
	if busy and busy_kind == "handle" and busy_data == "net":
		target += 0.3
	if stamina < 18.0:
		target += 0.25
	vignette_now = lerpf(vignette_now, target, 1.0 - exp(-3.0 * dt))
	hud.set_vignette(vignette_now)

# ------------------------------------------------------------------ actions
func _update_busy(dt: float) -> void:
	cd_feed = maxf(0.0, cd_feed - dt)
	cd_treat = maxf(0.0, cd_treat - dt)
	if not busy:
		return
	busy_t += dt
	if busy_t >= ACTION_DUR[busy_kind]:
		busy = false
		ranger.kneel(false)
		_finish(busy_kind, busy_data)

func start_timed(kind: String, data: String = "") -> void:
	if busy:
		return
	busy = true
	busy_kind = kind
	busy_data = data
	busy_t = 0.0
	if kind != "release" and not (kind == "place"):
		ranger.kneel(true)
	elif kind == "place":
		ranger.kneel(true)

func in_rehab_zone() -> bool:
	return pen_dist() < 6.5

func do_primary() -> void:
	if busy or hud.modal_open:
		return
	var a := _actions()
	if a[0].is_empty() or not a[0].enabled:
		if not a[0].is_empty() and a[0].get("why", "") != "":
			hud.toast(a[0].why, "bad")
		return
	match rescue.phase:
		"found":
			start_timed("assess")
		"assessed":
			var opts: Array = []
			for k in ["quiet", "net", "sedate"]:
				var d: Dictionary = RescueSystem.APPROACHES[k]
				opts.append({"id": k, "label": d.label, "blurb": d.blurb, "chance": rescue.chance_for(k)})
			hud.show_approach(opts)
		"handled":
			start_timed("pickup")
		"transport":
			start_timed("place")
		"rehab":
			if rescue.can_release():
				start_timed("release")
			else:
				start_timed("feed")

func do_secondary() -> void:
	if busy or hud.modal_open:
		return
	if rescue.phase == "rehab" and not rescue.can_release() and cd_treat <= 0.0 and in_rehab_zone():
		start_timed("treat")

func choose_approach(id: String) -> void:
	if rescue.phase == "assessed" and not busy:
		start_timed("handle", id)

func _finish(kind: String, data: String) -> void:
	var res: Dictionary = {}
	match kind:
		"assess":
			res = rescue.assess(rp())
			hud.toast(res.message, "good" if res.ok else "bad")
		"handle":
			res = rescue.handle(data, rp())
			if res.get("escaped", false):
				_fix_water_pos()
				fawn.mood = "run"
				burst(fawn.position + Vector3(0, 0.3, 0), Color("7E9A46"), 14)
				hud.toast(res.message, "bad")
				_refresh_beacons()
			else:
				hud.toast(res.message, "good" if res.ok else "bad")
		"pickup":
			res = rescue.pickup(rp())
			if res.ok:
				carrying = true
				ranger.set_carrying(true)
				fawn.reparent(ranger, false)
				fawn.position = Vector3(0, 1.1, 0.45)
				fawn.rotation = Vector3.ZERO
				fawn.mood = "rest"
				_refresh_beacons()
			hud.toast(res.message, "good" if res.ok else "bad")
		"place":
			res = rescue.deliver(rp(), pen2())
			if res.ok:
				carrying = false
				ranger.set_carrying(false)
				fawn.reparent(self, false)
				var pp: Vector2 = rescue.animal.pos
				fawn.position = Vector3(pp.x, world.height_at(pp.x, pp.y), pp.y)
				fawn.rotation = Vector3.ZERO
				fawn.mood = "rest"
				_refresh_beacons()
				burst(fawn.position + Vector3(0, 0.3, 0), Pal.SUN, 10)
			hud.toast(res.message, "good" if res.ok else "bad")
		"feed":
			res = rescue.feed()
			cd_feed = 4.0
			eat_t = 2.4
			hud.toast("%s drinks and eats. Trust grows." % rescue.animal.name, "good")
		"treat":
			res = rescue.treat()
			cd_treat = 5.0
			hud.toast("Wound cleaned and dressed. Stress eases.", "good")
		"release":
			res = rescue.release()
			if res.ok:
				released_t = 0.0
				var pn: Vector3 = world.spawn.pen
				var cl: Vector3 = world.spawn.clearing
				var away := Vector3(cl.x - pn.x, 0, cl.z - pn.z).normalized()
				release_target = pn + away * 45.0
				var b: Rect2 = world.spawn.bounds.grow(-1.0)
				release_target.x = clampf(release_target.x, b.position.x, b.end.x)
				release_target.z = clampf(release_target.z, b.position.y, b.end.y)
				hud.toast("%s is free. Go well." % rescue.animal.name, "good")
				burst(fawn.position + Vector3(0, 0.4, 0), Pal.SUN, 16)
			else:
				hud.toast(res.message, "bad")

func _fix_water_pos() -> void:
	var p: Vector2 = rescue.animal.pos
	var tries := 0
	while world.water_at(p.x, p.y) and tries < 8:
		p = p.lerp(rp(), 0.25)
		tries += 1
	rescue.animal.pos = p

func _show_summary() -> void:
	var mins := int(rescue.minutes)
	hud.show_summary({"outcome": rescue.outcome, "lost": false,
		"message": "%s recovered and returned to the woods. Thank you, ranger." % rescue.animal.name,
		"rows": [["Score", str(rescue.score)], ["Time", "%dh %02dm" % [mins / 60, mins % 60]], ["Attempts", str(rescue.attempts)],
			["Funds", "+%d" % rescue.funds], ["Reputation", str(rescue.reputation)]]})

# Returns [primary, secondary] dictionaries (empty = hidden).
func _actions() -> Array:
	var p: Dictionary = {}
	var s: Dictionary = {}
	if busy:
		p = {"label": ACTION_LABEL[busy_kind], "icon": "hand", "enabled": false, "progress": clampf(busy_t / ACTION_DUR[busy_kind], 0.0, 1.0)}
		return [p, s]
	var d := fawn_dist()
	match rescue.phase:
		"found":
			p = {"label": "Assess", "icon": "paw", "enabled": d <= RescueSystem.ASSESS_RANGE, "why": "Move closer to assess."}
		"assessed":
			p = {"label": "Stabilise", "icon": "hand", "enabled": d <= RescueSystem.HANDLE_RANGE, "why": "Get closer to approach her."}
		"handled":
			p = {"label": "Pick up", "icon": "carry", "enabled": d <= RescueSystem.PICKUP_RANGE, "why": "Move closer to lift her."}
		"transport":
			p = {"label": "Place in pen", "icon": "flag", "enabled": pen_dist() <= RescueSystem.PEN_RANGE, "why": "Carry her to the pen first."}
		"rehab":
			if rescue.can_release():
				p = {"label": "Release", "icon": "leaf", "enabled": in_rehab_zone(), "why": "Return to the pen."}
			else:
				p = {"label": "Feed", "icon": "drop", "enabled": cd_feed <= 0.0 and in_rehab_zone(), "why": "Stay by the pen."}
				s = {"label": "Treat", "icon": "needle", "enabled": cd_treat <= 0.0 and in_rehab_zone(), "key": "F"}
	return [p, s]

# ------------------------------------------------------------------ HUD feed
func _hint_text() -> String:
	var act := "tap the round button" if mobile else "press E"
	match rescue.phase:
		"tracking":
			return "Follow the glowing beacon to the next clue."
		"found":
			return "Get within 7 m of her, then %s to assess." % act
		"assessed":
			return "Move within 4 m, then %s to choose an approach." % act
		"handled":
			return "She is calm. %s to pick her up." % act.capitalize()
		"transport":
			return "Carry her to the rehab pen by the hut, then %s." % act
		"rehab":
			if rescue.can_release():
				return "She is strong again. %s to release her." % act.capitalize()
			return "Feed and treat her to speed recovery."
	return ""

func _update_hud() -> void:
	hud.set_status(day, hour, "clear", stamina, rescue.reputation)
	hud.set_hint(_hint_text() if not hud.modal_open else "")
	var a := _actions()
	hud.set_actions(a[0], a[1])
	# objective
	var step := 0
	var title := ""
	var detail := ""
	var target: Variant = null
	var ph := rescue.phase
	var an: Dictionary = rescue.animal
	match ph:
		"reported":
			title = "Listen for the radio"
		"tracking":
			step = 1 if rescue.clues_found() >= 2 else 0
			title = "Follow the trail"
			var nc: Variant = rescue.next_clue()
			if nc != null:
				target = nc.pos
				detail = "Clue %d of %d: look for %s." % [rescue.clues_found() + 1, rescue.clues.size(), nc.kind]
		"found":
			step = 2
			title = "Assess the fawn"
			detail = "Get within 7 m and check her condition."
			target = an.pos
		"assessed":
			step = 3
			title = "Secure %s" % an.name
			detail = "Move within 4 m and choose an approach."
			target = an.pos
		"handled":
			step = 4
			title = "Pick her up"
			detail = "She is calm. Lift her gently."
			target = an.pos
		"transport":
			step = 4
			title = "Carry her to the pen"
			detail = "The rehab pen is beside the hut."
			target = pen2()
		"rehab":
			step = 6 if rescue.can_release() else 5
			title = "Release %s" % an.name if rescue.can_release() else "Nurse her back to health"
			detail = "Ready to go home." if rescue.can_release() else "Recovery %d%%  |  keep feeding and treating." % int(100.0 - rescue.rehab_left / RescueSystem.REHAB_MINUTES * 100.0)
			target = pen2()
		"released":
			step = 7
			title = "Rescue complete"
		"lost":
			step = 0
			title = "Case lost"
	var dtxt := ""
	var ang := 0.0
	if target != null and not busy:
		var v: Vector2 = target
		var dx := v.x - ranger.position.x
		var dz := v.y - ranger.position.z
		ang = atan2(dx, -dz) + rig.yaw
		dtxt = "%d m" % int(Vector2(dx, dz).length())
	hud.set_objective(step, title, detail, dtxt, ang, target != null)
	# inspection
	hud.show_inspect(_inspect_data())

func _inspect_data() -> Dictionary:
	if hud.modal_open:
		return {}
	var an: Dictionary = rescue.animal
	var ph := rescue.phase
	if fawn.visible and ph in ["found", "assessed", "handled", "transport", "rehab"] and (fawn_dist() < 9.0 or carrying or ph == "rehab" and in_rehab_zone()):
		var mood := "Frightened"
		var h: float = an.health
		match ph:
			"handled": mood = "Calmer"
			"transport": mood = "Held close"
			"rehab":
				mood = "Eating" if eat_t > 0.0 else ("Anxious" if an.stress > 55.0 else ("Bright" if h >= 70.0 else "Resting"))
			_: mood = "Alert" if fawn.mood == "alert" else "Frightened"
		var cond := "Critical: weak and trembling." if h < 35.0 else ("Weak but stable. Deep laceration on the rear leg." if h < 55.0 else ("Improving. Wound is healing cleanly." if h < 75.0 else "Strong and curious."))
		var acts := ""
		match ph:
			"found": acts = "Actions: Assess"
			"assessed": acts = "Actions: Stabilise (quiet, net or sedate)"
			"handled": acts = "Actions: Pick up"
			"transport": acts = "Actions: Place in pen"
			"rehab": acts = "Actions: Release" if rescue.can_release() else "Actions: Feed, Treat"
		return {"name": an.name, "species": "White-tailed fawn", "mood": mood, "condition": cond, "actions": acts,
			"health": an.health, "hydration": an.hydration, "stress": an.stress, "trust": an.trust}
	var best: Wander = null
	var bd := 5.5
	for w: Wander in wild:
		var dd := w.animal.position.distance_to(ranger.position)
		if dd < bd:
			bd = dd
			best = w
	if best != null:
		var fox := best.animal.kind == "fox"
		var fleeing := best.state == "flee"
		return {"name": "Red fox" if fox else "Cottontail", "species": "Vulpes vulpes" if fox else "Sylvilagus floridanus",
			"mood": "Startled" if fleeing else ("Wary" if fox else "Nibbling"), "condition": "Healthy and wary. Best observed from a distance.", "actions": "",
			"health": 92.0, "hydration": 80.0, "stress": 70.0 if fleeing else 22.0, "trust": 4.0}
	return {}
