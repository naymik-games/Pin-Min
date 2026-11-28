# Pin-Min — Features Summary

## Overview
A minimalist 2D pinball game built in Godot with custom table layouts, modular playfield elements, and a crisp white-background / black-outline visual style.

## Game Modes
- **TABLE RUN**: Start with 5 balls and clear as many tables as possible to push progression and score.
- **SOLO TABLE**: Select a specific table on the home screen and play with 5 balls for the highest possible score. Clearing targets does not advance to another table.

## Project Structure & Systems
- **Home & Mode Selection (`scenes/home.tscn`, `scripts/home.gd`)**: Minimalist start screen offering **TABLE RUN**, **SOLO TABLE**, and table selection before loading `res://scenes/main.tscn`.
- **Core Loop & Run Flow (`scenes/main.tscn`, `scripts/main.gd`, `scripts/run_manager.gd`)**: Tracks ball count (5 balls per run), score, table progression, and mode-specific advancement rules.
- **HUD (`scripts/hud.gd`)**: Displays score, remaining balls, and active mode/table feedback.
- **Tables & Themes (`scenes/tables/table_0.tscn`–`table_3.tscn`, `assets/tables/*.tres`, `scripts/table.gd`, `scripts/table_themes.gd`, `scripts/table_wall.gd`)**: Table scenes, resource definitions, themes, and boundary walls.
- **Ball & Launch (`scenes/ball.tscn`, `scripts/ball.gd`, `scripts/launcher.gd`, `scripts/drain.gd`)**: Ball physics, launch impulse, and drain handling.
- **Flippers & Playfield Elements (`scenes/flipper.tscn`, `scripts/flipper.gd`, `scripts/bumper.gd`, `scripts/kicker.gd`, `scripts/kickback.gd`, `scripts/spinner.gd`, `scripts/target.gd`, `scripts/trap.gd`, `scripts/clear_burst.gd`)**: Flippers and interactive playfield components.
## Basic flow

1. **Start of a run.** The player starts with 5 balls and the goal is to clear as many tables as possible. A RunManager owns the balls and listens for drains. A table can also run standalone for testing, with its own ball count (default 3) and game over.
2. **Launch.** The ball waits at the launcher. The launcher is operated with the same left and right flipper inputs and shows a ring that fills.
3. **Play.** The player works the flippers and scores off the table features while collecting targets.
4. **Losing a ball.** A ball is lost when it falls into the Drain below the flippers, or into a kickback that has run out of charges. If balls remain, the next ball spawns at the launcher; otherwise the run ends in game over.
5. **Clearing a table.** Collect every target in every set to trigger the clear sequence, then the next table loads. After the last table, the tables rotate back to the first.
6. **End of the run.** The run ends when all balls are lost. Collected targets stay collected when a ball drains; only a restart brings them back.

## Controls and HUD

- **Controls:** left and right flipper actions, shared with the launcher.
- **HUD:** a top bar showing balls left, score and the current table, on a white background so it stays readable on any table color. A game-over panel dims the screen when the run ends.

## Table construction and look

- **Tables:** each table is its own scene (three test tables so far: `table_0`, `table_1`, `table_2`).
- **Outline:** a TableWall (Path2D) generates both the drawn line and the collision, with a helper that returns points between two positions along the curve. Plain walls only for now.
- **Closed outlines:** there is no lane running on below the outlanes, so anything that loses the ball has to be a drain area inside the table (the Drain, or a spent kickback).
- **Themes:** each table has a dropdown to pick a theme. Black on white and white on black exist, and more should be easy to add. The foreground color covers the outline, flippers, ball, launcher ring and table features; the background is a ColorRect named `TableBG`.
- **Ball tail (requested):** no tail at rest, growing longer with speed. It matches the ball's color and width at the ball, then fades and narrows toward the end.

## Targets and clearing

- **Targets:** yellow arcs along the walls that the ball collects. They disappear when hit and score points.
- **Sets:** targets are grouped by `set_id`. Set 0 is active first. Clearing the active set reveals the next one, and clearing the last set completes the table.
- **Clear sequence:** once all targets are done, the ball is recalled when it has a clear straight line to the launcher (or after a 12 second safety timeout). It is drawn to the launcher and stops, a yellow burst spreads from the launcher, and when the burst finishes the next table loads. If the ball drains during the wait, the burst starts anyway.
- **Considering:** a second mode where targets stay in place and earn points on every hit.

## Table features

- **Flippers:** left and right, driven by the flipper actions.
- **Bumpers (round and square):** kick the ball on contact, pop in size with a color flash, and award points. A small random angle variation keeps the ball from settling into repeating patterns.
- **Kicker:** a rectangle where one face is hot and kicks like a bumper. The other faces are plain walls. Choose the hot side and rotate the node to angle it. The pad on the hot face pushes out and flashes on a hit.
- **Spinner:** a bar the ball passes through. Ball speed across the bar sets how fast it spins, the spin decays, and every full revolution scores points. Drawn as a plate that turns edge-on to flat, and tinted while spinning.
- **Trap:** a dashed circle larger than the ball. The ball is frozen at the centre for a hold time, then launched at a set angle and speed, or in a random direction within a configurable arc. A short cooldown stops it re-capturing the ball it just released.
- **Kickback (ball saver):** an outlane pad that returns the ball straight up. It can be infinite or limited to a set number of kicks. Chevrons show how many charges remain, and a faint outline means it is spent. Once spent it acts as a drain. It refills each ball, or only on restart if the reset-each-ball option is off.

## Shared conventions for table features

- **Editor preview:** every feature script is a `@tool` script, so it draws in the editor and size and angle can be adjusted visually.
- **Scoring:** features join the `bumpers` group and emit `hit(source, points)`, so the table scores them automatically.
- **Theming:** the table's theme sets their color, along with the walls, flippers and bumpers.
- **Kick jitter:** kicks carry a small random angle variation (bumper and kicker 2°, kickback 1°, trap 2° when not random) to break up loops.
- **Kickback hooks:** kickbacks also join the `kickbacks` group, so the table can call `new_ball` and `rearm` on all of them. They drain the ball through the same handler as the Drain.

## Idea backlog

- **Drop targets:** a bank that drops when hit. When all of them are down, targets become active (exact behavior still to decide).
- **Rollover lanes:** lights up as the ball passes through, with a bonus when all are lit.
- **One-way gate:** the ball passes in one direction only.
- **Magnet or gravity well:** pulls the ball toward its centre.
- **Windmill:** a slowly rotating bar that bats the ball.
- **Moving bumper or wall:** slides along a path.
- **Portals:** a linked pair of holes the ball enters and leaves.
- **Booster strip:** adds speed in a direction, with a slow zone as its opposite.
- **Breakable bumper:** disappears after a set number of hits.
- **Opening gate:** a wall segment that opens once a condition is met.

## Open items

- Decide the drop target rules, such as what resets the bank and what it activates.
- Decide whether the second target mode (targets stay and score) gets built.
- Playtest and tune the newest features: kick speeds, spinner gain and damping, trap capture radius and hold time, kickback speed.
