extends Node

enum Mode {
	TABLE_RUN,
	SOLO_TABLE,
}

const TABLE_PATHS: Array[String] = [

	"res://scenes/tables/table_1.tscn",
	"res://scenes/tables/table_2.tscn",
	"res://scenes/tables/table_3.tscn",
	"res://scenes/tables/table_4.tscn",
	"res://scenes/tables/table_6.tscn",
]

const TABLE_NAMES: Array[String] = [

	"TABLE 1",
	"TABLE 2",
	"TABLE 3",
	"TABLE 4",
	"TABLE 5",
]

var mode: Mode = Mode.TABLE_RUN
var solo_table_index: int = 0


func start_table_run() -> void:
	mode = Mode.TABLE_RUN
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func start_solo_table(index: int) -> void:
	mode = Mode.SOLO_TABLE
	solo_table_index = clampi(index, 0, TABLE_PATHS.size() - 1)
	get_tree().change_scene_to_file("res://scenes/main.tscn")
