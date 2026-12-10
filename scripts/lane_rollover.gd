@tool
class_name LaneRollover
extends Area2D
## Lane rollover: a round sensor the ball rolls over without being deflected. Attach to a
## bare Area2D; it builds its own trigger shape at runtime and draws itself (in the editor
## too, so you can place and size it).
##
## Resting look: a dashed circle outline. When a ball crosses it, `hit` is emitted with
## `points` and the circle flashes filled in `hit_color`, then fades back to the outline.
## The table scores it automatically (it joins the "bumpers" group like the other elements).

signal hit(source: Node2D, points: int)
signal all_lit   ## every latching rollover is lit; emitted by the one that completed the set

@export var radius := 18.0:
	set(value):
		radius = value
		queue_redraw()

@export var points := 100
@export var bonus := false   ## lights one bonus light per crossing

## When on, a rollover stays lit once crossed, until every latching rollover has been lit.
## Then they all reset together and ll_lit is emitted.
@export var latching := false
@export var all_lit_points := 0       ## bonus awarded (via hit) when this completes the set
@export var reset_delay := 0.5       ## seconds the full set stays lit before resetting

@export var color := Color(0.13, 0.13, 0.13):
	set(value):
		color = value
		queue_redraw()

@export_group("Look")
@export var line_width := 2.0:
	set(value):
		line_width = value
		queue_redraw()
@export_range(2, 24) var dash_count := 12:
	set(value):
		dash_count = value
		queue_redraw()
## Fraction of each dash+gap period that is drawn.
@export_range(0.1, 0.9) var dash_fill := 0.55:
	set(value):
		dash_fill = value
		queue_redraw()
@export var hit_color := Color(0.94, 0.78, 0.33)  ## colour of the flash when crossed
@export var flash_time := 0.4                      ## seconds for the flash to fade out

var lit := false     ## latched state (only used when latching)
var _flash := 0.0   ## 1 = just hit, fades to 0
var _tween: Tween


func _ready() -> void:
	# In the editor we only need the drawing, not the physics.
	if Engine.is_editor_hint():
		return

	# Same group as Bumper/Kicker so the table's wiring and theming pick it up too.
	add_to_group("bumpers")
	add_to_group("lane_rollovers")
	monitorable = false

	var circle := CircleShape2D.new()
	circle.radius = radius
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)

	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if not (body is Ball):
		return
	_play_flash()
	hit.emit(self, points)
	if bonus:
		get_tree().call_group("bonus_lights", "light_next")
	if latching and not lit:
		lit = true
		queue_redraw()
		_check_all_lit()


## Resets this rollover to unlit.
func clear_lit() -> void:
	lit = false
	queue_redraw()


func _check_all_lit() -> void:
	var lanes: Array[LaneRollover] = []
	for n in get_tree().get_nodes_in_group("lane_rollovers"):
		var lane := n as LaneRollover
		if lane and lane.latching and lane.owner == owner:   # same table only
			lanes.append(lane)
	for lane in lanes:
		if not lane.lit:
			return
	if all_lit_points > 0:
		hit.emit(self, all_lit_points)
	all_lit.emit()
	await get_tree().create_timer(reset_delay).timeout
	for lane in lanes:
		if is_instance_valid(lane):
			lane.clear_lit()


func _play_flash() -> void:
	if _tween:
		_tween.kill()
	_flash = 1.0
	queue_redraw()
	_tween = create_tween()
	_tween.tween_method(_set_flash, 1.0, 0.0, flash_time)


func _set_flash(value: float) -> void:
	_flash = value
	queue_redraw()


func _draw() -> void:
	var draw_color := color.lerp(hit_color, _flash)

	if lit:
		draw_circle(Vector2.ZERO, radius, Color(hit_color, 0.9))
	elif _flash > 0.0:
		draw_circle(Vector2.ZERO, radius, Color(draw_color, _flash * 0.9))

	# Dashed outline: dash_count dashes evenly spaced around the circle.
	var period := TAU / dash_count
	var dash := period * dash_fill
	for i in dash_count:
		var start := i * period - dash * 0.5
		draw_arc(Vector2.ZERO, radius, start, start + dash, 8, draw_color, line_width, true)
