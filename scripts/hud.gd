class_name HUD
extends CanvasLayer
## Builds the in-run HUD (balls, score, tables cleared, home button) and the game over panel in code.

signal play_again
signal home_pressed

@export var text_color := Color(0.13, 0.13, 0.13)
@export var font_size := 28
@export var margin := 24
@export var dim_color := Color(0.571, 0.571, 0.571, 0.85)

@export var bar_bg := Color.WHITE
@export var panel_bg := Color.WHITE
@export var panel_border := Color(0.13, 0.13, 0.13)
@export var border_width := 3
@export var corner_radius := 16
@export_file("*.tscn") var home_scene_path := "res://scenes/home.tscn"

var _balls: Label
var _score: Label
var _tables: Label
var _game_over: Control
var _result: Label


func _ready() -> void:
	layer = 10
	_build_top_bar()
	_build_game_over()


# ---------------------------------------------------------------- public API

func set_balls(n: int) -> void:
	_balls.text = "Balls: %d" % n


func set_tables(n: int) -> void:
	_tables.text = "Tables: %d" % n


func set_score(n: int) -> void:
	_score.text = str(n)


func show_game_over(tables_cleared: int, score: int) -> void:
	_result.text = "Tables cleared: %d\nScore: %d" % [tables_cleared, score]
	_game_over.show()


func hide_game_over() -> void:
	_game_over.hide()


# ---------------------------------------------------------------- building

func _build_top_bar() -> void:
	# White backing so the bar stays readable on any table background. The padding lives
	# in the stylebox's content margins, and the bar still spans the full width.
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	var bar_box := StyleBoxFlat.new()
	bar_box.bg_color = bar_bg
	bar_box.content_margin_left = margin
	bar_box.content_margin_right = margin
	bar_box.content_margin_top = margin
	bar_box.content_margin_bottom = margin * 0.5
	bar.add_theme_stylebox_override("panel", bar_box)
	add_child(bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	bar.add_child(row)

	var top_home_button := Button.new()
	top_home_button.text = "Home"
	top_home_button.add_theme_font_size_override("font_size", max(18, font_size - 6))
	top_home_button.add_theme_color_override("font_color", text_color)
	top_home_button.add_theme_color_override("font_hover_color", text_color)
	top_home_button.add_theme_color_override("font_pressed_color", panel_bg)
	top_home_button.custom_minimum_size = Vector2(0, 44)
	top_home_button.add_theme_stylebox_override("normal", _make_box(panel_bg, 8))
	top_home_button.add_theme_stylebox_override("hover", _make_box(Color(0.94, 0.78, 0.33), 8))
	top_home_button.add_theme_stylebox_override("pressed", _make_box(panel_border, 8))
	top_home_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	top_home_button.pressed.connect(_on_home_pressed)
	row.add_child(top_home_button)

	_balls = _make_label("Balls: 0", HORIZONTAL_ALIGNMENT_LEFT)
	_score = _make_label("0", HORIZONTAL_ALIGNMENT_CENTER)
	_tables = _make_label("Tables: 0", HORIZONTAL_ALIGNMENT_RIGHT)
	for l in [_balls, _score, _tables]:
		row.add_child(l)


func _build_game_over() -> void:
	_game_over = Control.new()
	_game_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over.hide()
	add_child(_game_over)

	var dim := ColorRect.new()
	dim.color = dim_color
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)  # also swallows clicks behind the panel
	_game_over.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over.add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_box(panel_bg))
	center.add_child(panel)

	var inner := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		inner.add_theme_constant_override("margin_" + side, 32)
	panel.add_child(inner)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	inner.add_child(box)

	var title := _make_label("Run over", HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_font_size_override("font_size", font_size + 12)
	box.add_child(title)

	_result = _make_label("", HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_result)

	var replay_button := _make_panel_button("Play again")
	replay_button.pressed.connect(func(): play_again.emit())
	box.add_child(replay_button)

	var home_button := _make_panel_button("Home")
	home_button.pressed.connect(_on_home_pressed)
	box.add_child(home_button)


func _make_panel_button(label: String) -> Button:
	var button := Button.new()
	button.text = label
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.add_theme_color_override("font_pressed_color", panel_bg)
	button.custom_minimum_size = Vector2(0, 64)
	button.add_theme_stylebox_override("normal", _make_box(panel_bg, 12))
	button.add_theme_stylebox_override("hover", _make_box(Color(0.94, 0.78, 0.33), 12))
	button.add_theme_stylebox_override("pressed", _make_box(panel_border, 12))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return button


func _on_home_pressed() -> void:
	home_pressed.emit()
	if not home_scene_path.is_empty():
		var err := get_tree().change_scene_to_file(home_scene_path)
		if err != OK:
			push_error("Failed to load home scene '%s' (error %d)" % [home_scene_path, err])


func _make_box(bg: Color, radius := -1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = panel_border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(corner_radius if radius < 0 else radius)
	sb.anti_aliasing = true
	return sb


func _make_label(text: String, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", text_color)
	return l
