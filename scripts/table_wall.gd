@tool
class_name TableWall
extends Path2D
## A table outline defined by a Path2D curve. It draws itself AND builds its own collision
## from the same points, so the line you see is always the line the ball hits.
##
## Setup: add a Path2D to your table scene, attach this script, then draw the outline in the
## editor by adding curve points (drag handles for arcs). Leave the curve open for a drain gap.
## Use the Path2D toolbar's "Close Curve" button if you want a fully closed outline.
##
## Collision is a thin line shape (no thickness), which suits the ball's ray-cast CCD.
## The body is created at runtime as a hidden internal child, so nothing extra is saved in the scene.

signal rebuilt   ## emitted after the outline is regenerated (targets can listen and refresh)

@export var color := Color(0.13, 0.13, 0.13)
@export_range(1.0, 12.0, 0.5) var width := 3.0

@export_group("Physics")
@export_range(0.0, 1.5, 0.05) var bounce := 0.15
@export_range(0.0, 1.0, 0.05) var friction := 0.1

@export_group("Curve quality")
@export_range(1, 8) var max_stages := 5            ## subdivision depth for curved sections
@export_range(0.5, 10.0, 0.5) var tolerance_degrees := 2.0  ## lower = smoother arcs, more segments

## Tick in the inspector to force a rebuild (e.g. after swapping the curve resource).
@export var rebuild_now := false:
	set(value):
		rebuild_now = false
		if is_node_ready():
			rebuild()

var _points := PackedVector2Array()
var _body: StaticBody2D
var _shape_node: CollisionShape2D
var _watched: Curve2D


func _ready() -> void:
	_watch_curve()
	rebuild()


## Regenerates the drawing and collision from the curve.
func rebuild() -> void:
	if curve != _watched:
		_watch_curve()

	_points = curve.tessellate(max_stages, tolerance_degrees) if curve else PackedVector2Array()
	_ensure_body()

	# Open polyline: segment i joins point i to point i+1, with NO closing edge back to the start.
	var segments := PackedVector2Array()
	for i in range(_points.size() - 1):
		if _points[i].is_equal_approx(_points[i + 1]):
			continue  # skip zero-length segments
		segments.append(_points[i])
		segments.append(_points[i + 1])

	if segments.is_empty():
		_shape_node.shape = null
	else:
		var shape := ConcavePolygonShape2D.new()
		shape.segments = segments
		_shape_node.shape = shape

	var mat := PhysicsMaterial.new()
	mat.bounce = bounce
	mat.friction = friction
	_body.physics_material_override = mat

	queue_redraw()
	rebuilt.emit()


# ---------------------------------------------------------------- helpers for targets etc.

## Total length of the outline in pixels (local space).
func get_length() -> float:
	return curve.get_baked_length() if curve else 0.0


## True if the curve's last point sits on its first point (a closed outline).
func is_loop() -> bool:
	if curve == null or curve.point_count < 3:
		return false
	return curve.get_point_position(0).is_equal_approx(
		curve.get_point_position(curve.point_count - 1))


## Points along the outline between two positions given as ratios (0.0 = start, 1.0 = end).
## Returned in this node's LOCAL space. On a closed outline, from > to wraps around the seam.
func get_points_between(from_ratio: float, to_ratio: float, step := 4.0) -> PackedVector2Array:
	var length := get_length()
	return get_points_between_distance(from_ratio * length, to_ratio * length, step)


## Same as get_points_between, with positions in pixels along the outline.
## `step` is the spacing between returned points.
func get_points_between_distance(from_dist: float, to_dist: float, step := 4.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var length := get_length()
	if length <= 0.0:
		return out
	step = maxf(step, 0.5)

	if is_loop():
		if from_dist < 0.0 or from_dist > length:
			from_dist = fposmod(from_dist, length)
		if to_dist < 0.0 or to_dist > length:
			to_dist = fposmod(to_dist, length)
		if to_dist < from_dist:  # range crosses the seam
			_sample_range(out, from_dist, length, step)
			_sample_range(out, 0.0, to_dist, step)
			return out
	else:
		from_dist = clampf(from_dist, 0.0, length)
		to_dist = clampf(to_dist, 0.0, length)
		if to_dist < from_dist:
			push_warning("TableWall: from is after to on an open outline; returning nothing.")
			return out

	_sample_range(out, from_dist, to_dist, step)
	return out


## Same as get_points_between, converted to global coordinates.
func get_global_points_between(from_ratio: float, to_ratio: float, step := 4.0) -> PackedVector2Array:
	var local := get_points_between(from_ratio, to_ratio, step)
	var out := PackedVector2Array()
	for p in local:
		out.append(to_global(p))
	return out


# ---------------------------------------------------------------- internals

func _sample_range(out: PackedVector2Array, a: float, b: float, step: float) -> void:
	var d := a
	while d < b:
		out.append(curve.sample_baked(d, true))
		d += step
	out.append(curve.sample_baked(b, true))


func _watch_curve() -> void:
	if _watched and _watched.changed.is_connected(rebuild):
		_watched.changed.disconnect(rebuild)
	_watched = curve
	if _watched:
		_watched.changed.connect(rebuild)  # editing points in the editor rebuilds live


func _ensure_body() -> void:
	if _body:
		return
	_body = StaticBody2D.new()
	_body.name = "WallBody"
	_shape_node = CollisionShape2D.new()
	_body.add_child(_shape_node)
	add_child(_body, false, Node.INTERNAL_MODE_BACK)  # hidden from the scene dock, not saved


func _draw() -> void:
	if _points.size() < 2:
		return
	draw_polyline(_points, color, width, true)

	# Round the ends and any sharp corners so joints don't look notched.
	var r := width * 0.5
	draw_circle(_points[0], r, color)
	draw_circle(_points[_points.size() - 1], r, color)
	for i in range(1, _points.size() - 1):
		var a := (_points[i] - _points[i - 1]).normalized()
		var b := (_points[i + 1] - _points[i]).normalized()
		if a.dot(b) < 0.97:
			draw_circle(_points[i], r, color)
