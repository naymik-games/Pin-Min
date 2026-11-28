class_name Table
extends Node2D
## Example root script for a table scene. Wires the launcher, drain, bumpers and targets.
##
## Expected children (anywhere in the scene):
##   Launcher (Node2D, launcher.gd)       - ball_scene set to Ball.tscn
##   Drain (Area2D, drain.gd)             - below the flippers
##   FlipperLeft / FlipperRight           - flipper.gd
##   TableWall (Path2D, table_wall.gd)    - with Target nodes (target.gd) as its children
##   Bumpers (bumper.gd)
##   Kickbacks (kickback.gd)              - outlane ball savers; once spent they act as a drain
##
## Targets are grouped by their set_id. Set 0 starts active; collecting every target in the
## active set reveals the next set. Collecting the last set completes the table.
## Collected targets stay collected when the ball drains; only restart() brings them back.

signal score_changed(score: int)
signal balls_changed(balls_left: int)
signal set_completed(set_index: int)   ## a set of targets was cleared (set_index is its position, from 0)
signal table_completed                 ## every set cleared
signal game_over
signal ball_drained                    ## only emitted when the table is run-managed
signal theme_applied(fg: Color, bg: Color)
signal clear_started                   ## all targets done; the ball is being recalled (hook sound here)


@export var table_theme: TableThemes.Id = TableThemes.Id.BLACK_ON_WHITE
## true: the table runs its own balls/game over (testing a table on its own).
## false: a RunManager owns the balls and listens to ball_drained instead.
var standalone := true
@export var starting_balls := 3
@export var recall_timeout := 12.0     ## safety: recall the ball anyway if it never gets a clear path


var score := 0
var balls_left := 0

var _sets := {}                 # set_id -> Array of Target
var _set_ids: Array = []        # sorted set ids
var _active_set_index := -1
var _remaining := 0             # targets left in the active set
var _clearing := false
var _pulling := false
var _bursting := false
var _clear_time := 0.0

@onready var launcher: Launcher = $Launcher
@onready var drain: Drain = $Drain


func _ready() -> void:
	balls_left = starting_balls
	balls_changed.emit(balls_left)
	drain.ball_drained.connect(_on_ball_drained)
	apply_theme()
	# Bumpers add themselves to the "bumpers" group, so any placed in the scene score automatically.
	for b in get_tree().get_nodes_in_group("bumpers"):
		b.hit.connect(func(_bumper, pts: int): add_score(pts))

	# A kickback that has run out of charges acts as a drain, so it shares the Drain's handler.
	for k in get_tree().get_nodes_in_group("kickbacks"):
		k.ball_drained.connect(_on_ball_drained)
	# Each new ball: kickbacks refill if their reset_each_ball option is on.
	launcher.ball_spawned.connect(func(_ball): get_tree().call_group("kickbacks", "new_ball"))

	_setup_targets()


func add_score(points: int) -> void:
	score += points
	score_changed.emit(score)


## Starts the table over: score, balls and every target.
func restart() -> void:
	score = 0
	_clearing = false
	_pulling = false
	_bursting = false
	_clear_time = 0.0
	score_changed.emit(score)
	balls_left = starting_balls
	balls_changed.emit(balls_left)
	for set_id in _set_ids:
		for t in _sets[set_id]:
			t.reset()
	if not _set_ids.is_empty():
		_activate_set(0, false)
	get_tree().call_group("kickbacks", "rearm")   # a restart always refills them
	launcher.respawn()


# ---------------------------------------------------------------- balls

func _on_ball_drained(_ball: Ball) -> void:
	if _clearing:
		if not _pulling:                       # ball fell out before it could be recalled
			if is_instance_valid(launcher.ball):
				launcher.ball.queue_free()
			_start_burst()
		return
	if not standalone:
		ball_drained.emit()
		return
	balls_left -= 1
	balls_changed.emit(balls_left)
	if balls_left > 0:
		launcher.respawn()
	else:
		game_over.emit()


## Called by the RunManager when the player still has balls left.
func respawn_ball() -> void:
	launcher.respawn()

