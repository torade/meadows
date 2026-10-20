class_name GameLevel
extends Node2D
## Shared level metadata. Geometry stays in the editable level scene.

@export var level_title: String = "Meadow Crossing"
@export var world_bounds: Rect2i = Rect2i(0, 0, 1024, 704)

@onready var spawn_point: Marker2D = $SpawnPoint


func get_spawn_position() -> Vector2:
	return spawn_point.global_position
