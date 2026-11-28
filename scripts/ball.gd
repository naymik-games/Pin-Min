class_name Ball
extends RigidBody2D
## Pinball ball. Attach to a bare RigidBody2D root (no children needed).
## Builds its own circle collider and draws itself, so Ball.tscn is just this script.

signal stuck
signal pulled_in



@export var radius := 12.0
@export var color := Color(0.13, 0.13, 0.13)

@export_group("Tail")
@export var tail_enabled := true
@export var tail_time := 0.16    ## seconds of path the tail shows; max length = max_speed * tail_time

@export_group("Physics")
@export var max_speed := 1600.0
@export var bounce := 0.45
@export var friction := 0.05
@export var gravity_strength := 1.0   ## acts as table tilt; raise for a steeper table

@export_group("Anti-stuck")
@export var stuck_speed := 20.0       ## px/s below which the ball counts as "not moving"
@export var stuck_time := 2.0         ## seconds of not moving before a nudge
@export var nudge_speed := 220.0

var _stuck_timer := 0.0
var _trail: Array[Vector2] = []        # recent global positions, oldest first
var _trail_times: Array[float] = []
var _clock := 0.0
var _scripted := false     ## true while the ball is being moved by pull_to()

func _ready() -> void:
	mass = 1.0
	gravity_scale = gravity_strength
	can_sleep = false
	lock_rotation = true                       # keeps behaviour predictable
	continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY  # stops tunnelling through thin walls
	freeze_mode = RigidBody2D.FREEZE_MODE_KINEMATIC

	var mat := PhysicsMaterial.new()
	mat.bounce = bounce
	mat.friction = friction
	physics_material_override = mat

	# Build the collider unless one was added in the editor.
	var has_shape := false
	for c in get_children():
		if c is CollisionShape2D:
			has_shape = true
			break
	if not has_shape:
		var circle := CircleShape2D.new()
		circle.radius = radius
		var cs := CollisionShape2D.new()
		cs.shape = circle
		add_child(cs)


func _draw() -> void:
	_draw_tail()
	draw_circle(Vector2.ZERO, radius, color)


func _update_trail(delta: float) -> void:
	_clock += delta
	_trail.append(global_position)
	_trail_times.append(_clock)
	while not _trail_times.is_empty() and _clock - _trail_times[0] > tail_time:
		_trail.pop_front()
		_trail_times.pop_front()
	queue_redraw()


func _draw_tail() -> void:
	if not tail_enabled or _trail.is_empty():
		return

	# Path in local space, starting at the ball and running back through its history.
	var pts := PackedVector2Array([Vector2.ZERO])
	for i in range(_trail.size() - 1, -1, -1):
		var p := to_local(_trail[i])
		if pts[pts.size() - 1].distance_to(p) >= 1.0:   # skip near-duplicates (ball at rest)
			pts.append(p)
	if pts.size() < 2:
		return

	# Distance along the tail, so the fade and taper always span its full length.
	var dist := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		dist.append(dist[i - 1] + pts[i].distance_to(pts[i - 1]))
	var total := dist[dist.size() - 1]

	# Ribbon: full ball width and colour at the ball, narrowing and fading to nothing.
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var cols := PackedColorArray()
	for i in pts.size():
		var tangent := pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		tangent = tangent.normalized() if not tangent.is_zero_approx() else Vector2.RIGHT
		var normal := Vector2(-tangent.y, tangent.x)
		var t := dist[i] / total
		var half := maxf(radius * (1.0 - t), 0.05)
		left.append(pts[i] + normal * half)
		right.append(pts[i] - normal * half)
		cols.append(Color(color, color.a * (1.0 - t)))

	for i in pts.size() - 1:
		draw_polygon(
			PackedVector2Array([left[i], left[i + 1], right[i + 1], right[i]]),
			PackedColorArray([cols[i], cols[i + 1], cols[i + 1], cols[i]]))


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	# Speed cap: prevents the occasional runaway ball after a bumper/flipper combo.
	var v := state.linear_velocity
	if v.length() > max_speed:
		state.linear_velocity = v.normalized() * max_speed


func _physics_process(delta: float) -> void:
	if _scripted:                      # being pulled in: keep the tail, skip stuck logic
		_update_trail(delta)
		return
	if freeze:
		_stuck_timer = 0.0
		if not _trail.is_empty():          # held in the launcher: no tail
			_trail.clear()
			_trail_times.clear()
			queue_redraw()
		return

	_update_trail(delta)

	if linear_velocity.length() < stuck_speed:
		_stuck_timer += delta
		if _stuck_timer >= stuck_time:
			_stuck_timer = 0.0
			var dir := Vector2(randf_range(-1.0, 1.0), -1.0).normalized()
			apply_central_impulse(dir * nudge_speed * mass)
			stuck.emit()
	else:
		_stuck_timer = 0.0


## Freezes the ball and accelerates it in a straight line to `target`. Emits pulled_in on arrival.
func pull_to(target: Vector2, speed := 200.0) -> void:
	_scripted = true
	linear_velocity = Vector2.ZERO
	freeze = true
	var duration := clampf(global_position.distance_to(target) / speed, 0.2, 0.7)
	var tween := create_tween()
	tween.tween_property(self, "global_position", target, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished
	_scripted = false
	pulled_in.emit()
