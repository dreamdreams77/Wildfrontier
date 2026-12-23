class_name Hud
extends CanvasLayer
# Whole HUD built in code: top bar, objective stepper + compass, inspection panel, toasts, action buttons,
# approach dialog, pause/help overlay, summary card, stress vignette and touch controls.

signal primary_pressed
signal secondary_pressed
signal approach_chosen(id: String)
signal pause_toggled(paused: bool)
signal restart_requested
signal continue_requested

const STEPS := ["Track", "Find", "Assess", "Secure", "Carry", "Rehab", "Release"]
const VIGNETTE := "shader_type canvas_item;\nuniform float intensity = 0.0;\nuniform vec4 tint : source_color = vec4(0.45, 0.1, 0.28, 1.0);\nvoid fragment() { vec2 uv = UV - 0.5; float d = length(uv * vec2(1.0, 1.1)); COLOR = vec4(tint.rgb, smoothstep(0.3, 0.82, d) * intensity); }\n"

var mobile := false
var compact := false
var root: Control
var touch: Widgets.TouchControls
var vignette: ColorRect
var topbar: PanelContainer
var lbl_time: Label
var lbl_weather: Label
var ico_time: Widgets.IconRect
var ico_weather: Widgets.IconRect
var m_stamina: Widgets.Meter
var lbl_rep: Label
var btn_pause: Button
var objective: PanelContainer
var stepper: Widgets.Stepper
var lbl_title: Label
var lbl_detail: Label
var compass: Widgets.Compass
var inspect: PanelContainer
var ins_name: Label
var ins_species: Label
var ins_mood: Label
var ins_cond: Label
var ins_actions: Label
var ins_meters: Dictionary = {}
var stack: VBoxContainer
var hint_row: HBoxContainer
var hint_panel: PanelContainer
var lbl_hint: Label
var toasts: VBoxContainer
var btn_primary: Widgets.ActionButton
var btn_secondary: Widgets.ActionButton
var approach_panel: PanelContainer
var approach_box: VBoxContainer
var pause_overlay: Control
var pause_help: Label
var summary_overlay: Control
var summary_box: VBoxContainer
var modal_open := false
var _hint_text := ""

func setup(p_mobile: bool) -> void:
	mobile = p_mobile
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.build(18)
	add_child(root)
	_build()
	root.resized.connect(_layout)
	_layout()

func _label(text: String, size: int = 0, col: Color = UITheme.INK) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_color", col)
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	return l

