class_name Widgets
# Custom-drawn HUD controls. Each redraws only when its data changes.

class IconRect extends Control:
	var icon := "paw":
		set(v):
			if v != icon:
				icon = v
				queue_redraw()
	var color := Pal.PLUM
	func _init(p_icon: String = "paw", sz: float = 24.0, col: Color = Pal.PLUM) -> void:
		icon = p_icon
		color = col
		custom_minimum_size = Vector2(sz, sz)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		Icons.draw(self, icon, size * 0.5, minf(size.x, size.y) * 0.45, color)

class Meter extends Control:
	var label := ""
	var value := 0.0
	var color := Pal.MOSS
	var shown := -1.0
	func _init(p_label: String, col: Color) -> void:
		label = p_label
		color = col
		custom_minimum_size = Vector2(120, 24)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_value(v: float) -> void:
		if absf(v - value) > 0.4:
			value = v
			queue_redraw()
	func _draw() -> void:
		var f := get_theme_default_font()
		var fs := get_theme_default_font_size() - 3
		UITheme.fill_rect(self, Rect2(Vector2.ZERO, size), Color(0.3, 0.2, 0.32, 0.18), 9)
		var w := maxf(0.0, (size.x - 4.0) * clampf(value / 100.0, 0.0, 1.0))
		if w > 2.0:
			UITheme.fill_rect(self, Rect2(2, 2, w, size.y - 4), color.lightened(0.3), 8)
		draw_string(f, Vector2(9, size.y * 0.5 + fs * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.INK)
		draw_string(f, Vector2(0, size.y * 0.5 + fs * 0.36), str(roundi(value)), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 9, fs, UITheme.INK)

class Compass extends Control:
	var angle := 0.0
	var active := false
	var dist_text := ""
	func _init(sz: float = 78.0) -> void:
		custom_minimum_size = Vector2(sz, sz)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_state(a: float, act: bool, txt: String) -> void:
		if absf(a - angle) > 0.02 or act != active or txt != dist_text:
			angle = a
			active = act
			dist_text = txt
			queue_redraw()
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		draw_circle(c, r, Color(Pal.PLUM, 0.92))
		draw_arc(c, r - 3.0, 0, TAU, 40, Color(Pal.SUN, 0.5), 2.0)
		var f := get_theme_default_font()
		draw_string(f, c + Vector2(-5, -r + 15), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(Pal.CREAM, 0.55))
		if active:
			var d := Vector2(sin(angle), -cos(angle))
			var n := Vector2(-d.y, d.x)
			var tip := c + d * (r - 8.0)
			var base := c - d * 4.0
			draw_colored_polygon(PackedVector2Array([tip, base + n * 10.0, c + d * 3.0, base - n * 10.0]), Pal.EMBER)
		draw_string(f, Vector2(0, c.y + r * 0.62), dist_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, Pal.CREAM)

class Stepper extends Control:
	var steps: Array = []
	var index := 0
	func _init(p_steps: Array) -> void:
		steps = p_steps
		custom_minimum_size = Vector2(120, 22)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_index(i: int) -> void:
		if i != index:
			index = i
			queue_redraw()
	func _draw() -> void:
		var n := steps.size()
		if n < 2:
			return
		var pad := 10.0
		var step_w := (size.x - pad * 2.0) / float(n - 1)
		var y := size.y * 0.5
		for i in n:
			var x := pad + step_w * i
			if i < n - 1:
				draw_line(Vector2(x, y), Vector2(x + step_w, y), Pal.MOSS if i < index else Color(Pal.PLUM, 0.25), 3.0)
		for i in n:
			var x2 := pad + step_w * i
			if i < index:
				draw_circle(Vector2(x2, y), 8.0, Pal.MOSS)
				Icons.draw(self, "check", Vector2(x2, y), 6.0, Pal.CREAM)
			elif i == index:
				draw_circle(Vector2(x2, y), 10.0, Color(Pal.EMBER, 0.35))
				draw_circle(Vector2(x2, y), 7.0, Pal.EMBER)
			else:
				draw_circle(Vector2(x2, y), 6.0, Color(Pal.PLUM, 0.25))

class ActionButton extends Control:
	signal pressed
	var label := ""
	var key_hint := ""
	var icon := "hand"
	var enabled := true
	var progress := -1.0
	var round_style := false
	var accent := Pal.EMBER
	var _last_fire := 0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
	func configure(lbl: String, ico: String, en: bool, key: String, prog: float) -> void:
		if lbl != label or ico != icon or en != enabled or key != key_hint or absf(prog - progress) > 0.01:
			label = lbl
			icon = ico
			enabled = en
			key_hint = key
			progress = prog
			queue_redraw()
	func _gui_input(e: InputEvent) -> void:
		var hit := false
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			hit = true
		elif e is InputEventScreenTouch and e.pressed:
			hit = true
		if hit and enabled and progress < 0.0:
			var t := Time.get_ticks_msec()
			if t - _last_fire > 250:
				_last_fire = t
				pressed.emit()
			accept_event()
	func fire() -> void:
		if enabled and progress < 0.0:
			pressed.emit()
	func _draw() -> void:
		var f := get_theme_default_font()
		var col := accent if enabled else Color(0.62, 0.56, 0.5, 0.9)
		var fs := get_theme_default_font_size()
		if round_style:
			var c := size * 0.5
			var r := minf(size.x, size.y) * 0.5 - 3.0
			draw_circle(c + Vector2(0, 3), r, Color(0, 0, 0, 0.22))
			draw_circle(c, r, Color(Pal.PLUM, 0.92))
			draw_circle(c, r - 5.0, col)
			Icons.draw(self, icon, c + Vector2(0, -r * 0.18), r * 0.38, Pal.CREAM if enabled else Color(1, 1, 1, 0.7))
			draw_string(f, Vector2(0, c.y + r * 0.62), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, maxi(11, fs - 5), Pal.CREAM if enabled else Color(1, 1, 1, 0.75))
			if progress >= 0.0:
				draw_arc(c, r - 1.0, -PI / 2.0, -PI / 2.0 + TAU * progress, 32, Pal.SUN, 5.0)
		else:
			var rect := Rect2(Vector2.ZERO, size)
			UITheme.fill_rect(self, Rect2(rect.position + Vector2(0, 3), rect.size), Color(0, 0, 0, 0.2), 22)
			UITheme.fill_rect(self, rect, Color(Pal.PLUM, 0.94), 22)
			UITheme.fill_rect(self, rect.grow(-4), col, 19)
			Icons.draw(self, icon, Vector2(30, size.y * 0.5), 11.0, Pal.CREAM)
			var tcol := Pal.CREAM if enabled else Color(1, 1, 1, 0.75)
			draw_string(f, Vector2(52, size.y * 0.5 + fs * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, size.x - 100, fs, tcol)
			if key_hint != "":
				UITheme.fill_rect(self, Rect2(size.x - 44, size.y * 0.5 - 13, 30, 26), Color(Pal.PLUM, 0.55), 7)
				draw_string(f, Vector2(size.x - 44, size.y * 0.5 + 6), key_hint, HORIZONTAL_ALIGNMENT_CENTER, 30, fs - 3, Pal.CREAM)
			if progress >= 0.0:
				UITheme.fill_rect(self, Rect2(14, size.y - 11, (size.x - 28) * progress, 5), Pal.SUN, 3)

class TouchControls extends Control:
	# Left virtual joystick, drag-to-orbit, two-finger pinch zoom. Action buttons are ActionButton nodes owned by the HUD.
	signal orbit(delta: Vector2)
	signal zoom(amount: float)
	var move := Vector2.ZERO
	var enabled := true
	var blockers: Array = []   # Controls whose rect swallows touches (buttons, modal panels)
	var _stick := -1
	var _base := Vector2.ZERO
	var _knob := Vector2.ZERO
	var _drag: Dictionary = {}
	var _pinch := 0.0
	const RADIUS := 64.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
	func _blocked(p: Vector2) -> bool:
		for b in blockers:
			if is_instance_valid(b) and b.is_visible_in_tree() and b.get_global_rect().has_point(p):
				return true
		return false
	func _input(e: InputEvent) -> void:
		if not enabled:
			return
		var vs := get_viewport_rect().size
		if e is InputEventScreenTouch:
			var p: Vector2 = e.position
			if e.pressed:
				if _blocked(p):
					return
				if _stick == -1 and p.x < vs.x * 0.5 and p.y > vs.y * 0.3:
					_stick = e.index
					_base = p
					_knob = p
					queue_redraw()
				else:
					_drag[e.index] = p
					_pinch = _pinch_dist()
			else:
				if e.index == _stick:
					_stick = -1
					move = Vector2.ZERO
					queue_redraw()
				_drag.erase(e.index)
				_pinch = _pinch_dist()
		elif e is InputEventScreenDrag:
			if e.index == _stick:
				var off: Vector2 = e.position - _base
				if off.length() > RADIUS:
					off = off.normalized() * RADIUS
				_knob = _base + off
				move = off / RADIUS
				queue_redraw()
			elif _drag.has(e.index):
				_drag[e.index] = e.position
				if _drag.size() >= 2:
					var d := _pinch_dist()
					if _pinch > 0.0:
						zoom.emit((_pinch - d) * 0.02)
					_pinch = d
				else:
					orbit.emit(e.relative)
	func _pinch_dist() -> float:
		if _drag.size() < 2:
			return 0.0
		var k := _drag.keys()
		return (_drag[k[0]] - _drag[k[1]]).length()
	func _draw() -> void:
		var vs := get_viewport_rect().size
		var b := _base if _stick != -1 else Vector2(RADIUS + 36.0, vs.y - RADIUS - 56.0)
		var k := _knob if _stick != -1 else b
		var a := 1.0 if _stick != -1 else 0.55
		draw_circle(b, RADIUS + 6.0, Color(Pal.PLUM, 0.28 * a))
		draw_arc(b, RADIUS + 6.0, 0, TAU, 40, Color(Pal.CREAM, 0.6 * a), 3.0)
		draw_circle(k, 30.0, Color(Pal.CREAM, 0.85 * a))
		draw_arc(k, 30.0, 0, TAU, 24, Color(Pal.PLUM, 0.7 * a), 3.0)
