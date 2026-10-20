class_name CatPlayer
extends CharacterBody2D
## Reusable top-down controller. World collisions are concentrated at the cat's feet.

@export_range(1.0, 300.0, 1.0) var move_speed: float = 80.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var camera: Camera2D = $Camera2D

var facing: StringName = &"down"


func _physics_process(_delta: float) -> void:
	# get_vector limits diagonal speed and preserves analogue stick strength.
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * move_speed
	move_and_slide()
	_update_animation(direction)


func place_at(spawn_position: Vector2) -> void:
	global_position = spawn_position
	velocity = Vector2.ZERO
	facing = &"down"
	animated_sprite.play(&"idle_down")
	camera.reset_smoothing()
	camera.force_update_scroll()


func set_camera_bounds(bounds: Rect2i) -> void:
	camera.limit_left = bounds.position.x
	camera.limit_top = bounds.position.y
	camera.limit_right = bounds.end.x
	camera.limit_bottom = bounds.end.y
	camera.reset_smoothing()


func _update_animation(direction: Vector2) -> void:
	if not direction.is_zero_approx():
		if absf(direction.x) > absf(direction.y):
			facing = &"right" if direction.x > 0.0 else &"left"
		else:
			facing = &"down" if direction.y > 0.0 else &"up"
	var prefix := "idle_" if direction.is_zero_approx() else "walk_"
	animated_sprite.play(StringName(prefix + String(facing)))
