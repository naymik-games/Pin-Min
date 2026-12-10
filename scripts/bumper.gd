class_name Bumper
extends StaticBody2D
## Round or square bumper. Attach to a bare StaticBody2D; it builds its own colliders
## and draws itself. On a hit it kicks the ball away and pops larger, then settles back.
##
## The pop only scales the DRAWING. The collider stays the same size, because
## scaling physics bodies at runtime causes unreliable collisions.
##
## Square bumpers: rotate the node to angle them. The kick follows the face that was hit.

signal hit(bumper: Bumper, points: int)

enum Kind { ROUND, SQUARE }

@export var kind: Kind = Kind.ROUND
@export var radius := 28.0              ## round bumper
@export var size := Vector2(56.0, 56.0) ## square bumper
@export var color := Color(0.13, 0.13, 0.13)
@export var points := 100
@export var bonus := false   ## lights one bonus light per hit

@export_group("Kick")
@export var kick_speed := 700.0         ## minimum speed the ball leaves at
@export var keep_speed := 0.8           ## fraction of incoming speed kept if it's higher
@export var trigger_margin := 3.0       ## trigger zone extends this far past the surface
@export var bounce := 0.3               ## backup bounce if the ball touches the body itself
@export var cooldown := 0.05            ## seconds before it can trigger again
@export var kick_jitter := 2.0          ## random kick angle variation, +/- degrees (stops repeating loops)

@export_group("Pop")
@export var pop_scale := 1.25
@export var hit_color := Color(0.94, 0.78, 0.33)  ## colour the bumper flashes to on a hit
@export var pop_up_time := 0.04
@export var pop_down_time := 0.14

var _pop := 1.0
var _tween: Tween
var _last_hit := -1.0


func _ready() -> void:
	add_to_group("bumpers")

	var mat := PhysicsMaterial.new()
	mat.bounce = bounce
	physics_material_override = mat

	# Solid body.
	var body_shape := CollisionShape2D.new()
	body_shape.shape = _make_shape(0.0)
	add_child(body_shape)

	# Slightly larger trigger zone that applies the kick.
	var area := Area2D.new()
	var area_shape := CollisionShape2D.new()
	area_shape.shape = _make_shape(trigger_margin)
	area.add_child(area_shape)
	add_child(area)
	area.body_entered.connect(_on_body_entered)


func _make_shape(extra: float) -> Shape2D:
	if kind == Kind.ROUND:
		var circle := CircleShape2D.new()
		circle.radius = radius + extra
		return circle
	var rect := RectangleShape2D.new()
	rect.size = size + Vector2.ONE * extra * 2.0
	return rect


func _on_body_entered(body: Node2D) -> void:
	if not (body is Ball):
		return

	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_hit < cooldown:
		return
	_last_hit = now

	var ball := body as Ball
	var speed := maxf(kick_speed, ball.linear_velocity.length() * keep_speed)
	var direction := _kick_direction(ball.global_position)
	direction = direction.rotated(deg_to_rad(randf_range(-kick_jitter, kick_jitter)))
	ball.set_deferred("linear_velocity", direction * speed)

	_play_pop()
	hit.emit(self, points)
	if bonus:
		get_tree().call_group("bonus_lights", "light_next")


func _kick_direction(ball_pos: Vector2) -> Vector2:
	var to_ball := ball_pos - global_position
	if to_ball.is_zero_approx():
		return Vector2.UP

	if kind == Kind.ROUND:
		return to_ball.normalized()

	# Square: kick along the normal of whichever face the ball is nearest to.
	var local := to_ball.rotated(-global_rotation)
	var half := size * 0.5
	var normal: Vector2
	if absf(local.x) / half.x > absf(local.y) / half.y:
		normal = Vector2(signf(local.x), 0.0)
	else:
		normal = Vector2(0.0, signf(local.y))
	return normal.rotated(global_rotation)


func _play_pop() -> void:
	if _tween:
		_tween.kill()  # re-hit mid-pop restarts from the current size
	_tween = create_tween()
	_tween.tween_method(_set_pop, _pop, pop_scale, pop_up_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_pop, pop_scale, 1.0, pop_down_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_pop(value: float) -> void:
	_pop = value
	queue_redraw()


func _draw() -> void:
	# The flash rides on the same animation as the pop: fully hit_color at peak size,
	# fading back to the base colour as the bumper settles.
	var t := 0.0
	if pop_scale > 1.0:
		t = clampf((_pop - 1.0) / (pop_scale - 1.0), 0.0, 1.0)
	var draw_color := color.lerp(hit_color, t)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_pop, _pop))
	if kind == Kind.ROUND:
		draw_circle(Vector2.ZERO, radius, draw_color)
	else:
		draw_rect(Rect2(-size * 0.5, size), draw_color)
