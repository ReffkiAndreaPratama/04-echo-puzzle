extends Node

## Captures a real screenshot of Echo Loop mid-puzzle.
##   Godot --path . res://tests/screenshot.tscn
## Writes res://docs/screenshot.png and quits.

const OUT := "res://docs/screenshot.png"

var game: PuzzleGame = null
var _setup_done := false
var _staged_frame := 0


func _ready() -> void:
	var packed := load("res://scenes/main.tscn")
	add_child(packed.instantiate())
	DirAccess.make_dir_recursive_absolute("res://docs")


func _process(_delta: float) -> void:
	game = get_node_or_null("Main/Game") as PuzzleGame
	if game == null:
		push_error("scene nodes missing")
		get_tree().quit(1)
		return

	if not _setup_done:
		_setup_done = true
		# Stage "Twin Gates" (level 6) with two echoes holding both plates and
		# the player about to walk through the second door.
		game.goto_level(5)
		# Run 1: drop straight down the shaft onto plate 1 at (2,7).
		for i in 5:
			game.try_move(2)
		game.end_run()
		# Run 2: down to row 7, then right onto plate 2 at (8,7).
		for i in 5:
			game.try_move(2)
		for i in 6:
			game.try_move(1)
		game.end_run()
		# Run 3: drop down the shaft; by move 5 both echoes are on their
		# plates and both doors stand open for the screenshot.
		for d in [2, 2, 2, 2, 2, 0]:
			game.try_move(int(d))
		game.queue_redraw()
		_staged_frame = 0
		return

	_staged_frame += 1
	if _staged_frame < 24:
		return

	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(OUT)
	if err != OK:
		push_error("could not save screenshot")
		get_tree().quit(1)
		return
	print("screenshot written: ", OUT, "  (", img.get_width(), "x", img.get_height(), ")")
	get_tree().quit(0)