func _build() -> void:
	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = VIGNETTE
	sm.shader = sh
	vignette.material = sm
	root.add_child(vignette)
	if mobile:
		touch = Widgets.TouchControls.new()
		root.add_child(touch)
	# ---- top bar
	topbar = PanelContainer.new()
	topbar.add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL, UITheme.EDGE, 18, 2, 12.0))
	topbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(topbar)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	topbar.add_child(hb)
	ico_time = Widgets.IconRect.new("sun", 26, Pal.EMBER)
	hb.add_child(ico_time)
	lbl_time = _label("Day 1  07:30", 18)
	hb.add_child(lbl_time)
	ico_weather = Widgets.IconRect.new("cloud", 26, Pal.TEAL)
	hb.add_child(ico_weather)
	lbl_weather = _label("Clear", 18)
	hb.add_child(lbl_weather)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(sp)
	hb.add_child(Widgets.IconRect.new("bolt", 22, Pal.EMBER))
	m_stamina = Widgets.Meter.new("Stamina", Pal.FERN)
	m_stamina.custom_minimum_size = Vector2(130, 24)
	m_stamina.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(m_stamina)
	hb.add_child(Widgets.IconRect.new("star", 22, Pal.CLAY))
	lbl_rep = _label("10", 18)
	hb.add_child(lbl_rep)
	btn_pause = Button.new()
	btn_pause.custom_minimum_size = Vector2(40, 36)
	btn_pause.focus_mode = Control.FOCUS_NONE
	var pi := Widgets.IconRect.new("pause", 20, UITheme.INK)
	pi.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn_pause.add_child(pi)
	btn_pause.pressed.connect(func(): set_paused(true))
	hb.add_child(btn_pause)
	# ---- objective card
	objective = PanelContainer.new()
	objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(objective)
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 4)
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective.add_child(ov)
	stepper = Widgets.Stepper.new(STEPS)
	ov.add_child(stepper)
	var oh := HBoxContainer.new()
	oh.add_theme_constant_override("separation", 10)
	oh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(oh)
	var otv := VBoxContainer.new()
	otv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	otv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	oh.add_child(otv)
	lbl_title = _label("Waiting for the radio", 20)
	lbl_title.add_theme_color_override("font_color", Pal.PLUM)
	otv.add_child(lbl_title)
	lbl_detail = _label("", 15, Color(UITheme.INK, 0.85))
	lbl_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_detail.custom_minimum_size = Vector2(200, 0)
	otv.add_child(lbl_detail)
	compass = Widgets.Compass.new(80)
	oh.add_child(compass)
	# ---- inspect panel
	inspect = PanelContainer.new()
	inspect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspect.visible = false
	root.add_child(inspect)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 6)
	iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspect.add_child(iv)
	var ih := HBoxContainer.new()
	ih.add_theme_constant_override("separation", 8)
	ih.mouse_filter = Control.MOUSE_FILTER_IGNORE
	iv.add_child(ih)
	ih.add_child(Widgets.IconRect.new("paw", 34, Pal.CLAY))
	var inv := VBoxContainer.new()
	inv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ih.add_child(inv)
	ins_name = _label("Aponi", 22, Pal.PLUM)
	inv.add_child(ins_name)
	ins_species = _label("White-tailed fawn", 14, Color(UITheme.INK, 0.8))
	inv.add_child(ins_species)
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", UITheme.box(Pal.PLUM, Color(0, 0, 0, 0), 12, 0, 10.0))
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ih.add_child(pill)
	ins_mood = _label("Frightened", 14, Pal.CREAM)
	pill.add_child(ins_mood)
	ins_cond = _label("", 14, Color(UITheme.INK, 0.9))
	ins_cond.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ins_cond.custom_minimum_size = Vector2(200, 0)
	iv.add_child(ins_cond)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	iv.add_child(grid)
	for entry in [["health", "Health", Pal.MOSS], ["hydration", "Hydration", Pal.TEAL], ["stress", "Stress", Pal.EMBER], ["trust", "Trust", Pal.CLAY]]:
		var m := Widgets.Meter.new(entry[1], entry[2])
		m.custom_minimum_size = Vector2(110, 24)
		m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(m)
		ins_meters[entry[0]] = m
	ins_actions = _label("", 14, Pal.TEAL)
	ins_actions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ins_actions.custom_minimum_size = Vector2(200, 0)
	iv.add_child(ins_actions)
	# ---- bottom stack (hint line; inspect panel joins it in compact layouts)
	stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stack)
	hint_row = HBoxContainer.new()
	hint_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(hint_row)
	hint_panel = PanelContainer.new()
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL_DARK, Color(Pal.SUN, 0.35), 16, 1, 14.0))
	hint_row.add_child(hint_panel)
	lbl_hint = _label("", 16, Pal.CREAM)
	lbl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_panel.add_child(lbl_hint)
	hint_panel.visible = false
	# ---- toasts
	toasts = VBoxContainer.new()
	toasts.add_theme_constant_override("separation", 6)
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toasts)
	# ---- action buttons
	btn_primary = Widgets.ActionButton.new()
	btn_primary.round_style = mobile
	btn_primary.pressed.connect(func(): primary_pressed.emit())
	root.add_child(btn_primary)
	btn_secondary = Widgets.ActionButton.new()
	btn_secondary.round_style = mobile
	btn_secondary.accent = Pal.TEAL
	btn_secondary.pressed.connect(func(): secondary_pressed.emit())
	btn_secondary.visible = false
	root.add_child(btn_secondary)
	if mobile:
		touch.blockers = [btn_primary, btn_secondary, btn_pause]
		btn_primary.visible = false
	# ---- modal overlays
	approach_panel = PanelContainer.new()
	approach_panel.visible = false
	root.add_child(approach_panel)
	approach_box = VBoxContainer.new()
	approach_box.add_theme_constant_override("separation", 6)
	approach_panel.add_child(approach_box)
	pause_overlay = _make_overlay()
	summary_overlay = _make_overlay()
	summary_box = summary_overlay.get_child(1).get_child(0).get_child(0)
	var pb: VBoxContainer = pause_overlay.get_child(1).get_child(0).get_child(0)
	pb.add_child(_label("Paused", 28, Pal.PLUM))
	pause_help = _label("", 16)
	pause_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pause_help.custom_minimum_size = Vector2(320, 0)
	pb.add_child(pause_help)
	var rb := Button.new()
	rb.text = "Resume"
	rb.pressed.connect(func(): set_paused(false))
	pb.add_child(rb)
	var rs := Button.new()
	rs.text = "Restart rescue"
	rs.pressed.connect(func(): restart_requested.emit())
	pb.add_child(rs)
	pause_help.text = ("Left stick: move.  Drag: orbit camera.  Pinch: zoom.\nRight button: context action (Assess, Secure, Pick up, Feed, Release).\n\nFollow the glowing beacons to find the injured fawn, keep her calm, carry her to the rehab pen and nurse her back to health." if mobile
		else "WASD: move.  Shift: sprint.  Mouse drag: orbit.  Scroll: zoom.\nE: context action.  F: second action.  Esc / P: pause.\n\nFollow the glowing beacons to find the injured fawn, keep her calm, carry her to the rehab pen and nurse her back to health.")

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_ESCAPE or e.keycode == KEY_P):
		if summary_overlay.visible or approach_panel.visible:
			return
		set_paused(not pause_overlay.visible)

