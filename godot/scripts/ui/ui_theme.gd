class_name UITheme
# Warm cream / plum / moss HUD theme built entirely from StyleBoxFlat.

const INK := Color("3A2B40")
const PANEL := Color(0.953, 0.902, 0.784, 0.93)
const PANEL_DARK := Color(0.29, 0.208, 0.322, 0.92)
const EDGE := Color("B99A72")

static func box(bg: Color, border: Color = EDGE, radius: int = 16, bw: int = 2, pad: float = 12.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.7
	s.content_margin_bottom = pad * 0.7
	s.shadow_color = Color(0.15, 0.08, 0.2, 0.28)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 3)
	s.anti_aliasing = true
	return s

static func build(font_size: int = 18) -> Theme:
	var t := Theme.new()
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Nunito", "Quicksand", "Segoe UI", "Helvetica Neue", "Noto Sans", "DejaVu Sans", "sans-serif"])
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	t.default_font = f
	t.default_font_size = font_size
	t.set_stylebox("panel", "PanelContainer", box(PANEL))
	t.set_color("font_color", "Label", INK)
	t.set_font_size("font_size", "Label", font_size)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var bg := Pal.CREAM
		var bd := EDGE
		match st:
			"hover": bg = Color("FBEFD2")
			"pressed": bg = Color("E5CFA4")
			"disabled": bg = Color(0.85, 0.8, 0.7, 0.7)
			"focus": bg = Color(0, 0, 0, 0)
		var sb := box(bg, bd, 14, 2, 14.0)
		sb.shadow_size = 3 if st != "pressed" else 0
		if st == "focus":
			sb.border_color = Pal.EMBER
			sb.bg_color = Color(0, 0, 0, 0)
			sb.shadow_size = 0
		t.set_stylebox(st, "Button", sb)
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(INK, 0.45))
	t.set_font_size("font_size", "Button", font_size)
	return t

# Lightweight rounded rectangle helper for custom-drawn widgets.
static func fill_rect(ci: CanvasItem, r: Rect2, col: Color, radius: float = 8.0) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(int(radius))
	s.anti_aliasing = true
	ci.draw_style_box(s, r)
