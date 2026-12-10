@tool
class_name BonusLights
extends Node2D
## Bonus lights: a row of purely visual lights. Table elements with their `bonus` flag set
## light one each time they activate. When the ball drains (or is recalled after a clear)
## the table calls collect(): the player gets `value_per_light` for each lit light, the
## lights flash, then reset. Once every light is lit, further activations do nothing.
## Unpaid bonus never carries over to another table (each table has its own lights).

signal lights_changed(lit: int)
signal bonus_awarded(points: int)

@export_range(1, 12) var count := 3:
	set(value):
		count = value
		queue_redraw()

@export var value_per_light := 1000

@export var radius := 8.0:
	set(value):
		radius = value
		queue_redraw()

@export var spacing := 26.0:
	set(value):
		spacing = value
		queue_redraw()

@export var horizontal := true:
	set(value):
		horizontal = value
		queue_redraw()

@export var color := Color(0.13, 0.13, 0.13):
	set(value):
		color = value
		queue_redraw()

@export var lit_color := Color(0.94, 0.78, 0.33)
@export var line_width := 2.0

@export_group("Payout flash")
@export var flash_count := 3
@export var flash_interval := 0.12

var lit := 0
var _paying := false
var _flash_on := false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group("bonus_lights")


## Lights the next light. Ignored when all are lit or a payout is flashing.
func light_next() -> void:
	if _paying or lit >= count:
		return
	lit += 1
	lights_changed.emit(lit)
	queue_redraw()


## Returns the bonus owed for the lit lights, then flashes and resets them.
## Returns 0 (and does nothing) if none are lit.
func collect() -> int:
	if _paying or lit == 0:
		return 0
	var total := lit * value_per_light
	bonus_awarded.emit(total)
	_flash_and_reset()
	return total


## Clears the lights immediately (no payout).
func reset() -> void:
	_paying = false
	lit = 0
	_flash_on = false
	lights_changed.emit(lit)
	queue_redraw()


func _flash_and_reset() -> void:
	_paying = true
	for i in flash_count:
		_flash_on = true
		queue_redraw()
		await get_tree().create_timer(flash_interval).timeout
		if not _paying:
			return   # reset() was called meanwhile
		_flash_on = false
		queue_redraw()
		await get_tree().create_timer(flash_interval).timeout
		if not _paying:
			return
	reset()


func _draw() -> void:
	var step := Vector2(spacing, 0.0) if horizontal else Vector2(0.0, spacing)
	var origin := -step * (count - 1) * 0.5
	for i in count:
		var p := origin + step * i
		var is_lit := (i < lit and not _paying) or (_paying and _flash_on)
		if Engine.is_editor_hint():
			is_lit = false
		if is_lit:
			draw_circle(p, radius, lit_color)
		else:
			draw_arc(p, radius, 0.0, TAU, 24, color, line_width, true)
