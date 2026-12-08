class_name EchoSim
extends RefCounted

## Deterministic puzzle simulation with replaying "echoes".
##
## Every attempt is a *run*: the board resets, the player starts again, and up
## to `budget` moves may be made. Ending a run records its input sequence as an
## echo. On later runs each echo walks its own recorded path again, one tile per
## move, and freezes in place once its sequence runs out.
##
## Echoes are ghosts: they ignore obstacles and replay their recorded path
## exactly, which makes every run's timing perfectly predictable. The player
## is blocked by walls, closed doors and boxes only. Plates are held by the
## player, any box, or any echo.
##
## The whole class is free of Node/scene state so tests can drive it directly.

const DIRS: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0),
]
const DIR_NAMES := ["U", "R", "D", "L"]

var board: Dictionary
var budget := 40

var player := Vector2i.ZERO
var boxes: Array[Vector2i] = []
var history: Array[int] = []          ## inputs of the current run
var echoes: Array = []                ## [{inputs: Array[int]}]
var won := false
var run_count := 0
var total_moves := 0

var _start_player := Vector2i.ZERO
var _start_boxes: Array[Vector2i] = []


func _init(p_board: Dictionary, p_budget: int = 40) -> void:
	board = p_board
	budget = p_budget
	_start_player = board["player"]
	for b in board["boxes"]:
		_start_boxes.append(Vector2i(b))
	reset_all()


func reset_all() -> void:
	echoes.clear()
	run_count = 0
	_begin_run()


func _begin_run() -> void:
	player = Vector2i(_start_player)
	boxes.clear()
	for b in _start_boxes:
		boxes.append(Vector2i(b))
	history.clear()
	won = false
	run_count += 1


## Ends the current run, turning it into an echo, then starts a fresh one.
func end_run() -> void:
	if not history.is_empty():
		echoes.append({"inputs": history.duplicate()})
	_begin_run()


func can_move(dir: int) -> bool:
	if won or history.size() >= budget:
		return false
	var target := _step(player, dir)
	if Board.is_solid(board, target):
		return false
	if Board.tile_at(board, target) == Board.DOOR and not door_open(_id_at(target)):
		return false
	if _box_at(target) >= 0:
		var beyond := _step(target, dir)
		if Board.is_solid(board, beyond):
			return false
		if Board.tile_at(board, beyond) == Board.DOOR and not door_open(_id_at(beyond)):
			return false
		if _box_at(beyond) >= 0:
			return false
	return true


## Attempts one move. Returns true when the world changed.
func move(dir: int) -> bool:
	if not can_move(dir) or not _try_move(dir):
		return false
	total_moves += 1
	if player == board["goal"]:
		won = true
		return true
	if history.size() >= budget:
		end_run()
	return true


## Shared by move() and undo(): applies one input if it is legal.
func _try_move(dir: int) -> bool:
	var target := _step(player, dir)
	if Board.is_solid(board, target):
		return false
	if Board.tile_at(board, target) == Board.DOOR and not door_open(_id_at(target)):
		return false
	var box_index := _box_at(target)
	if box_index >= 0:
		var beyond := _step(target, dir)
		if Board.is_solid(board, beyond):
			return false
		if Board.tile_at(board, beyond) == Board.DOOR and not door_open(_id_at(beyond)):
			return false
		if _box_at(beyond) >= 0:
			return false
		boxes[box_index] = beyond
	player = target
	history.append(dir)
	return true


func undo() -> bool:
	if history.is_empty() or won:
		return false
	# Rebuild the run from scratch minus its last input; echoes stay untouched.
	var kept := history.duplicate()
	kept.pop_back()
	_begin_run_soft()
	for d in kept:
		_try_move(d)
	return true


## Undo without touching the run counter (used by undo()).
func _begin_run_soft() -> void:
	player = Vector2i(_start_player)
	boxes.clear()
	for b in _start_boxes:
		boxes.append(Vector2i(b))
	history.clear()


# ------------------------------------------------------------------ echoes

## Position of echo `index` after `k` moves of the current run.
## Echoes are ghosts: they replay their recorded path exactly, ignore every
## obstacle, and freeze on their final cell once the sequence runs out. That
## makes the timing of every run perfectly predictable from either end.
func echo_position(index: int, k: int) -> Vector2i:
	var inputs: Array = echoes[index]["inputs"]
	var pos := Vector2i(_start_player)
	for i in mini(k, inputs.size()):
		pos = _step(pos, int(inputs[i]))
	return pos


## Every echo's position after the current number of moves.
func echo_positions() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in echoes.size():
		out.append(echo_position(i, history.size()))
	return out


# ------------------------------------------------------------------ plates

func _id_at(pos: Vector2i) -> int:
	for p in board["plates"]:
		if p["pos"] == pos:
			return int(p["id"])
	for d in board["doors"]:
		if d["pos"] == pos:
			return int(d["id"])
	return 0


func plate_pressed(id: int) -> bool:
	for p in board["plates"]:
		if int(p["id"]) != id:
			continue
		var pos: Vector2i = p["pos"]
		if pos == player:
			return true
		for b in boxes:
			if b == pos:
				return true
		for e in echo_positions():
			if e == pos:
				return true
	return false


func door_open(id: int) -> bool:
	return plate_pressed(id)


## Door tile openness as it should be drawn this frame.
func door_state(pos: Vector2i) -> bool:
	return door_open(_id_at(pos))


# ------------------------------------------------------------------ helpers

func _step(pos: Vector2i, dir: int) -> Vector2i:
	return pos + DIRS[posmod(dir, 4)]


func _box_at(pos: Vector2i) -> int:
	for i in boxes.size():
		if boxes[i] == pos:
			return i
	return -1


## Input sequence as a compact string, e.g. "DDRUL".
static func encode(inputs: Array) -> String:
	var out := ""
	for d in inputs:
		out += DIR_NAMES[posmod(int(d), 4)]
	return out


## Compact string back into inputs. Unknown characters are skipped.
static func decode(text: String) -> Array[int]:
	var out: Array[int] = []
	for ch in text:
		var idx := DIR_NAMES.find(ch.to_upper())
		if idx >= 0:
			out.append(idx)
	return out
