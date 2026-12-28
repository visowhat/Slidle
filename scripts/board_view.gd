extends Control

signal pair_chosen(move: Dictionary, target: Vector2i)
signal settled

const Model = preload("res://scripts/board_model.gd")
const Token = preload("res://scripts/tile_token.gd")
const Special = preload("res://scripts/special_tiles.gd")
const NONE := Vector2i(-1, -1)
const GOLD := Color("#ffdf55")

var model: Model
var input_locked := false
var pitch: float
var tokens: Array[Token] = []
var active := NONE
var press_point := Vector2.ZERO
var axis := Vector2i.ZERO
var offset := Vector2i.ZERO
var moving: Array[Vector2i] = []
var pending := {}
var hint := {}
var tween: Tween
var effects: Control
var removed: Array[Vector2i] = []
var burst := 0.0
var choosing := NONE
var star_charge := 1:
	set(value):
		if value == star_charge:
			return
		star_charge = value
		# Refresh the preview in place, without resetting a drag or a pending choice.
		var grid: Array[int] = pending.grid if not pending.is_empty() else model.cells
		for i in range(grid.size()):
			if grid[i] == Model.STAR:
				tokens[i].star_charge = value


func setup(board: Model) -> void:
	model = board
	pitch = size.x / model.cols
	for _i in range(model.cells.size()):
		var token := Token.new()
		token.size = Vector2.ONE * pitch
		token.pivot_offset = token.size / 2
		token.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(token)
		tokens.append(token)
	effects = Control.new()
	effects.size = size
	effects.mouse_filter = Control.MOUSE_FILTER_IGNORE
	effects.z_index = 4
	effects.draw.connect(_draw_effects)
	add_child(effects)
	reset_view()


func reset_view() -> void:
	if tween != null:
		tween.kill()
		tween = null
	active = NONE
	choosing = NONE
	axis = Vector2i.ZERO
	offset = Vector2i.ZERO
	moving = []
	pending = {}
	hint = {}
	removed = []
	_render(model.cells, model.modifiers)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and active != NONE:
		reset_view()


func _cell(point: Vector2) -> Vector2i:
	return Vector2i((point / pitch).floor())


func _corner(cell: Vector2i) -> Vector2:
	return Vector2(cell) * pitch


func _center(cell: Vector2i) -> Vector2:
	return _corner(cell) + Vector2.ONE * pitch * 0.5


func _token(cell: Vector2i) -> Token:
	return tokens[model.index(cell)]


func _render(grid: Array[int], modifiers: Dictionary) -> void:
	var turns := model.random_left()
	for i in range(grid.size()):
		var cell := Vector2i(i % model.cols, int(i / model.cols))
		var token := tokens[i]
		var selected := cell == active
		var marked := false
		if not pending.is_empty():
			selected = cell == pending.landing
			marked = cell in pending.targets
		elif not hint.is_empty():
			selected = cell == hint.origin
			marked = cell == hint.targets[0]
		token.position = _corner(cell)
		token.z_index = 2 if selected else 0
		token.scale = Vector2.ONE
		token.modulate = Color.WHITE
		if not pending.is_empty() and not marked and not selected:
			token.modulate = Color(0.43, 0.43, 0.43)
		if grid[i] == Model.STAR:
			token.star_charge = star_charge
		token.configure(grid[i], selected, marked, modifiers.get(i, Special.NONE), turns)
	queue_redraw()
	effects.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if input_locked or tween != null:
		return
	# Touch is mapped to the primary mouse pointer by the project settings.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.canceled:
			reset_view()
		elif event.pressed:
			_press(event.position)
		else:
			_release(event.position)
		accept_event()
	elif event is InputEventMouseMotion and active != NONE:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_drag(event.position)
		else:
			reset_view()
		accept_event()


func _press(point: Vector2) -> void:
	var cell := _cell(point)
	if not pending.is_empty():
		if cell in pending.targets:
			choosing = cell
		else:
			reset_view()
		return
	if model.at(cell) == Model.EMPTY or model.is_hidden(cell):
		reset_view()
		return
	press_point = point
	active = cell
	hint = {}
	_render(model.cells, model.modifiers)


func _drag(point: Vector2) -> void:
	var travel := (point - press_point) / pitch
	if axis == Vector2i.ZERO:
		if maxf(absf(travel.x), absf(travel.y)) < 0.15:
			return
		axis = Vector2i.RIGHT if absf(travel.x) >= absf(travel.y) else Vector2i.DOWN
	var along := travel.dot(Vector2(axis))
	var direction := axis if along >= 0 else -axis
	var shift := model.slide(active, direction)
	var distance := minf(absf(along), shift.limit)
	for cell in moving:
		_token(cell).position = _corner(cell)
		_token(cell).z_index = 0
	moving = shift.line
	offset = direction * roundi(distance)
	for cell in moving:
		_token(cell).z_index = 2 if cell == active else 1
		_token(cell).position = _corner(cell) + Vector2(direction) * distance * pitch
	queue_redraw()


