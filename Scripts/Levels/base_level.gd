class_name GameLevel
extends Node2D
## Shared metadata and navigation sampled from the actual, editable world colliders.

const CELL_SIZE := 16
const ENVIRONMENT_SCRIPT = preload("res://Scripts/World/level_environment.gd")

@export var level_title: String = "Meadow Crossing"
@export var world_bounds: Rect2i = Rect2i(0, 0, 1024, 704)
@export var level_number: int = 1
@export var key_hint: String = "inside the orchard"
@export var initial_objective: String = "Find the key in the orchard"
@export var intro_message: String = "Find the orchard key, then reach the old coop."
@export var key_found_message: String = "Key found! Cross the bridge and reach the old coop."
@export var nighttime: bool = false

@onready var spawn_point: Marker2D = $SpawnPoint

var navigation := AStarGrid2D.new()
var navigation_ready: bool = false
var environment: Node2D


func _ready() -> void:
	environment = ENVIRONMENT_SCRIPT.new()
	environment.name = "Environment"
	add_child(environment)
	environment.setup(self)


func get_spawn_position() -> Vector2:
	return spawn_point.global_position


func prepare_navigation() -> void:
	# TileMapLayer collision bodies are synchronized at the end of a frame.
	await get_tree().physics_frame
	await get_tree().physics_frame
	navigation.region = Rect2i(Vector2i.ZERO, world_bounds.size / CELL_SIZE)
	navigation.cell_size = Vector2(CELL_SIZE, CELL_SIZE)
	navigation.offset = Vector2(8, 8)
	navigation.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	navigation.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	navigation.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	navigation.update()
	var query := PhysicsShapeQueryParameters2D.new()
	var feet := CircleShape2D.new()
	feet.radius = 5.5
	query.shape = feet
	query.collision_mask = 1
	var space := get_world_2d().direct_space_state
	for y in navigation.region.size.y:
		for x in navigation.region.size.x:
			var cell := Vector2i(x, y)
			query.transform = Transform2D(0.0, to_global(navigation.get_point_position(cell)))
			navigation.set_point_solid(cell, not space.intersect_shape(query, 1).is_empty())
	navigation_ready = true


func find_path(from: Vector2, destination: Vector2) -> PackedVector2Array:
	if not navigation_ready:
		return PackedVector2Array()
	var start := _nearest_open_cell(Vector2i((to_local(from) / CELL_SIZE).floor()))
	var goal := _nearest_open_cell(Vector2i((to_local(destination) / CELL_SIZE).floor()))
	if start.x < 0 or goal.x < 0:
		return PackedVector2Array()
	var cells := navigation.get_id_path(start, goal)
	var result := PackedVector2Array()
	for cell in cells:
		result.append(to_global(navigation.get_point_position(cell)))
	return result


func has_line_of_sight(from: Vector2, destination: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, destination, 1)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _nearest_open_cell(cell: Vector2i) -> Vector2i:
	for radius in range(4):
		for y in range(-radius, radius + 1):
			for x in range(-radius, radius + 1):
				var candidate := cell + Vector2i(x, y)
				if navigation.is_in_boundsv(candidate) and not navigation.is_point_solid(candidate):
					return candidate
	return Vector2i(-1, -1)
