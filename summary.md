# Pin-Min — Project Summary

Context document for future chats. Godot **4.7**, GDScript, Mobile renderer, portrait 720×1280 (`canvas_items`, `expand`). Project name `PinMin`.

## Game description

A minimalist, flat-colour pinball game: thin line art, filled shapes, one accent yellow (`Color(0.94, 0.78, 0.33)`) used for hit/flash/charge states.

**Controls:** two flipper buttons (`flip_left` / `flip_right` input actions) or touch (left/right half of the screen). There is no separate launch key: holding a flip button charges the launcher ring, releasing fires the ball.

**Modes** (chosen on the home screen, stored in the `GameSession` autoload):
- **Table Run** (`Mode.TABLE_RUN`): start on table 1. Clear every target and you advance to the next table automatically. The run has a shared pool of balls (5) and ends at game over. HUD shows balls, score and tables cleared.
- **Solo Table** (`Mode.SOLO_TABLE`): pick a table; clearing it resets its targets and play continues on the same table (`reset_for_solo_loop`), score and ball count are kept. Goal: get as far as possible.

**Table goal:** targets are strips of wall, grouped into sets by `set_id`. Set 0 is active first; collecting every target in the active set reveals the next. Collecting the last set clears the table: the ball is recalled to the launcher, a `ClearBurst` animation plays, then `table_completed` fires.

**Themes:** each table has a `table_theme` (`TableThemes.Id`: black on white, white on black). `Table.apply_theme()` colours the background and every element automatically.

## Project layout

```
scenes/
  main.tscn          game scene (RunManager + HUD + table container)
  home.tscn          mode / table select
  ball.tscn  flipper.tscn
  tables/table_0..6.tscn   (GameSession.TABLE_PATHS lists the ones in use)
scripts/            one script per element (see below)
project.godot       autoload: GameSession; main scene is main.tscn
```

## Architecture

**Flow:** `home.gd` sets `GameSession.mode` / `solo_table_index` → `main.gd` wires `RunManager` signals to `HUD`, then `run.start_run()`. `RunManager` instantiates the table scene into `table_container`, sets `table.standalone = false` and `table.solo_mode`, owns the ball count, banks score between tables (`_banked_score`), and emits `balls_changed`, `tables_cleared_changed`, `score_changed`, `table_loaded`, `run_ended`.

**`Table`** (`table.gd`, root of each table scene) — the hub:
- Expects children `Launcher`, `Drain`, flippers, a `TableWall` (Path2D) with `Target` children, plus any elements anywhere beneath.
- Wires elements by **groups** (elements add themselves in `_ready`, only at runtime, not in the editor):
  - `bumpers`: Bumper, Kicker, Spinner, Trap, Kickback, LaneRollover. Table connects each one's `hit(source, points)` to `add_score`.
  - `kickbacks`: `rearm` / `new_ball` calls; a spent Kickback emits `ball_drained` like a Drain.
  - `targets`: Target sets and clear logic.
  - `lane_rollovers`: `clear_lit` on restart.
  - `bonus_lights`: `collect` / `reset`.
- Signals: `score_changed`, `balls_changed`, `set_completed`, `table_completed`, `game_over`, `ball_drained` (run-managed only), `theme_applied`, `clear_started`.
- `_on_ball_drained` pays the bonus, then (standalone) decrements balls and respawns, or (run-managed) emits `ball_drained` to the RunManager. `_start_burst` (recall after clear) also pays the bonus. Also handles touch flipper input and `apply_theme()`.
- **When adding a new element class:** add it to the `is` list in `apply_theme()` so it receives the theme colour, and add it to the `bumpers` group so its points score.

## Element conventions

All elements are **bare nodes with a script** that builds its own collision at runtime and draws itself with `_draw()`. Most are `@tool` so they appear in the editor (collision is skipped there via `Engine.is_editor_hint()`). They have a `color` export (themed by the table) and usually `points` and a `hit(source, points)` signal. Collision on Area2D triggers is built in code (no editor shapes). Indentation is **tabs**.

| Script | Base | Behaviour |
|---|---|---|
| `ball.gd` (Ball) | RigidBody2D | CCD ray cast, speed cap, tapered tail, anti-stuck nudge, `pull_to()` for recall |
| `launcher.gd` | Node2D | ring charged by flip buttons, spawns/respawns ball |
| `flipper.gd` | | left/right, keyboard + touch |
| `drain.gd` | Area2D | emits `ball_drained` |
| `table_wall.gd` | Path2D | outline walls drawn/collided from the curve |
| `target.gd` | Area2D | strip along the wall, `set_id`, `collected` signal |
| `bumper.gd` | StaticBody2D | round or square, pops and kicks |
| `kicker.gd` | StaticBody2D | slingshot, one hot face |
| `spinner.gd` | Area2D | plate that spins, points per revolution |
| `trap.gd` | Area2D | dashed circle that holds the ball then ejects |
| `kickback.gd` | Area2D | outlane saver with charges; acts as a drain when spent |
| `one_way_gate.gd` | | emits `ball_passed` |
| `lane_rollover.gd` | Area2D | dashed circle, scores on each crossing |
| `bonus_lights.gd` | Node2D | purely visual bonus meter |
| `clear_burst.gd` | | clear animation |
| `table_themes.gd` | RefCounted | `Id` enum and `THEMES` (fg/bg); add a theme by adding to both |
| `hud.gd` | CanvasLayer | HUD and game-over panel, built in code |

### Lane rollover
- Draws a dashed circle; flashes filled in `hit_color` on a crossing.
- `latching`: when on, a crossed rollover stays lit until all latching rollovers on the same table (same `owner`) are lit. They then reset together after `reset_delay`, `all_lit` is emitted and `all_lit_points` is awarded.

### Bonus system
- `BonusLights` shows `count` lights. Elements with `bonus = true` call `get_tree().call_group("bonus_lights", "light_next")` when they activate (every hit lights one more; a Spinner lights one per spin).
- When all are lit, nothing more happens.
- On ball drain or clear recall, `Table._pay_bonus()` calls `collect()`: `lit × value_per_light` is added to the score, the lights flash, then reset.
- Unpaid bonus doesn't carry between tables.

## Notes for future work
- Adding an element: `@tool` script, `class_name`, group `bumpers`, `hit` signal, `color` export, draw in `_draw()`, build the collider only when `not Engine.is_editor_hint()`, add to `apply_theme()`. Add `bonus` and a call to `light_next` if it should feed the bonus.
- Collision must not be resized at runtime (draw-only animation, e.g. the bumper pop).
- `GameSession.TABLE_PATHS` and `TABLE_NAMES` define the playable tables; `table_0` and `table_5` aren't in the list.
- Untested/unplayed in-engine as of this writing: LaneRollover (latching), BonusLights and the `bonus` flags were written without running the project.
