extends SceneTree

const Model = preload("res://scripts/board_model.gd")
const MahjongScript = preload("res://scripts/mahjong.gd")
const Special = preload("res://scripts/special_tiles.gd")


func _init() -> void:
	var failures: Array[String] = []
	seed(89071)
	_test_level_generation(failures)
	_test_mahjong_atlas(failures)
	_test_star_layouts(failures)
	_test_tap_and_holes(failures)
	_test_line_push_and_snap(failures)
	_test_failed_push_is_transactional(failures)
	_test_special_pair(failures)
	_test_shuffle_preserves_holes(failures)
	if failures.is_empty():
		print("BoardModel: all tests passed")
	else:
		for failure in failures:
			push_error(failure)
	quit(1 if not failures.is_empty() else 0)


func _test_mahjong_atlas(failures: Array[String]) -> void:
	var atlas := Image.new()
	var status := atlas.load_svg_from_string(FileAccess.get_file_as_string("res://assets/mahjong.svg"))
	if status != OK:
		failures.append("Mahjong atlas failed to load")
		return
	for face in range(45):
		var used := atlas.get_region(Rect2i((face % 9) * 160, int(face / 9) * 160, 160, 160)).get_used_rect()
		var should_be_empty := face in [16, 17, 44]
		if used.has_area() == should_be_empty:
			failures.append("Mahjong atlas face %d has unexpected artwork coverage" % face)


func _blank(rows := 6, cols := 6) -> Model:
	var model := Model.new()
	model.rows = rows
	model.cols = cols
	model.cells.resize(rows * cols)
	model.cells.fill(Model.EMPTY)
	return model


func _test_level_generation(failures: Array[String]) -> void:
	var total := 0
	var pushes := 0
	var seen_faces := {}
	if MahjongScript.face(Model.STAR) != 8:
		failures.append("Star tiles must show nine wan")
	for level in range(1, 31):
		var model := Model.new()
		model.setup(level)
		_check_mahjong_deal(model, seen_faces, failures)
		_check_special_deal(model, failures)
		var tier := int((level - 1) / 10)
		var side := 6 + 2 * tier
		if model.rows != side or model.cols != side or model.cells.size() != side * side:
			failures.append("Level %d has incorrect board dimensions" % level)
		if not model.has_possible_move():
			failures.append("Level %d starts without a valid move" % level)
		if model.cells.count(Model.STAR) != (4 if level % 5 == 2 else 0):
			failures.append("Level %d has the wrong star count" % level)
		var remaining := side * side
		while remaining > 0:
			var move := model.find_hint()
			if move.is_empty():
				failures.append("Level %d stalled at %d tiles" % [level, remaining])
				break
			var cleared := model.commit(move, move.targets[0])
			if cleared.size() < 2 or cleared.size() % 2 != 0:
				failures.append("Level %d proposed an invalid hint" % level)
				break
			total += 1
			if move.offset != Vector2i.ZERO:
				pushes += 1
			remaining -= cleared.size()
			if model.cells.count(Model.EMPTY) != side * side - remaining:
				failures.append("Level %d changed the tile count unexpectedly" % level)
				break
	if seen_faces.size() != 34:
		failures.append("Expected 34 non-flower faces across all levels, got %d" % seen_faces.size())
	print("30 levels without shuffling: %d moves (%d slides)" % [total, pushes])


func _check_mahjong_deal(model: Model, seen_faces: Dictionary, failures: Array[String]) -> void:
	var suits := {}
	var kinds_by_face := {}
	for kind in model.cells:
		var face := MahjongScript.face(kind)
		if face < 0 or face in [16, 17] or face >= 36:
			failures.append("Level %d dealt a flower or invalid face %d" % [model.level, face])
			return
		var suit_id := int(face / MahjongScript.COLUMNS)
		if kind != Model.STAR and suit_id != MahjongScript.Suit.HONOR and face % MahjongScript.COLUMNS >= MahjongScript.rank_limit(model.level):
			failures.append("Level %d dealt a locked numbered face %d" % [model.level, face])
		if suit_id == MahjongScript.Suit.HONOR and model.level < 11:
			failures.append("Level %d dealt an honor before level 11" % model.level)
		if kinds_by_face.get(face, kind) != kind:
			failures.append("Level %d has different kinds sharing face %d" % [model.level, face])
			return
		kinds_by_face[face] = kind
		seen_faces[face] = true
		suits[int(face / 9)] = true
	for kind in kinds_by_face.values():
		if model.cells.count(kind) % 2 != 0:
			failures.append("Level %d has an unpaired kind %d" % [model.level, kind])
	var actual := suits.keys()
	actual.sort()
	var expected := [MahjongScript.Suit.WAN, MahjongScript.Suit.DOT, MahjongScript.Suit.BAMBOO]
	if model.level >= 11:
		expected.append(MahjongScript.Suit.HONOR)
	expected.sort()
	if actual != expected:
		failures.append("Level %d has unexpected suits %s" % [model.level, actual])
	if model.level == 1 and kinds_by_face.size() != 15:
		failures.append("Level 1 must show all three suits from 1 to 5")
	if model.level == 10 and suits.has(MahjongScript.Suit.HONOR):
		failures.append("Level 10 must not contain honor tiles")
	if model.level == 11 and not suits.has(MahjongScript.Suit.HONOR):
		failures.append("Level 11 must introduce honor tiles")


