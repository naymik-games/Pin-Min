@tool
class_name OneWayGate
extends StaticBody2D
## Thin directional gate. Passes balls moving through one long side and blocks
## balls on the opposite side.

signal ball_passed(ball: Ball)

enum PassFrom { TOP, BOTTOM }

@export var width := 84.0:
	set(value):
		width = maxf(8.0, value)
		queue_redraw()

@export var thickness := 8.0:
	set(value):
		thickness = maxf(2.0, value)
		queue_redraw()

@export var pass_from: PassFrom = PassFrom.TOP:
	set(value):
		pass_from = value
		queue_redraw()

@export var color := Color(0.13, 0.13, 0.13):
	set(value):
		color = value
		queue_redraw()

@export_group("Physics & Sensor")
@export var bounce := 0.15
@export var approach_zone := 28.0       ## how far out on each side the gate watches for balls
@export var show_direction_tick := true

var _sensor: Area2D
var _exempt_balls: Dictionary = {}      # instance_id (int) -> Ball


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	var mat := PhysicsMaterial.new()
	mat.bounce = bounce
	physics_material_override = mat

	# Solid thin barrier.
	var wall_rect := RectangleShape2D.new()
	wall_rect.size = Vector2(width, thickness)
	var wall_shape := CollisionShape2D.new()
	wall_shape.shape = wall_rect
	add_child(wall_shape)

	# Wide sensor zone so approaching balls get exempted before touching the wall.
	var sensor_rect := RectangleShape2D.new()
	sensor_rect.size = Vector2(width + 16.0, thickness + approach_zone * 2.0)
	var sensor_shape := CollisionShape2D.new()
	sensor_shape.shape = sensor_rect

	_sensor = Area2D.new()
	_sensor.monitorable = false
	_sensor.add_child(sensor_shape)
	add_child(_sensor)
	_sensor.body_exited.connect(_on_sensor_body_exited)


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or _sensor == null:
		return

	for body in _sensor.get_overlapping_bodies():
		if not (body is Ball):
			continue
		var ball := body as Ball
		var id := ball.get_instance_id()
		if _exempt_balls.has(id):
			continue

		if _is_approaching_from_allowed_side(ball):
			_exempt_balls[id] = ball
			add_collision_exception_with(ball)
			ball_passed.emit(ball)


func _is_approaching_from_allowed_side(ball: Ball) -> bool:
	var local_pos := to_local(ball.global_position)
	var local_vel := ball.linear_velocity.rotated(-global_rotation)
	var half_t := thickness * 0.5

	if pass_from == PassFrom.TOP:
		# Ball is above the gate (-Y) and moving downward (+Y).
		return local_pos.y < -half_t * 0.5 and local_vel.y > 10.0
	else:
		# Ball is below the gate (+Y) and moving upward (-Y).
		return local_pos.y > half_t * 0.5 and local_vel.y < -10.0


func _on_sensor_body_exited(body: Node2D) -> void:
	if not (body is Ball):
		return
	var id := body.get_instance_id()
	if _exempt_balls.has(id):
		_exempt_balls.erase(id)
		remove_collision_exception_with(body)


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	for id in _exempt_balls.keys():
		var ball := _exempt_balls[id] as Ball
		if is_instance_valid(ball):
			remove_collision_exception_with(ball)
	_exempt_balls.clear()


func _draw() -> void:
	var half_w := width * 0.5
	var half_t := thickness * 0.5
	var dir := Vector2.DOWN if pass_from == PassFrom.TOP else Vector2.UP

	draw_rect(Rect2(Vector2(-half_w, -half_t), Vector2(width, thickness)), color)

	if show_direction_tick:
		var tip := dir * (half_t + minf(8.0, width * 0.12))
		var base_l := -dir * half_t + Vector2(-minf(7.0, width * 0.1), 0.0)
		var base_r := -dir * half_t + Vector2(minf(7.0, width * 0.1), 0.0)
		draw_line(base_l, tip, color, 2.0, true)
		draw_line(base_r, tip, color, 2.0, true)
