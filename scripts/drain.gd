class_name Drain
extends Area2D
## Place below the flippers. Emits when a ball falls into it.
## Builds its own rectangle collider unless you add a CollisionShape2D yourself.

signal ball_drained(ball: Ball)

@export var size := Vector2(800.0, 60.0)


func _ready() -> void:
	var has_shape := false
	for c in get_children():
		if c is CollisionShape2D:
			has_shape = true
			break
	if not has_shape:
		var rect := RectangleShape2D.new()
		rect.size = size
		var cs := CollisionShape2D.new()
		cs.shape = rect
		add_child(cs)

	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body is Ball:
		ball_drained.emit(body)
