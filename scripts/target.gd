@tool
class_name Target
extends Area2D
## A collectible stretch of wall. Add it as a CHILD of a TableWall (Path2D).
##
## from_ratio / to_ratio choose which part of the wall it covers (0.0 = start of the outline,
## 1.0 = end). It draws a coloured strip that sits just inside the wall line, and builds a thin
## hit area along that strip. When the ball touches it, the strip pops and fades away and the
## target emits `collected`. Targets only come back when the table calls reset().
##
## Because the strip is sampled from the wall's own curve, it hugs arcs exactly and follows
## the wall if you reshape it. It updates live in the editor as you change the exports.
##
## Targets with the same set_id form a set. Table.gd reveals the sets one at a time.

signal collected(target: Target, points: int)

@export_group("Placement")
@export_range(0.0, 1.0, 0.001) var from_ratio := 0.1:
	set(value):
		from_ratio = value
		_request_rebuild()
@export_range(0.0, 1.0, 0.001) var to_ratio := 0.2:
	set(value):
		to_ratio = value
		_request_rebuild()
## Which side of the wall counts as "inside". Auto works it out from the outline's winding.
@export_enum("Auto", "Left of travel", "Right of travel") var inward_side := 0:
	set(value):
		inward_side = value
		_request_rebuild()
## Extra space between the wall line and the strip, on top of the touching distance.
@export var gap := 0.0:
	set(value):
		gap = value
		_request_rebuild()

@export_group("Look")
@export var color := Color(0.94, 0.78, 0.33):
	set(value):
		color = value
		queue_redraw()
@export_range(1.0, 16.0, 0.5) var width := 4.0:
	set(value):
		width = value
		_request_rebuild()
@export_range(1.0, 16.0, 0.5) var sample_step := 4.0:  ## spacing of the points along the strip
	set(value):
		sample_step = value
		_request_rebuild()

@export_group("Gameplay")
@export var set_id := 0       ## targets with the same id are collected together as one set
@export var points := 100
@export var hit_margin := 4.0 ## hit area extends this far past the strip on each side
@export var show_hit_area := false:  ## debug: draws the hit area in translucent red
	set(value):
		show_hit_area = value
		queue_redraw()

@export_group("Animation")
@export var collect_time := 0.3
@export var collect_pop := 0.8     ## how much the strip swells before vanishing
@export var reveal_time := 0.3

var wall: TableWall

var _strip_points := PackedVector2Array()
var _hit_shapes: Array[CollisionShape2D] = []
var _hit_quads: Array[PackedVector2Array] = []
var _rebuild_queued := false
var _active := true
var _collected := false
var _alpha := 1.0
var _width_mul := 1.0
var _tween: Tween


func _ready() -> void:
	add_to_group("targets")
	monitorable = false
	rebuild()
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)


# ---------------------------------------------------------------- public API

func is_collected() -> bool:
	return _collected


func is_active() -> bool:
	return _active


