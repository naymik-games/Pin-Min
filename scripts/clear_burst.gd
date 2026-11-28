class_name ClearBurst
extends Node2D
## Table-clear burst: a flash, two expanding shockwave rings and radial rays.
## Add as a child at the launcher's position, set the exports, then call play().

signal finished

@export var color := Color(0.94, 0.78, 0.33)
@export var duration := 3.0
@export var max_radius := 900.0      ## how far the rings travel (Table sets this to the screen diagonal)
@export var ray_count := 28
@export var ring_width := 10.0

var _t := 0.0
var _rays: Array[Dictionary] = []


func play() -> void:
	z_index = 100                     # above the table, bumpers and ball
	for i in ray_count:
		_rays.append({
			"angle": TAU * (float(i) + randf_range(-0.4, 0.4)) / ray_count,
			"speed": randf_range(0.55, 1.0),     # how far this ray travels
			"length": randf_range(0.04, 0.12),   # streak length, as a fraction of max_radius
			"width": randf_range(2.0, 5.0),
		})
	var tween := create_tween()
	tween.tween_method(_set_progress, 0.0, 1.0, duration)
	tween.finished.connect(_on_done)


func _set_progress(value: float) -> void:
	_t = value
	queue_redraw()


func _on_done() -> void:
	finished.emit()
	queue_free()


func _draw() -> void:
	var eased := 1.0 - pow(1.0 - _t, 3.0)    # fast out, slow settle
	var fade := 1.0 - _t

	# Opening flash.
	var flash := clampf(1.0 - _t / 0.25, 0.0, 1.0)
	if flash > 0.0:
		draw_circle(Vector2.ZERO, lerpf(70.0, 12.0, flash), Color(color, flash))

	# Two shockwave rings, the second slightly behind and thinner.
	_draw_ring(_t, 1.0, ring_width)
	_draw_ring(clampf((_t - 0.12) / 0.88, 0.0, 1.0), 0.8, ring_width * 0.5)

	# Rays shoot outward as streaks that thin and fade.
	for r in _rays:
		var dir := Vector2.from_angle(r["angle"])
		var head: float = max_radius * r["speed"] * eased
		var tail := maxf(head - max_radius * r["length"] * (1.0 - _t * 0.5), 0.0)
		draw_line(dir * tail, dir * head, Color(color, fade), maxf(r["width"] * fade, 1.0), true)


func _draw_ring(t: float, size_scale: float, width: float) -> void:
	if t <= 0.0 or t >= 1.0:
		return
	var radius := max_radius * size_scale * (1.0 - pow(1.0 - t, 3.0))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 128, Color(color, 1.0 - t), lerpf(width, 1.0, t), true)
