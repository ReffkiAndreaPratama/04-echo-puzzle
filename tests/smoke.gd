extends Node

## Headless smoke test for Echo Loop Puzzle.
##   Godot --headless --path . res://tests/smoke.tscn

var failures: Array[String] = []
var checks := 0
var game: PuzzleGame = null
var ui: PuzzleUI = null
var _phase := 0
var _proc_before := 0
var _draw_before := 0


func _ready() -> void:
	var packed := load("res://scenes/main.tscn")
	if packed == null:
		_fail("could not load main.tscn")
		_phase = 99
		_finish()
		return
	add_child(packed.instantiate())


func _process(_delta: float) -> void:
	match _phase:
		0:
			_boot()
		1:
			_phase = 3
			_check(game.process_count > _proc_before, "process loop runs (%d -> %d)" % [_proc_before, game.process_count])
			_check(game.draw_count > _draw_before, "board repaints every frame (%d -> %d)" % [_draw_before, game.draw_count])
			_finish()
		3, 99:
			return


func _boot() -> void:
	game = get_node_or_null("Main/Game") as PuzzleGame
	ui = get_node_or_null("Main/UI") as PuzzleUI
	if game == null or ui == null:
		_phase = 99
		_fail("scene nodes missing")
		_finish()
		return

	_check(ui.game == game, "UI holds back-reference to Game")
	_check(game.ui == ui, "Game holds back-reference to UI")
	_check(game.levels_data.size() == 8, "campaign has 8 levels (%d)" % game.levels_data.size())
	_check(game.sim != null, "a level is loaded at boot")

	_test_board_validation()
	_test_levels_all_parse()
	_test_box_and_door_level2()
	_test_echo_holds_plate_level4()
	_test_undo_and_budget()
	_test_encode_decode()
	_test_game_loop(game, ui)

	_proc_before = game.process_count
	_draw_before = game.draw_count
	_phase = 1


# ------------------------------------------------------------------ board

func _test_board_validation() -> void:
	var errs: Array = []
	var _b: Variant = Board.parse(["#####", "#P.G#", "#####"], errs)
	_check(_b != null and errs.is_empty(), "a minimal valid map parses")

	errs.clear()
	_check(Board.parse(["#####", "#..G#", "#####"], errs) == null and not errs.is_empty(),
		"a map without a player is rejected (%s)" % str(errs))

	errs.clear()
	_check(Board.parse(["#####", "#P..#", "#####"], errs) == null,
		"a map without a goal is rejected")

	errs.clear()
	_check(Board.parse(["#####", "#PG.#", "###.#"], errs) == null,
		"an open map frame is rejected")

	errs.clear()
	_check(Board.parse(["#####", "#PXG#", "#####"], errs) == null,
		"an unknown character is rejected")

	errs.clear()
	_check(Board.parse(["#####", "#PaG#", "#####"], errs) == null,
		"a door without its plate is rejected")

	errs.clear()
	_check(Board.parse(["####", "#PG#", "####"], errs) == null,
		"a too-narrow map is rejected")


func _test_levels_all_parse() -> void:
	var errs: Array = []
	var levels := Levels.load_all(errs)
	_check(levels.size() == 8, "all 8 shipped levels parse (%d)" % levels.size())
	_check(errs.is_empty(), "no parse errors in the campaign (%s)" % str(errs))
	for i in levels.size():
		var board: Dictionary = levels[i]["board"]
		_check(int(levels[i]["budget"]) > 0, "level %d (%s) has a move budget" % [i + 1, str(levels[i]["name"])])
		_check(Board.tile_at(board, board["goal"]) == Board.GOAL, "level %d goal cell is a goal tile" % (i + 1))
		_check(not Board.is_solid(board, board["player"]), "level %d player start is open" % (i + 1))


# ------------------------------------------------------------------ sim

func _level_sim(index: int) -> EchoSim:
	var errs: Array = []
	var levels := Levels.load_all(errs)
	return EchoSim.new(levels[index]["board"], int(levels[index]["budget"]))


func _test_box_and_door_level2() -> void:
	var sim := _level_sim(1)
	_check(sim.player == Vector2i(3, 2), "level 2 starts the player at (3,2) (%s)" % str(sim.player))
	_check(not sim.door_open(1), "door starts closed")

	_check(sim.move(2), "step down toward the box")
	_check(sim.move(2), "push the box onto the plate")
	_check(sim.plate_pressed(1), "the box holds the plate down")
	_check(sim.door_open(1), "the door opens under the box")

	# Walk right along row 4, drop to row 5, cross the door to the goal.
	for dir_seq in [[1, 1, 1, 1, 2, 1, 1, 1, 1, 1]]:
		for d in dir_seq:
			sim.move(int(d))
	_check(sim.won, "the full level-2 route reaches the goal")