func _check_special_deal(model: Model, failures: Array[String]) -> void:
	var counts := Special.counts(model.level)
	var actual := model.modifiers.values()
	var pool := {}
	for i in model.modifiers:
		if model.cells[i] == Model.STAR or model.cells[i] == Model.EMPTY:
			failures.append("Invalid special overlap on level %d" % model.level)
		if model.modifiers[i] == Special.RANDOM:
			pool[model.cells[i]] = true
	if actual.count(1) + actual.count(2) != counts.get(Special.ICE, 0) or actual.count(2) != Special.DOUBLE_ICE.get(model.level, 0):
		failures.append("Wrong ice distribution on level %d" % model.level)
	if actual.count(Special.HIDDEN) != counts.get(Special.HIDDEN, 0):
		failures.append("Wrong hidden count on level %d" % model.level)
	if pool.size() != counts.get(Special.RANDOM, 0) or actual.count(Special.RANDOM) != pool.size() or pool.size() in [1, 2]:
		failures.append("Invalid random pool on level %d" % model.level)


func _test_star_layouts(failures: Array[String]) -> void:
	var model := Model.new()
	for level in [2, 7, 12, 17, 22, 27]:
		var layouts := []
		for _attempt in range(4):
			model.setup(level)
			_check_special_deal(model, failures)
			var stars: Array[int] = []
			for i in range(model.cells.size()):
				if model.cells[i] == Model.STAR:
					stars.append(i)
			if stars.size() != 4 or (level == 2 and stars != [14, 15, 20, 21]):
				failures.append("Level %d has unexpected star positions: %s" % [level, stars])
			if stars not in layouts:
				layouts.append(stars)
		if level != 2 and layouts.size() < 2:
			failures.append("Level %d should vary star positions on replay" % level)
	for level in Special.RANDOM_COUNTS:
		model.setup(level)
		_check_special_deal(model, failures)
		if not model._has_hint_route():
			failures.append("Unsolvable random-tile layout on level %d" % level)


func _test_tap_and_holes(failures: Array[String]) -> void:
	var model := _blank()
	model.cells[model.index(Vector2i(1, 1))] = 2
	model.cells[model.index(Vector2i(4, 1))] = 2
	model.cells[model.index(Vector2i(2, 2))] = 3
	model.cells[model.index(Vector2i(2, 3))] = 3
	model.cells[model.index(Vector2i(3, 1))] = 4
	if not model.plan(Vector2i(1, 1)).targets.is_empty():
		failures.append("A different tile should block line of sight")
	model.cells[model.index(Vector2i(3, 1))] = Model.EMPTY
	var move := model.plan(Vector2i(1, 1))
	if move.targets != [Vector2i(4, 1)]:
		failures.append("A tap should match an unobstructed same-row tile across holes")
	var cleared := model.commit(move, Vector2i(4, 1))
	if cleared.size() != 2 or model.at(Vector2i(1, 1)) != Model.EMPTY or model.at(Vector2i(4, 1)) != Model.EMPTY:
		failures.append("A match should leave holes at both original cells")
	if model.at(Vector2i(2, 2)) != 3 or model.at(Vector2i(2, 3)) != 3:
		failures.append("A pair match should not remove unrelated tiles")


