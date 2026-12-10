@tool
class_name Kicker
extends StaticBody2D
## Rectangular kicker (slingshot style). Attach to a bare StaticBody2D; it builds its own
## colliders at runtime and draws itself (in the editor too, so you can size and angle it).
##
## Solid on every side, but one face is "hot": a ball touching it is kicked away along
## that face's normal. The other faces behave like plain walls.
##
## Choose the hot face with hot_side, then rotate the node to angle the whole kicker.
## The pad animation only moves the DRAWING; colliders never change at runtime.

signal hit(source: Node2D, points: int)

enum HotSide { TOP, RIGHT, BOTTOM, LEFT }

## How far the trigger strip reaches back inside the body, so contact always overlaps it.
const TRIGGER_INSET := 2.0

@export var size := Vector2(96.0, 28.0):
	set(value):
		size = value
		queue_redraw()

## Face (in the node's local space) that kicks.
@export var hot_side: HotSide = HotSide.TOP:
	set(value):
		hot_side = value
		queue_redraw()

@export var color := Color(0.13, 0.13, 0.13):
	set(value):
		color = value
		queue_redraw()

@export var points := 50
@export var bonus := false   ## lights one bonus light per kick

@export_group("Kick")
@export var kick_speed := 700.0         ## minimum speed the ball leaves at
@export var keep_speed := 0.8           ## fraction of incoming speed kept if it's higher
@export var trigger_margin := 3.0       ## trigger strip extends this far past the hot face
@export var bounce := 0.3               ## bounce off the non-hot faces (and the hot face if it misses)
@export var cooldown := 0.05            ## seconds before it can trigger again
@export var kick_jitter := 2.0          ## random kick angle variation, +/- degrees (stops repeating loops)

@export_group("Pad")
## Thickness of the drawn hot-face pad.
@export var pad_thickness := 6.0:
	set(value):
		pad_thickness = value
		queue_redraw()

## Cosmetic gap between pad and body.
@export var pad_gap := 3.0:
	set(value):
		pad_gap = value
		queue_redraw()

@export var pop_extend := 4.0           ## how far the pad pushes out on a hit
@export var hit_color := Color(0.94, 0.78, 0.33)  ## colour the pad flashes to on a hit
@export var pop_out_time := 0.04
@export var pop_back_time := 0.14

var _pop := 0.0   ## 0 = resting, 1 = fully pushed out
var _tween: Tween
var _last_hit := -1.0


func _ready() -> void:
	# In the editor we only need the drawing, not the physics.
	if Engine.is_editor_hint():
		return

	# Same group as Bumper so the table's wiring and theming pick kickers up too.
	add_to_group("bumpers")

	var mat := PhysicsMaterial.new()
	mat.bounce = bounce
	physics_material_override = mat

	# Solid body.
	var body_rect := RectangleShape2D.new()
	body_rect.size = size
	var body_shape := CollisionShape2D.new()
	body_shape.shape = body_rect
	add_child(body_shape)

	# Thin trigger strip along the hot face only.
	var n := _local_normal()
	var strip_rect := RectangleShape2D.new()
	strip_rect.size = _oriented(n, trigger_margin + TRIGGER_INSET, _face_length(n))
	var strip_shape := CollisionShape2D.new()
	strip_shape.shape = strip_rect
	strip_shape.position = n * (_half_depth(n) + (trigger_margin - TRIGGER_INSET) * 0.5)

	var area := Area2D.new()
	area.add_child(strip_shape)
	add_child(area)
	area.body_entered.connect(_on_body_entered)


func _local_normal() -> Vector2:
	match hot_side:
		HotSide.RIGHT:
			return Vector2.RIGHT
		HotSide.BOTTOM:
			return Vector2.DOWN
		HotSide.LEFT:
			return Vector2.LEFT
	return Vector2.UP


## Half the kicker's thickness measured along the hot face's normal.
func _half_depth(n: Vector2) -> float:
	return n.abs().dot(size) * 0.5


## Length of the hot face.
func _face_length(n: Vector2) -> float:
	return Vector2(n.y, n.x).abs().dot(size)


## Rectangle size with `thickness` along the normal and `length` across it.
func _oriented(n: Vector2, thickness: float, length: float) -> Vector2:
	return n.abs() * thickness + Vector2(n.y, n.x).abs() * length


func _on_body_entered(body: Node2D) -> void:
	if not (body is Ball):
		return

	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_hit < cooldown:
		return
	_last_hit = now

	var ball := body as Ball
	var normal := _local_normal().rotated(global_rotation)
	normal = normal.rotated(deg_to_rad(randf_range(-kick_jitter, kick_jitter)))
	var speed := maxf(kick_speed, ball.linear_velocity.length() * keep_speed)
	ball.set_deferred("linear_velocity", normal * speed)

	_play_pop()
	hit.emit(self, points)
	if bonus:
		get_tree().call_group("bonus_lights", "light_next")


func _play_pop() -> void:
	if _tween:
		_tween.kill()  # re-hit mid-pop restarts from the current position
	_tween = create_tween()
	_tween.tween_method(_set_pop, _pop, 1.0, pop_out_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_pop, 1.0, 0.0, pop_back_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_pop(value: float) -> void:
	_pop = value
	queue_redraw()


func _draw() -> void:
	var n := _local_normal()
	var half_n := _half_depth(n)
	var length := _face_length(n)

	# Body: the full rectangle, shortened on the hot side to leave room for the pad.
	var cut := pad_thickness + pad_gap
	var body_size := size - n.abs() * cut
	var body_center := -n * (cut * 0.5)
	draw_rect(Rect2(body_center - body_size * 0.5, body_size), color)

	# Pad on the hot face. It pushes outward and flashes on a hit.
	var pad_size := _oriented(n, pad_thickness, length)
	var pad_center := n * (half_n - pad_thickness * 0.5 + pop_extend * _pop)
	draw_rect(Rect2(pad_center - pad_size * 0.5, pad_size), color.lerp(hit_color, _pop))