func _make_overlay() -> Control:
	var o := Control.new()
	o.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.mouse_filter = Control.MOUSE_FILTER_STOP
	o.visible = false
	root.add_child(o)
	var dim := ColorRect.new()
	dim.color = Color(0.12, 0.06, 0.16, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(cc)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UITheme.box(Color(0.96, 0.92, 0.82, 0.98), UITheme.EDGE, 22, 3, 22.0))
	cc.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	pc.add_child(vb)
	return o

# ------------------------------------------------------------------ layout
func _layout() -> void:
	var vs := root.size
	if vs.x < 10.0:
		return
	compact = vs.x < 700.0
	var bar_h := 46.0 if compact else 52.0
	topbar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	topbar.offset_left = 10
	topbar.offset_right = -10
	topbar.offset_top = 8
	topbar.offset_bottom = 8 + bar_h
	lbl_weather.visible = not compact
	m_stamina.custom_minimum_size.x = 60.0 if compact else 130.0
	m_stamina.label = "" if compact else "Stamina"
	var top := 8.0 + bar_h + 8.0
	if compact:
		objective.set_anchors_preset(Control.PRESET_TOP_WIDE)
		objective.offset_left = 10
		objective.offset_right = -10
	else:
		objective.set_anchors_preset(Control.PRESET_TOP_LEFT)
		objective.offset_left = 10
		objective.offset_right = 10 + 400
	objective.offset_top = top
	objective.offset_bottom = top
	objective.add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL, UITheme.EDGE, 18, 2, 12.0))
	var obj_h := 150.0 if compact else 160.0
	# toasts
	toasts.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toasts.offset_left = 20
	toasts.offset_right = -20
	toasts.offset_top = (top + obj_h + 6.0) if compact else top
	toasts.offset_bottom = toasts.offset_top
	toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	# inspect panel & hint stack
	var inspect_parent := stack if compact else root
	if inspect.get_parent() != inspect_parent:
		inspect.reparent(inspect_parent, false)
		if compact:
			stack.move_child(inspect, 1)
	if compact:
		inspect.set_anchors_preset(Control.PRESET_TOP_LEFT)
		inspect.offset_left = 0
		inspect.offset_right = 0
		inspect.offset_top = 0
		inspect.offset_bottom = 0
		inspect.custom_minimum_size = Vector2(0, 0)
	else:
		inspect.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		inspect.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		inspect.offset_left = -10 - 300
		inspect.offset_right = -10
		inspect.offset_top = top
		inspect.offset_bottom = top
	inspect.add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL, UITheme.EDGE, 18, 2, 12.0))
	stack.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	stack.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var bottom_margin := 100.0
	if mobile:
		bottom_margin = 190.0 if compact else 24.0
	stack.offset_left = 10
	stack.offset_right = -10 if not (mobile and not compact) else -150
	stack.offset_bottom = -bottom_margin
	stack.offset_top = -bottom_margin - 10
	lbl_hint.custom_minimum_size.x = minf(vs.x - 60.0, 560.0)
	# action buttons
	if mobile:
		btn_primary.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		btn_primary.offset_left = -136
		btn_primary.offset_right = -24
		btn_primary.offset_top = -160
		btn_primary.offset_bottom = -48
		btn_secondary.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		btn_secondary.offset_left = -240
		btn_secondary.offset_right = -156
		btn_secondary.offset_top = -120
		btn_secondary.offset_bottom = -36
	else:
		btn_primary.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		btn_primary.offset_left = -160
		btn_primary.offset_right = 160
		btn_primary.offset_top = -86
		btn_primary.offset_bottom = -28
		btn_secondary.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		btn_secondary.offset_left = 176
		btn_secondary.offset_right = 346
		btn_secondary.offset_top = -82
		btn_secondary.offset_bottom = -32
	if touch:
		touch.queue_redraw()
	approach_panel.set_anchors_preset(Control.PRESET_CENTER)
	approach_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	approach_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	approach_panel.add_theme_stylebox_override("panel", UITheme.box(Color(0.96, 0.92, 0.82, 0.98), UITheme.EDGE, 22, 3, 18.0))

