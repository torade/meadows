extends Node2D
## Owns one level attempt. Retrying rebuilds the level, pickups, enemies, and stats.

signal ready_for_play
signal level_completed(summary: Dictionary)

enum Phase { LOADING, PLAYING, DEAD, COMPLETE }

const LASER_SCENE = preload("res://Scenes/Combat/Laser.tscn")

@onready var level: GameLevel = $Level01
@onready var player: CatPlayer = $Player
@onready var hud: ExplorationHUD = $HUD
@onready var gameplay: Node2D = $Level01/Gameplay
@onready var exit: MeadowExit = $Level01/Gameplay/Exit
@onready var projectiles: Node2D = $Projectiles

var phase: Phase = Phase.LOADING
var eggs: int = 0
var total_eggs: int = 0
var has_key: bool = false
var defeated_chickens: int = 0
var total_chickens: int = 0
var elapsed_seconds: float = 0.0
var completion_summary: Dictionary = {}
var restarting: bool = false


func _ready() -> void:
	player.controls_enabled = false
	player.set_camera_bounds(level.world_bounds)
	reset_player()
	hud.set_level_title(level.level_title)
	player.health_changed.connect(_on_health_changed)
	player.died.connect(_on_player_died)
	player.shot_fired.connect(_on_shot_fired)
	hud.retry_requested.connect(request_restart)
	exit.activation_requested.connect(_on_exit_activated)
	exit.proximity_changed.connect(_on_exit_proximity_changed)
	for child in gameplay.get_node("Pickups").get_children():
		var pickup := child as MeadowPickup
		pickup.collected.connect(_on_pickup_collected)
		if pickup.kind == MeadowPickup.Kind.EGG:
			total_eggs += 1
	for child in gameplay.get_node("Chickens").get_children():
		var chicken := child as EnemyChicken
		chicken.defeated.connect(_on_chicken_defeated)
		total_chickens += 1
	hud.set_health(player.health, CatPlayer.MAX_HEALTH)
	hud.set_collectibles(eggs, total_eggs, has_key)
	hud.set_timer(0.0)
	await level.prepare_navigation()
	for child in gameplay.get_node("Chickens").get_children():
		(child as EnemyChicken).initialize(player, level)
	phase = Phase.PLAYING
	player.controls_enabled = true
	hud.show_message("Find the orchard key, then reach the old coop.", 7.0)
	ready_for_play.emit()


func _process(delta: float) -> void:
	if phase == Phase.PLAYING:
		elapsed_seconds += delta
		hud.set_timer(elapsed_seconds)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart_level") and phase != Phase.LOADING:
		request_restart()
		get_viewport().set_input_as_handled()


func reset_player() -> void:
	player.place_at(level.get_spawn_position())


func request_restart() -> void:
	if restarting:
		return
	restarting = true
	player.controls_enabled = false
	call_deferred("_reload_level")


func _reload_level() -> void:
	var result := get_tree().reload_current_scene()
	if result != OK:
		restarting = false
		push_error("Could not restart the level: %s" % error_string(result))


func _on_shot_fired(origin: Vector2, direction: Vector2) -> void:
	if phase != Phase.PLAYING:
		return
	var laser := LASER_SCENE.instantiate() as LaserProjectile
	laser.direction = direction.normalized()
	projectiles.add_child(laser)
	laser.global_position = origin


func _on_health_changed(current: int, maximum: int) -> void:
	hud.set_health(current, maximum)
	if phase == Phase.PLAYING and current > 0:
		hud.show_message("Ouch! You are briefly protected. Keep moving!", 2.0)


func _on_pickup_collected(pickup: MeadowPickup) -> void:
	if phase != Phase.PLAYING:
		return
	if pickup.kind == MeadowPickup.Kind.KEY:
		has_key = true
		exit.set_unlocked(true)
		hud.set_objective("Take the key to the old coop")
		hud.show_message("Key found! Cross the bridge and reach the old coop.", 7.0)
		if is_instance_valid(exit.nearby_player):
			_on_exit_proximity_changed(true)
	else:
		eggs += 1
	hud.set_collectibles(eggs, total_eggs, has_key)


func _on_chicken_defeated(_at_position: Vector2) -> void:
	if phase == Phase.PLAYING:
		defeated_chickens += 1


func _on_player_died() -> void:
	if phase != Phase.PLAYING:
		return
	phase = Phase.DEAD
	_freeze_gameplay()
	hud.show_result(false, _make_summary())


func _on_exit_proximity_changed(nearby: bool) -> void:
	if not nearby:
		hud.set_exit_hint("")
	elif has_key:
		hud.set_exit_hint("E / gamepad A: use the key and leave")
	else:
		hud.set_exit_hint("Door locked. Find the key inside the orchard.")


func _on_exit_activated() -> void:
	if phase != Phase.PLAYING or exit.nearby_player != player:
		return
	if not has_key:
		hud.show_message("The door needs the golden orchard key.", 3.0)
		return
	phase = Phase.COMPLETE
	_freeze_gameplay()
	completion_summary = _make_summary()
	hud.show_result(true, completion_summary)
	# Stage 3's level manager can consume this, including the surviving hearts.
	level_completed.emit(completion_summary)


func _freeze_gameplay() -> void:
	player.controls_enabled = false
	player.velocity = Vector2.ZERO
	player.animated_sprite.play(StringName("idle_" + String(player.facing)))
	for child in gameplay.get_node("Chickens").get_children():
		(child as EnemyChicken).active = false
	for child in projectiles.get_children():
		child.queue_free()


func _make_summary() -> Dictionary:
	return {
		"time": elapsed_seconds,
		"eggs": eggs,
		"total_eggs": total_eggs,
		"chickens": defeated_chickens,
		"total_chickens": total_chickens,
		"hearts": player.health,
	}
