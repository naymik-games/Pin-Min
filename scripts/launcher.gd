class_name Launcher
extends Node2D
## Ring launcher, driven by the flipper buttons (no separate launch key).
## Place this node where the ball should sit. Press flip_left / flip_right to start
## charging: the ring fills with colour. Release to fire the ball out of the ring.
## While a ball is in play the ring stays as an empty outline.

signal ball_spawned(ball: Ball)
signal ball_launched(ball: Ball)
signal charge_changed(charge: float, stage: int)

@export var ball_scene: PackedScene
@export var left_action := "flip_left"
@export var right_action := "flip_right"
@export var auto_spawn := true

@export_group("Aim")
@export var launch_dir := Vector2.UP
@export var launch_angle_deg := 38.0   ## tilt from launch_dir; the video fires up and to the right
@export var aim_by_side := true       ## true: left button alone fires up-left, otherwise up-right

@export_group("Power")
@export var charge_time := 0.6         ## seconds of holding to reach full power
@export var min_speed := 500.0
@export var max_speed := 1200.0
@export var stages := 6

@export_group("Ring visual")
@export var ring_radius := 24.0        ## keep larger than the ball radius
@export var ring_width := 2.0
@export var ring_color := Color(0.13, 0.13, 0.13)
@export var fill_color := Color(0.94, 0.78, 0.33)
@export var fill_fraction := 0.35      ## ring is fully filled at this fraction of charge (quick fill)
@export var drain_time := 0.3          ## fill shrinks away over this long after firing

var ball: Ball
var charge := 0.0
var charging := false

var _loaded := false        ## a ball is waiting in the ring
var _touch_held := false
var _latched_left := false
var _latched_right := false
var _fill := 0.0
var _fill_tween: Tween

var _touch_left := false
var _touch_right := false

func _ready() -> void:
	if auto_spawn:
		# Deferred: the parent is still busy adding its children during _ready.
		spawn_ball.call_deferred()


func _physics_process(delta: float) -> void:
	if not _loaded:
		return

	# Needs a fresh press, so a flipper held down when the ball appears won't auto-fire.
	if not charging:
		if Input.is_action_just_pressed(left_action) or Input.is_action_just_pressed(right_action):
			begin_charge()
		return

	var left_down := Input.is_action_pressed(left_action) or _touch_left
	var right_down := Input.is_action_pressed(right_action) or _touch_right
	_latched_left = _latched_left or left_down
	_latched_right = _latched_right or right_down

	charge = minf(charge + delta / charge_time, 1.0)
	_set_fill(clampf(charge / fill_fraction, 0.0, 1.0))
	_emit_charge()

	if not (left_down or right_down or _touch_held):
		release_charge()


func set_touch_sides(left_held: bool, right_held: bool) -> void:
	var prev_any := _touch_left or _touch_right
	_touch_left = left_held
	_touch_right = right_held
	var now_any := _touch_left or _touch_right

	if not _loaded:
		return

	# Start charging on a fresh touch press while ball is waiting in the ring.
	if not charging and not prev_any and now_any:
		begin_charge(true)
	elif charging and not now_any and not Input.is_action_pressed(left_action) \
			and not Input.is_action_pressed(right_action):
		release_charge()


func clear_touch_state() -> void:
	_touch_left = false
	_touch_right = false
	_touch_held = false

## Public so on-screen buttons can drive it: begin_charge(true) on press, release_charge() on release.
func begin_charge(from_touch := false) -> void:
	if _loaded and not charging:
		charging = true
		charge = 0.0
		_touch_held = from_touch
		_latched_left = false
		_latched_right = false
		if _fill_tween:
			_fill_tween.kill()


func release_charge() -> void:
	if charging:
		_launch()


func spawn_ball() -> void:
	if ball_scene == null:
		push_error("Launcher: assign a ball_scene.")
		return
	ball = ball_scene.instantiate() as Ball
	ball.freeze = true  # held in place until launched
	get_parent().add_child(ball)
	ball.global_position = global_position
	_loaded = true
	charge = 0.0
	charging = false
	_set_fill(0.0)
	_emit_charge()
	ball_spawned.emit(ball)


## Call when the ball drains and the player still has balls left.
func respawn() -> void:
	if is_instance_valid(ball):
		ball.queue_free()
	ball = null
	_loaded = false
	if _fill_tween:
		_fill_tween.kill()
	spawn_ball()


func _launch() -> void:
	charging = false
	_loaded = false
	_touch_held = false

	var side := 1.0
	if aim_by_side and _latched_left and not _latched_right:
		side = -1.0
	var dir := launch_dir.normalized().rotated(deg_to_rad(launch_angle_deg) * side)
	var speed := lerpf(min_speed, max_speed, charge)

	var launched := ball
	launched.freeze = false

	# The colour drains out of the ring as the ball leaves it.
	if _fill_tween:
		_fill_tween.kill()
	_fill_tween = create_tween()
	_fill_tween.tween_method(_set_fill, _fill, 0.0, drain_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Wait one physics frame so the body is fully simulated again before pushing it.
	await get_tree().physics_frame
	if is_instance_valid(launched):
		launched.apply_central_impulse(dir * speed * launched.mass)
		ball_launched.emit(launched)

	charge = 0.0
	_emit_charge()


func _set_fill(value: float) -> void:
	_fill = value
	queue_redraw()


func _emit_charge() -> void:
	var stage := clampi(floori(charge * stages), 0, stages - 1)
	charge_changed.emit(charge, stage)


func _draw() -> void:
	if _fill > 0.0:
		draw_circle(Vector2.ZERO, ring_radius * _fill, fill_color)
	draw_arc(Vector2.ZERO, ring_radius, 0.0, TAU, 48, ring_color, ring_width, true)
