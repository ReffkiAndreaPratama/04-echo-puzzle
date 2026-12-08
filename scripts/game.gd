class_name PuzzleGame
extends Node2D

## Echo Loop Puzzle controller: level loading, keyboard input, smooth
## rendering of the discrete simulation, and progress persistence.
##
## The mechanic: each level gives you a move budget per run. End a run early
## (Space) and everything you just did replays as a translucent "echo" on the
## next run — holding pressure plates open, standing in doorways, pushing
## timing windows wide enough to slip through. Reach the goal to clear.

const VIEW_W := 1280
const VIEW_H := 720
const TOP_H := 84
const BOT_H := 118
const BOARD_REGION_H := VIEW_H - TOP_H - BOT_H

const SAVE_PATH := "user://echo_loop.cfg"

const COLOR_BG := Color("#0b0f16")
const COLOR_WALL := Color("#2e3b52")
const COLOR_WALL_TOP := Color("#46597a")
const COLOR_FLOOR_A := Color("#16202e")
const COLOR_FLOOR_B := Color("#121a26")
const COLOR_GOAL := Color("#3ddc84")
const COLOR_BOX := Color("#c98a4b")
const COLOR_BOX_DARK := Color("#9a652f")
const COLOR_PLAYER := Color("#5ad1ff")
const PLATE_COLORS: Array[Color] = [Color("#37c8d9"), Color("#e06c9f"), Color("#ffb454")]
const ECHO_COLORS: Array[Color] = [
	Color("#9d7bff"), Color("#ff9f43"), Color("#ff6b9d"),
	Color("#4dd0a6"), Color("#5aa9ff"), Color("#e8d44d"),
]

const HINTS := [
	"Walk to the green goal. Arrows or WASD to move.",
	"Push the box onto the plate to open the door.",
	"Push the box down through the gap, onto the plate. Then walk around to the door.",
	"Run 1: stand on the plate and end the run. Run 2: walk through.",
	"Echo holds plate 1 while you push the box onto plate 2.",
	"Two echoes, two doors: hold plate 1, then hold plate 2, then go.",
	"Your echo holds door a open long enough to push the box through to b.",
	"Everything at once: two echoes for plates 1 and 2, the box on plate 3.",
]

var levels_data: Array[Dictionary] = []
var level_index := 0
var sim: EchoSim = null
var ui: PuzzleUI = null

var solved := {}
var cell := 48.0
var origin := Vector2.ZERO
var draw_count := 0
var process_count := 0
var moves_made := 0

var _disp_player := Vector2.ZERO
var _disp_boxes: Array[Vector2] = []
var _disp_echoes: Array[Vector2] = []


func _ready() -> void:
	var errors: Array = []
	levels_data = Levels.load_all(errors)
	if levels_data.is_empty():
		push_error("no levels loaded: %s" % str(errors))
		return
	_load_progress()
	goto_level(level_index)


func attach_ui(p_ui: PuzzleUI) -> void:
	ui = p_ui
	sync_ui()


func sync_ui() -> void:
	if ui != null and sim != null:
		ui.refresh(self)


# ------------------------------------------------------------------ levels

func goto_level(index: int) -> void:
	if levels_data.is_empty():
		return
	level_index = clampi(index, 0, levels_data.size() - 1)
	var level: Dictionary = levels_data[level_index]
	sim = EchoSim.new(level["board"], int(level["budget"]))
	_layout()
	_snap_display()
	_save_progress()
	sync_ui()
	queue_redraw()


func restart_level() -> void:
	if sim != null:
		sim.reset_all()
		_snap_display()
		sync_ui()
		queue_redraw()


func next_level() -> void:
	goto_level(level_index + 1)


func prev_level() -> void:
	goto_level(level_index - 1)


func _layout() -> void:
	var board: Dictionary = sim.board
	var w := int(board["width"])
	var h := int(board["height"])
	cell = minf(56.0, minf(1180.0 / float(w), float(BOARD_REGION_H - 24) / float(h)))
	origin = Vector2(
		(float(VIEW_W) - float(w) * cell) * 0.5,
		float(TOP_H) + (float(BOARD_REGION_H) - float(h) * cell) * 0.5)


func _cell_center(pos: Vector2i) -> Vector2:
	return origin + Vector2(float(pos.x) + 0.5, float(pos.y) + 0.5) * cell


