@tool
class_name Spinner
extends Area2D
## Spinner: a bar the ball passes straight through, which sets it spinning. Attach to a
## bare Area2D; it builds its own trigger shape at runtime and draws itself (in the editor
## too, so you can size and angle it).
##
## Top-down, the spinner is a flat plate turning about its long axis: it looks like a thin
## line when edge-on and widens to full `plate_depth` when flat. The ball should cross it
## along the node's local Y axis, so rotate the node to match the lane it sits in.
##
## The faster the ball crosses, the faster the spinner turns. The spin then decays, and
## every full revolution emits `hit` with `points_per_revolution`.
## Rough revolutions per crossing: speed * spin_gain / spin_damping / TAU (before the cap).
##
## In the editor the plate is drawn flat so you can see its full size; at runtime it rests
## edge-on.

signal hit(source: Node2D, points: int)

@export var length := 80.0:
	set(value):
		length = value
		queue_redraw()

## Apparent width of the plate when it is flat to the camera.
@export var plate_depth := 22.0:
	set(value):
		plate_depth = value
		queue_redraw()

## Line width when the plate is edge-on (the resting look).
@export var thickness := 3.0:
	set(value):
		thickness = value
		queue_redraw()

@export var color := Color(0.13, 0.13, 0.13):
	set(value):
		color = value
		queue_redraw()

@export var points_per_revolution := 10
## Lights one bonus light per spin (on its first revolution after it starts moving).
@export var bonus := false

@export_group("Spin")
@export var spin_gain := 0.05           ## rad/s of spin per px/s of ball speed across the bar
@export var spin_damping := 2.0         ## how fast the spin dies out (higher = fewer spins)
@export var max_spin := 60.0            ## rad/s cap
@export var min_spin := 0.8             ## below this the spinner stops and settles edge-on
@export var settle_speed := 5.0         ## rad/s used to ease back to edge-on once stopped
@export var detect_thickness := 8.0     ## trigger strip depth; keep it thin but not tiny
@export_range(0.0, 0.5) var ball_drag := 0.0  ## fraction of speed the ball loses crossing

@export_group("Flash")
@export var hit_color := Color(0.94, 0.78, 0.33)  ## colour the plate shifts toward while spinning
@export var flash_spin := 25.0          ## spin (rad/s) at which the colour is fully hit_color

var _angle := 0.0     ## drawing angle; 0 = edge-on
var _omega := 0.0     ## current spin, rad/s (sign = direction)
var _bonus_given := false  ## already lit a bonus light during this spin
var _progress := 0.0  ## angle turned since the spinner last started, for revolution counting


func _ready() -> void:
	# In the editor we only need the drawing, not the physics.
	if Engine.is_editor_hint():
		return

	# Same group as Bumper/Kicker so the table's wiring and theming pick spinners up too.
	add_to_group("bumpers")

	monitorable = false

	var rect := RectangleShape2D.new()
	rect.size = Vector2(length, detect_thickness)
	var shape := CollisionShape2D.new()
	shape.shape = rect
	add_child(shape)

	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if not (body is Ball):
		return

	var ball := body as Ball
	var across := Vector2.DOWN.rotated(global_rotation)
	var speed_across := ball.linear_velocity.dot(across)

	# Crossing in the opposite direction to the current spin slows it, like a real plate.
	var added := signf(speed_across) * minf(absf(speed_across) * spin_gain, max_spin)
	_omega = clampf(_omega + added, -max_spin, max_spin)

	if ball_drag > 0.0:
		ball.set_deferred("linear_velocity", ball.linear_velocity * (1.0 - ball_drag))


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	if _omega == 0.0:
		# Ease back to the nearest edge-on position.
		var rest := roundf(_angle / PI) * PI
		if not is_equal_approx(_angle, rest):
			_angle = move_toward(_angle, rest, settle_speed * delta)
			queue_redraw()
		return

	_omega *= exp(-spin_damping * delta)
	if absf(_omega) < min_spin:
		_omega = 0.0
		_progress = 0.0
		_bonus_given = false
		queue_redraw()
		return

	var step := _omega * delta
	_angle = fposmod(_angle + step, TAU)
	_progress += absf(step)
	while _progress >= TAU:
		_progress -= TAU
		hit.emit(self, points_per_revolution)
		if bonus and not _bonus_given:
			_bonus_given = true
			get_tree().call_group("bonus_lights", "light_next")

	queue_redraw()


func _draw() -> void:
	var angle := PI * 0.5 if Engine.is_editor_hint() else _angle
	var width := maxf(thickness, plate_depth * absf(sin(angle)))

	var t := clampf(absf(_omega) / flash_spin, 0.0, 1.0)
	var draw_color := color.lerp(hit_color, t)

	draw_rect(Rect2(-length * 0.5, -width * 0.5, length, width), draw_color)
