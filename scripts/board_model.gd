extends RefCounted
class_name BoardModel

const Mahjong = preload("res://scripts/mahjong.gd")
const Special = preload("res://scripts/special_tiles.gd")
const EMPTY := -1
const STAR := Mahjong.STAR
const DIRECTIONS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
# Tuned openings: level 1 introduces a two-way tap, all levels have a no-shuffle route.
const SEED_OFFSETS := {1: 349, 4: 2, 5: 1, 8: 1, 10: 1, 19: 1, 24: 2, 26: 1, 28: 1}

var level := 1
var rows := 6
var cols := 6
var kind_count := 9
var cells: Array[int] = []
var modifiers := {}
var turns := 0
var rng := RandomNumberGenerator.new()


func setup(level_number: int, fresh_layout := true) -> void:
	level = clampi(level_number, 1, 30)
	var tier := int((level - 1) / 10)
	rows = 6 + tier * 2
	cols = rows
	turns = 0
	modifiers.clear()
	rng.seed = 89071 + level * 7919 + int(SEED_OFFSETS.get(level, 0))
	cells.clear()
	var counts := Special.counts(level)
	var star_pairs: int = int(counts.get(Special.STAR, 0) / 2)
	var ordinary_pairs := int(rows * cols / 2) - star_pairs
	var kinds := Mahjong.palette(level, ordinary_pairs)
	kind_count = kinds.size()
	var pairs := kinds.duplicate()
	for extra in range(ordinary_pairs - pairs.size()):
		pairs.append(kinds[(level + extra) % kinds.size()])
	_shuffle(pairs)
	if level == 2:
		cells.resize(rows * cols)
		cells.fill(EMPTY)
		var mid := int(rows / 2) - 1
		for y in [mid, mid + 1]:
			for x in [mid, mid + 1]:
				cells[index(Vector2i(x, y))] = STAR
		for kind in pairs:
			for _copy in 2:
				var spot := cells.find(EMPTY)
				cells[spot] = kind
		return
	for kind in pairs:
		cells.append_array([kind, kind])
	if star_pairs > 0:
		cells.append_array([STAR, STAR, STAR, STAR])
	var safe_layout := cells.duplicate()
	if fresh_layout:
		var fallback_state := rng.state
		# Keep a randomized opening while checking the complete no-shuffle route.
		for _attempt in range(8):
			cells = safe_layout.duplicate()
			if counts.has(Special.STAR) or counts.has(Special.RANDOM):
				rng.seed = randi()
			_shuffle(cells)
			_place_modifiers(counts)
			if _has_hint_route():
				return
		cells = safe_layout
		rng.state = fallback_state
	_place_modifiers(counts)
	if not has_possible_move():
		_make_pair()


func _place_modifiers(counts: Dictionary) -> void:
	modifiers.clear()
	if counts.is_empty() or (counts.size() == 1 and counts.has(Special.STAR)):
		return
	var spots: Array[int] = []
	for i in range(cells.size()):
		if cells[i] != STAR:
			spots.append(i)
	_shuffle(spots)
	# Pick different existing faces for the pool; even the last two can always swap.
	var faces := {}
	var pool_size: int = counts.get(Special.RANDOM, 0)
	for spot in spots:
		if faces.size() == pool_size:
			break
		if not faces.has(cells[spot]):
			faces[cells[spot]] = true
			modifiers[spot] = Special.RANDOM
	for id in [Special.HIDDEN, Special.ICE]:
		var left: int = counts.get(id, 0)
		for spot in spots:
			if left == 0:
				break
			if not modifiers.has(spot):
				modifiers[spot] = 2 if id == Special.ICE and left <= Special.DOUBLE_ICE.get(level, 0) else id
				left -= 1


func _has_hint_route() -> bool:
	var trial := BoardModel.new()
	trial.rows = rows
	trial.cols = cols
	trial.restore(snapshot())
	var remaining := cells.size()
	while remaining > 0:
		var move := trial.find_hint()
		if move.is_empty():
			return false
		var cleared := trial.commit(move, move.targets[0])
		if cleared.is_empty():
			return false
		remaining -= cleared.size()
	return true


func snapshot() -> Dictionary:
	return {"cells": cells.duplicate(), "modifiers": modifiers.duplicate(),
		"turns": turns, "rng_state": rng.state}


