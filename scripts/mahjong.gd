extends RefCounted

# Rows in mahjong.svg. Each face ID is also its matching key.
enum Suit { WAN, HONOR, DOT, BAMBOO, FLOWER }
const COLUMNS := 9
const RANK_COUNTS := [9, 7, 9, 9, 8]
const NUMBERED_SUITS := [Suit.WAN, Suit.DOT, Suit.BAMBOO]
const FIRST_LEVEL := {Suit.WAN: 1, Suit.DOT: 1, Suit.BAMBOO: 1, Suit.HONOR: 11}
const NINE_WAN := 8
const STAR := 45


static func face(kind: int) -> int:
	return NINE_WAN if kind == STAR else kind


static func has_stars(level: int) -> bool:
	return level % 5 == 2


static func rank_limit(level: int) -> int:
	if level >= 10:
		return 9
	if level >= 8:
		return 8
	if level >= 6:
		return 7
	if level >= 4:
		return 6
	return 5


static func available_faces(level: int) -> Array[int]:
	var faces: Array[int] = []
	for suit in NUMBERED_SUITS:
		for rank in range(rank_limit(level)):
			if suit == Suit.WAN and rank == NINE_WAN and has_stars(level):
				continue
			faces.append(suit * COLUMNS + rank)
	if level >= FIRST_LEVEL[Suit.HONOR]:
		for face_id in range(Suit.HONOR * COLUMNS, Suit.HONOR * COLUMNS + RANK_COUNTS[Suit.HONOR]):
			faces.append(face_id)
	return faces


static func palette(level: int, count: int) -> Array[int]:
	var faces := available_faces(level)
	var wanted := mini(count, faces.size())
	var kinds: Array[int] = []
	if wanted <= 0:
		return kinds
	if wanted == 1:
		kinds.append(faces[0])
		return kinds
	# Spread a smaller board's face set across the full unlocked range.
	for slot in range(wanted):
		var index := roundi(float(slot) * float(faces.size() - 1) / float(wanted - 1))
		kinds.append(faces[index])
	return kinds
