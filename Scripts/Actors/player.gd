class_name CatPlayer
extends CharacterBody2D
## Reusable controller, health, and weapon input. The main scene owns projectiles.

signal health_changed(current: int, maximum: int)
signal died
signal shot_fired(origin: Vector2, direction: Vector2)

const MAX_HEALTH := 3
const INVULNERABILITY_SECONDS := 1.1
const FIRE_INTERVAL := 0.24

@export_range(1.0, 300.0, 1.0) var move_speed: float = 80.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var camera: Camera2D = $Camera2D
@onready var blaster: Node2D = $Blaster

var facing: StringName = &"down"
var health: int = MAX_HEALTH
var controls_enabled: bool = true
var aim_direction := Vector2.DOWN
var invulnerability_left: float = 0.0
var fire_cooldown: float = 0.0
var knockback := Vector2.ZERO
var mouse_aim: bool = false


func _physics_process(delta: float) -> void:
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	invulnerability_left = maxf(0.0, invulnerability_left - delta)
	var blink := invulnerability_left > 0.0 and int(invulnerability_left * 12.0) % 2 == 0
	animated_sprite.modulate.a = 0.35 if blink else 1.0
	blaster.modulate.a = animated_sprite.modulate.a
	if not controls_enabled:
		velocity = Vector2.ZERO
		return
	# get_vector limits diagonal speed and preserves analogue stick strength.
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * move_speed + knockback
	knockback = knockback.move_toward(Vector2.ZERO, 400.0 * delta)
	move_and_slide()
	_update_animation(direction)
	_update_aim(direction)
	if Input.is_action_pressed("fire"):
		fire()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		mouse_aim = true
	elif event is InputEventJoypadButton:
		mouse_aim = false
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.25:
		mouse_aim = false


func _update_aim(movement: Vector2) -> void:
	var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if not stick.is_zero_approx():
		aim_direction = stick.normalized()
		mouse_aim = false
	elif mouse_aim:
		var toward_mouse := get_global_mouse_position() - blaster.global_position
		if toward_mouse.length() > 3.0:
			aim_direction = toward_mouse.normalized()
	elif not movement.is_zero_approx():
		aim_direction = movement.normalized()
	blaster.rotation = aim_direction.angle()


func fire() -> bool:
	if not controls_enabled or health <= 0 or fire_cooldown > 0.0:
		return false
	fire_cooldown = FIRE_INTERVAL
	# Start at the pivot, not beyond a nearby wall; swept projectile tests the full shot.
	shot_fired.emit(blaster.global_position, aim_direction)
	return true


func take_damage(source_position: Vector2, amount: int = 1) -> bool:
	if amount <= 0 or not controls_enabled or health <= 0 or invulnerability_left > 0.0:
		return false
	health = maxi(0, health - maxi(0, amount))
	invulnerability_left = INVULNERABILITY_SECONDS
	knockback = source_position.direction_to(global_position) * 110.0
	health_changed.emit(health, MAX_HEALTH)
	if health == 0:
		controls_enabled = false
		velocity = Vector2.ZERO
		died.emit()
	return true


func reset_health(starting_health: int = MAX_HEALTH) -> void:
	health = clampi(starting_health, 1, MAX_HEALTH)
	invulnerability_left = 0.0
	knockback = Vector2.ZERO
	health_changed.emit(health, MAX_HEALTH)


func place_at(spawn_position: Vector2) -> void:
	global_position = spawn_position
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	facing = &"down"
	aim_direction = Vector2.DOWN
	blaster.rotation = aim_direction.angle()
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
