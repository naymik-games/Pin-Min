extends Control

const COLOR_BG := Color.WHITE
const COLOR_INK := Color.BLACK
const BORDER_PX := 2

var _selected_table: int = 0
var _table_buttons: Array[Button] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_sync_table_buttons()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = COLOR_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 24)
	center.add_child(col)

	var title_box := PanelContainer.new()
	title_box.add_theme_stylebox_override("panel", _panel_style(28, 12))
	col.add_child(title_box)

	var title := Label.new()
	title.text = "PIN-MIN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", COLOR_INK)
	title.add_theme_font_size_override("font_size", 40)
	title_box.add_child(title)

	var run_btn := _make_button("TABLE RUN", Vector2(260, 58), 22)
	run_btn.pressed.connect(func(): GameSession.start_table_run())
	col.add_child(run_btn)

	var solo_box := VBoxContainer.new()
	solo_box.alignment = BoxContainer.ALIGNMENT_CENTER
	solo_box.add_theme_constant_override("separation", 10)
	col.add_child(solo_box)

	var solo_header := Label.new()
	solo_header.text = "SOLO TABLE"
	solo_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	solo_header.add_theme_color_override("font_color", COLOR_INK)
	solo_header.add_theme_font_size_override("font_size", 16)
	solo_box.add_child(solo_header)

	var table_row := HBoxContainer.new()
	table_row.alignment = BoxContainer.ALIGNMENT_CENTER
	table_row.add_theme_constant_override("separation", 8)
	solo_box.add_child(table_row)

	_table_buttons.clear()
	for i in range(GameSession.TABLE_NAMES.size()):
		var btn := _make_button(GameSession.TABLE_NAMES[i], Vector2(92, 38), 13)
		btn.pressed.connect(_on_select_table.bind(i))
		table_row.add_child(btn)
		_table_buttons.append(btn)

	var solo_start_btn := _make_button("PLAY SOLO", Vector2(260, 48), 18)
	solo_start_btn.pressed.connect(func(): GameSession.start_solo_table(_selected_table))
	solo_box.add_child(solo_start_btn)

	run_btn.grab_focus()


func _make_button(label_text: String, min_size: Vector2, font_size: int) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = min_size
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", font_size)
	_style_button(btn, false)
	return btn


func _style_button(btn: Button, inverted: bool) -> void:
	var bg := COLOR_INK if inverted else COLOR_BG
	var fg := COLOR_BG if inverted else COLOR_INK

	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", COLOR_BG)
	btn.add_theme_color_override("font_pressed_color", COLOR_BG)
	btn.add_theme_color_override("font_focus_color", fg)

	btn.add_theme_stylebox_override("normal", _button_style(bg))
	btn.add_theme_stylebox_override("hover", _button_style(COLOR_INK))
	btn.add_theme_stylebox_override("pressed", _button_style(COLOR_INK))
	btn.add_theme_stylebox_override("focus", _button_style(bg))


func _sync_table_buttons() -> void:
	for i in range(_table_buttons.size()):
		_style_button(_table_buttons[i], i == _selected_table)


func _panel_style(pad_x: int, pad_y: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = COLOR_BG
	s.border_color = COLOR_INK
	s.set_border_width_all(BORDER_PX)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


func _button_style(bg: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = COLOR_INK
	s.set_border_width_all(BORDER_PX)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


func _on_select_table(index: int) -> void:
	_selected_table = index
	_sync_table_buttons()