func _snap_display() -> void:
	_disp_player = _cell_center(sim.player)
	_disp_boxes.clear()
	for b in sim.boxes:
		_disp_boxes.append(_cell_center(b))
	_disp_echoes.clear()
	for e in sim.echo_positions():
		_disp_echoes.append(_cell_center(e))


# ------------------------------------------------------------------ actions

## One discrete move. Returns true when the world changed.
func try_move(dir: int) -> bool:
	if sim == null or sim.won:
		return false
	if sim.move(dir):
		moves_made += 1
		if sim.won:
			solved[level_index] = true
			_save_progress()
		sync_ui()
		return true
	return false


func end_run() -> void:
	if sim == null or sim.won:
		return
	sim.end_run()
	_snap_display()
	sync_ui()
	queue_redraw()


func undo_move() -> bool:
	if sim != null and sim.undo():
		_snap_display()
		sync_ui()
		return true
	return false


# ------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		match key.keycode:
			KEY_UP, KEY_W:
				try_move(0)
			KEY_RIGHT, KEY_D:
				try_move(1)
			KEY_DOWN, KEY_S:
				try_move(2)
			KEY_LEFT, KEY_A:
				try_move(3)
			KEY_SPACE, KEY_E:
				if sim != null and sim.won:
					next_level()
				else:
					end_run()
			KEY_ENTER, KEY_KP_ENTER:
				if sim != null and sim.won:
					next_level()
				else:
					end_run()
			KEY_BACKSPACE, KEY_Z:
				undo_move()
			KEY_R:
				restart_level()
			KEY_N:
				next_level()
			KEY_P:
				prev_level()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
				goto_level(int(key.keycode) - int(KEY_1))


# ------------------------------------------------------------------ HUD data

func level_name() -> String:
	return str(levels_data[level_index]["name"]) if sim != null else ""


func hint_text() -> String:
	return str(HINTS[level_index]) if level_index < HINTS.size() else ""


func echo_texts() -> Array[String]:
	if sim == null:
		return []
	var out: Array[String] = []
	for i in sim.echoes.size():
		out.append("Echo %d: %s" % [i + 1, EchoSim.encode(sim.echoes[i]["inputs"])])
	return out


# ------------------------------------------------------------------ loop

