extends SceneTree

const Model = preload("res://scripts/board_model.gd")
const INITIAL := ["ABCDCC", "ABEFGG", "IEEFEC", "HDIGFH", "BGIDHF", "DBAHAI"]

var model := Model.new()
var expected: Array[int] = []
var pairs := 0
var rebounds := 0
var failed := false


# Two-digit positions are one-based row/column, as read from the 30 fps recording.
func _cell(rc: int) -> Vector2i:
	return Vector2i(rc % 10 - 1, int(rc / 10) - 1)


func _check(ok: bool, frame: int, message: String) -> void:
	if not ok and not failed:
		failed = true
		push_error("Recording frame %d: %s" % [frame, message])


func _pair(frame: int, start: int, end: int, offset := Vector2i.ZERO) -> void:
	if failed:
		return
	var origin := _cell(start)
	var target := _cell(end)
	var landing := origin + offset
	var move := model.plan(origin, offset)
	_check(model.cells == expected, frame, "planning changed the board")
	_check(move.get("landing") == landing, frame, "incorrect landing for %d" % start)
	if start == 33:
		_check(move.targets.size() == 2 and target in move.targets and _cell(23) in move.targets,
			frame, "opening tap must offer both the left and upper brushes")
	else:
		_check(move.targets == [target], frame, "expected only %d, got %s" % [end, move.targets])
	if failed:
		return

	var kind := expected[model.index(origin)]
	_check(kind != Model.EMPTY and kind == expected[model.index(target)], frame, "invalid pair")
	# At frame 457 the top two tiles in the three-tile push survive the clear.
	if start == 56:
		expected[model.index(_cell(26))] = expected[model.index(_cell(36))]
		expected[model.index(_cell(36))] = expected[model.index(_cell(46))]
	expected[model.index(origin)] = Model.EMPTY
	expected[model.index(landing)] = kind
	_check(move.grid == expected, frame, "incorrect preview or pushed tile positions")
	var cleared := model.commit(move, target)
	_check(cleared == [landing, target], frame, "incorrect clear positions: %s" % [cleared])
	expected[model.index(landing)] = Model.EMPTY
	expected[model.index(target)] = Model.EMPTY
	_check(model.cells == expected, frame, "unexpected board after clearing %d and %d" % [start, end])
	pairs += 1


func _rebound(frame: int, start: int, offset: Vector2i, unmatched: int) -> void:
	if failed:
		return
	var origin := _cell(start)
	var move := model.plan(origin, offset)
	_check(move.get("landing") == origin + offset, frame, "drag should reach the preview position")
	_check(move.targets.is_empty(), frame, "drag unexpectedly found a partner")
	_check(model.cells == expected, frame, "failed preview changed the board")
	_check(model.commit(move, _cell(unmatched)).is_empty(), frame, "failed drag cleared tiles")
	_check(model.cells == expected, frame, "rebound did not restore all tiles")
	rebounds += 1


func _initialize() -> void:
	model.rows = 6
	model.cols = 6
	for row in INITIAL:
		for letter in row:
			expected.append("ABCDEFGHI".find(letter))
	model.cells.assign(expected)

	_pair(62, 33, 32)
	_pair(118, 34, 24)
	_pair(164, 25, 26)
	_pair(198, 15, 16)
	_pair(227, 43, 53)
	_pair(256, 21, 11)
	_pair(271, 22, 12)

	_rebound(326, 44, Vector2i.UP * 2, 52)
	_rebound(354, 42, Vector2i.RIGHT, 54)
	_rebound(376, 45, Vector2i.LEFT, 56)
	_rebound(416, 45, Vector2i.UP * 2, 56)
	_pair(460, 56, 45, Vector2i.UP)
	_pair(516, 36, 55, Vector2i.DOWN * 2)

	_rebound(588, 42, Vector2i.RIGHT, 54)
	_rebound(673, 52, Vector2i.RIGHT, 44)
	_rebound(743, 26, Vector2i.LEFT * 2, 13)
	_pair(773, 35, 23, Vector2i.LEFT * 2)
	_pair(814, 26, 13, Vector2i.LEFT * 3)

	# Across gaps the logical landing precedes the visual snap toward the partner.
	_pair(921, 31, 66, Vector2i.RIGHT * 5)
	_pair(989, 14, 42, Vector2i.LEFT * 2)
	_pair(1040, 52, 44, Vector2i.UP)
	_pair(1084, 51, 62, Vector2i.RIGHT)
	_pair(1115, 54, 61, Vector2i.LEFT * 3)
	_pair(1165, 64, 41, Vector2i.UP * 2)
	_pair(1193, 65, 63, Vector2i.LEFT)

	_check(pairs == 18 and rebounds == 7 and model.cells.count(Model.EMPTY) == 36,
		1199, "incomplete replay")
	if not failed:
		print("Recording replay passed: 18 pairs, 7 rebounds, 36 empty cells.")
	quit(1 if failed else 0)
