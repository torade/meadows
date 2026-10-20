class_name LaserProjectile
extends Node2D
## Swept ray collision prevents a fast laser skipping through walls or chickens.

@export var speed: float = 280.0
@export var lifetime: float = 0.85

var direction := Vector2.RIGHT
var expired: bool = false


func _ready() -> void:
	rotation = direction.angle()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if expired:
		return
	var destination := global_position + direction * speed * delta
	var query := PhysicsRayQueryParameters2D.create(global_position, destination, 1 | 4)
	query.collide_with_areas = true
	query.hit_from_inside = true
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit["position"]
		var target: Node = hit["collider"]
		if target is Area2D:
			target = target.get_parent()
		if target.has_method("take_damage"):
			target.call("take_damage", 1)
		_expire()
		return
	global_position = destination
	lifetime -= delta
	if lifetime <= 0.0:
		_expire()


func _draw() -> void:
	draw_line(Vector2(-7, 0), Vector2.ZERO, Color(0.45, 0.87, 0.76, 0.5), 4.0)
	draw_line(Vector2(-6, 0), Vector2.ZERO, Color(0.85, 1.0, 0.85), 2.0)


func _expire() -> void:
	expired = true
	queue_free()
