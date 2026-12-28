extends Control

const BoardModelScript = preload("res://scripts/board_model.gd")
const BoardView = preload("res://scripts/board_view.gd")
const TileTokenScript = preload("res://scripts/tile_token.gd")
const Mahjong = preload("res://scripts/mahjong.gd")
const Special = preload("res://scripts/special_tiles.gd")
const SpecialGuide = preload("res://scripts/special_guide.gd")
const DESIGN_SIZE := Vector2(540, 960)
const INK := Color("#29454c")
const MUTED := Color("#698078")
const CREAM := Color("#fffaf0")
const MINT := Color("#edf7f0")
const CORAL := Color("#ff7467")
const TEAL := Color("#71cbb8")

var design: Control
var current_screen := "home"
var overlay_open := false
var overlay_kind := ""
var model: BoardModelScript
var board: BoardView
var current_level := 1
var moves: int:
	get: return model.turns if model != null else 0
var cleared_tiles := 0
var goal_tiles := 0
var time_left := 600.0
var combo_count := 0
var combo_timer := 0.0
var unlocked_level := 1
var best_stars: Dictionary = {}
var seen_tutorials: Array[int] = []
var progress_path := "user://slidle.cfg"
var undo_stack: Array[Dictionary] = []
var remaining_label: Label
var moves_label: Label
var progress_fill: ColorRect
var combo_label: Label
var combo_track: Panel
var combo_fill: ColorRect
var toast_label: Label
var toast_timer := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_load_progress()
	_create_design()
	get_viewport().size_changed.connect(_fit_design)
	_fit_design()
	_show_home()


func _process(delta: float) -> void:
	if current_screen == "play" and not overlay_open and cleared_tiles < goal_tiles:
		var second := ceili(time_left)
		time_left = maxf(0.0, time_left - delta)
		if combo_timer > 0.0:
			combo_timer = maxf(0, combo_timer - delta)
			combo_fill.size.x = 220.0 * combo_timer / _combo_duration()
			if combo_timer <= 0.0:
				combo_count = 0
				_update_game_labels()
		if ceili(time_left) != second:
			_update_game_labels()
		if time_left <= 0.0:
			_show_timeout()
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0 and is_instance_valid(toast_label):
			toast_label.get_parent().hide()


func _draw() -> void:
	var viewport_size := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, viewport_size), MINT)
	var colors := [Color("#d3ecdd"), Color("#f8dbb5"), Color("#cce7ee"), Color("#f5cdd0")]
	for i in range(22):
		var x := fposmod(float(i * 137 + 29), maxf(1.0, viewport_size.x))
		var y := fposmod(float(i * 83 + 47), maxf(1.0, viewport_size.y))
		var side := 4.0 + float(i % 3) * 2.0
		if x < 24 or x > viewport_size.x - 24:
			draw_rect(Rect2(x, y, side, side * 1.8), colors[i % colors.size()], true)


func _create_design() -> void:
	design = Control.new()
	design.name = "PortraitDesign"
	design.position = Vector2.ZERO
	design.size = DESIGN_SIZE
	design.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(design)
	var loaded_font := load("res://assets/fonts/SlidleUI.otf")
	if loaded_font is Font:
		var ui_theme := Theme.new()
		ui_theme.default_font = loaded_font
		ui_theme.default_font_size = 20
		theme = ui_theme


func _fit_design() -> void:
	if not is_instance_valid(design):
		return
	var viewport_size := get_viewport_rect().size
	var scale_factor := minf(viewport_size.x / DESIGN_SIZE.x, viewport_size.y / DESIGN_SIZE.y)
	design.scale = Vector2.ONE * scale_factor
	design.position = (viewport_size - DESIGN_SIZE * scale_factor) / 2.0
	queue_redraw()


func _clear_design() -> void:
	for child in design.get_children():
		child.queue_free()
	board = null
	toast_label = null
	toast_timer = 0.0
	overlay_open = false
	overlay_kind = ""


