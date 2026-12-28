extends Control
class_name ToolGlyph

var glyph_kind := 0
var ink := Color("#29454c")


func configure(kind: int, color: Color) -> void:
	glyph_kind = kind
	ink = color
	queue_redraw()


func _draw() -> void:
	var center := size / 2.0
	match glyph_kind:
		0:
			draw_arc(center + Vector2(0, -2), 9, PI * 0.13, PI * 0.87, 20, ink, 2.6, true)
			draw_line(center + Vector2(-4, 8), center + Vector2(4, 8), ink, 2.6, true)
			draw_line(center + Vector2(-3, 12), center + Vector2(3, 12), ink, 2.6, true)
			draw_circle(center + Vector2(-7, -1), 1.5, ink)
			draw_circle(center + Vector2(7, -1), 1.5, ink)
		1:
			draw_arc(center + Vector2(2, 1), 10, PI * 0.13, PI * 1.78, 24, ink, 3.0, true)
			draw_line(center + Vector2(-8, -9), center + Vector2(-13, -3), ink, 3.0, true)
			draw_line(center + Vector2(-8, -9), center + Vector2(-2, -12), ink, 3.0, true)
		2:
			draw_line(center + Vector2(-11, -7), center + Vector2(10, -7), ink, 2.4, true)
			draw_line(center + Vector2(10, -7), center + Vector2(5, -11), ink, 2.4, true)
			draw_line(center + Vector2(10, -7), center + Vector2(5, -3), ink, 2.4, true)
			draw_line(center + Vector2(11, 7), center + Vector2(-10, 7), ink, 2.4, true)
			draw_line(center + Vector2(-10, 7), center + Vector2(-5, 3), ink, 2.4, true)
			draw_line(center + Vector2(-10, 7), center + Vector2(-5, 11), ink, 2.4, true)
