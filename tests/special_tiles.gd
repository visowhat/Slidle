extends SceneTree

const Model = preload("res://scripts/board_model.gd")
const Special = preload("res://scripts/special_tiles.gd")

var board: Model
var failures: Array[String] = []


func _init() -> void:
	_test_frozen()
	_test_hidden_push()
	_test_star_neighbors()
	_test_random_cycle()
	_test_random_survivors()
	_test_shuffle()
	for message in failures:
		push_error(message)
	if failures.is_empty():
		print("Special tiles passed: ice, hidden, star neighbors, random pool and undo.")
	quit(0 if failures.is_empty() else 1)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)


# Same one-based row/column notation as the recording replay (23 = row 2, column 3).
func _cell(rc: int) -> Vector2i:
	return Vector2i(rc % 10 - 1, int(rc / 10) - 1)


func _deal(faces: Dictionary, marks: Dictionary) -> void:
	board = Model.new()
	board.rng.seed = 731
	board.cells.resize(board.rows * board.cols)
	board.cells.fill(Model.EMPTY)
	for rc in faces:
		board.cells[board.index(_cell(rc))] = faces[rc]
	for rc in marks:
		board.modifiers[board.index(_cell(rc))] = marks[rc]


func _mark(rc: int) -> int:
	return board.modifiers.get(board.index(_cell(rc)), Special.NONE)


func _pair(a: int, b: int, offset := Vector2i.ZERO, combo := 0) -> void:
	var move := board.plan(_cell(a), offset)
	var cleared := board.commit(move, _cell(b), combo)
	_check(not cleared.is_empty(), "Expected to match %d to %d" % [a, b])


func _test_frozen() -> void:
	_deal({11: 1, 12: 2, 14: 2, 42: 1}, {12: Special.ICE})
	for rc in [11, 12]:
		_check(board.slide(_cell(rc), Vector2i.RIGHT).limit == 0, "Frozen tile moved from %d" % rc)
		_check(board.plan(_cell(rc), Vector2i.RIGHT).targets.is_empty(), "Cannot push or drag ice")
	_check(_cell(12) in board.plan(_cell(14)).targets, "Ice can be a direct target")
	_pair(12, 14)
	_check(_mark(12) == Special.NONE and board.at(_cell(12)) == Model.EMPTY, "Direct ice clear")


func _test_hidden_push() -> void:
	_deal({23: 3, 43: 3}, {23: Special.HIDDEN})
	_check(board.slide(_cell(23), Vector2i.RIGHT).limit == 0, "Hidden tile initiated a slide")
	_check(board.plan(_cell(23)).targets.is_empty() and board.plan(_cell(43)).targets.is_empty(),
		"Hidden face participated as origin or target")
	_check(board.find_hint().is_empty(), "Hint exposed a hidden match")

	# Push 21,22,23 two cells right. The question mark at 25 is not next to the landing at 23.
	_deal({21: 1, 22: 2, 23: 3, 43: 1, 11: 4, 13: 4, 34: 2, 45: 3},
		{23: Special.HIDDEN, 11: Special.ICE, 13: Special.ICE})
	var original := board.snapshot()
	var move := board.plan(_cell(21), Vector2i.RIGHT * 2)
	_check(move.get("modifiers", {}).get(board.index(_cell(25))) == Special.HIDDEN
		and _mark(23) == Special.HIDDEN, "Push preview must move the mark without committing")
	board.commit(move, _cell(43))
	_check(_mark(25) == Special.HIDDEN and _mark(23) == Special.NONE, "Hidden mark left behind")
	_check(_mark(13) == Special.NONE and _mark(11) == Special.ICE, "Thaw at landing, not origin")
	_pair(24, 34)
	_check(_mark(25) == Special.NONE and board.at(_cell(25)) == 3, "Neighbor did not reveal face")
	_pair(25, 45)
	board.restore(original)
	_check(_mark(23) == Special.HIDDEN and _mark(13) == Special.ICE and board.turns == 0,
		"Undo did not restore the question mark, ice and turn counter")


func _test_star_neighbors() -> void:
	# The star and bonus columns touch the same double ice at 22 from opposite sides.
	_deal({21: Model.STAR, 31: Model.STAR, 22: 1, 32: 2, 23: 3, 33: 3, 52: 2, 54: 1,
		14: 4, 44: 4, 15: 5, 45: 5, 16: 6, 46: 6, 56: 7, 66: 7},
		{22: 2, 32: Special.HIDDEN, 14: Special.ICE, 44: Special.HIDDEN,
		15: Special.RANDOM, 16: Special.RANDOM, 56: Special.RANDOM})
	_pair(21, 31, Vector2i.ZERO, 10)
	_check(board.turns == 1 and board.cells.count(Model.EMPTY) == 24
		and board.at(_cell(23)) == Model.EMPTY and board.at(_cell(33)) == Model.EMPTY,
		"Bonus must select only ordinary pairs without extra turns")
	_check(_mark(22) == 1 and _mark(32) == Special.NONE, "One thaw per turn and adjacent reveal")
	_check(_mark(14) == Special.ICE and _mark(44) == Special.HIDDEN, "Diagonal hit")
	_pair(32, 52)
	_check(_mark(22) == Special.NONE and board.at(_cell(22)) == 1, "Second layer did not thaw")