func restore(state: Dictionary) -> void:
	cells = state.cells.duplicate()
	modifiers = state.modifiers.duplicate()
	turns = state.turns
	rng.state = state.rng_state


func inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < cols and cell.y >= 0 and cell.y < rows


func index(cell: Vector2i) -> int:
	return cell.y * cols + cell.x


func at(cell: Vector2i) -> int:
	return cells[index(cell)] if inside(cell) else EMPTY


func is_hidden(cell: Vector2i) -> bool:
	return inside(cell) and modifiers.get(index(cell), 0) == Special.HIDDEN


func random_left() -> int:
	if modifiers.values().count(Special.RANDOM) <= 1:
		return 0
	return Special.RANDOM_INTERVAL - turns % Special.RANDOM_INTERVAL


func _shuffle(values: Array[int]) -> void:
	for i in range(values.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var value := values[i]
		values[i] = values[j]
		values[j] = value


func slide(origin: Vector2i, direction: Vector2i) -> Dictionary:
	var line: Array[Vector2i] = []
	var limit := 0
	if direction in DIRECTIONS and at(origin) != EMPTY and not is_hidden(origin):
		# Only the unbroken stretch in front of the finger travels with it.
		var cursor := origin
		while at(cursor) != EMPTY:
			if modifiers.get(index(cursor), 0) > 0:
				return {"line": line, "limit": 0}
			line.append(cursor)
			cursor += direction
		while inside(cursor) and at(cursor) == EMPTY:
			limit += 1
			cursor += direction
	return {"line": line, "limit": limit}


func _targets(grid: Array[int], marks: Dictionary, origin: Vector2i, pushed: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for direction in DIRECTIONS:
		# A tile already travelling in the same group cannot be its partner.
		if direction == pushed:
			continue
		var cursor: Vector2i = origin + direction
		while inside(cursor) and grid[index(cursor)] == EMPTY:
			cursor += direction
		if inside(cursor) and grid[index(cursor)] == grid[index(origin)] and marks.get(index(cursor), 0) != Special.HIDDEN:
			result.append(cursor)
	return result


func plan(origin: Vector2i, offset := Vector2i.ZERO) -> Dictionary:
	var invalid := {"targets": []}
	if at(origin) == EMPTY or is_hidden(origin):
		return invalid
	var grid := cells
	var marks := modifiers
	var pushed := Vector2i.ZERO
	if offset != Vector2i.ZERO:
		var direction := offset.sign()
		var shift := slide(origin, direction)
		if absi(offset.x) + absi(offset.y) > shift.limit:
			return invalid
		grid = cells.duplicate()
		marks = modifiers.duplicate()
		var line: Array[Vector2i] = shift.line
		if line.size() > 1:
			pushed = direction
		for i in range(line.size() - 1, -1, -1):
			var source := index(line[i])
			var destination := index(line[i] + offset)
			grid[destination] = grid[source]
			grid[source] = EMPTY
			if marks.has(source):
				marks[destination] = marks[source]
				marks.erase(source)
	var landing := origin + offset
	return {
		"origin": origin, "offset": offset, "landing": landing, "grid": grid,
		"modifiers": marks, "targets": _targets(grid, marks, landing, pushed)
	}


static func star_charge(combo_count: int) -> int:
	return maxi(1, combo_count)


func commit(move: Dictionary, target: Vector2i, combo_count := 0) -> Array[Vector2i]:
	var cleared: Array[Vector2i] = []
	if target not in move.get("targets", []):
		return cleared
	var fresh := plan(move.origin, move.offset)
	if target not in fresh.targets:
		return cleared
	cells = fresh.grid
	modifiers = fresh.modifiers
	var landing: Vector2i = fresh.landing
	var bonus := at(landing) == STAR
	cleared.append(landing)
	cleared.append(target)
	cells[index(landing)] = EMPTY
	cells[index(target)] = EMPTY
	modifiers.erase(index(landing))
	modifiers.erase(index(target))
	if bonus:
		_clear_bonus_pairs(cleared, star_charge(combo_count))
	_resolve_neighbors(cleared)
	turns += 1
	if turns % Special.RANDOM_INTERVAL == 0:
		_rotate_pool()
	return cleared


func _resolve_neighbors(cleared: Array[Vector2i]) -> void:
	# Gather first: two hits from the same match still melt only one layer.
	var affected := {}
	for cell in cleared:
		for direction in DIRECTIONS:
			var neighbor: Vector2i = cell + direction
			if inside(neighbor):
				var spot := index(neighbor)
				if modifiers.has(spot):
					affected[spot] = true
	for spot in affected:
		var mark: int = modifiers[spot]
		if mark == Special.HIDDEN or mark == Special.ICE:
			modifiers.erase(spot)
		elif mark > Special.ICE:
			modifiers[spot] = mark - 1


func _rotate_pool() -> void:
	# The surviving tiles are the pool. A shuffled cycle has no fixed positions.
	var spots: Array[int] = []
	for spot in modifiers:
		if modifiers[spot] == Special.RANDOM:
			spots.append(spot)
	if spots.size() < 2:
		return
	_shuffle(spots)
	var last := cells[spots[-1]]
	for i in range(spots.size() - 1, 0, -1):
		cells[spots[i]] = cells[spots[i - 1]]
	cells[spots[0]] = last


func _clear_bonus_pairs(cleared: Array[Vector2i], pairs: int) -> void:
	# Pair ordinary tiles in board order, ignoring obstructions and other stars.
	var first := {}
	for i in range(cells.size()):
		var kind := cells[i]
		if kind == EMPTY or kind == STAR or modifiers.has(i):
			continue
		if not first.has(kind):
			first[kind] = i
			continue
		for spot in [first[kind], i]:
			cleared.append(Vector2i(spot % cols, int(spot / cols)))
			cells[spot] = EMPTY
		first.erase(kind)
		pairs -= 1
		if pairs == 0:
			break


func find_hint() -> Dictionary:
	# Taps first, then shortest slides, including those pushing other tiles.
	var origins: Array[Vector2i] = []
	for i in range(cells.size()):
		if cells[i] == EMPTY or modifiers.get(i, 0) == Special.HIDDEN:
			continue
		var origin := Vector2i(i % cols, int(i / cols))
		if cells[i] == STAR:
			origins.push_front(origin)
		else:
			origins.append(origin)
	for origin in origins:
		var options := _targets(cells, modifiers, origin, Vector2i.ZERO)
		if not options.is_empty():
			return plan(origin)
	var best := {}
	var shortest := maxi(rows, cols)
	for origin in origins:
		for direction in DIRECTIONS:
			var limit: int = slide(origin, direction).limit
			for distance in range(1, mini(shortest, limit + 1)):
				var move := plan(origin, direction * distance)
				if not move.targets.is_empty():
					if distance == 1:
						return move
					best = move
					shortest = distance
					break
	return best


func has_possible_move() -> bool:
	return not find_hint().is_empty()


func shuffle_remaining() -> bool:
	var spots: Array[int] = []
	for i in range(cells.size()):
		if cells[i] != EMPTY and modifiers.get(i, 0) <= 0:
			spots.append(i)
	if spots.size() < 2:
		return false
	var before := snapshot()
	for _attempt in range(6):
		for i in range(spots.size() - 1, 0, -1):
			_swap_tiles(spots[i], spots[rng.randi_range(0, i)])
		if has_possible_move():
			return true
	if _make_pair():
		return true
	restore(before)
	return false


func _swap_tiles(a: int, b: int) -> void:
	if a == b:
		return
	var face := cells[a]
	cells[a] = cells[b]
	cells[b] = face
	var mark: int = modifiers.get(a, 0)
	if modifiers.has(b):
		modifiers[a] = modifiers[b]
	else:
		modifiers.erase(a)
	if mark != 0:
		modifiers[b] = mark
	else:
		modifiers.erase(b)


func _make_pair() -> bool:
	for i in range(cells.size()):
		if cells[i] == EMPTY or modifiers.get(i, 0) == Special.HIDDEN:
			continue
		for partner in range(cells.size()):
			if partner == i or cells[partner] != cells[i] or modifiers.get(partner, 0) not in [0, Special.RANDOM]:
				continue
			for direction in DIRECTIONS:
				var cursor: Vector2i = Vector2i(i % cols, int(i / cols)) + direction
				while inside(cursor) and at(cursor) == EMPTY:
					cursor += direction
				if inside(cursor) and modifiers.get(index(cursor), 0) <= 0:
					_swap_tiles(partner, index(cursor))
					return true
	return false