func _release(point: Vector2) -> void:
	if not pending.is_empty():
		if choosing != NONE and choosing == _cell(point):
			_choose(pending, choosing)
		else:
			reset_view()
		return
	if active == NONE:
		return
	# Short flicks may deliver only down/up events, with no intermediate motion.
	_drag(point)
	if axis != Vector2i.ZERO and offset == Vector2i.ZERO:
		_rebound()
		return
	var move := model.plan(active, offset)
	if move.targets.is_empty():
		_rebound()
		return
	active = NONE
	axis = Vector2i.ZERO
	moving = []
	if move.targets.size() > 1:
		pending = move
		_render(move.grid, move.modifiers)
	else:
		_choose(move, move.targets[0])


func _rebound() -> void:
	if moving.is_empty():
		moving.append(active)
	tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for cell in moving:
		tween.tween_property(_token(cell), "position", _corner(cell), 0.11)
	tween.chain().tween_callback(reset_view)


func _choose(move: Dictionary, target: Vector2i) -> void:
	pending = {}
	choosing = NONE
	_render(move.grid, move.modifiers)
	pair_chosen.emit(move, target)


func show_hint(move: Dictionary) -> void:
	reset_view()
	hint = move
	_render(model.cells, model.modifiers)


func animate_clear(cleared: Array[Vector2i]) -> void:
	removed = cleared.duplicate()
	# Tokens still show the post-slide preview. Only animate changes on surviving tiles.
	var changing: Array[int] = []
	for i in range(tokens.size()):
		if model.cells[i] == Model.EMPTY:
			continue
		if tokens[i].kind != model.cells[i] or tokens[i].modifier != model.modifiers.get(i, Special.NONE):
			changing.append(i)
	var landing := removed[0]
	var target := removed[1]
	# A frozen tile can be tapped across holes but must not slide toward its partner.
	if _token(landing).modifier > 0:
		landing = removed[1]
		target = removed[0]
	var contact := target + (landing - target).sign()
	var piece := _token(landing)
	piece.z_index = 2
	burst = 0.0
	tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if contact != landing and piece.modifier <= 0:
		tween.tween_property(piece, "position", _corner(contact), 0.085)
	tween.tween_property(piece, "scale", Vector2.ONE * 1.08, 0.045)
	tween.parallel().tween_property(_token(target), "scale", Vector2.ONE * 1.08, 0.045)
	tween.tween_method(_set_burst, 0.0, 1.0, 0.42 if removed.size() > 2 else 0.16)
	if not changing.is_empty():
		var change := tween.parallel().tween_method(_transition_tiles.bind(changing, model.random_left()), 0.0, 1.0, 0.23)
		change.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		change.set_delay(0.18 if removed.size() > 2 else 0.02)
	tween.tween_callback(_finish_animation)


func _transition_tiles(progress: float, changing: Array[int], turns: int) -> void:
	for i in changing:
		tokens[i].transition_to(model.cells[i], model.modifiers.get(i, Special.NONE), turns, progress)


func _set_burst(value: float) -> void:
	burst = value
	for i in range(removed.size()):
		var age := _age(i)
		_token(removed[i]).scale = Vector2.ONE * maxf(0, 1.0 - age * 2.6)
	effects.queue_redraw()


func _age(i: int) -> float:
	return burst if i < 2 else maxf(0, (burst - 0.65) / 0.35)


func _finish_animation() -> void:
	tween = null
	reset_view()
	settled.emit()


func _draw() -> void:
	if model == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("#865436"))
	for y in range(model.rows):
		for x in range(model.cols):
			if (x + y) % 2 == 0:
				draw_rect(Rect2(_corner(Vector2i(x, y)), Vector2.ONE * pitch), Color("#8e5d3d"))
	if active != NONE and axis != Vector2i.ZERO and not moving.is_empty():
		var pos := _corner(active + offset)
		var guide := Color(1.0, 0.9, 0.64, 0.25)
		draw_rect(Rect2(0, pos.y, size.x, pitch), guide)
		draw_rect(Rect2(pos.x, 0, pitch, size.y), guide)
		draw_circle(_center(active), pitch * 0.09, Color.WHITE)


func _draw_effects() -> void:
	if not hint.is_empty() and hint.offset != Vector2i.ZERO:
		var direction := Vector2(hint.offset).normalized()
		var start := _center(hint.origin) + direction * pitch * 0.34
		var tip := _center(hint.landing)
		for width in [9.0, 5.0]:
			var color := Color("#25494c") if width == 9.0 else GOLD
			effects.draw_line(start, tip, color, width, true)
			for side in [-1, 1]:
				effects.draw_line(tip, tip - direction.rotated(side * 0.65) * 14, color, width, true)
	if removed.is_empty() or burst <= 0:
		return
	for i in range(removed.size()):
		var center := _token(removed[i]).position + Vector2.ONE * pitch * 0.5
		if i >= 2 and burst < 0.65:
			var from := _center(removed[i % 2])
			var pos := from.lerp(center, burst / 0.65)
			effects.draw_line(from.lerp(pos, 0.7), pos, GOLD, 4, true)
			effects.draw_circle(pos, pitch * 0.12, Color.WHITE)
			continue
		var age := _age(i)
		for j in range(8):
			var angle := j * TAU / 8.0 + i * 0.32
			var point := center + Vector2.from_angle(angle) * pitch * (0.18 + age * 0.52)
			var color := GOLD if j % 2 == 0 else Color.WHITE
			effects.draw_circle(point, pitch * (1 - age) * 0.12, color)
