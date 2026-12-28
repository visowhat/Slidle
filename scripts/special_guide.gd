extends Control

signal dismissed

const Special = preload("res://scripts/special_tiles.gd")
const Token = preload("res://scripts/tile_token.gd")
const Mahjong = preload("res://scripts/mahjong.gd")
const Demo = preload("res://scripts/special_demo.gd")
const INK := Color("#29454c")
const TEAL := Color("#247967")
const CREAM := Color("#fffaf0")
const CORAL := Color("#ff7467")
const RULES := {
	Special.STAR: "星砖配对，至少多消 1 对普通砖。\n从 2 连消起，连消几次就多消几对。\n连消中断，蓄能回到 1 层。",
	Special.ICE: "冰封时可配对，不能移动或被推。\n消除上、下、左、右相邻的砖，\n每次融掉一层冰。",
	Special.HIDDEN: "只能被推，不能主动移动或配对。\n消除上、下、左、右相邻的砖，\n翻出真实图案后就能正常配对。",
	Special.RANDOM: "可移动、被推和配对。每手动消 3 对，\n剩下的随机砖就在原位交换图案。\n消掉的图案退出，剩 1 块就不换了。",
}

var panel: Panel


func _ready() -> void:
	size = Vector2(540, 960)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 10
	get_viewport().size_changed.connect(queue_redraw)


func _draw() -> void:
	draw_rect(get_global_transform().affine_inverse() * get_viewport_rect(), Color(INK, 0.54))


func show_tutorial(id: int) -> void:
	_show_demo(id, [])


func _show_demo(id: int, catalog: Array[int]) -> void:
	_open(486)
	_label(Special.title(id), Rect2(20, 18, 428, 50), 31)
	var caption := _label("", Rect2(20, 239, 428, 36), 19, TEAL)
	var demo := Demo.new()
	demo.position = Vector2(52, 78)
	panel.add_child(demo)
	demo.start(id, caption)
	_label(RULES[id], Rect2(20, 280, 428, 100), 20)
	if catalog.is_empty():
		_action("知道了", dismissed.emit)
	else:
		_action("返回图鉴", show_catalog.bind(catalog))


func show_catalog(ids: Array[int]) -> void:
	const ROW := 148
	_open(190 + maxi(1, ids.size()) * ROW)
	_label("特殊砖图鉴", Rect2(20, 18, 428, 50), 29)
	if ids.is_empty():
		_label("还没有解锁特殊砖", Rect2(20, 98, 428, 44), 22)
		_label("继续闯关，发现新的砖块", Rect2(20, 147, 428, 36), 18, TEAL)
	for i in range(ids.size()):
		var id := ids[i]
		var y := 78 + i * ROW
		var line := ColorRect.new()
		line.color = Color("#dce7dd")
		line.position = Vector2(24, y)
		line.size = Vector2(420, 1)
		panel.add_child(line)
		var button := _button(Rect2(10, y + 2, 448, ROW - 4), Color.TRANSPARENT, Color("#e7f5eb"))
		button.tooltip_text = "查看%s演示" % Special.title(id)
		button.pressed.connect(_show_demo.bind(id, ids))
		var tile := Token.new()
		tile.size = Vector2(80, 80)
		tile.position = Vector2(24, y + 34)
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(tile)
		if id == Special.STAR:
			tile.configure(Mahjong.STAR)
		else:
			tile.configure(13 if id == Special.ICE else 3, false, false, id, 3)
		_label(Special.title(id), Rect2(122, y + 12, 220, 34), 22, INK, HORIZONTAL_ALIGNMENT_LEFT)
		_label("▶ 演示", Rect2(346, y + 12, 94, 34), 16, TEAL, HORIZONTAL_ALIGNMENT_RIGHT)
		_label(RULES[id], Rect2(122, y + 46, 324, 91), 18, INK, HORIZONTAL_ALIGNMENT_LEFT)
	_action("返回选关", dismissed.emit)


func _open(height: float) -> void:
	if is_instance_valid(panel):
		panel.hide()
		panel.queue_free()
	panel = Panel.new()
	panel.size = Vector2(468, height)
	panel.position = (size - panel.size) / 2
	var style := _style(CREAM, 24)
	style.set_border_width_all(2)
	style.border_color = Color.WHITE
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 5)
	style.shadow_color = Color(INK, 0.18)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)


func _style(fill: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	return style


func _label(text: String, rect: Rect2, font_size: int, color := INK, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.text = text
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	panel.add_child(label)
	return label


func _button(rect: Rect2, normal: Color, hover: Color) -> Button:
	var button := Button.new()
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_stylebox_override("normal", _style(normal, 16))
	button.add_theme_stylebox_override("hover", _style(hover, 16))
	button.add_theme_stylebox_override("pressed", _style(hover.darkened(0.12), 16))
	panel.add_child(button)
	return button


func _action(text: String, callback: Callable) -> void:
	var button := _button(Rect2(32, panel.size.y - 92, 404, 66), CORAL, CORAL.lightened(0.06))
	button.text = text
	button.add_theme_font_size_override("font_size", 21)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, CREAM)
	button.pressed.connect(callback)