func _test_random_cycle() -> void:
	_deal({11: 1, 12: 2, 13: 3, 31: 1, 32: 2, 33: 3, 41: 4, 42: 4, 51: 5, 52: 5, 61: 6, 62: 6},
		{11: Special.RANDOM, 12: Special.RANDOM, 13: Special.RANDOM})
	board.commit(board.plan(_cell(11)), _cell(12))
	board.find_hint()
	_check(board.turns == 0 and board.random_left() == 3, "Failure or hint consumed a turn")
	_pair(41, 42)
	_pair(51, 52)
	_check(board.random_left() == 1 and board.cells.slice(0, 3) == [1, 2, 3], "Premature reroll")
	var before := board.snapshot()
	_pair(61, 62)
	var after := board.cells.duplicate()
	var faces := after.slice(0, 3)
	faces.sort()
	_check(faces == [1, 2, 3] and board.random_left() == 3, "Random pool or countdown changed")
	for rc in [11, 12, 13]:
		_check(_mark(rc) == Special.RANDOM and board.at(_cell(rc)) != rc - 10, "Unchanged random face")
	board.restore(before)
	_check(board.turns == 2 and board.cells.slice(0, 3) == [1, 2, 3], "Undo did not rewind the pool")
	_pair(61, 62)
	_check(board.cells == after, "Redo after undo did not reproduce the random deal")


func _test_random_survivors() -> void:
	_deal({11: 1, 12: 2, 16: 3, 33: 1, 34: 3, 36: 2, 41: 4, 42: 4, 51: 5, 52: 5,
		43: 6, 44: 6, 53: 7, 54: 7}, {11: Special.RANDOM, 12: Special.RANDOM, 16: Special.RANDOM})
	_pair(11, 33, Vector2i.RIGHT * 2)
	_check(_mark(14) == Special.RANDOM and board.modifiers.size() == 2, "Pushed random tile lost")
	_pair(41, 42)
	_pair(51, 52)
	_check(board.at(_cell(14)) == 3 and board.at(_cell(16)) == 2, "Only surviving faces should swap")
	_pair(14, 34)
	_pair(43, 44)
	_pair(53, 54)
	_check(board.turns == 6 and board.random_left() == 0 and board.at(_cell(16)) == 2,
		"The final random face must stay fixed")
	_pair(16, 36)
	_check(board.modifiers.is_empty() and board.cells.count(Model.EMPTY) == 36, "Pool not exhausted")


func _inventory() -> Dictionary:
	var counts := {}
	for i in range(board.cells.size()):
		var tile := Vector2i(board.cells[i], board.modifiers.get(i, Special.NONE))
		counts[tile] = counts.get(tile, 0) + 1
	return counts


func _test_shuffle() -> void:
	_deal({11: 1, 12: 2, 13: 3, 14: 4, 15: 5, 16: Model.STAR,
		21: 1, 22: 2, 23: 3, 24: 4, 25: 5, 26: Model.STAR, 61: 6, 62: 6},
		{11: Special.ICE, 12: Special.HIDDEN, 13: Special.RANDOM, 14: Special.RANDOM, 15: Special.RANDOM})
	_pair(61, 62)
	var before := board.snapshot()
	var inventory := _inventory()
	for _attempt in range(3):
		_check(board.shuffle_remaining() and board.has_possible_move(), "Shuffle failed on a playable deal")
		_check(_inventory() == inventory, "Shuffle detached modifiers from their faces")
		_check(_mark(11) == Special.ICE and board.at(_cell(11)) == 1, "Shuffle moved ice")
		_check(board.turns == 1 and board.random_left() == 2, "Shuffle advanced the reroll timer")
		for i in range(board.cells.size()):
			if before.cells[i] == Model.EMPTY:
				_check(board.cells[i] == Model.EMPTY, "Shuffle filled a hole")

	_deal({11: 1, 12: 1, 21: 2, 22: 2},
		{11: Special.HIDDEN, 12: Special.HIDDEN, 21: Special.HIDDEN, 22: Special.HIDDEN})
	before = board.snapshot()
	_check(not board.shuffle_remaining(), "Hidden-only shuffle cannot produce a match")
	_check(board.snapshot() == before, "Failed shuffle must preserve the full state")
