class_name Flipper
extends AnimatableBody2D
## Attach to an AnimatableBody2D placed at the flipper's PIVOT point.
## It builds its own tapered collision shape and draws itself.
##
## Left flipper:  side = Left,  action = "flip_left"
## Right flipper: side = Right, action = "flip_right"
## The angles below are written for the LEFT flipper; the Right side mirrors them.

signal flipped   ## emitted on the frame the flipper starts moving up (hook up sound/haptics)

@export_enum("Left", "Right") var side := 0
@export var action := "flip_left"

@export_group("Shape")
@export var length := 90.0
@export var base_radius := 12.0
@export var tip_radius := 6.0
@export var color := Color(0.13, 0.13, 0.13)

@export_group("Motion")
@export var rest_deg := 30.0      ## resting angle (tip pointing down)
@export var active_deg := -30.0   ## flipped angle (tip pointing up)
@export var swing_speed := 36.0   ## rad/s when flipping up (fast = punchy)
@export var drop_speed := 12.0    ## rad/s when falling back
@export var bounce := 0.2

var _mirror := 1.0
var _was_pressed := false
var _touch_pressed := false
var _poly := PackedVector2Array()


func _ready() -> void:
	_mirror = 1.0 if side == 0 else -1.0
	sync_to_physics = true   # lets the engine hand the flipper's velocity to the ball

	var mat := PhysicsMaterial.new()
	mat.bounce = bounce
	physics_material_override = mat

	_build_shape()
	rotation = deg_to_rad(rest_deg * _mirror)


## Call from on-screen touch buttons: flipper.set_touch_pressed(true/false)
func set_touch_pressed(value: bool) -> void:
	_touch_pressed = value


func _physics_process(delta: float) -> void:
	var pressed := Input.is_action_pressed(action) or _touch_pressed
	if pressed and not _was_pressed:
		flipped.emit()
	_was_pressed = pressed

	var target := deg_to_rad((active_deg if pressed else rest_deg) * _mirror)
	var speed := swing_speed if pressed else drop_speed
	# Move in _physics_process so the physics server sees real motion.
	rotation = move_toward(rotation, target, speed * delta)


func _build_shape() -> void:
	var dir := _mirror
	var pts := PackedVector2Array()
	var steps := 16
	for i in steps:
		var a := TAU * float(i) / float(steps)
		var unit := Vector2(cos(a), sin(a))
		pts.append(unit * base_radius)
		pts.append(Vector2(length * dir, 0.0) + unit * tip_radius)

	_poly = Geometry2D.convex_hull(pts)
	if _poly.size() > 1 and _poly[0] == _poly[_poly.size() - 1]:
		_poly.remove_at(_poly.size() - 1)

	var cp := CollisionPolygon2D.new()
	cp.polygon = _poly
	add_child(cp)
	queue_redraw()


func _draw() -> void:
	if _poly.size() >= 3:
		draw_colored_polygon(_poly, color)