## Shows or hides the target (used by Table.gd to reveal sets). An inactive target
## can't be hit. A collected target stays gone, whatever its active state.
func set_active(value: bool, animate := true) -> void:
	_active = value
	if _collected:
		return
	set_deferred("monitoring", value)
	_kill_tween()
	if value and animate:
		_tween = create_tween()
		_tween.tween_method(_set_vis, 0.0, 1.0, reveal_time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_set_vis(1.0 if value else 0.0)


## Collects the target (normally called by the ball touching it).
func collect() -> void:
	if _collected or not _active:
		return
	_collected = true
	set_deferred("monitoring", false)
	_kill_tween()
	_tween = create_tween()
	_tween.tween_method(_set_collect, 0.0, 1.0, collect_time)
	collected.emit(self, points)


## Brings a collected target back (table restart). Call set_active afterwards to show it.
func reset() -> void:
	_collected = false
	set_active(_active, false)


# ---------------------------------------------------------------- building

func rebuild() -> void:
	_rebuild_queued = false
	_clear_hit_shapes()
	_strip_points = PackedVector2Array()

	wall = get_parent() as TableWall
	if wall == null:
		push_warning("Target must be a child of a TableWall.")
		queue_redraw()
		return
	if not wall.rebuilt.is_connected(_request_rebuild):
		wall.rebuilt.connect(_request_rebuild)  # follow the wall if it gets reshaped

	var raw := _remove_near_duplicates(wall.get_points_between(from_ratio, to_ratio, sample_step))
	if raw.size() < 2:
		queue_redraw()
		return

	# Sit the strip just inside the wall: half the wall's thickness + half the strip's + gap.
	var distance := wall.width * 0.5 + width * 0.5 + gap
	_strip_points = _offset_inward(raw, _inward_sign(), distance)
	_hit_quads = _make_hit_quads()
	queue_redraw()

	if not Engine.is_editor_hint():
		_build_hit_shapes()


func _request_rebuild() -> void:
	if not is_node_ready() or _rebuild_queued:
		return
	_rebuild_queued = true
	rebuild.call_deferred()  # coalesces several export changes into one rebuild


## +1 pushes points to the right of the direction of travel, -1 to the left.
func _inward_sign() -> float:
	if inward_side == 1:
		return -1.0
	if inward_side == 2:
		return 1.0

	# Auto: the sign of the outline's enclosed area tells us which way it winds.
	# (An open outline is treated as closed by a straight line between its ends.)
	var outline := wall.get_points_between(0.0, 1.0, 8.0)
	var area := 0.0
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		area += a.x * b.y - b.x * a.y
	return 1.0 if area >= 0.0 else -1.0


func _offset_inward(pts: PackedVector2Array, side: float, distance: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var last := pts.size() - 1
	for i in pts.size():
		var tangent := pts[mini(i + 1, last)] - pts[maxi(i - 1, 0)]
		if tangent.is_zero_approx():
			tangent = Vector2.RIGHT
		tangent = tangent.normalized()
		var right_normal := Vector2(-tangent.y, tangent.x)  # right of travel on screen (y is down)
		out.append(pts[i] + right_normal * side * distance)
	return out


## Splits the strip into short convex quads (a ribbon centred on the strip, wide enough to
## overlap a ball touching the wall). Many small convex shapes are far more reliable than one
## long concave polygon, which Godot can fail to decompose (leaving the target unhittable).
func _make_hit_quads() -> Array[PackedVector2Array]:
	var quads: Array[PackedVector2Array] = []
	var pts := _decimate(_strip_points, 12.0)
	if pts.size() < 2:
		return quads

	var half := width * 0.5 + hit_margin
	var last := pts.size() - 1
	var normals := PackedVector2Array()
	for i in pts.size():
		var tangent := pts[mini(i + 1, last)] - pts[maxi(i - 1, 0)]
		if tangent.is_zero_approx():
			tangent = Vector2.RIGHT
		tangent = tangent.normalized()
		normals.append(Vector2(-tangent.y, tangent.x) * half)

	# Neighbouring quads share their edge normals, so there are no gaps between them.
	for i in last:
		quads.append(PackedVector2Array([
			pts[i] + normals[i],
			pts[i + 1] + normals[i + 1],
			pts[i + 1] - normals[i + 1],
			pts[i] - normals[i],
		]))
	return quads


func _build_hit_shapes() -> void:
	for quad in _hit_quads:
		var convex := ConvexPolygonShape2D.new()
		convex.set_point_cloud(quad)  # builds the convex hull, so a twisted quad can't fail
		var node := CollisionShape2D.new()
		node.shape = convex
		add_child(node, false, Node.INTERNAL_MODE_BACK)  # hidden internal child, not saved
		_hit_shapes.append(node)


func _clear_hit_shapes() -> void:
	for node in _hit_shapes:
		if is_instance_valid(node):
			node.queue_free()
	_hit_shapes.clear()
	_hit_quads.clear()


func _remove_near_duplicates(pts: PackedVector2Array, min_dist := 0.5) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		if out.is_empty() or out[out.size() - 1].distance_to(p) >= min_dist:
			out.append(p)
	return out


## Keeps roughly one point per `spacing` pixels, always keeping the first and last.
func _decimate(pts: PackedVector2Array, spacing: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if pts.is_empty():
		return out
	out.append(pts[0])
	for i in range(1, pts.size() - 1):
		if out[out.size() - 1].distance_to(pts[i]) >= spacing:
			out.append(pts[i])
	var end := pts[pts.size() - 1]
	if out.size() > 1 and out[out.size() - 1].distance_to(end) < spacing * 0.25:
		out[out.size() - 1] = end  # last point is nearly on top of the previous one
	else:
		out.append(end)
	return out


# ---------------------------------------------------------------- hit handling + animation

func _on_body_entered(body: Node2D) -> void:
	if body is Ball:
		collect()


func _kill_tween() -> void:
	if _tween:
		_tween.kill()
		_tween = null


func _set_vis(value: float) -> void:
	_alpha = value
	_width_mul = value
	queue_redraw()


func _set_collect(t: float) -> void:
	# Swells briefly, then shrinks and fades out.
	_alpha = 1.0 - t
	_width_mul = (1.0 - t) * (1.0 + collect_pop * sin(t * PI))
	queue_redraw()


func _draw() -> void:
	if show_hit_area:
		for quad in _hit_quads:
			var hull := Geometry2D.convex_hull(quad)
			if hull.size() > 1 and hull[0] == hull[hull.size() - 1]:
				hull.remove_at(hull.size() - 1)
			if hull.size() >= 3:
				draw_colored_polygon(hull, Color(1.0, 0.0, 0.0, 0.3))

	if _strip_points.size() < 2 or _alpha <= 0.0 or _width_mul <= 0.0:
		return
	var c := Color(color, color.a * _alpha)
	var w := width * _width_mul
	draw_polyline(_strip_points, c, w, true)
	if _alpha >= 0.99:  # round caps (skipped mid-fade so the overlap doesn't show)
		draw_circle(_strip_points[0], w * 0.5, c)
		draw_circle(_strip_points[_strip_points.size() - 1], w * 0.5, c)
