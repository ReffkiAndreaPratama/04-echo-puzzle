# Echo Loop Puzzle

A Sokoban-flavoured puzzle game built around one unusual mechanic: **your past
attempts become ghosts that replay alongside you.** Written from scratch in
Godot 4.7.

![Screenshot](docs/screenshot.png)

## The mechanic

Every level gives you a **move budget per run**. Reach the goal and the level is
cleared. But some doors are held shut by pressure plates, and a plate needs
something *standing on it* — a box, you, or... a previous version of you.

Press **Space** to end a run early. Everything you did is recorded, and on the
next run a translucent **echo** replays your exact path, one tile per move, then
freezes on its final cell. Leave an echo standing on a plate and the door stays
open for the whole rest of the run. Later levels need two echoes, a box parked
on a third plate, or an echo timed so a door is open exactly when you arrive.

Echoes are ghosts: they phase through walls and boxes but still hold plates.
That sounds like a simplification, but it is what makes the timing readable —
both of your timelines tick in lockstep, so the puzzle is always about *where*
you left yourself, never about negotiating with a simulation.

## The campaign

Eight hand-built levels, each teaching one idea:

| # | Level | Idea |
| --- | --- | --- |
| 1 | First Steps | Walk to the goal |
| 2 | Weight | A box holds a plate open |
| 3 | The Gap | Push the box through the only opening |
| 4 | First Echo | A past run holds the plate for you |
| 5 | Long Haul | Echo for door one, box for door two |
| 6 | Twin Gates | Two echoes, two doors, three runs |
| 7 | Freight | Push a box through a door your echo holds |
| 8 | Finale | Two echoes and a box — all three gates |

Progress (which levels you cleared and where you left off) is saved to
`user://echo_loop.cfg` automatically.

## Controls

| Action | Key |
| --- | --- |
| Move | Arrow keys or `WASD` |
| End run (create echo) | `Space` or `E` |
| Undo move | `Backspace` or `Z` |
| Reset level | `R` |
| Next / previous level | `N` / `P` |
| Jump to level 1–8 | `1`–`8` |

## Layout

```
project.godot
scenes/main.tscn        Game (Node2D) + UI (CanvasLayer)
scripts/board.gd        ASCII map parser/validator, tile queries
scripts/levels.gd       the 8-level campaign data
scripts/sim.gd          deterministic simulation: movement, boxes, plates,
                        doors, echoes, move budgets, undo, input codec
scripts/game.gd         level loading, keyboard input, eased rendering,
                        progress persistence
scripts/ui.gd           HUD: level, run/move stats, hints, echo sequences
tests/smoke.tscn        headless suite (79 checks)
tests/screenshot.tscn   captures docs/screenshot.png
```

Maps are plain strings (`#` wall, `P` player, `B` box, `G` goal, `1–3` plates,
`a–c` doors), so a level is a few lines of text and the parser rejects anything
malformed — open frames, missing goals, doors without plates.

## Running

Open the project in Godot 4.7+ and run `scenes/main.tscn`, or:

```sh
godot --path . res://scenes/main.tscn
```

## Tests

```sh
godot --headless --path . res://tests/smoke.tscn
```

79 checks covering map validation (every malformed-map rule), all eight shipped
levels parsing, box pushing, plates and doors driven by boxes *and* by echoes,
the full solve routes for the Weight and First Echo levels, undo rebuilds,
budget-triggered run endings, the input-sequence codec, ghost phasing, and the
game/HUD wiring end to end.

```
SMOKE TEST PASSED  (79 checks)
```

## Design notes

**Why ghosts phase.** The first design made echoes solid and collision-aware,
which created a nasty dependency loop: echo positions depend on door state,
door state depends on plates, plates depend on echo positions. Worse, a stalled
echo silently diverged from what the player remembered doing. Making echoes pure
recordings — no collisions, no physics — removes the loop entirely and makes
every run perfectly predictable from the input string alone. Collision-aware
echoes are a fun idea for a sequel with a real solver; for a readable puzzle,
determinism wins.

**Undo by replay.** Rather than tracking inverse moves (which box pushes make
messy), undo rebuilds the current run from the start minus its last input. Runs
are at most 40 moves, so the rebuild is trivially cheap and provably identical
to having played it that way.

**The budget is the level timer.** Capping moves per run instead of wall-clock
time keeps everything turn-based and testable, and it forces the real question —
*where should I leave my past self?* — instead of speed.

## Screenshot

![Echo Loop mid-puzzle](docs/screenshot.png)
