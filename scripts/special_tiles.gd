extends RefCounted

const Mahjong = preload("res://scripts/mahjong.gd")

# Positive modifiers are ice depths. STAR is a guide ID, not a face or modifier.
const NONE := 0
const ICE := 1
const HIDDEN := -1
const RANDOM := -2
const STAR := -3
const ORDER: Array[int] = [STAR, ICE, HIDDEN, RANDOM]
const RANDOM_INTERVAL := 3

const ICE_COUNTS := {6: 2, 11: 3, 15: 4, 19: 5, 23: 6, 27: 8, 30: 10}
const DOUBLE_ICE := {23: 2, 27: 3, 30: 4}
const HIDDEN_COUNTS := {10: 2, 15: 3, 19: 4, 23: 5, 27: 6, 30: 7}
const RANDOM_COUNTS := {14: 3, 18: 4, 22: 5, 26: 6, 30: 7}


static func title(id: int) -> String:
	match id:
		STAR: return "充能星星砖"
		ICE: return "冰冻砖"
		HIDDEN: return "隐藏砖"
		RANDOM: return "随机砖"
	return ""


static func counts(level: int) -> Dictionary:
	var result := {}
	if Mahjong.has_stars(level):
		result[STAR] = 4
	if ICE_COUNTS.has(level):
		result[ICE] = ICE_COUNTS[level]
	if HIDDEN_COUNTS.has(level):
		result[HIDDEN] = HIDDEN_COUNTS[level]
	if RANDOM_COUNTS.has(level):
		result[RANDOM] = RANDOM_COUNTS[level]
	return result


static func unlocked(level: int) -> Array[int]:
	var ids: Array[int] = []
	for current in range(1, level + 1):
		for id in counts(current):
			if id not in ids:
				ids.append(id)
	return ids