func _show_home() -> void:
	current_screen = "home"
	_clear_design()
	_add_panel(design, Rect2(22, 21, 496, 72), CREAM, Color("#d6e7d9"), 21)
	var mark := TextureRect.new()
	mark.position = Vector2(34, 29)
	mark.size = Vector2(56, 56)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.texture = load("res://assets/branding/slidle-icon.svg")
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	design.add_child(mark)
	_add_label(design, "滑滑乐", Rect2(100, 32, 210, 40), 31, INK)
	_add_label(design, "SLIDLE", Rect2(102, 66, 130, 18), 12, MUTED)
	_add_panel(design, Rect2(391, 39, 108, 36), Color("#e4f4e9"), Color("#c9e2d1"), 16)
	_add_label(design, "第 %02d 关" % unlocked_level, Rect2(391, 41, 108, 32), 15, INK, HORIZONTAL_ALIGNMENT_CENTER)

	_add_label(design, "滑一滑，消一消", Rect2(34, 124, 472, 48), 32, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_add_label(design, "点按配对 · 滑动推砖", Rect2(34, 174, 472, 30), 18, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_add_panel(design, Rect2(28, 222, 484, 392), Color("#dcefe2"), Color("#c9dfd0"), 25)
	_add_panel(design, Rect2(36, 230, 468, 376), CREAM, Color("#fffdf8"), 22)
	_add_label(design, "今日小挑战", Rect2(55, 248, 220, 28), 17, INK)
	_add_label(design, "轻松开局", Rect2(352, 249, 130, 25), 14, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_home_preview()
	_add_label(design, "10 分钟清空整盘", Rect2(46, 565, 448, 30), 17, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_add_button(design, "开始游戏", Rect2(34, 660, 472, 78), _start_unlocked, CORAL, CREAM, 25, 20)
	_add_button(design, "选择关卡", Rect2(34, 757, 472, 64), _show_levels, Color("#d8eee0"), INK, 20, 17)
	_add_panel(design, Rect2(34, 848, 472, 68), Color("#fffdf8"), Color("#d6e7d9"), 18)
	_add_label(design, "已收集星星", Rect2(54, 861, 205, 20), 14, MUTED)
	_add_label(design, "%d  /  90" % _total_stars(), Rect2(54, 882, 205, 25), 19, INK)
	_add_label(design, "本地进度已保存", Rect2(277, 869, 207, 28), 14, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_home_preview() -> void:
	var kinds := Mahjong.palette(unlocked_level, 8)
	var layout := [
		0, 2, 5, -1, 1, 6,
		4, 3, 5, 7, 1, -1,
		6, 0, 2, 3, -1, 4,
		6, 7, 1, 3, 0, 5,
		2, 4, 1, 7, -1, 5,
		4, 2, 0, 6, 7, 3,
	]
	var start := Vector2(138, 290)
	_add_panel(design, Rect2(132, 284, 276, 276), Color("#865436"), Color("#71482e"), 10)
	for i in range(36):
		var token = TileTokenScript.new()
		var column := i % 6
		var row := int(i / 6)
		token.position = start + Vector2(column * 44, row * 44)
		token.size = Vector2(44, 44)
		token.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var slot: int = layout[i]
		token.configure(kinds[slot] if slot >= 0 else BoardModelScript.EMPTY)
		design.add_child(token)


func _show_levels() -> void:
	current_screen = "levels"
	_clear_design()
	_add_button(design, "返回", Rect2(26, 25, 82, 48), _show_home, CREAM, INK, 16, 13)
	_add_label(design, "选择关卡", Rect2(122, 27, 296, 44), 26, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var help := _add_button(design, "?", Rect2(458, 21, 56, 56), _open_catalog, CREAM, INK, 28, 28)
	help.tooltip_text = "特殊砖图鉴"
	_add_label(design, "已解锁到第 %d 关" % unlocked_level, Rect2(35, 83, 470, 25), 15, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(26, 127)
	scroll.size = Vector2(488, 728)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	design.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 11)
	scroll.add_child(grid)
	for level in range(1, 31):
		var item := Control.new()
		item.custom_minimum_size = Vector2(86, 88)
		grid.add_child(item)
		var locked := level > unlocked_level
		var cell_button := Button.new()
		cell_button.position = Vector2.ZERO
		cell_button.size = Vector2(86, 88)
		cell_button.focus_mode = Control.FOCUS_NONE
		cell_button.add_theme_stylebox_override("normal", _stylebox(Color("#dcebe0") if locked else CREAM, Color("#cadfd1"), 15, 1))
		cell_button.add_theme_stylebox_override("hover", _stylebox(Color("#f3fff6") if not locked else Color("#dcebe0"), TEAL, 15, 2))
		cell_button.add_theme_stylebox_override("pressed", _stylebox(Color("#d2eadb"), TEAL.darkened(0.1), 15, 2))
		cell_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		item.add_child(cell_button)
		var number_color := Color("#9aaea2") if locked else INK
		var number := _add_label(item, "%02d" % level, Rect2(0, 13, 86, 31), 23, number_color, HORIZONTAL_ALIGNMENT_CENTER)
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var star_count := int(best_stars.get(str(level), 0))
		var star_line := "- - -" if locked else "%s%s%s" % ["★" if star_count >= 1 else "·", "★" if star_count >= 2 else "·", "★" if star_count >= 3 else "·"]
		var stars := _add_label(item, star_line, Rect2(0, 50, 86, 21), 13, Color("#e8ac3d") if not locked else Color("#b6c6ba"), HORIZONTAL_ALIGNMENT_CENTER)
		stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell_button.pressed.connect(_on_level_pressed.bind(level))


func _on_level_pressed(level: int) -> void:
	if overlay_open:
		return
	if level > unlocked_level:
		_show_toast("先完成前面的关卡吧")
		return
	_start_level(level)


func _start_unlocked() -> void:
	_start_level(unlocked_level)


func _start_level(level: int) -> void:
	current_level = clampi(level, 1, 30)
	cleared_tiles = 0
	time_left = 600.0
	combo_count = 0
	combo_timer = 0.0
	undo_stack.clear()
	model = BoardModelScript.new()
	model.setup(current_level)
	goal_tiles = model.cells.size()
	_show_game()
	_show_new_special()


func _open_guide(kind: String) -> SpecialGuide:
	overlay_open = true
	overlay_kind = kind
	if board != null:
		board.input_locked = true
	var guide := SpecialGuide.new()
	guide.set_meta("overlay_item", true)
	design.add_child(guide)
	return guide


func _open_catalog() -> void:
	if overlay_open:
		return
	var guide := _open_guide("catalog")
	guide.dismissed.connect(_close_overlay, CONNECT_ONE_SHOT)
	guide.show_catalog(Special.unlocked(unlocked_level))


func _show_new_special() -> void:
	# Older saves can enter a mixed level before seeing any of its tutorials.
	for id in Special.counts(current_level):
		if id not in seen_tutorials:
			var guide := _open_guide("tutorial")
			guide.dismissed.connect(_finish_tutorial.bind(id), CONNECT_ONE_SHOT)
			guide.show_tutorial(id)
			return


func _finish_tutorial(id: int) -> void:
	seen_tutorials.append(id)
	_save_progress()
	_close_overlay()
	_show_new_special()


func _show_game() -> void:
	current_screen = "play"
	_clear_design()
	_add_button(design, "返回", Rect2(23, 24, 78, 48), _show_home, CREAM, INK, 16, 13)
	_add_label(design, "第 %02d 关" % current_level, Rect2(133, 25, 274, 46), 25, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_add_button(design, "暂停", Rect2(438, 24, 78, 48), _open_pause, CREAM, INK, 16, 13)
	_add_panel(design, Rect2(26, 86, 488, 82), CREAM, Color("#d7e7da"), 18)
	remaining_label = _add_label(design, "剩余 %d 块" % goal_tiles, Rect2(45, 100, 190, 27), 18, INK)
	moves_label = _add_label(design, "10:00", Rect2(336, 96, 156, 36), 24, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_add_panel(design, Rect2(44, 139, 452, 12), Color("#e4eee6"), Color("#e4eee6"), 6)
	progress_fill = ColorRect.new()
	progress_fill.position = Vector2(44, 139)
	progress_fill.size = Vector2(452, 12)
	progress_fill.color = TEAL
	design.add_child(progress_fill)
	progress_fill.clip_contents = true
	combo_label = _add_label(design, "", Rect2(145, 174, 250, 36), 23, INK, HORIZONTAL_ALIGNMENT_CENTER)
	combo_track = _add_panel(design, Rect2(159, 212, 222, 9), Color("#d1e3d9"), Color("#d1e3d9"), 4)
	combo_fill = ColorRect.new()
	combo_fill.position = Vector2(160, 213)
	combo_fill.size = Vector2(220, 7)
	combo_fill.color = CORAL
	design.add_child(combo_fill)
	_add_panel(design, Rect2(14, 233, 512, 516), Color("#966143"), Color("#805137"), 20)
	_add_panel(design, Rect2(14, 229, 512, 512), Color("#f7bf70"), Color("#ad7444"), 20)
	_add_panel(design, Rect2(24, 239, 492, 492), Color("#865436"), Color("#754526"), 10)
	board = BoardView.new()
	board.position = Vector2(30, 245)
	board.size = Vector2(480, 480)
	design.add_child(board)
	board.setup(model)
	board.pair_chosen.connect(_apply_move)
	board.settled.connect(_after_clear)
	_add_tool_button(Rect2(34, 801, 146, 78), "提示", 0, _use_hint, Color("#fff0c4"))
	_add_tool_button(Rect2(197, 801, 146, 78), "撤销", 1, _undo_move, Color("#dceff3"))
	_add_tool_button(Rect2(360, 801, 146, 78), "洗牌", 2, _shuffle_board, Color("#f9e0e4"))
	var caption := "同行或同列，无遮挡即可配对" if not model.cells.has(BoardModelScript.STAR) else "连消为星砖蓄能，每层多消一对"
	_add_label(design, caption, Rect2(35, 896, 470, 30), 16, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_update_game_labels()


func _apply_move(move: Dictionary, target: Vector2i) -> void:
	if overlay_open:
		return
	var before := model.snapshot()
	# Spend the charge on the tiles before this manual match advances the combo.
	var cleared := model.commit(move, target, combo_count)
	if cleared.is_empty():
		board.reset_view()
		return
	_save_undo_snapshot(before)
	cleared_tiles += cleared.size()
	combo_count += 1
	combo_timer = _combo_duration()
	if is_instance_valid(toast_label):
		toast_label.get_parent().hide()
	_update_game_labels()
	board.animate_clear(cleared)


func _combo_duration() -> float:
	return maxf(1.5, 4.5 - (combo_count - 2) * 0.3)


func _after_clear() -> void:
	if cleared_tiles == goal_tiles:
		_show_win()
	elif not model.has_possible_move():
		_show_toast("暂无配对，试试洗牌或撤销")


func _save_undo_snapshot(before: Dictionary) -> void:
	undo_stack.append({"board": before, "cleared": cleared_tiles, "combo": combo_count, "combo_timer": combo_timer})
	if undo_stack.size() > 30:
		undo_stack.pop_front()


func _undo_move() -> void:
	if overlay_open or cleared_tiles == goal_tiles:
		return
	if undo_stack.is_empty():
		board.reset_view()
		_show_toast("还没有可以撤销的操作")
		return
	var snapshot: Dictionary = undo_stack.pop_back()
	model.restore(snapshot.board)
	cleared_tiles = int(snapshot["cleared"])
	combo_count = int(snapshot.get("combo", 0))
	combo_timer = float(snapshot.get("combo_timer", 0.0))
	board.reset_view()
	_update_game_labels()
	_show_toast("已撤销")


func _use_hint() -> void:
	if overlay_open or cleared_tiles == goal_tiles:
		return
	var hint := model.find_hint()
	if hint.is_empty():
		_show_toast("暂无配对，试试洗牌或撤销")
		return
	board.show_hint(hint)
	if hint.offset == Vector2i.ZERO:
		_show_toast("轻点黄框砖块，再选一块同款" if hint.targets.size() > 1 else "轻点黄框砖块即可配对")
	else:
		var direction: Vector2i = hint.offset.sign()
		var word: String = {Vector2i.LEFT: "左", Vector2i.RIGHT: "右", Vector2i.UP: "上", Vector2i.DOWN: "下"}[direction]
		_show_toast("黄框砖块向%s滑动 %d 格" % [word, absi(hint.offset.x) + absi(hint.offset.y)])


func _shuffle_board() -> void:
	if overlay_open or cleared_tiles == goal_tiles:
		return
	var before := model.snapshot()
	if not model.shuffle_remaining():
		board.reset_view()
		_show_toast("无法洗出配对，请撤销或重新开始")
		return
	_save_undo_snapshot(before)
	board.reset_view()
	_update_game_labels()
	_show_toast("砖块已重新洗牌")


func _update_game_labels() -> void:
	if not is_instance_valid(remaining_label) or model == null:
		return
	remaining_label.text = "剩余 %d 块" % maxi(0, goal_tiles - cleared_tiles)
	moves_label.text = _format_time(ceilf(time_left))
	board.star_charge = BoardModelScript.star_charge(combo_count)
	combo_label.text = "连消 ×%d" % combo_count if combo_count >= 2 else ""
	combo_track.visible = combo_count >= 2
	combo_fill.visible = combo_track.visible
	combo_fill.size.x = 220.0 * combo_timer / _combo_duration()
	var ratio := float(cleared_tiles) / float(maxi(1, goal_tiles))
	progress_fill.size.x = 452.0 * ratio


func _open_pause() -> void:
	if overlay_open or cleared_tiles == goal_tiles:
		return
	board.reset_view()
	_show_overlay("先歇一歇", "这一关会为你保留进度。", "继续游戏", _close_overlay, "重新开始", _restart_level)
	overlay_kind = "pause"


func _restart_level() -> void:
	_start_level(current_level)


func _close_overlay() -> void:
	for child in design.get_children():
		if child.has_meta("overlay_item"):
			child.hide()
			child.queue_free()
	overlay_open = false
	overlay_kind = ""
	if board != null:
		board.input_locked = false


func _show_win() -> void:
	var stars := _calculate_stars()
	var key := str(current_level)
	best_stars[key] = maxi(stars, int(best_stars.get(key, 0)))
	if current_level == unlocked_level:
		unlocked_level = mini(30, unlocked_level + 1)
	_save_progress()
	var primary_text := "下一关" if current_level < 30 else "再玩一次"
	var primary_action: Callable = _next_level if current_level < 30 else _restart_level
	_show_overlay("闯关成功", "本关获得 %d 颗星\n用时 %s" % [stars, _format_time(600.0 - time_left)], primary_text, primary_action, "选关", _show_levels)
	overlay_kind = "win"


func _show_timeout() -> void:
	if overlay_open:
		return
	board.reset_view()
	_show_overlay("时间到啦", "还剩 %d 块，再挑战一次吧！" % (goal_tiles - cleared_tiles), "重新挑战", _restart_level, "返回选关", _show_levels)
	overlay_kind = "timeout"


func _next_level() -> void:
	_start_level(mini(30, current_level + 1))


func _calculate_stars() -> int:
	if time_left >= 240.0:
		return 3
	if time_left >= 60.0:
		return 2
	return 1


func _format_time(total_seconds: float) -> String:
	var seconds := maxi(0, int(total_seconds))
	return "%02d:%02d" % [int(seconds / 60.0), seconds % 60]


func _show_overlay(title: String, body: String, primary_text: String, primary_action: Callable, secondary_text: String, secondary_action: Callable = Callable()) -> void:
	if overlay_open:
		_close_overlay()
	overlay_open = true
	var shade := ColorRect.new()
	shade.position = Vector2.ZERO
	shade.size = DESIGN_SIZE
	shade.color = Color(INK.r, INK.g, INK.b, 0.42)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.set_meta("overlay_item", true)
	design.add_child(shade)
	var panel_rect := Rect2(62, 308, 416, 342)
	if secondary_text.is_empty():
		panel_rect = Rect2(62, 321, 416, 316)
	_add_panel(design, panel_rect, CREAM, Color("#fffdf8"), 25).set_meta("overlay_item", true)
	var title_y := panel_rect.position.y + 30.0
	var title_node := _add_label(design, title, Rect2(90, title_y, 360, 46), 28, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title_node.set_meta("overlay_item", true)
	var body_node := _add_label(design, body, Rect2(94, title_y + 60, 352, 80), 17, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	body_node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_node.set_meta("overlay_item", true)
	var button_y := panel_rect.position.y + panel_rect.size.y - (145.0 if not secondary_text.is_empty() else 82.0)
	var primary := _add_button(design, primary_text, Rect2(96, button_y, 348, 58), primary_action, CORAL, CREAM, 19, 16)
	primary.set_meta("overlay_item", true)
	if not secondary_text.is_empty():
		var secondary := _add_button(design, secondary_text, Rect2(96, button_y + 68, 348, 52), secondary_action, Color("#dcefe2"), INK, 16, 14)
		secondary.set_meta("overlay_item", true)


func _show_toast(message: String) -> void:
	if not is_instance_valid(toast_label):
		var panel := Panel.new()
		panel.position = Vector2(78, 755)
		panel.size = Vector2(384, 40)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_theme_stylebox_override("panel", _stylebox(Color("#29454c"), Color("#29454c"), 13, 1))
		design.add_child(panel)
		toast_label = _add_label(panel, message, Rect2(10, 0, 364, 40), 17, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		toast_label.text = message
		toast_label.get_parent().show()
	toast_timer = 1.7


func _add_panel(parent: Control, rect: Rect2, fill: Color, border: Color, radius: int) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _stylebox(fill, border, radius, 1))
	parent.add_child(panel)
	return panel


func _add_label(parent: Control, text: String, rect: Rect2, font_size: int, color: Color, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.text = text
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _add_button(parent: Control, text: String, rect: Rect2, action: Callable, fill: Color, text_color: Color, font_size: int, radius: int) -> Button:
	var button := Button.new()
	button.position = rect.position
	button.size = rect.size
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.add_theme_color_override("font_pressed_color", text_color)
	button.add_theme_stylebox_override("normal", _stylebox(fill, fill.darkened(0.08), radius, 1))
	button.add_theme_stylebox_override("hover", _stylebox(fill.lightened(0.06), fill.darkened(0.04), radius, 1))
	button.add_theme_stylebox_override("pressed", _stylebox(fill.darkened(0.1), fill.darkened(0.15), radius, 2))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	parent.add_child(button)
	button.pressed.connect(action)
	return button


func _add_tool_button(rect: Rect2, caption: String, glyph_kind: int, action: Callable, fill: Color) -> void:
	var button := Button.new()
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_stylebox_override("normal", _stylebox(fill, fill.darkened(0.06), 15, 1))
	button.add_theme_stylebox_override("hover", _stylebox(fill.lightened(0.08), TEAL, 15, 1))
	button.add_theme_stylebox_override("pressed", _stylebox(fill.darkened(0.08), TEAL.darkened(0.1), 15, 2))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	design.add_child(button)
	button.pressed.connect(action)
	var glyph := ToolGlyph.new()
	glyph.position = Vector2(48, 8)
	glyph.size = Vector2(50, 32)
	glyph.configure(glyph_kind, INK)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(glyph)
	var label := _add_label(button, caption, Rect2(8, 42, rect.size.x - 16, 28), 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _stylebox(fill: Color, border: Color, radius: int, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style


func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(progress_path) != OK:
		return
	unlocked_level = clampi(int(config.get_value("progress", "unlocked", 1)), 1, 30)
	best_stars = config.get_value("progress", "stars", {})
	seen_tutorials.assign(config.get_value("progress", "tutorials", []))


func _save_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("progress", "unlocked", unlocked_level)
	config.set_value("progress", "stars", best_stars)
	config.set_value("progress", "tutorials", seen_tutorials)
	config.save(progress_path)


func _total_stars() -> int:
	var total := 0
	for value in best_stars.values():
		total += int(value)
	return total
