class_name RunManager
extends Node

signal balls_changed(balls_left: int)
signal tables_cleared_changed(count: int)
signal score_changed(score: int)
signal table_loaded(table: Table)
signal run_ended(tables_cleared: int, score: int)

const STARTING_BALLS := 5

@export var table_scenes: Array[PackedScene] = []   # table_0, table_1, table_2, table_3
@export var table_container: Node                    # empty Node2D that holds the active table
@export var next_table_delay := 0.0                  # pause between a clear and the next table

var balls_left := 0
var tables_cleared := 0
var score := 0

var _banked_score := 0       # score from tables already cleared (Table Run only)
var _table_index := 0
var _table: Table
var _transitioning := false
var _running := false
var _is_solo_table := false


func start_run() -> void:
	_is_solo_table = (GameSession.mode == GameSession.Mode.SOLO_TABLE)
	balls_left = STARTING_BALLS
	tables_cleared = 0
	score = 0
	_banked_score = 0
	_table_index = GameSession.solo_table_index if _is_solo_table else 0
	_transitioning = false
	_running = true
	balls_changed.emit(balls_left)
	tables_cleared_changed.emit(tables_cleared)
	score_changed.emit(score)
	_load_table(_table_index)


func _load_table(index: int) -> void:
	if _table:
		_table.queue_free()
		_table = null

	var scene: PackedScene = _resolve_table_scene(index)
	var table := scene.instantiate() as Table
	table.standalone = false
	table.solo_mode = _is_solo_table
	table.ball_drained.connect(_on_ball_drained)
	table.table_completed.connect(_on_table_completed)
	table.score_changed.connect(_on_table_score_changed)
	table_container.add_child(table)
	_table = table
	_transitioning = false
	table_loaded.emit(table)


func _on_table_completed() -> void:
	if _transitioning or not _running or _is_solo_table:
		return
	_transitioning = true
	tables_cleared += 1
	_banked_score += _table.score
	tables_cleared_changed.emit(tables_cleared)

	if next_table_delay > 0.0:
		await get_tree().create_timer(next_table_delay).timeout
	if not _running:
		return

	var pool_size := table_scenes.size() if not table_scenes.is_empty() else GameSession.TABLE_PATHS.size()
	_table_index = (_table_index + 1) % pool_size
	_load_table(_table_index)

func _resolve_table_scene(index: int) -> PackedScene:
	if not table_scenes.is_empty():
		return table_scenes[index % table_scenes.size()]
	return load(GameSession.TABLE_PATHS[index % GameSession.TABLE_PATHS.size()]) as PackedScene


func _on_ball_drained() -> void:
	if _transitioning or not _running:
		return
	balls_left -= 1
	balls_changed.emit(balls_left)
	if balls_left > 0:
		_table.respawn_ball()
	else:
		_running = false
		run_ended.emit(tables_cleared, score)


#func _on_table_completed() -> void:
	#if _transitioning or not _running:
		#return
	#_transitioning = true               # ignores a drain while clear/transition resolves
	#tables_cleared += 1
	#tables_cleared_changed.emit(tables_cleared)
#
	#if next_table_delay > 0.0:
		#await get_tree().create_timer(next_table_delay).timeout
	#if not _running:
		#return
#
	#if _is_solo_table:
		## Stay on the selected table; keep score and remaining balls.
		#_table.reset_for_solo_loop()
		#_transitioning = false
		#return
#
	#_banked_score += _table.score
	#var pool_size := table_scenes.size() if not table_scenes.is_empty() else GameSession.TABLE_PATHS.size()
	#_table_index = (_table_index + 1) % pool_size
	#_load_table(_table_index)


func _on_table_score_changed(table_score: int) -> void:
	if _is_solo_table:
		score = table_score
	else:
		score = _banked_score + table_score
	score_changed.emit(score)
