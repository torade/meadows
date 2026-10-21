class_name EnemyChicken
extends CharacterBody2D
## Nest-bound state machine. Grid paths prevent chasing into rivers or fences.

signal defeated(at_position: Vector2)

enum State { IDLE, PATROL, CHASE, RETURN, DEAD }

@export var patrol_speed: float = 24.0
@export var chase_speed: float = 56.0
@export var detection_radius: float = 88.0
@export var home_leash: float = 136.0
@export var max_health: int = 2
@export var patrol_offsets := PackedVector2Array([
	Vector2(-24, 0), Vector2(0, -24), Vector2(24, 0), Vector2(0, 24),
])

@onready var sprite: Sprite2D = $Sprite2D
@onready var contact_area: Area2D = $ContactArea
@onready var cluck: AudioStreamPlayer2D = $Cluck

var state: State = State.IDLE
var health: int = 2
var active: bool = false
var home := Vector2.ZERO
var player: CatPlayer
var level: GameLevel
var patrol_index: int = 0
var wait_left: float = 0.6
var repath_left: float = 0.0
var animation_time: float = 0.0
var flash_left: float = 0.0
var path := PackedVector2Array()
var path_index: int = 0
var cluck_wait: float = 0.0
var clucks_triggered: int = 0
var audio_rng := RandomNumberGenerator.new()


func _ready() -> void:
	health = max_health
	home = global_position
	audio_rng.seed = hash(home)
	cluck_wait = audio_rng.randf_range(0.4, 2.8)


func initialize(target: CatPlayer, current_level: GameLevel) -> void:
	player = target
	level = current_level
	active = true


func _physics_process(delta: float) -> void:
	if not active or state == State.DEAD:
		velocity = Vector2.ZERO
		return
	flash_left = maxf(0.0, flash_left - delta)
	sprite.modulate = Color(1.0, 0.5, 0.5) if flash_left > 0.0 else Color.WHITE
	repath_left -= delta
	animation_time += delta
	var player_distance := global_position.distance_to(player.global_position)
	_tick_cluck(delta, player_distance)
	var home_distance := global_position.distance_to(home)
	if state in [State.IDLE, State.PATROL]:
		if player.controls_enabled and player_distance < detection_radius:
			if level.has_line_of_sight(global_position, player.global_position):
				_change_state(State.CHASE)
	match state:
		State.IDLE:
			velocity = Vector2.ZERO
			wait_left -= delta
			if wait_left <= 0.0 and not patrol_offsets.is_empty():
				_change_state(State.PATROL)
		State.PATROL:
			if _follow(home + patrol_offsets[patrol_index], patrol_speed):
				patrol_index = (patrol_index + 1) % patrol_offsets.size()
				_change_state(State.IDLE)
		State.CHASE:
			if home_distance > home_leash or player_distance > detection_radius * 1.65:
				_change_state(State.RETURN)
			elif not player.controls_enabled:
				_change_state(State.RETURN)
			else:
				_follow(player.global_position, chase_speed)
		State.RETURN:
			if _follow(home, patrol_speed * 1.4):
				_change_state(State.IDLE)
	move_and_slide()
	if absf(velocity.x) > 0.1:
		sprite.flip_h = velocity.x < 0.0
	sprite.frame = 4 + int(animation_time * 8.0) % 4 if velocity.length() > 1.0 else int(animation_time * 2.0) % 2
	for body in contact_area.get_overlapping_bodies():
		if body is CatPlayer:
			body.take_damage(global_position)


func _follow(destination: Vector2, speed: float) -> bool:
	if repath_left <= 0.0:
		path = level.find_path(global_position, destination)
		path_index = 0
		# Do not step backwards to the current cell's center on every chase update.
		if path.size() > 1 and global_position.distance_to(path[0]) < 11.5:
			path_index = 1
		repath_left = 0.35
	while path_index < path.size() and global_position.distance_to(path[path_index]) < 2.0:
		path_index += 1
	if path_index >= path.size():
		velocity = Vector2.ZERO
		# Track a player moving within the last cell instead of stopping at its center.
		if state == State.CHASE and global_position.distance_to(destination) > 2.0:
			if level.has_line_of_sight(global_position, destination):
				velocity = global_position.direction_to(destination) * speed
		return true
	velocity = global_position.direction_to(path[path_index]) * speed
	return false


func _tick_cluck(delta: float, player_distance: float) -> void:
	if cluck.playing:
		return
	cluck_wait -= delta
	if cluck_wait <= 0.0:
		cluck_wait = audio_rng.randf_range(1.5, 3.5)
		if player_distance < cluck.max_distance:
			cluck.pitch_scale = audio_rng.randf_range(0.96, 1.04)
			clucks_triggered += 1
			if AudioServer.get_driver_name() != "Dummy":
				cluck.play()


func set_audio_paused(paused: bool) -> void:
	cluck.stream_paused = paused


func _change_state(next: State) -> void:
	state = next
	repath_left = 0.0
	path.clear()
	path_index = 0
	if next == State.IDLE:
		wait_left = 0.8


func take_damage(amount: int = 1) -> void:
	if amount <= 0 or state == State.DEAD:
		return
	health -= maxi(0, amount)
	flash_left = 0.12
	if health <= 0:
		state = State.DEAD
		active = false
		cluck.stop()
		set_deferred("collision_layer", 0)
		defeated.emit(global_position)
		queue_free()