# ---------------------------------------------------------------- targets

func _setup_targets() -> void:
	_sets.clear()
	for node in get_tree().get_nodes_in_group("targets"):
		if node is Target and is_ancestor_of(node):
			if not _sets.has(node.set_id):
				_sets[node.set_id] = []
			_sets[node.set_id].append(node)
			node.collected.connect(_on_target_collected)

	_set_ids = _sets.keys()
	_set_ids.sort()
	if not _set_ids.is_empty():
		_activate_set(0, false)


func _activate_set(index: int, animate: bool) -> void:
	_active_set_index = index
	var active_id = _set_ids[index]
	_remaining = 0
	for set_id in _set_ids:
		var is_active: bool = set_id == active_id
		for t in _sets[set_id]:
			t.set_active(is_active, animate)
			if is_active and not t.is_collected():
				_remaining += 1


func _on_target_collected(_target: Target, points: int) -> void:
	add_score(points)
	_remaining -= 1
	if _remaining > 0:
		return

	set_completed.emit(_active_set_index)
	if _active_set_index + 1 < _set_ids.size():
		_activate_set(_active_set_index + 1, true)
	else:
		_begin_clear()


# ---------------------------------------------------------------- theme

func apply_theme(id: TableThemes.Id = table_theme) -> void:
	var fg := TableThemes.foreground(id)
	var bg := TableThemes.background(id)

	# Background.
	var bg_rect := find_child("TableBG", true, false) as ColorRect
	if bg_rect:
		bg_rect.color = bg
	RenderingServer.set_default_clear_color(bg)   # covers any area outside TableBG

	# Outline, flippers and bumpers.
	for n in find_children("*", "", true, false):
		if n is TableWall or n is Flipper or n is Bumper or n is Kicker or n is Spinner \
				or n is Trap or n is Kickback:
			n.color = fg
			n.queue_redraw()

	# Launcher ring, plus every ball it spawns (the ball doesn't exist yet at load).
	launcher.ring_color = fg
	launcher.queue_redraw()
	if not launcher.ball_spawned.is_connected(_theme_ball):
		launcher.ball_spawned.connect(_theme_ball)
	_ball_color = fg
	if is_instance_valid(launcher.ball):
		_theme_ball(launcher.ball)

	theme_applied.emit(fg, bg)


var _ball_color := Color(0.13, 0.13, 0.13)

func _theme_ball(ball: Ball) -> void:
	ball.color = _ball_color
	ball.queue_redraw()


# ---------------------------------------------------------------- clear sequence

func _begin_clear() -> void:
	_clearing = true
	_clear_time = 0.0
	clear_started.emit()


func _physics_process(delta: float) -> void:
	if not _clearing or _pulling or _bursting:
		return
	var ball := launcher.ball
	if not is_instance_valid(ball):
		_start_burst()
		return
	_clear_time += delta
	if _has_clear_path(ball) or _clear_time >= recall_timeout:
		_pulling = true
		ball.pulled_in.connect(_start_burst, CONNECT_ONE_SHOT)
		ball.pull_to(launcher.global_position)


## True if a ball-sized shape can travel in a straight line from the ball to the launcher
## without touching a wall, bumper or flipper (areas such as targets and the drain are ignored).
func _has_clear_path(ball: Ball) -> bool:
	var circle := CircleShape2D.new()
	circle.radius = ball.radius * 0.9
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = circle
	params.transform = Transform2D(0.0, ball.global_position)
	params.motion = launcher.global_position - ball.global_position
	params.exclude = [ball.get_rid()]
	params.collide_with_bodies = true
	params.collide_with_areas = false
	var result := get_world_2d().direct_space_state.cast_motion(params)
	return result.size() >= 2 and result[0] >= 1.0


func _start_burst() -> void:
	if _bursting:
		return
	_bursting = true
	var burst := ClearBurst.new()
	burst.color = launcher.fill_color                 # the yellow
	burst.max_radius = get_viewport_rect().size.length()
	burst.position = to_local(launcher.global_position)
	add_child(burst)
	burst.finished.connect(func(): table_completed.emit())
	burst.play()
