@tool
class_name Trap
extends Area2D
## Trap (saucer): the ball drops in, is frozen at the centre for `hold_time`, then is
## launched back into play. Attach to a bare Area2D; it builds its own trigger shape at
## runtime and draws itself (in the editor too, so you can size and aim it).
##
## Drawn as a dashed circle larger than the ball. The trigger is a small circle at the
## centre, so the ball is captured once its edge touches it: the effective capture
## distance is (ball radius + capture_radius) from the centre. Keep that inside `radius`.
##
## eject_angle is in degrees, relative to the node's rotation: 0 = up, positive = clockwise.
## In the editor an arrow (or an arc, with random_eject) previews the launch direction.

signal hit(source: Node2D, points: int)

## Fraction of each dash slot that is drawn (the rest is the gap).
const DASH_FILL := 0.55
@export var hide_visual: bool = false
@export var radius := 24.0:
	set(value):
		radius = value
		queue_redraw()

@export_range(1, 64) var dash_count := 14:
	set(value):
		dash_count = value
		queue_redraw()

@export var line_width := 3.0:
	set(value):
		line_width = value
		queue_redraw()

@export var color := Color(0.13, 0.13, 0.13):
	set(value):
		color = value
		queue_redraw()

@export var points := 100
@export var bonus := false   ## lights one bonus light per capture

@export_group("Hold")
@export var hold_time := 0.8            ## seconds the ball is held before launch
@export var capture_radius := 8.0       ## trigger circle; slightly smaller than the ball
@export var cooldown := 0.5             ## seconds after a launch before it can capture again

@export_group("Eject")
@export_range(-180.0, 180.0) var eject_angle := 0.0:
	set(value):
		eject_angle = value
		queue_redraw()
@export var eject_speed := 800.0
@export var random_eject := false:
	set(value):
		random_eject = value
		queue_redraw()
## Width of the random cone (centred on eject_angle) used when random_eject is on.
@export_range(0.0, 360.0) var random_arc := 360.0:
	set(value):
		random_arc = value
		queue_redraw()
@export var eject_jitter := 2.0         ## +/- degrees of random variation when random_eject is off

@export_group("Flash")
@export var hit_color := Color(0.94, 0.78, 0.33)  ## colour of the ring while it holds a ball
@export var spin_speed := 3.0           ## rad/s the dashes turn while holding

var _held_ball: Ball
var _hold_left := 0.0
var _cooldown_left := 0.0
var _spin := 0.0


func _ready() -> void:
	# In the editor we only need the drawing, not the physics.
	if Engine.is_editor_hint():
		return

	# Same group as Bumper/Kicker/Spinner so the table's wiring and theming pick traps up too.
	add_to_group("bumpers")

	monitorable = false

	var circle := CircleShape2D.new()
	circle.radius = capture_radius
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)

	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if not (body is Ball):
		return
	if _held_ball != null or _cooldown_left > 0.0:
		return

	_held_ball = body as Ball
	_hold_left = hold_time
	_capture.call_deferred(_held_ball)  # physics state can't change mid-callback
	hit.emit(self, points)
	if bonus:
		get_tree().call_group("bonus_lights", "light_next")


func _capture(ball: Ball) -> void:
	if not is_instance_valid(ball):
		_held_ball = null
		return
	ball.freeze = true
	ball.linear_velocity = Vector2.ZERO
	ball.angular_velocity = 0.0
	ball.global_position = global_position
	queue_redraw()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	if _cooldown_left > 0.0:
		_cooldown_left -= delta

	if _held_ball == null:
		return

	# The ball can disappear while held (table reset, run over).
	if not is_instance_valid(_held_ball):
		_held_ball = null
		queue_redraw()
		return

	_spin = fposmod(_spin + spin_speed * delta, TAU)
	_hold_left -= delta
	queue_redraw()
	if _hold_left <= 0.0:
		_eject()


func _eject() -> void:
	var ball := _held_ball
	_held_ball = null
	_cooldown_left = cooldown
	queue_redraw()

	ball.freeze = false
	ball.sleeping = false
	ball.linear_velocity = _eject_direction() * eject_speed


func _eject_direction() -> Vector2:
	var spread := random_arc if random_eject else eject_jitter * 2.0
	var degrees := eject_angle + randf_range(-spread * 0.5, spread * 0.5)
	return Vector2.UP.rotated(global_rotation + deg_to_rad(degrees))


func _draw() -> void:
	if Engine.is_editor_hint():
		_draw_eject_preview()
	if hide_visual:
		return
	var ring_color := hit_color if _held_ball != null else color
	var step := TAU / dash_count
	var dash := step * DASH_FILL
	for i in dash_count:
		var start := _spin + i * step
		draw_arc(Vector2.ZERO, radius, start, start + dash, 8, ring_color, line_width, true)

	


## Editor-only: shows where the ball will be launched.
func _draw_eject_preview() -> void:
	var preview := Color(color, 0.45)
	var center := -PI * 0.5 + deg_to_rad(eject_angle)  # Vector2.UP is -PI/2

	if random_eject:
		var half := deg_to_rad(random_arc) * 0.5
		draw_arc(Vector2.ZERO, radius * 1.4, center - half, center + half, 32, preview, line_width, true)
		return

	var dir := Vector2.from_angle(center)
	var tip := dir * radius * 1.6
	draw_line(dir * radius * 0.4, tip, preview, line_width, true)
	draw_line(tip, tip - dir.rotated(0.5) * radius * 0.35, preview, line_width, true)
	draw_line(tip, tip - dir.rotated(-0.5) * radius * 0.35, preview, line_width, true)
