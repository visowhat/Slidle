extends SceneTree

const Model = preload("res://scripts/board_model.gd")
const View = preload("res://scripts/board_view.gd")
const Special = preload("res://scripts/special_tiles.gd")

var model := Model.new()
var board := View.new()
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)


func _deal(faces: Dictionary, marks: Dictionary) -> void:
	model.cells.fill(Model.EMPTY)
	for i in faces:
		model.cells[i] = faces[i]
	model.modifiers = marks
	model.turns = 0
	board.reset_view()


func _point(i: int) -> Vector2:
	return board._center(Vector2i(i % model.cols, int(i / model.cols)))


func _gesture(start: int, end := -1) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = _point(start)
	event.pressed = true
	board._gui_input(event)
	if end >= 0:
		var motion := InputEventMouseMotion.new()
		motion.position = _point(end)
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		board._gui_input(motion)
		event.position = motion.position
	event.pressed = false
	board._gui_input(event)


func _match(move: Dictionary, target: Vector2i) -> void:
	board.animate_clear(model.commit(move, target))
	board.tween.pause()


func _step(seconds := 1.0) -> void:
	if board.tween != null:
		board.tween.custom_step(seconds)


func _test_ice() -> void:
	_deal({0: 3, 1: 6, 2: 2, 4: 2, 5: 3, 7: 6}, {1: Special.HIDDEN, 2: Special.ICE, 5: Special.ICE})
	await process_frame
	_gesture(1, 7)
	_check(board.tween == null and board.active == View.NONE, "Hidden tile accepted a drag")
	_gesture(7)
	_step()
	_gesture(2, 3)
	_step()
	_gesture(0, 1)
	_step()
	_check(model.turns == 0 and model.cells[2] == 2, "Hidden target or frozen move accepted")
	_gesture(2)
	_step(0.05)
	_check(board.tokens[2].position == board._corner(Vector2i(2, 0)), "Frozen tile slid during the snap")
	_step(0.14)
	await process_frame
	_check(model.turns == 1 and model.modifiers.is_empty(), "Direct ice pair or neighbor effect failed")
	_check(board.tokens[5]._progress > 0.0 and board.tokens[1]._progress > 0.0, "Missing melt or reveal")
	board.reset_view()
	_check(board.tween == null and board.tokens[5].modifier == 0 and board.tokens[1]._progress == 0.0,
		"Reset retained old effects")


func _test_pushed_back() -> void:
	# Push 12 and 13 three cells right; 16 touches the landing at 15, old slot 13 does not.
	_deal({12: 0, 13: 1, 9: 0, 21: 0, 35: 0, 28: 1}, {13: Special.HIDDEN})
	_gesture(12, 15)
	_check(board.pending.get("targets", []).size() == 2 and board.tokens[16].modifier == Special.HIDDEN,
		"Preview exposed a pushed question mark")
	_gesture(0)
	_check(board.pending.is_empty() and model.turns == 0 and board.tokens[13].modifier == Special.HIDDEN,
		"Cancelled push did not restore the hidden tile")
	_gesture(12, 15)
	_gesture(9)
	_step(0.15)
	await process_frame
	_check(board.tokens[16]._progress > 0.0 and model.cells[16] == 1, "Reveal did not follow the push")
	_step()
	_check(model.turns == 1 and board.tokens[16].modifier == 0 and board.tokens[16].kind == 1,
		"Pushed tile did not reveal its original face")


func _test_random() -> void:
	_deal({0: 0, 1: 0, 6: 1, 7: 1, 12: 2, 13: 2, 20: 3, 21: 4, 22: 5, 26: 3, 27: 4, 28: 5},
		{20: Special.RANDOM, 21: Special.RANDOM, 22: Special.RANDOM})
	var tile := board.tokens[20]
	var corner := tile.position
	board.input_locked = true
	_gesture(0)
	board.input_locked = false
	_check(model.turns == 0 and tile.random_turns == 3, "Tutorial allowed input")
	for i in 2:
		_gesture(i * 6)
		_step()
		_check(tile.kind == 3 and tile.random_turns == 2 - i, "Random countdown failed")
	_gesture(12)
	_step(0.17)
	await process_frame
	_check(tile.kind == 3 and model.cells[20] != 3 and tile._progress > 0.0, "Third turn did not flip")
	_step()
	_check(tile.kind == model.cells[20] and tile.position == corner and tile.random_turns == 3,
		"Random face or position drifted after the flip")


func _run() -> void:
	model.cells.resize(model.rows * model.cols)
	model.cells.fill(Model.EMPTY)
	root.add_child(board)
	board.size = Vector2(480, 480)
	board.setup(model)
	board.pair_chosen.connect(_match)
	await _test_ice()
	await _test_pushed_back()
	await _test_random()
	board.queue_free()
	await process_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("Special gestures passed: ice, pushed reveal, preview, countdown, flip and reset.")
	quit(0 if failures.is_empty() else 1)
