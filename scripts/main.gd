extends Node

@onready var run: RunManager = $RunManager
@onready var hud: HUD = $HUD


func _ready() -> void:
	run.balls_changed.connect(hud.set_balls)
	run.tables_cleared_changed.connect(hud.set_tables)
	run.score_changed.connect(hud.set_score)
	run.run_ended.connect(hud.show_game_over)
	hud.play_again.connect(_on_play_again)
	run.start_run()


func _on_play_again() -> void:
	hud.hide_game_over()
	run.start_run()
