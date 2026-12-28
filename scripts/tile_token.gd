extends Control
class_name TileToken

const Mahjong = preload("res://scripts/mahjong.gd")
const Special = preload("res://scripts/special_tiles.gd")
const FACES := preload("res://assets/mahjong.svg")
const STAR := Mahjong.STAR

var kind := 0
var modifier := Special.NONE
var random_turns := 0
var selected := false
var hinted := false
var _next_kind := 0
var _next_modifier := Special.NONE
var _next_turns := 0
var _progress := 0.0
var star_charge := 1:
	set(value):
		if star_charge != value:
			star_charge = value
			queue_redraw()


func _init() -> void:
	# Keep the fine strokes legible on the home preview and the 10x10 board.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func configure(tile_kind: int, is_selected := false, is_hinted := false, special := 0, turns_left := 0) -> void:
	kind = tile_kind
	modifier = special
	random_turns = turns_left if special == Special.RANDOM else 0
	selected = is_selected
	hinted = is_hinted
	_progress = 0.0
	queue_redraw()


# The board and the tutorial both drive this from their own resettable timeline.
func transition_to(tile_kind: int, special: int, turns_left: int, progress: float) -> void:
	_next_kind = tile_kind
	_next_modifier = special
	_next_turns = turns_left
	_progress = clampf(progress, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	if kind < 0:
		return
	var side := minf(size.x, size.y)
	var depth := roundf(side * 0.065)
	var rect := Rect2(0.8, 0.8, size.x - 1.6, size.y - 1.6 - depth)
	var radius := roundi(side * 0.13)
	var face_up := _progress >= 0.5
	var image := _next_kind if face_up else kind
	var special := _next_modifier if face_up else modifier
	var frost := 0.0
	if modifier > 0:
		frost = 1.0 - _progress if _next_modifier <= 0 else 1.0 - sin(PI * _progress) * 0.45
	if modifier == Special.HIDDEN and _progress > 0.0:
		var width := maxf(0.04, absf(cos(PI * _progress)))
		draw_set_transform(Vector2(size.x * (1.0 - width) * 0.5, 0), 0, Vector2(width, 1))

	var base := Color("#fffdf3").lerp(Color("#c9f5ff"), frost)
	var rim := Color.WHITE.lerp(Color("#36bcf1"), frost)
	var foot := Color("#3da986").lerp(Color("#257db5"), frost)
	var edge := 1
	if special == Special.HIDDEN:
		base = Color("#5351a5")
		rim = Color("#c0caff")
		foot = Color("#332e72")
		edge = 2
	elif special == Special.RANDOM:
		base = Color("#fff1de")
		rim = Color("#ff8360")
		foot = Color("#ce4d37")
		edge = 2
	elif image == STAR:
		base = Color("#ffea96")
		rim = Color("#ffbd38")
		foot = Color("#8657bd")
		edge = 2
	if selected or hinted:
		rim = Color("#fff000") if selected else Color("#22fff4")
		edge = maxi(3, roundi(side * 0.06))
		base = base.lerp(rim, 0.42 if selected else 0.22)
	_box(Rect2(rect.position + Vector2(0, depth), rect.size), foot, radius, foot.darkened(0.3), 1)
	_box(rect, base, radius, rim, edge)
	if selected or hinted:
		_box(rect.grow(-edge), Color.TRANSPARENT, radius - edge, Color("#e8901e") if selected else Color("#04717e"), 1)

	if special == Special.HIDDEN:
		_draw_back(rect, side)
		return

	var face := Mahjong.face(image)
	var cell := Vector2(face % Mahjong.COLUMNS, int(face / Mahjong.COLUMNS))
	var pitch := FACES.get_width() / float(Mahjong.COLUMNS)
	var source := Rect2(cell * pitch, Vector2.ONE * pitch)
	var extent := rect.size.y * lerpf(0.94, 0.82, frost)
	var center := rect.get_center()
	var stretch := Vector2.ONE
	if image == STAR or special == Special.RANDOM:
		extent = rect.size.y * 0.72
		center.y -= rect.size.y * 0.115
	if image == STAR:
		_multiplier(rect, side)
	elif special == Special.RANDOM:
		_draw_countdown(rect, side, _next_turns if face_up else random_turns)
		stretch.y = maxf(0.04, absf(cos(PI * _progress)))
	var stamp := Rect2(center - stretch * extent * 0.5, stretch * extent)
	draw_texture_rect_region(FACES, stamp, source)
	if frost > 0.0:
		_draw_ice(rect.grow(-edge), frost, special)
	if modifier > 0 and _progress > 0.0 and _progress < 1.0:
		_draw_thaw(rect, _progress)


func _box(rect: Rect2, fill: Color, radius: int, border: Color, width: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.border_color = border
	style.set_border_width_all(width)
	draw_style_box(style, rect)


func _center_text(center: Vector2, text: String, px: int, bold := false) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var baseline := center + Vector2(-width, font.get_ascent(px) - font.get_descent(px)) * 0.5
	if bold:
		draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 2, Color.WHITE)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)