# ------------------------------------------------------------------ API used by Main
func set_status(day: int, hour: float, weather: String, stamina: float, rep: int) -> void:
	var hh := int(hour) % 24
	var mm := int((hour - floorf(hour)) * 60.0)
	var t := ("D%d %02d:%02d" if compact else "Day %d  %02d:%02d") % [day, hh, mm]
	if t != lbl_time.text:
		lbl_time.text = t
		ico_time.icon = "sun" if hour >= 6.0 and hour < 19.0 else "moon"
		ico_time.color = Pal.EMBER if hour >= 6.0 and hour < 19.0 else Pal.SUN
		ico_time.queue_redraw()
	if weather.capitalize() != lbl_weather.text:
		lbl_weather.text = weather.capitalize()
		ico_weather.icon = "rain" if weather == "rain" else "cloud"
	m_stamina.set_value(stamina)
	lbl_rep.text = str(rep)

func set_objective(step: int, title: String, detail: String, dist_text: String, angle: float, active: bool) -> void:
	stepper.set_index(step)
	lbl_title.text = title
	lbl_detail.text = detail
	lbl_detail.visible = detail != ""
	compass.set_state(angle, active, dist_text)

func set_hint(text: String) -> void:
	if text == _hint_text:
		return
	_hint_text = text
	lbl_hint.text = text
	hint_panel.visible = text != ""

func set_actions(primary: Dictionary, secondary: Dictionary) -> void:
	var show_p := not primary.is_empty()
	btn_primary.visible = show_p
	if show_p:
		btn_primary.configure(primary.label, primary.get("icon", "hand"), primary.get("enabled", true), "" if mobile else primary.get("key", "E"), primary.get("progress", -1.0))
	var show_s := not secondary.is_empty()
	btn_secondary.visible = show_s
	if show_s:
		btn_secondary.configure(secondary.label, secondary.get("icon", "needle"), secondary.get("enabled", true), "" if mobile else secondary.get("key", "F"), secondary.get("progress", -1.0))

