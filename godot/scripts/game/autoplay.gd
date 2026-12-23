class_name Autoplay
extends Node
# `-- --autoplay [--phase=start|tracking|found|carry|rehab|release|summary]`
# Scripted ranger that plays the whole rescue so each phase can be screenshotted. Stops (idles) once the goal phase is reached.

var main: Node
var goal := "summary"
var done := false
var cool := 0.0
var rehab_toggle := false
var hold := 0.0

func _process(dt: float) -> void:
	if main == null or done:
		return
	cool = maxf(0.0, cool - dt)
	var r: RescueSystem = main.rescue
	var me: Vector2 = main.rp()
	main.auto_dir = Vector3.ZERO
	main.auto_sprint = true
	main.time_mult = 1.0
	if goal == "start":
		_stop()
		return
	if main.busy or main.hud.modal_open and r.phase != "assessed":
		return
	match r.phase:
		"reported":
			pass
		"tracking":
			var n: Variant = r.next_clue()
			if goal == "tracking" and r.clues_found() >= 1:
				_stop()
			elif n != null:
				_go(n.pos, 0.5)
		"found":
			if goal == "found" and main.fawn_dist() < 6.5:
				hold += dt
				if hold > 0.8:
					_stop()
				return
			_go(r.animal.pos, 3.0)
			if main.fawn_dist() < 6.0 and cool <= 0.0:
				main.do_primary()
				cool = 0.5
		"assessed":
			if main.fawn_dist() > 3.6:
				_go(r.animal.pos, 3.0)
			elif not main.hud.modal_open and cool <= 0.0:
				main.do_primary()
				cool = 0.5
			elif main.hud.modal_open:
				main.hud.approach_panel.visible = false
				main.hud.modal_open = false
				main.choose_approach("quiet")
		"handled":
			if main.fawn_dist() > 2.5:
				_go(r.animal.pos, 1.8)
			elif cool <= 0.0:
				main.do_primary()
				cool = 0.5
		"transport":
			if goal == "carry" and main.pen_dist() < 16.0:
				_stop()
				return
			_go(main.pen2(), 2.5)
			if main.pen_dist() < 3.5 and cool <= 0.0:
				main.do_primary()
				cool = 0.5
		"rehab":
			if r.can_release():
				if cool <= 0.0:
					main.do_primary()
					cool = 0.5
			else:
				if main.pen_dist() > 4.0:
					_go(main.pen2(), 3.0)
				elif goal == "rehab" and r.feeds >= 1 and r.treats >= 1:
					hold += dt
					if hold > 1.2:
						_stop()
				elif cool <= 0.0:
					if rehab_toggle:
						main.do_secondary()
					else:
						main.do_primary()
					rehab_toggle = not rehab_toggle
					cool = 0.4
				main.time_mult = 40.0 if goal != "rehab" else 1.0
		"released":
			hold += dt
			if goal == "release" and hold > 1.6:
				_stop()
			elif goal == "summary" and main.summary_shown:
				_stop()
		"lost":
			_stop()

var _last := Vector3.ZERO
var _stuck := 0.0
func _go(p: Vector2, stop: float) -> void:
	var to := Vector3(p.x - main.ranger.position.x, 0, p.y - main.ranger.position.z)
	if to.length() > stop:
		main.auto_dir = to.normalized()
		# the scripted ranger cannot path-find around the creek: if it stops making progress, hop it ahead (screenshots only)
		_stuck = _stuck + 0.1 if main.ranger.position.distance_to(_last) < 0.05 else 0.0
		_last = main.ranger.position
		if _stuck > 2.0:
			_stuck = 0.0
			var np: Vector3 = main.ranger.position + to.normalized() * 5.0
			main.ranger.position = Vector3(np.x, main.world.height_at(np.x, np.z), np.z)

func _stop() -> void:
	main.auto_dir = Vector3.ZERO
	main.time_mult = 1.0
	done = true
	print("AUTOPLAY reached ", goal, " phase=", main.rescue.phase)