func _test_echo_holds_plate_level4() -> void:
	var sim := _level_sim(3)
	# Run 1: walk down the left shaft and stand on plate 1.
	for i in 4:
		sim.move(2)
	sim.move(3)
	_check(sim.plate_pressed(1), "run 1: the player holds the plate")
	_check(sim.door_open(1), "run 1: the door is open while standing there")

	sim.end_run()
	_check(sim.echoes.size() == 1, "ending the run records one echo")
	_check(sim.run_count == 2, "run counter advanced")
	_check(not sim.door_open(1), "run 2 starts with the door closed")

	# Run 2: retrace the same five moves; the echo lands on the plate with us.
	for i in 4:
		sim.move(2)
	_check(not sim.door_open(1), "door still closed one step before the echo arrives")
	sim.move(3)
	_check(sim.echo_position(0, sim.history.size()) == Vector2i(2, 6),
		"the echo replays to the plate (%s)" % str(sim.echo_position(0, sim.history.size())))
	_check(sim.door_open(1), "the echo holds the door open")

	# Up the shaft and through the door to the goal on row 4.
	sim.move(0)
	sim.move(0)
	for i in 10:
		sim.move(1)
	_check(sim.won, "run 2 slips through the echo-held door and wins")


func _test_undo_and_budget() -> void:
	var sim := _level_sim(0)
	var start := Vector2i(sim.player)
	sim.move(1)
	var after_one := Vector2i(sim.player)
	_check(after_one != start, "a move changes the player cell")
	_check(sim.undo(), "undo succeeds with history present")
	_check(sim.player == start and sim.history.is_empty(), "undo rebuilds the run without the last move")
	_check(not sim.undo(), "undo with no history is a no-op")

	# Budget: a 3-move run must end itself and become an echo.
	var errs: Array = []
	var board: Variant = Board.parse(["#######", "#P...G#", "#######"], errs)
	var tiny := EchoSim.new(board, 3)
	tiny.move(1)
	tiny.move(1)
	_check(tiny.run_count == 1 and tiny.echoes.is_empty(), "still in run 1 before the budget")
	tiny.move(1)
	_check(tiny.echoes.size() == 1 and tiny.run_count == 2,
		"hitting the budget ends the run into an echo")
	_check(tiny.history.is_empty(), "the new run starts with clean history")


func _test_encode_decode() -> void:
	var seq := EchoSim.decode("DDRUL")
	_check(seq == [2, 2, 1, 0, 3], "decode maps letters to directions (%s)" % str(seq))
	_check(EchoSim.encode(seq) == "DDRUL", "encode round-trips")
	_check(EchoSim.decode("ddxL") == [2, 2, 3], "decode is case-insensitive and skips junk")

	# Ghost echoes ignore walls: a hand-made path through the border replays.
	var sim := _level_sim(0)
	sim.echoes.append({"inputs": [3, 3, 3, 3, 3]})
	_check(sim.echo_position(0, 5).x < sim.player.x,
		"ghost echoes phase through walls (%s)" % str(sim.echo_position(0, 5)))


# ------------------------------------------------------------------ game + UI

func _test_game_loop(g: PuzzleGame, u: PuzzleUI) -> void:
	g.goto_level(0)
	_check(g.level_index == 0, "goto_level(0) selected the first level")
	_check(u.level_label.text.contains("First Steps"), "HUD names the level (%s)" % u.level_label.text)
	_check(u.hint_label.text.length() > 0, "HUD shows a hint")

	var before := Vector2i(g.sim.player)
	_check(g.try_move(1), "try_move right succeeds")
	_check(g.sim.player != before, "the player cell changed (%s -> %s)" % [str(before), str(g.sim.player)])
	_check(g.moves_made >= 1, "the move counter advances")

	# A wall bump must be refused cleanly.
	for i in 20:
		g.try_move(0)
	_check(not Board.is_solid(g.sim.board, g.sim.player), "wall bumps never leave the player inside geometry")

	g.end_run()
	_check(g.sim.echoes.size() == 1, "END RUN records an echo through the game API")
	_check(not u.echo_label.text.contains("No echoes"), "HUD lists the recorded echo")

	_check(g.undo_move() == false, "undo on a fresh run is refused")

	g.goto_level(3)
	_check(u.level_label.text.contains("First Echo"), "HUD follows level switches (%s)" % u.level_label.text)
	_check(g.sim.echoes.is_empty(), "switching levels wipes echoes")

	g.restart_level()
	_check(g.sim.run_count == 1 and g.sim.history.is_empty(), "restart resets the run counter")


# ------------------------------------------------------------------ harness

func _check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures.append(label)
		print("FAIL  ", label)
	else:
		print("ok    ", label)


func _fail(label: String) -> void:
	failures.append(label)
	print("FAIL  ", label)


func _finish() -> void:
	_phase = 99
	print("")
	if failures.is_empty():
		print("SMOKE TEST PASSED  (%d checks)" % checks)
	else:
		print("SMOKE TEST FAILED  (%d/%d checks failed)" % [failures.size(), checks])
		for f in failures:
			print("  - ", f)
	get_tree().quit(0 if failures.is_empty() else 1)
