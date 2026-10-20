extends Node2D
## Owns one selected campaign level. Retrying rebuilds this map with three hearts.

signal ready_for_play
signal level_completed(summary: Dictionary)

enum Phase { LOADING, PLAYING, DEAD, COMPLETE }

const LASER_SCENE = preload("res://Scenes/Combat/Laser.tscn")

@export_range(0, 3) var level_id: int = 0

var level: GameLevel
var gameplay: Node2D
var exit: MeadowExit

@onready var player: CatPlayer = $Player
@onready var hud: ExplorationHUD = $HUD
@onready var projectiles: Node2D = $Projectiles
@onready var progress: ProgressStore = get_node("/root/Progress")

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
	if level_id == 0:
		level_id = progress.selected_level
	if not progress.is_unlocked(level_id):
		call_deferred("request_level_select")
		return
	var info := LevelCatalog.get_level(level_id)
	var scene := load(info["scene"]) as PackedScene
	if scene == null:
		call_deferred("request_level_select")
		return
	level = scene.instantiate() as GameLevel
	add_child(level)
	gameplay = level.get_node("Gameplay") as Node2D
	exit = gameplay.get_node("Exit") as MeadowExit
	player.set_camera_bounds(level.world_bounds)
	reset_player()
	hud.set_level_title(level.level_title)
	hud.set_chapter(level_id, info["chapter"])
	hud.set_objective(level.initial_objective)
	player.health_changed.connect(_on_health_changed)
	player.died.connect(_on_player_died)
	player.shot_fired.connect(_on_shot_fired)
	hud.retry_requested.connect(request_restart)
	hud.next_requested.connect(request_next_level)
	hud.menu_requested.connect(request_level_select)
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
	player.reset_health(progress.entry_hearts if progress.selected_level == level_id else 3)
	hud.set_collectibles(eggs, total_eggs, has_key)
	hud.set_timer(0.0)
	await level.prepare_navigation()
	for child in gameplay.get_node("Chickens").get_children():
		(child as EnemyChicken).initialize(player, level)
	phase = Phase.PLAYING
	player.controls_enabled = true
	hud.show_message(level.intro_message, 7.0)
	ready_for_play.emit()


func _process(delta: float) -> void:
	if phase == Phase.PLAYING:
		elapsed_seconds += delta
		hud.set_timer(elapsed_seconds)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart_level") and phase != Phase.LOADING:
		request_restart()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("level_select"):
		request_level_select()
		get_viewport().set_input_as_handled()


func reset_player() -> void:
	player.place_at(level.get_spawn_position())


func request_restart() -> void:
	if restarting:
		return
	restarting = true
	player.controls_enabled = false
	progress.begin_level(level_id, 3)
	call_deferred("_reload_level")


func request_next_level() -> void:
	if restarting or phase != Phase.COMPLETE or level_id >= LevelCatalog.COUNT:
		return
	if progress.begin_level(level_id + 1, player.health):
		restarting = true
		call_deferred("_reload_level")


func request_level_select() -> void:
	if restarting:
		return
	restarting = true
	player.controls_enabled = false
	call_deferred("_open_level_select")


func _open_level_select() -> void:
	get_tree().change_scene_to_file(LevelCatalog.MENU_SCENE)


func _reload_level() -> void:
	var result := get_tree().change_scene_to_file(LevelCatalog.GAME_SCENE)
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
		hud.show_message(level.key_found_message, 7.0)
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
	hud.show_result(false, _make_summary(), level_id)


func _on_exit_proximity_changed(nearby: bool) -> void:
	if not nearby:
		hud.set_exit_hint("")
	elif has_key:
		hud.set_exit_hint("E / gamepad A: use the key and leave")
	else:
		hud.set_exit_hint("Door locked. Find the key %s." % level.key_hint)


func _on_exit_activated() -> void:
	if phase != Phase.PLAYING or exit.nearby_player != player:
		return
	if not has_key:
		hud.show_message("The door needs the golden key %s." % level.key_hint, 3.0)
		return
	phase = Phase.COMPLETE
	_freeze_gameplay()
	completion_summary = _make_summary()
	var previous := progress.get_record(level_id)
	completion_summary["new_best_time"] = previous.is_empty() or elapsed_seconds < float(previous.get("best_time", INF))
	completion_summary["save_ok"] = progress.record_completion(level_id, completion_summary)
	completion_summary["best_time"] = progress.get_record(level_id).get("best_time", elapsed_seconds)
	hud.show_result(true, completion_summary, level_id)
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
		"time": maxf(elapsed_seconds, 0.001),
		"eggs": eggs,
		"total_eggs": total_eggs,
		"chickens": defeated_chickens,
		"total_chickens": total_chickens,
		"hearts": player.health,
	}
