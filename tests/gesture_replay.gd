extends SceneTree

const Main = preload("res://scripts/main.gd")
const Model = preload("res://scripts/board_model.gd")
const View = preload("res://scripts/board_view.gd")
const Special = preload("res://scripts/special_tiles.gd")

var game: Main
var board: View
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, message: String) -> void:
	if not value:
		failures.append(message)


func _button(at: Vector2i, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = (Vector2(at) + Vector2(0.5, 0.5)) * board.pitch
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	board._gui_input(event)


func _touch(at: Vector2i) -> void:
	_button(at, true)
	_button(at, false)


func _motion(at: Vector2i) -> void:
	var event := InputEventMouseMotion.new()
	event.position = (Vector2(at) + Vector2(0.5, 0.5)) * board.pitch
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	board._gui_input(event)


func _finish_effect() -> void:
	if board.tween != null:
		board.tween.custom_step(2.0)


func _test_star_charge() -> void:
	game._start_level(2)
	board = game.board
	var star := board._token(Vector2i(3, 2))
	_check(star.star_charge == 1, "Initial star charge")
	_touch(Vector2i(3, 3))
	_touch(Vector2i(2, 3))
	_finish_effect()
	_check(game.cleared_tiles == 4 and game.combo_count == 1 and star.star_charge == 1, "First star pair")
	_touch(Vector2i(3, 2))
	_finish_effect()
	_check(game.cleared_tiles == 8 and game.combo_count == 2, "Second star pair uses the displayed charge")
	game._undo_move()
	_check(game.cleared_tiles == 4 and game.model.cells.count(Model.STAR) == 2, "Undo star effect")
	game._undo_move()

	# Make horizontal pairs around the four demo stars so the first row builds a combo.
	for i in range(game.model.cells.size()):
		if game.model.cells[i] != Model.STAR:
			game.model.cells[i] = int(i / 2) % 9
	board.reset_view()
	for count in range(1, 4):
		_touch(Vector2i((count - 1) * 2, 0))
		_finish_effect()
		_check(game.combo_count == count and star.star_charge == count, "Ordinary pair %d charge" % count)
	_touch(Vector2i(3, 3))
	_touch(Vector2i(2, 3))
	_finish_effect()
	_check(game.cleared_tiles == 14 and game.combo_count == 4 and star.star_charge == 4, "Three bonus pairs, one combo step")
	game._undo_move()
	_check(game.cleared_tiles == 6 and game.combo_count == 3 and star.star_charge == 3, "Undo restores charge")

	_touch(Vector2i(3, 3))
	game._process(5.0)
	_check(board.pending.get("targets", []).size() == 2 and game.combo_count == 0, "Expiry preserves star choice")
	_check(star.star_charge == 1 and board._token(Vector2i(3, 3)).star_charge == 1, "Expiry resets star badges")
	_touch(Vector2i(2, 3))
	_finish_effect()
	_check(game.cleared_tiles == 10 and game.combo_count == 1, "Expired choice clears one bonus pair")


func _run() -> void:
	game = Main.new()
	root.add_child(game)
	# This replay exercises the board; the guide has its own first-visit test.
	game.seen_tutorials.assign(Special.ORDER)
	for level in [1, 11, 21]:
		game._start_level(level)
		board = game.board
		var m := game.model
		var original := m.cells.duplicate()
		var offer := m.find_hint()
		_touch(offer.origin)
		if offer.targets.size() > 1:
			_touch(offer.targets[0])
		_finish_effect()
		_check(game.cleared_tiles == 2 and board.tween == null, "Tap failed on level %d" % level)
		game._undo_move()
		_check(m.cells == original and game.cleared_tiles == 0, "Undo failed on level %d" % level)
		game._shuffle_board()
		game._undo_move()
		_check(m.cells == original, "Shuffle undo failed")
		_check(board._cell(Vector2(479, 479)) == Vector2i(m.cols - 1, m.rows - 1), "Board edge")

	game._start_level(1)
	board = game.board
	# Keep the two-target input fixture independent of the opening's suit distribution.
	game.model.cells.fill(Model.EMPTY)
	for spot in [8, 13, 14, 35]:
		game.model.cells[spot] = 1
	for spot in [24, 25]:
		game.model.cells[spot] = 2
	board.reset_view()
	_touch(Vector2i(2, 2))
	_check(board.pending.get("targets", []).size() == 2 and game.cleared_tiles == 0, "Two targets")
	_touch(Vector2i.ZERO)
	_check(board.pending.is_empty() and game.cleared_tiles == 0, "Cancel multiple choice")
	_touch(Vector2i(2, 2))
	_touch(Vector2i(1, 2))
	_finish_effect()
	_check(game.cleared_tiles == 2 and game.model.at(Vector2i(2, 1)) != Model.EMPTY, "Choose one target")
	_touch(Vector2i(0, 4))
	_finish_effect()
	_check(game.combo_count == 2 and game.combo_track.visible, "Timed combo")
	game._process(4.6)
	_check(game.combo_count == 0 and not game.combo_track.visible, "Combo expiration")

	_test_star_charge()

	game._start_level(1)
	board = game.board
	var model := game.model
	model.cells.fill(Model.EMPTY)
	# A pushed three-tile group and a partner off its axis.
	model.cells[29] = 1
	model.cells[23] = 2
	model.cells[17] = 3
	model.cells[22] = 1
	model.cells[0] = 3
	model.cells[1] = 2
	board.reset_view()
	var before := model.cells.duplicate()
	_button(Vector2i(5, 4), true)
	_motion(Vector2i(5, 2))
	_check(board.moving.size() == 3 and board._token(Vector2i(5, 2)).position.y == 0, "Three-tile drag")
	_check(before == model.cells, "Drag mutated the board")
	_button(Vector2i(5, 2), false)
	_finish_effect()
	_check(game.moves == 0 and model.cells == before and board.tween == null, "Unmatched drag rebound")
	_button(Vector2i(5, 4), true)
	_button(Vector2i(5, 3), false)
	_finish_effect()
	_check(game.moves == 1 and model.cells[11] == 3 and model.cells[17] == 2, "Quick flick without motion")
	game._undo_move()
	_check(model.cells == before and game.moves == 0, "Undo pushed group")
	game.queue_free()
	await process_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("Board input passed: three sizes, choice, combo, stars, rebound, flick and undo.")
	quit(0 if failures.is_empty() else 1)
