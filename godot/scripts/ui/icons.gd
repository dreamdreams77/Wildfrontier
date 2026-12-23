class_name Icons
# Simple vector icons drawn with CanvasItem primitives (no emoji, no textures). c = centre, r = half size.

static func draw(ci: CanvasItem, name: String, c: Vector2, r: float, col: Color) -> void:
	var w := maxf(2.0, r * 0.18)
	match name:
		"sun":
			ci.draw_circle(c, r * 0.5, col)
			for i in 8:
				var a := TAU * i / 8.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * r * 0.72, c + Vector2(cos(a), sin(a)) * r, col, w)
		"moon":
			ci.draw_circle(c, r * 0.8, col)
			ci.draw_circle(c + Vector2(r * 0.4, -r * 0.25), r * 0.7, Pal.PLUM)
		"cloud":
			ci.draw_circle(c + Vector2(-r * 0.4, r * 0.15), r * 0.4, col)
			ci.draw_circle(c + Vector2(0.0, -r * 0.15), r * 0.5, col)
			ci.draw_circle(c + Vector2(r * 0.45, r * 0.15), r * 0.38, col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.4, r * 0.1), Vector2(r * 0.85, r * 0.45)), col)
		"rain":
			draw(ci, "cloud", c + Vector2(0, -r * 0.2), r * 0.9, col)
			for i in 3:
				var x := -r * 0.45 + i * r * 0.45
				ci.draw_line(c + Vector2(x, r * 0.55), c + Vector2(x - r * 0.15, r * 0.95), col, w)
		"paw":
			ci.draw_circle(c + Vector2(0, r * 0.28), r * 0.42, col)
			for p in [Vector2(-0.62, -0.1), Vector2(-0.22, -0.52), Vector2(0.22, -0.52), Vector2(0.62, -0.1)]:
				ci.draw_circle(c + p * r, r * 0.2, col)
		"leaf":
			var pts := PackedVector2Array([c + Vector2(-r * 0.8, r * 0.6), c + Vector2(-r * 0.5, -r * 0.3), c + Vector2(r * 0.2, -r * 0.85), c + Vector2(r * 0.85, -r * 0.7), c + Vector2(r * 0.6, r * 0.0), c + Vector2(-r * 0.1, r * 0.6)])
			ci.draw_colored_polygon(pts, col)
			ci.draw_line(c + Vector2(-r * 0.8, r * 0.8), c + Vector2(r * 0.4, -r * 0.4), Pal.CREAM, w * 0.7)
		"pause":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.6), Vector2(r * 0.4, r * 1.2)), col)
			ci.draw_rect(Rect2(c + Vector2(r * 0.15, -r * 0.6), Vector2(r * 0.4, r * 1.2)), col)
		"help":
			ci.draw_arc(c + Vector2(0, -r * 0.2), r * 0.45, PI, TAU + 0.6, 14, col, w)
			ci.draw_line(c + Vector2(r * 0.1, r * 0.1), c + Vector2(0, r * 0.35), col, w)
			ci.draw_circle(c + Vector2(0, r * 0.7), w * 0.8, col)
		"check":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.6, 0), c + Vector2(-r * 0.15, r * 0.45), c + Vector2(r * 0.65, -r * 0.5)]), col, w * 1.3)
		"heart":
			ci.draw_circle(c + Vector2(-r * 0.32, -r * 0.2), r * 0.38, col)
			ci.draw_circle(c + Vector2(r * 0.32, -r * 0.2), r * 0.38, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.68, -r * 0.0), c + Vector2(r * 0.68, 0), c + Vector2(0, r * 0.8)]), col)
		"drop":
			ci.draw_circle(c + Vector2(0, r * 0.25), r * 0.5, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.46, r * 0.1), c + Vector2(r * 0.46, r * 0.1), c + Vector2(0, -r * 0.85)]), col)
		"bolt":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.15, -r), c + Vector2(-r * 0.55, r * 0.12), c + Vector2(-r * 0.05, r * 0.12), c + Vector2(-r * 0.2, r), c + Vector2(r * 0.55, -r * 0.2), c + Vector2(r * 0.05, -r * 0.2)]), col)
		"hand":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.5, -r * 0.1), Vector2(r, r * 0.8)), col)
			for i in 4:
				ci.draw_rect(Rect2(c + Vector2(-r * 0.5 + i * r * 0.27, -r * 0.8 + (0.12 if i == 0 or i == 3 else 0.0) * r), Vector2(r * 0.2, r * 0.8)), col)
		"flag":
			ci.draw_line(c + Vector2(-r * 0.5, r * 0.9), c + Vector2(-r * 0.5, -r * 0.9), col, w)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.5, -r * 0.9), c + Vector2(r * 0.7, -r * 0.45), c + Vector2(-r * 0.5, 0)]), col)
		"clock":
			ci.draw_arc(c, r * 0.85, 0, TAU, 20, col, w)
			ci.draw_line(c, c + Vector2(0, -r * 0.5), col, w)
			ci.draw_line(c, c + Vector2(r * 0.35, r * 0.1), col, w)
		"needle":
			ci.draw_line(c + Vector2(-r * 0.7, r * 0.7), c + Vector2(r * 0.5, -r * 0.5), col, w * 1.4)
			ci.draw_rect(Rect2(c + Vector2(r * 0.3, -r * 0.9), Vector2(r * 0.6, r * 0.3)), col)
		"arrow":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.7, r * 0.7), c + Vector2(0, r * 0.3), c + Vector2(-r * 0.7, r * 0.7)]), col)
		"star":
			var pts2 := PackedVector2Array()
			for i in 10:
				var a2 := -PI / 2.0 + TAU * i / 10.0
				pts2.append(c + Vector2(cos(a2), sin(a2)) * r * (1.0 if i % 2 == 0 else 0.45))
			ci.draw_colored_polygon(pts2, col)
		"carry":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.8, -r * 0.1), Vector2(r * 1.6, r * 0.5)), col)
			ci.draw_circle(c + Vector2(r * 0.8, -r * 0.1), r * 0.3, col)
			ci.draw_line(c + Vector2(-r * 0.5, r * 0.4), c + Vector2(-r * 0.5, r * 0.9), col, w)
			ci.draw_line(c + Vector2(r * 0.3, r * 0.4), c + Vector2(r * 0.3, r * 0.9), col, w)
		_:
			ci.draw_circle(c, r * 0.5, col)