func _process(delta: float) -> void:
	process_count += 1
	if sim != null:
		var k := 1.0 - exp(-delta * 16.0)
		_disp_player = _disp_player.lerp(_cell_center(sim.player), k)
		while _disp_boxes.size() < sim.boxes.size():
			_disp_boxes.append(_cell_center(sim.boxes[sim.boxes.size() - 1]))
		for i in sim.boxes.size():
			_disp_boxes[i] = _disp_boxes[i].lerp(_cell_center(sim.boxes[i]), k)
		var targets := sim.echo_positions()
		while _disp_echoes.size() < targets.size():
			_disp_echoes.append(_disp_player)
		for i in targets.size():
			_disp_echoes[i] = _disp_echoes[i].lerp(_cell_center(targets[i]), k)
		if _disp_echoes.size() > targets.size():
			_disp_echoes.resize(targets.size())
	queue_redraw()
	sync_ui()


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	draw_count += 1
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COLOR_BG)
	if sim == null:
		return
	var board: Dictionary = sim.board
	var w := int(board["width"])
	var h := int(board["height"])

	# Goal glow first so it sits under everything else on that tile.
	var goal_center := _cell_center(board["goal"])
	var pulse := 0.75 + 0.25 * sin(float(Time.get_ticks_msec()) / 300.0)
	draw_circle(goal_center, cell * 0.42 * pulse, Color(COLOR_GOAL, 0.25))
	draw_circle(goal_center, cell * 0.30, Color(COLOR_GOAL.darkened(0.45)))

	for y in h:
		for x in w:
			var pos := Vector2i(x, y)
			var tile := Board.tile_at(board, pos)
			var r := Rect2(origin + Vector2(float(x), float(y)) * cell, Vector2(cell, cell))
			match tile:
				Board.WALL:
					draw_rect(r, COLOR_WALL)
					draw_rect(Rect2(r.position, Vector2(cell, 4.0)), COLOR_WALL_TOP)
				Board.PLATE:
					draw_rect(r, COLOR_FLOOR_A if (x + y) % 2 == 0 else COLOR_FLOOR_B)
					var pid := sim._id_at(pos)
					var pressed := sim.plate_pressed(pid)
					var col: Color = PLATE_COLORS[pid - 1] if pid >= 1 and pid <= 3 else PLATE_COLORS[0]
					var plate_r := r.grow(-cell * 0.22)
					draw_rect(plate_r, col.darkened(0.15 if pressed else 0.55))
					draw_rect(plate_r, col, false, 2.0)
					if pressed:
						draw_rect(Rect2(plate_r.position + Vector2(cell * 0.16, cell * 0.16),
							plate_r.size * 0.68), Color(col, 0.5))
				Board.DOOR:
					draw_rect(r, COLOR_FLOOR_A if (x + y) % 2 == 0 else COLOR_FLOOR_B)
					var open := sim.door_state(pos)
					var dcol: Color = Color("#3ddc84") if open else Color("#e05555")
					var door_r := r.grow(-cell * 0.10)
					draw_rect(door_r, dcol.darkened(0.35))
					draw_rect(door_r, dcol, false, 2.0)
					if not open:
						for i in 3:
							var bx := door_r.position.x + door_r.size.x * (0.22 + 0.28 * float(i))
							draw_rect(Rect2(bx, door_r.position.y + 3.0, 3.0, door_r.size.y - 6.0), dcol.lightened(0.25))
				_:
					draw_rect(r, COLOR_FLOOR_A if (x + y) % 2 == 0 else COLOR_FLOOR_B)

	# Boxes
	for i in _disp_boxes.size():
		var c := _disp_boxes[i]
		var half := cell * 0.36
		draw_rect(Rect2(c - Vector2(half, half), Vector2(half * 2.0, half * 2.0)), COLOR_BOX_DARK)
		draw_rect(Rect2(c - Vector2(half * 0.82, half * 0.82), Vector2(half * 1.64, half * 1.64)), COLOR_BOX)
		draw_rect(Rect2(c - Vector2(half * 0.82, half * 0.82), Vector2(half * 1.64, 4.0)), COLOR_BOX.lightened(0.25))

	# Echoes (ghosts) under the player.
	var targets := sim.echo_positions()
	for i in _disp_echoes.size():
		var c := _disp_echoes[i]
		var col: Color = ECHO_COLORS[posmod(i, ECHO_COLORS.size())]
		draw_circle(c, cell * 0.34, Color(col, 0.45))
		draw_arc(c, cell * 0.34, 0.0, TAU, 28, Color(col, 0.9), 2.0, true)
		draw_circle(c, cell * 0.10, Color(col, 0.85))
		if i < targets.size():
			var remaining: int = sim.echoes[i]["inputs"].size() - sim.history.size()
			if remaining <= 0:
				draw_arc(c, cell * 0.40, 0.0, TAU, 28, Color(1, 1, 1, 0.25), 1.5, true)

	# Player
	var pr := cell * 0.34
	draw_circle(_disp_player + Vector2(2, 3), pr, Color(0, 0, 0, 0.35))
	draw_circle(_disp_player, pr, COLOR_PLAYER)
	draw_circle(_disp_player, pr * 0.55, COLOR_PLAYER.lightened(0.35))
	var facing := Vector2.ZERO
	if not sim.history.is_empty():
		facing = Vector2(EchoSim.DIRS[sim.history[sim.history.size() - 1]])
	if facing == Vector2.ZERO:
		facing = Vector2.RIGHT
	draw_circle(_disp_player + facing * pr * 0.8, pr * 0.22, Color.WHITE)

	# Goal marker on top
	draw_arc(goal_center, cell * 0.30, 0.0, TAU, 28, COLOR_GOAL, 2.5, true)
	draw_circle(goal_center, cell * 0.09, COLOR_GOAL.lightened(0.4))


# ------------------------------------------------------------------ persistence

func _load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		level_index = int(cfg.get_value("progress", "level", 0))
		var text := str(cfg.get_value("progress", "solved", ""))
		for part in text.split(","):
			if part.is_valid_int():
				solved[int(part)] = true


func _save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "level", level_index)
	var parts: Array[String] = []
	for k in solved.keys():
		parts.append(str(k))
	cfg.set_value("progress", "solved", ",".join(parts))
	cfg.save(SAVE_PATH)