func _draw_back(rect: Rect2, side: float) -> void:
	var center := rect.get_center()
	_box(rect.grow(-side * 0.09), Color("#6864c4"), roundi(side * 0.07), Color("#adaff5"), 1)
	for sign_x in [-1, 1]:
		var at := center + Vector2(sign_x * side * 0.30, 0)
		var d := side * 0.055
		draw_colored_polygon([at + Vector2(0, -d * 1.6), at + Vector2(d, 0),
			at + Vector2(0, d * 1.6), at - Vector2(d, 0)], Color("#ffdf82"))
	_center_text(center, "?", roundi(side * 0.72), true)


func _draw_ice(rect: Rect2, strength: float, layers: int) -> void:
	var side := rect.size.x
	var high := Color("#ffffff", strength * 0.9)
	_box(rect, Color("#68dbff", strength * 0.21), roundi(side * 0.12),
		Color("#65dfff", strength), maxi(2, roundi(side * 0.055)))
	for corner: Vector2 in [rect.position, rect.end]:
		var inward := (rect.get_center() - corner).sign() * rect.size
		var tip := corner + inward * Vector2(0.10, 0.10)
		var left := corner + inward * Vector2(0.05, 0.57)
		var right := corner + inward * Vector2(0.56, 0.04)
		var facet := corner + inward * Vector2(0.21, 0.22)
		draw_colored_polygon([tip, left, facet], Color("#18aee9", strength * 0.5))
		draw_colored_polygon([tip, right, facet], Color("#ffffff", strength * 0.74))
		draw_polyline([left, facet, right], high, 1.1, true)
	var center := rect.position + rect.size * Vector2(0.15, 0.16)
	var radius := side * 0.145
	draw_circle(center, radius, Color("#1272b9", strength), true, -1, true)
	for i in 6:
		var axis := Vector2.UP.rotated(i * TAU / 6.0) * radius
		var fork := axis.orthogonal() * 0.21
		draw_line(center, center + axis * 0.85, high, 1.3, true)
		draw_polyline([center + axis * 0.68 + fork, center + axis * 0.44,
			center + axis * 0.68 - fork], high, 1.0, true)
	if layers > 1:
		var badge := rect.end - Vector2.ONE * radius
		draw_circle(badge, radius, Color("#1262a6"), true, -1, true)
		_center_text(badge, str(layers), maxi(10, roundi(side * 0.23)))


func _draw_thaw(rect: Rect2, progress: float) -> void:
	# Subpixel shards can collapse to degenerate triangles at the end of the tween.
	var length := rect.size.x * 0.11 * (1.0 - progress)
	if length < 0.5:
		return
	for i in 8:
		var axis := Vector2.UP.rotated((i + 0.5) * TAU / 8.0)
		var at := rect.get_center() + axis * rect.size * (0.36 + 0.28 * progress)
		at.y += rect.size.y * 0.17 * progress * progress
		var tip := axis * length
		var edge := tip.orthogonal() * 0.65
		draw_colored_polygon([at + tip, at + edge, at - edge], Color("#d7fcff"))
		draw_colored_polygon([at - tip, at + edge, at - edge], Color("#4bdefc"))


func _draw_countdown(rect: Rect2, side: float, turns: int) -> void:
	var px := maxi(10, roundi(side * 0.20))
	var width := px * (2.55 if turns > 0 else 1.75)
	var badge := Rect2(rect.get_center().x - width * 0.5, rect.end.y - px - 4, width, px + 3)
	_box(badge, Color("#bf3c32"), px / 2, Color("#ffd589"), 1)
	var center := Vector2(badge.position.x + px * 0.87, badge.get_center().y)
	for sign_y in [-1, 1]:
		var offset := Vector2(0, sign_y * px * 0.25)
		var arrow := center + Vector2(px * 0.46, 0) + offset
		draw_polyline([center - Vector2(px * 0.46, 0) - offset, center - offset,
			arrow], Color.WHITE, 1.2, true)
		draw_colored_polygon([arrow + Vector2(px * 0.12, 0), arrow - Vector2(px * 0.24, px * 0.19),
			arrow - Vector2(px * 0.24, -px * 0.19)], Color.WHITE)
	if turns > 0:
		_center_text(center + Vector2(px * 1.08, 0), str(turns), px)


func _multiplier(rect: Rect2, side: float) -> void:
	var font := get_theme_default_font()
	var px := maxi(10, roundi(side * 0.20))
	var text := "\u00d7%d" % star_charge
	var extent := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var badge := Rect2(Vector2.ZERO, Vector2(ceilf(extent.x) + px + 7, px + 3))
	badge.position = Vector2(rect.get_center().x - badge.size.x / 2, rect.end.y - badge.size.y - 1)
	_box(badge, Color("#56227d"), px / 2, Color("#ffed9c"), 1)
	var center := Vector2(badge.position.x + px * 0.5 + 3, badge.get_center().y)
	var points := PackedVector2Array()
	for i in 10:
		points.append(center + Vector2.UP.rotated(i * PI / 5) * px * (0.54 if i % 2 == 0 else 0.27))
	draw_colored_polygon(points, Color("#ffdb38"))
	var baseline := center.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5
	draw_string(font, Vector2(badge.position.x + px + 4, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
