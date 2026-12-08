class_name Levels
extends RefCounted

## The campaign: eight hand-built maps ordered by the mechanic they teach.
##
## 1 First Steps   walk to the goal
## 2 Weight        a box holds a plate open
## 3 The Gap       push the box through the only opening
## 4 First Echo    a past run holds the plate for you
## 5 Long Haul     echo for the door, box for the second door
## 6 Twin Gates    two echoes, two doors, three runs
## 7 Freight       push a box through a door your echo holds
## 8 Finale        two echoes and a box, all three gates

const ALL: Array[Dictionary] = [
	{
		"name": "First Steps",
		"budget": 40,
		"map": [
			"############",
			"#..........#",
			"#....P.....#",
			"#..........#",
			"#.......G..#",
			"#..........#",
			"############",
		],
	},
	{
		"name": "Weight",
		"budget": 40,
		"map": [
			"################",
			"#.......#......#",
			"#..P....#......#",
			"#.......#......#",
			"#..B....#......#",
			"#..1....a...G..#",
			"#.......#......#",
			"################",
		],
	},
	{
		"name": "The Gap",
		"budget": 40,
		"map": [
			"################",
			"#......P.......#",
			"#......B.......#",
			"#..............#",
			"#######.########",
			"#..............#",
			"#......1.......#",
			"############a###",
			"#.....G........#",
			"################",
		],
	},
	{
		"name": "First Echo",
		"budget": 30,
		"map": [
			"################",
			"#....#.........#",
			"#..P.#.........#",
			"#....#.........#",
			"#....a......G..#",
			"#....#.........#",
			"#.1..#.........#",
			"#....#.........#",
			"#....#.........#",
			"################",
		],
	},
	{
		"name": "Long Haul",
		"budget": 40,
		"map": [
			"################",
			"#.....#....#...#",
			"#..P..#....#...#",
			"#.....#....#...#",
			"#.....a....#...#",
			"#.....#....#...#",
			"#.....#.B..b.G.#",
			"#.1....#.2..#..#",
			"#.....#....#...#",
			"################",
		],
	},
	{
		"name": "Twin Gates",
		"budget": 40,
		"map": [
			"################",
			"#....#....#....#",
			"#.P..#....#....#",
			"#....a....b....#",
			"#....#....#....#",
			"#....#....#..G.#",
			"#....#....#....#",
			"#.1..#..2.#....#",
			"#....#....#....#",
			"################",
		],
	},
	{
		"name": "Freight",
		"budget": 40,
		"map": [
			"################",
			"#....#....#....#",
			"#.P..#....#....#",
			"#....#....#....#",
			"#....#....#....#",
			"#..B.a....b..G.#",
			"#....#..2.#....#",
			"#.1..#....#....#",
			"#....#....#....#",
			"################",
		],
	},
	{
		"name": "Finale",
		"budget": 40,
		"map": [
			"################",
			"#....#....#..#.#",
			"#.P..#....#..#.#",
			"#....a....#..#G#",
			"#....#....#..#.#",
			"#....#..B.b..#.#",
			"#....#....#..c.#",
			"#.1..#2...#.3..#",
			"#....#....#..#.#",
			"################",
		],
	},
]


## Parses every level once; returns Array of {name, budget, board} and appends
## any parse problem to `errors`.
static func load_all(errors: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for level in ALL:
		var board: Variant = Board.parse(level["map"], errors)
		if board == null:
			errors.append("level %s failed to parse" % str(level["name"]))
			continue
		out.append({
			"name": str(level["name"]),
			"budget": int(level["budget"]),
			"board": board,
		})
	return out
