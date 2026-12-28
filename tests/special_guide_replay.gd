extends SceneTree

const Main = preload("res://scripts/main.gd")
const Guide = preload("res://scripts/special_guide.gd")
const Demo = preload("res://scripts/special_demo.gd")
const Special = preload("res://scripts/special_tiles.gd")
const FIRST_LEVELS := [2, 6, 10, 14]

var game: Main
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)


func _guide() -> Guide:
	for node in game.design.get_children():
		if node is Guide and not node.is_queued_for_deletion():
			return node
	return null


func _press_action() -> void:
	for child in _guide().panel.get_children():
		if child is Button and not child.text.is_empty():
			child.pressed.emit()
			return
	failures.append("Missing guide action")


func _check_demo(id: int) -> void:
	var title_found := false
	var demo_found := false
	for child in _guide().panel.get_children():
		if child is Label and child.text == Special.title(id):
			title_found = true
		if child is Demo:
			demo_found = true
			child.loop.pause()
			for i in range(70):
				child.loop.custom_step(0.1)
			_check(not child.caption.text.is_empty(), "Blank demonstration")
	_check(title_found and demo_found, "Wrong tutorial for %s" % Special.title(id))


func _check_catalog(count: int) -> void:
	game._show_levels()
	for child in game.design.get_children():
		if child is Button and child.text == "?" and not child.is_queued_for_deletion():
			child.pressed.emit()
			break
	_check(game.overlay_kind == "catalog", "Missing question-mark entry")
	var entries := []
	for child in _guide().panel.get_children():
		if child is Button and child.text.is_empty():
			entries.append(child)
	_check(entries.size() == count, "Catalog should contain %d entries" % count)
	if count > 0:
		entries[-1].pressed.emit()
		_check_demo(Special.ORDER[count - 1])
		_press_action()
		_check(game.overlay_kind == "catalog", "Replay must return to the catalog")
	_press_action()
	_check(not game.overlay_open and game.current_screen == "levels", "Catalog exit")


func _run() -> void:
	var test_path := "user://guide-test-%d.cfg" % Time.get_ticks_usec()
	game = Main.new()
	game.progress_path = test_path
	root.add_child(game)
	_check_catalog(0)
	for i in range(FIRST_LEVELS.size()):
		var level: int = FIRST_LEVELS[i]
		game.unlocked_level = level
		game._start_level(level)
		_check(game.overlay_kind == "tutorial" and game.board.input_locked, "First encounter missing")
		_check_demo(Special.ORDER[i])
		game._process(7.0)
		game._shuffle_board()
		_check(game.time_left == 600.0 and game.undo_stack.is_empty(), "Tutorial did not pause play")
		_press_action()
		_check(not game.overlay_open and not game.board.input_locked, "Tutorial did not release input")
		game._restart_level()
		_check(not game.overlay_open, "Tutorial repeated")
		_check_catalog(i + 1)
		await process_frame
	game.queue_free()
	await process_frame
	game = Main.new()
	game.progress_path = test_path
	root.add_child(game)
	_check(game.seen_tutorials == Special.ORDER and game.unlocked_level == 14, "Tutorial save failed")
	game._start_level(14)
	_check(not game.overlay_open, "Tutorial repeated after reload")
	for i in range(3):
		var move := game.model.find_hint()
		game._apply_move(move, move.targets[0])
		game.board.tween.custom_step(2.0)
	var after := game.model.snapshot()
	game._undo_move()
	_check(game.moves == 2 and game.combo_count == 2, "Random turn undo")
	var next := game.model.find_hint()
	game._apply_move(next, next.targets[0])
	_check(game.model.snapshot() == after, "Redo changed the random pool")
	game.seen_tutorials.clear()
	game._start_level(30)
	for id in [Special.ICE, Special.HIDDEN, Special.RANDOM]:
		_check_demo(id)
		_press_action()
	_check(not game.overlay_open, "Mixed board tutorial queue did not finish")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
	for message in failures:
		push_error(message)
	if failures.is_empty():
		print("Guide passed: unlocks, animation, timer, replay, persistence, undo and mixed levels.")
	quit(0 if failures.is_empty() else 1)
