extends Control

const Special = preload("res://scripts/special_tiles.gd")
const Mahjong = preload("res://scripts/mahjong.gd")
const Token = preload("res://scripts/tile_token.gd")
const PITCH := 70
const STAR := Mahjong.STAR
const LAYOUTS := {
	Special.STAR: [1, 5, STAR, 3, 6, 1, 5, STAR, 3, 6],
	Special.ICE: [9, 1, 13, 13, 2, 9, 1, 3, 3, 2],
	Special.HIDDEN: [9, 1, 13, -1, 13, 9, 3, 1, 3, 4],
	Special.RANDOM: [2, 9, 3, 13, 6, 2, 0, 0, 9, 6],
}

var tiles: Array[Token] = []
var caption: Label
var loop: Tween


func start(id: int, status: Label) -> void:
	caption = status
	size = Vector2(364, 154)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(10):
		var tile := Token.new()
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.size = Vector2.ONE * PITCH
		tile.pivot_offset = tile.size / 2
		add_child(tile)
		tiles.append(tile)
	loop = create_tween().set_loops()
	loop.tween_callback(_reset.bind(id))
	match id:
		Special.STAR:
			_match([0, 5], "先配一对普通砖")
			_match([1, 6], "再配一对普通砖")
			loop.tween_callback(_charge)
			_match([2, 7], "连消 ×2，星砖蓄能 2 层")
			_match([3, 8, 4, 9], "额外消除 2 对普通砖")
		Special.ICE:
			_match([1, 6], "消除冰冻砖左侧的砖")
			_reveal("冰层融化，恢复移动")
		Special.HIDDEN:
			loop.tween_callback(_say.bind("向右推，问号砖跟着走"))
			loop.tween_interval(0.55)
			for i in [1, 2]:
				loop.parallel().tween_property(tiles[i], "position:x", PITCH, 0.45).as_relative().set_delay(0.55)
			_match([1, 7], "消除问号砖左侧的砖")
			_reveal("翻出真实图案，就能配对")
			loop.tween_interval(0.65)
			_match([2, 4], "两块红中配对消除")
		Special.RANDOM:
			_match([0, 5], "第 1 次配对")
			loop.tween_callback(_count_down.bind(2))
			_match([4, 9], "第 2 次配对")
			loop.tween_callback(_count_down.bind(1))
			_match([6, 7], "第 3 次配对")
			loop.tween_callback(_say.bind("位置不变，图案互换"))
			_flip(1, 3, Special.RANDOM, 3)
			_flip(2, 13, Special.RANDOM, 3)
			_flip(3, 9, Special.RANDOM, 3)
	loop.tween_interval(0.16 if id == Special.STAR else 1.0)


func _draw() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#865436")
	style.border_color = Color("#f7bf70")
	style.set_border_width_all(4)
	style.set_corner_radius_all(11)
	draw_style_box(style, Rect2(Vector2.ZERO, size))
	for i in range(0, 10, 2):
		draw_rect(Rect2(_corner(i), Vector2.ONE * PITCH), Color("#956342"))


func _corner(i: int) -> Vector2:
	return Vector2(7, 7) + Vector2(i % 5, int(i / 5)) * PITCH


func _reset(id: int) -> void:
	for i in range(tiles.size()):
		var tile := tiles[i]
		tile.position = _corner(i)
		tile.scale = Vector2.ONE
		tile.star_charge = 1
		var modifier := Special.NONE
		if id == Special.RANDOM and i in [1, 2, 3]:
			modifier = Special.RANDOM
		elif i == 2 and id in [Special.HIDDEN, Special.ICE]:
			modifier = id
		tile.configure(LAYOUTS[id][i], false, false, modifier, 3)


func _say(text: String) -> void:
	caption.text = text


func _highlight(indices: Array, text: String) -> void:
	_say(text)
	for i in range(indices.size()):
		var tile := tiles[indices[i]]
		tile.selected = i % 2 == 0
		tile.hinted = not tile.selected
		tile.queue_redraw()


func _match(indices: Array, text: String) -> void:
	loop.tween_callback(_highlight.bind(indices, text))
	loop.tween_interval(0.42)
	for i in indices:
		loop.parallel().tween_property(tiles[i], "scale", Vector2.ONE * 1.07, 0.16).set_delay(0.42)
	loop.tween_interval(0.18)
	for i in indices:
		loop.parallel().tween_property(tiles[i], "scale", Vector2.ZERO, 0.21).set_delay(0.18)


func _charge() -> void:
	for i in [2, 7]:
		tiles[i].star_charge = 2


func _count_down(turns: int) -> void:
	for i in [1, 2, 3]:
		tiles[i].configure(tiles[i].kind, false, false, Special.RANDOM, turns)


func _reveal(text: String) -> void:
	loop.tween_callback(_say.bind(text))
	_flip(2, 13, Special.NONE, 0)


func _flip(index: int, kind: int, modifier: int, turns: int) -> void:
	var tile := tiles[index]
	loop.parallel().tween_method(func(t: float): tile.transition_to(kind, modifier, turns, t), 0.0, 1.0, 0.4)
	loop.parallel().tween_callback(tile.configure.bind(kind, false, false, modifier, turns)).set_delay(0.4)