func show_inspect(d: Dictionary) -> void:
	if d.is_empty():
		inspect.visible = false
		return
	inspect.visible = true
	ins_name.text = d.name
	ins_species.text = d.species
	ins_mood.text = d.mood
	ins_cond.text = d.condition
	ins_actions.text = d.get("actions", "")
	ins_actions.visible = ins_actions.text != ""
	for k in ins_meters:
		ins_meters[k].set_value(d.get(k, 0.0))

func toast(text: String, kind: String = "info") -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := UITheme.PANEL_DARK
	var edge := Color(Pal.SUN, 0.4)
	if kind == "good":
		edge = Pal.FERN
	elif kind == "bad":
		edge = Pal.EMBER
	p.add_theme_stylebox_override("panel", UITheme.box(bg, edge, 16, 2, 14.0))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var l := _label(text, 16, Pal.CREAM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(minf(root.size.x - 60.0, 380.0), 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	toasts.add_child(p)
	while toasts.get_child_count() > 3:
		toasts.get_child(0).queue_free()
		toasts.remove_child(toasts.get_child(0))
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.25)
	tw.tween_interval(4.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)

func set_vignette(v: float) -> void:
	(vignette.material as ShaderMaterial).set_shader_parameter("intensity", clampf(v, 0.0, 0.85))

func show_approach(options: Array) -> void:
	for c in approach_box.get_children():
		c.queue_free()
	approach_box.add_child(_label("How will you secure her?", 22, Pal.PLUM))
	for o in options:
		var b := Button.new()
		b.text = "%s   %d%%" % [o.label, roundi(o.chance * 100.0)]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(minf(root.size.x - 80.0, 340.0), 44)
		var id: String = o.id
		b.pressed.connect(func(): _pick_approach(id))
		approach_box.add_child(b)
		var bl := _label(o.blurb, 13, Color(UITheme.INK, 0.8))
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bl.custom_minimum_size = Vector2(minf(root.size.x - 80.0, 340.0), 0)
		approach_box.add_child(bl)
	var cb := Button.new()
	cb.text = "Not yet"
	cb.pressed.connect(func(): _pick_approach(""))
	approach_box.add_child(cb)
	approach_panel.visible = true
	modal_open = true

func _pick_approach(id: String) -> void:
	approach_panel.visible = false
	modal_open = false
	if id != "":
		approach_chosen.emit(id)

func set_paused(p: bool) -> void:
	pause_overlay.visible = p
	modal_open = p or approach_panel.visible or summary_overlay.visible
	pause_toggled.emit(p)

func show_summary(d: Dictionary) -> void:
	for c in summary_box.get_children():
		c.queue_free()
	var lost: bool = d.get("lost", false)
	summary_box.add_child(_label("Case lost" if lost else "Case closed: " + str(d.outcome).capitalize(), 28, Pal.PLUM))
	var msg := _label(d.message, 16)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.custom_minimum_size = Vector2(minf(root.size.x - 90.0, 340.0), 0)
	summary_box.add_child(msg)
	if not lost:
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 24)
		g.add_theme_constant_override("v_separation", 4)
		for row in d.rows:
			g.add_child(_label(row[0], 16, Color(UITheme.INK, 0.8)))
			var v := _label(row[1], 18, Pal.PLUM)
			v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g.add_child(v)
		summary_box.add_child(g)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	summary_box.add_child(hb)
	if not lost:
		var b1 := Button.new()
		b1.text = "Keep exploring"
		b1.pressed.connect(func():
			summary_overlay.visible = false
			modal_open = false
			continue_requested.emit())
		hb.add_child(b1)
	var b2 := Button.new()
	b2.text = "Play again"
	b2.pressed.connect(func(): restart_requested.emit())
	hb.add_child(b2)
	summary_overlay.visible = true
	modal_open = true
