class_name PuzzleUI
extends CanvasLayer

## HUD for Echo Loop: level title, run/move/echo stats, hint, echo sequences,
## and the action buttons. All state is pulled fresh from the game each frame
## via refresh(), so the HUD can never drift from the simulation.

const VIEW_W := 1280
const BOT_Y := 720 - 118

const DARK := Color("#121926")
const PANEL := Color("#0d1219")
const TEXT := Color("#e8eef7")
const DIM := Color("#8fa3c0")
const ACCENT := Color("#5ad1ff")
const GREEN := Color("#3ddc84")

var game: PuzzleGame = null

var level_label: Label = null
var stats_label: Label = null
var progress_label: Label = null
var hint_label: Label = null
var echo_label: Label = null
var win_label: Label = null
var endrun_button: Button = null
var undo_button: Button = null
var restart_button: Button = null
var prev_button: Button = null
var next_button: Button = null


func _ready() -> void:
	layer = 10
	_build()
	game = get_node("../Game") as PuzzleGame
	if game != null:
		game.attach_ui(self)


func _build() -> void:
	var top := _rect(Vector2(0, 0), Vector2(VIEW_W, 84), DARK)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect(Vector2(0, 83), Vector2(VIEW_W, 1), Color("#33415c"))

	level_label = _label(Vector2(24, 10), Vector2(640, 34), 24, TEXT)
	stats_label = _label(Vector2(24, 48), Vector2(720, 24), 15, DIM)
	progress_label = _label(Vector2(VIEW_W - 384, 16), Vector2(360, 30), 16, GREEN, HORIZONTAL_ALIGNMENT_RIGHT)
	var pips_caption := _label(Vector2(VIEW_W - 384, 50), Vector2(360, 22), 13, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	pips_caption.text = "keys 1-8 jump to a level"

	var bottom := _rect(Vector2(0, BOT_Y), Vector2(VIEW_W, 118), PANEL)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect(Vector2(0, BOT_Y), Vector2(VIEW_W, 1), Color("#33415c"))

	hint_label = _label(Vector2(24, BOT_Y + 8), Vector2(820, 24), 15, ACCENT)
	echo_label = _label(Vector2(24, BOT_Y + 34), Vector2(820, 48), 13, DIM)

	endrun_button = _button(Vector2(872, BOT_Y + 12), Vector2(180, 42), "END RUN  (Space)")
	endrun_button.pressed.connect(func() -> void: game.end_run())
	undo_button = _button(Vector2(1064, BOT_Y + 12), Vector2(100, 42), "UNDO")
	undo_button.pressed.connect(func() -> void: game.undo_move())
	restart_button = _button(Vector2(1176, BOT_Y + 12), Vector2(80, 42), "RESET")
	restart_button.pressed.connect(func() -> void: game.restart_level())

	prev_button = _button(Vector2(872, BOT_Y + 64), Vector2(120, 40), "◀ PREV")
	prev_button.pressed.connect(func() -> void: game.prev_level())
	next_button = _button(Vector2(1004, BOT_Y + 64), Vector2(120, 40), "NEXT ▶")
	next_button.pressed.connect(func() -> void: game.next_level())
	var help := _label(Vector2(24, BOT_Y + 86), Vector2(820, 22), 13, DIM)
	help.text = "Arrows/WASD move · Space end run · Backspace undo · R reset · N/P next/prev level"

	win_label = _label(Vector2(0, 300), Vector2(VIEW_W, 60), 42, GREEN, HORIZONTAL_ALIGNMENT_CENTER)
	win_label.text = "Level cleared!"
	win_label.visible = false


func refresh(g: PuzzleGame) -> void:
	if g == null or g.sim == null or level_label == null:
		return
	var sim := g.sim
	level_label.text = "%d. %s" % [g.level_index + 1, g.level_name()]
	var solved_count := 0
	for k in g.solved.keys():
		solved_count += 1
	progress_label.text = "Cleared %d / %d" % [solved_count, g.levels_data.size()]
	stats_label.text = "Run %d   ·   moves %d / %d   ·   echoes %d" % [
		sim.run_count, sim.history.size(), sim.budget, sim.echoes.size()]
	hint_label.text = g.hint_text()

	var texts := g.echo_texts()
	echo_label.text = "\n".join(texts) if not texts.is_empty() else "No echoes yet — end a run (Space) and your path replays as a ghost."
	win_label.visible = sim.won
	endrun_button.text = "NEXT LEVEL  (Space)" if sim.won else "END RUN  (Space)"


# ------------------------------------------------------------------ widgets

func _rect(pos: Vector2, size: Vector2, col: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = size
	r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func _label(pos: Vector2, size: Vector2, font_size: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _button(pos: Vector2, size: Vector2, text: String) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = size
	b.text = text
	b.focus_mode = Control.FOCUS_NONE

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#1e2836")
	normal.border_color = Color("#3b465c")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)

	var hover := normal.duplicate()
	hover.bg_color = Color("#2a3648")
	var pressed := normal.duplicate()
	pressed.bg_color = Color("#35445a")

	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_font_size_override("font_size", 14)
	add_child(b)
	return b
