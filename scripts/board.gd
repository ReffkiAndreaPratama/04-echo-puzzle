class_name Board
extends RefCounted

## Static level map: parses ASCII maps into a tile grid plus entity spawns.
##
## Legend
##   #   wall            .   floor
##   P   player start    B   box        G   goal
##   1 2 3  pressure plate (id 1..3)
##   a b c  door (paired with plate 1 2 3)
##
## Maps are arrays of equal-length strings; every map is framed by walls.

const EMPTY := 0
const WALL := 1
const FLOOR := 2
const GOAL := 3
const PLATE := 4
const DOOR := 5

const LEGEND := {
	"#": WALL,
	".": FLOOR,
	"G": GOAL,
	"1": PLATE,
	"2": PLATE,
	"3": PLATE,
	"a": DOOR,
	"b": DOOR,
	"c": DOOR,
}


## Returns null for a malformed map; the reason is appended to `errors`
## (pass an Array — it is filled in place).
static func parse(lines: Array, errors: Array) -> Variant:
	if lines.is_empty():
		errors.append("empty map")
		return null
	var width := str(lines[0]).length()
	if width < 5:
		errors.append("map is too narrow")
		return null

	var tiles := PackedByteArray()
	var player := Vector2i(-1, -1)
	var goal := Vector2i(-1, -1)
	var boxes: Array[Vector2i] = []
	var plates: Array[Dictionary] = []
	var doors: Array[Dictionary] = []

	for y in lines.size():
		var row := str(lines[y])
		if row.length() != width:
			errors.append("row %d has width %d, expected %d" % [y, row.length(), width])
			return null
		for x in width:
			var ch := row[x]
			var pos := Vector2i(x, y)
			if LEGEND.has(ch):
				var tile: int = LEGEND[ch]
				tiles.append(tile)
				if tile == GOAL:
					goal = pos
				elif tile == PLATE:
					plates.append({"pos": pos, "id": _id_of(ch)})
				elif tile == DOOR:
					doors.append({"pos": pos, "id": _id_of(ch)})
				continue
			match ch:
				"P":
					tiles.append(FLOOR)
					player = pos
				"B":
					tiles.append(FLOOR)
					boxes.append(pos)
				_:
					errors.append("unknown character %s at (%d,%d)" % [ch, x, y])
					return null

	if player.x < 0:
		errors.append("map has no player start")
		return null
	if goal.x < 0:
		errors.append("map has no goal")
		return null
	for d in doors:
		var wanted: int = d["id"]
		var found := false
		for p in plates:
			if int(p["id"]) == wanted:
				found = true
		if not found:
			errors.append("door at %s has no matching plate" % str(d["pos"]))
			return null

	# The frame must be solid so nothing can walk off the map.
	for x in width:
		if tiles[x] != WALL or tiles[(lines.size() - 1) * width + x] != WALL:
			errors.append("map frame is not closed")
			return null
	for y in lines.size():
		if tiles[y * width] != WALL or tiles[y * width + width - 1] != WALL:
			errors.append("map frame is not closed")
			return null

	return {
		"width": width,
		"height": lines.size(),
		"tiles": tiles,
		"player": player,
		"goal": goal,
		"boxes": boxes,
		"plates": plates,
		"doors": doors,
	}


static func _id_of(ch: String) -> int:
	match ch:
		"1", "a":
			return 1
		"2", "b":
			return 2
		_:
			return 3


static func tile_at(board: Dictionary, pos: Vector2i) -> int:
	if pos.x < 0 or pos.y < 0 or pos.x >= int(board["width"]) or pos.y >= int(board["height"]):
		return EMPTY
	return int(board["tiles"][pos.y * int(board["width"]) + pos.x])


## True when a body may occupy this cell (ignores doors/plates, which are floor).
static func is_solid(board: Dictionary, pos: Vector2i) -> bool:
	return tile_at(board, pos) == WALL


static func is_floor(board: Dictionary, pos: Vector2i) -> bool:
	var t := tile_at(board, pos)
	return t == FLOOR or t == GOAL or t == PLATE or t == DOOR