func _test_line_push_and_snap(failures: Array[String]) -> void:
	var model := _blank()
	model.cells[model.index(Vector2i(2, 0))] = 2
	model.cells[model.index(Vector2i(2, 1))] = 3
	model.cells[model.index(Vector2i(2, 2))] = 4
	model.cells[model.index(Vector2i(4, 2))] = 2
	var move := model.plan(Vector2i(2, 0), Vector2i(0, 2))
	if move.targets != [Vector2i(4, 2)]:
		failures.append("A dragged tile should match a same-row target beyond an empty gap")
	if move.grid[model.index(Vector2i(2, 1))] != Model.EMPTY or move.grid[model.index(Vector2i(2, 2))] != 2:
		failures.append("A push should move the contiguous line by the dragged distance")
	var cleared := model.commit(move, Vector2i(4, 2))
	if cleared.size() != 2 or model.at(Vector2i(2, 2)) != Model.EMPTY:
		failures.append("The dragged tile should be removed after aligning with its pair")
	if model.at(Vector2i(2, 3)) != 3 or model.at(Vector2i(2, 4)) != 4:
		failures.append("The non-matching pushed tiles should stay in their new positions")


func _test_failed_push_is_transactional(failures: Array[String]) -> void:
	var model := _blank()
	model.cells[model.index(Vector2i(3, 3))] = 0
	model.cells[model.index(Vector2i(3, 4))] = 1
	model.cells[model.index(Vector2i(1, 5))] = 1
	var before: Array[int] = model.cells.duplicate()
	var move := model.plan(Vector2i(3, 3), Vector2i(0, 1))
	if not move.targets.is_empty() or model.cells != before:
		failures.append("An unmatched moved tile should rebound without changing the board")
	var blocked := _blank()
	blocked.cells[blocked.index(Vector2i(3, 4))] = 0
	blocked.cells[blocked.index(Vector2i(3, 5))] = 1
	var no_space := blocked.plan(Vector2i(3, 4), Vector2i.DOWN)
	if no_space.has("grid") or blocked.at(Vector2i(3, 4)) != 0:
		failures.append("A piece pushed against an occupied edge should stay in place")
	model.cells[model.index(Vector2i(3, 4))] = 0
	if not model.plan(Vector2i(3, 3), Vector2i.DOWN).targets.is_empty():
		failures.append("The tiles moving together at 56.6s must not match each other")
	if not model.plan(Vector2i(3, 3), Vector2i(1, 1)).targets.is_empty():
		failures.append("Diagonal moves must be rejected")


func _test_special_pair(failures: Array[String]) -> void:
	var model := _blank()
	model.cells[model.index(Vector2i(1, 1))] = Model.STAR
	model.cells[model.index(Vector2i(4, 1))] = Model.STAR
	model.cells[model.index(Vector2i(3, 3))] = Model.STAR
	model.cells[model.index(Vector2i(4, 3))] = Model.STAR
	model.cells[model.index(Vector2i(0, 2))] = 3
	model.cells[model.index(Vector2i(5, 3))] = 3
	model.cells[model.index(Vector2i(0, 0))] = 1
	model.cells[model.index(Vector2i(5, 5))] = 1
	model.cells[model.index(Vector2i(0, 1))] = 1
	model.cells[model.index(Vector2i(5, 4))] = 1
	var initial := model.cells.duplicate()
	# Includes repeated kinds, excess charge and a final pair with no ordinary tiles.
	for combo in [0, 1, 2, 3, 20]:
		model.cells = initial.duplicate()
		var move := model.plan(Vector2i(1, 1))
		var cleared := model.commit(move, Vector2i(4, 1), combo)
		var expected := 2 + 2 * clampi(combo, 1, 3)
		if cleared.size() != expected or model.cells.count(Model.STAR) != 2:
			failures.append("Incorrect bonus at combo %d" % combo)
		move = model.plan(Vector2i(3, 3))
		cleared = model.commit(move, Vector2i(4, 3), 2)
		if cleared.size() != 10 - expected or model.cells.count(Model.EMPTY) != 36:
			failures.append("Second star pair did not respect available pairs at combo %d" % combo)


func _test_shuffle_preserves_holes(failures: Array[String]) -> void:
	var model := Model.new()
	model.setup(1)
	var move := model.find_hint()
	var holes := model.commit(move, move.targets[0])
	var inventory := model.cells.duplicate()
	inventory.sort()
	model.shuffle_remaining()
	var after := model.cells.duplicate()
	after.sort()
	if after != inventory:
		failures.append("Shuffle changed tile inventory")
	for cell in holes:
		if model.at(cell) != Model.EMPTY:
			failures.append("Shuffle should preserve removed cells")
	if not model.has_possible_move():
		failures.append("Shuffle should leave at least one possible move")
