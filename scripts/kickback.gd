@tool
class_name Kickback
extends Area2D
## Kickback / ball saver. Attach to a bare Area2D and place it in an outlane. While armed,
## a ball entering the zone is kicked straight up (relative to the node's rotation). Once
## its charges are used up it acts as a drain instead: a ball entering the zone emits
## `ball_drained`, which table.gd connects to the same handler as the real Drain. That lets
## it work on a closed outline with nothing beyond the lane.
##
## Armed look: a filled pad across the bottom of the zone with one chevron per remaining
## charge (one chevron if infinite). When disarmed only a faint pad outline is drawn.
## Kicks push the pad up and flash it. In the editor the zone outline is shown as well.
##
## Re-arming:
##   new_ball()  call when a new ball starts; refills charges only if reset_each_ball is on.
##   rearm()     always refills charges (e.g. after a target set is completed).
## From table.gd, for every kickback at once:
##   get_tree().call_group("kickbacks", "new_ball")

signal hit(source: Node2D, points: int)
signal ball_drained(ball: Ball)         ## a ball entered while disarmed (same as Drain's)

const MAX_CHEVRONS := 4
const CHEVRON_WIDTH := 3.0
const DISARMED_ALPHA := 0.3

## Trigger zone. Make it as wide as the lane.
@export var size := Vector2(36.0, 28.0):
	set(value):
		size = value
		queue_redraw()

@export var color := Color(0.13, 0.13, 0.13):
	set(value):
		color = value
		queue_redraw()

@export var points := 0                 ## awarded per kick (0 = none)
@export var bonus := false            ## lights one bonus light per kick

@export_group("Charges")
@export var infinite := false:
	set(value):
		infinite = value
		queue_redraw()
@export_range(1, 9) var charges := 1:   ## kicks available when not infinite
	set(value):
		charges = value
		queue_redraw()
@export var reset_each_ball := true     ## refill charges when new_ball() is called

@export_group("Kick")
@export var kick_speed := 900.0
@export var kick_jitter := 1.0          ## random angle variation, +/- degrees

@export_group("Look")
@export var pad_height := 5.0:
	set(value):
		pad_height = value
		queue_redraw()
@export var pop_extend := 4.0           ## how far the pad pushes up on a kick
@export var hit_color := Color(0.94, 0.78, 0.33)  ## colour the pad flashes to on a kick
@export var pop_out_time := 0.04
@export var pop_back_time := 0.14

var _charges_left := 0
var _pop := 0.0   ## 0 = resting, 1 = fully pushed up
var _tween: Tween


func _ready() -> void:
	# In the editor we only need the drawing, not the physics.
	if Engine.is_editor_hint():
		return

	# Same group as the other table features so wiring and theming pick it up, plus its own
	# group so the table can re-arm every kickback in one call.
	add_to_group("bumpers")
	add_to_group("kickbacks")

	_charges_left = charges
	monitorable = false

	var rect := RectangleShape2D.new()
	rect.size = size
	var shape := CollisionShape2D.new()
	shape.shape = rect
	add_child(shape)

	body_entered.connect(_on_body_entered)


## Is it currently able to kick?
func is_armed() -> bool:
	return infinite or _charges_left > 0


## Call when a new ball starts. Does nothing if reset_each_ball is off.
func new_ball() -> void:
	if reset_each_ball:
		rearm()


## Always refills the charges.
func rearm() -> void:
	var was_armed := is_armed()
	_charges_left = charges
	if not was_armed:
		_play_pop()  # small flash so the player sees it come back
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if not (body is Ball):
		return
	# Out of charges: behave like the Drain so the table loses the ball.
	if not is_armed():
		ball_drained.emit(body as Ball)
		return

	if not infinite:
		_charges_left -= 1

	var degrees := randf_range(-kick_jitter, kick_jitter)
	var direction := Vector2.UP.rotated(global_rotation + deg_to_rad(degrees))
	(body as Ball).set_deferred("linear_velocity", direction * kick_speed)

	_play_pop()
	queue_redraw()
	hit.emit(self, points)
	if bonus:
		get_tree().call_group("bonus_lights", "light_next")


func _play_pop() -> void:
	if _tween:
		_tween.kill()  # re-trigger mid-pop restarts from the current position
	_tween = create_tween()
	_tween.tween_method(_set_pop, _pop, 1.0, pop_out_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_pop, 1.0, 0.0, pop_back_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_pop(value: float) -> void:
	_pop = value
	queue_redraw()


func _draw() -> void:
	var half := size * 0.5
	# The editor has no runtime state, so preview it fully armed.
	var left := charges if Engine.is_editor_hint() else _charges_left
	var armed := infinite or left > 0

	# Pad across the bottom of the zone; pushes up on a kick.
	var pad := Rect2(-half.x, half.y - pad_height - pop_extend * _pop, size.x, pad_height)
	if armed:
		draw_rect(pad, color.lerp(hit_color, _pop))
	else:
		draw_rect(pad, Color(color, DISARMED_ALPHA), false, 1.5)

	# One chevron per remaining charge (one if infinite), stacked upward from the pad.
	if armed:
		var count := 1 if infinite else mini(left, MAX_CHEVRONS)
		var chevron_w := size.x * 0.28
		var chevron_h := size.x * 0.2
		var base := half.y - pad_height - 4.0
		for i in count:
			var y := base - i * (chevron_h + 4.0)
			var points_line := PackedVector2Array([
				Vector2(-chevron_w, y), Vector2(0.0, y - chevron_h), Vector2(chevron_w, y)])
			draw_polyline(points_line, color, CHEVRON_WIDTH, true)

	if Engine.is_editor_hint():
		draw_rect(Rect2(-half, size), Color(color, 0.25), false, 1.0)
