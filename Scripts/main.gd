extends Node2D
## Owns one selected campaign level. Retrying rebuilds this map with three hearts.

signal ready_for_play
signal level_completed(summary: Dictionary)

enum Phase { LOADING, PLAYING, INSTRUCTIONS, SETTINGS, PAUSED, LEVELS, DEAD, COMPLETE }

const LASER_SCENE = preload("res://Scenes/Combat/Laser.tscn")

@export_range(0, 4) var level_id: int = 0

var level: GameLevel
var gameplay: Node2D
var exit: MeadowExit

@onready var player: CatPlayer = $Player
@onready var hud: ExplorationHUD = $HUD
@onready var projectiles: Node2D = $Projectiles
@onready var progress: ProgressStore = get_node("/root/Progress")
@onready var audio: GameAudioController = GameAudioController.get_or_create(get_tree())
@onready var sound_effects: Node2D = $SoundEffects

var phase: Phase = Phase.LOADING
var eggs: int = 0
var total_eggs: int = 0
var has_key: bool = false
var defeated_chickens: int = 0
var total_chickens: int = 0
var elapsed_seconds: float = 0.0
var completion_summary: Dictionary = {}
var restarting: bool = false
var phase_before_settings: Phase = Phase.PLAYING
var phase_before_pause: Phase = Phase.PLAYING


func _ready() -> void:
	player.controls_enabled = false
	get_viewport().audio_listener_enable_2d = true
	$Player/AudioListener2D.make_current()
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
	level.environment.configure_player(player)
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
	hud.instructions_acknowledged.connect(_on_instructions_acknowledged)
	hud.settings_requested.connect(open_audio_settings)
	hud.settings_panel.closed.connect(_on_audio_settings_closed)
	hud.pause_requested.connect(toggle_pause_menu)
	hud.resume_requested.connect(resume_from_pause)
	hud.levels_requested.connect(open_pause_levels)
	hud.pause_levels.back_requested.connect(close_pause_levels)
	hud.pause_levels.level_requested.connect(_start_selected_level)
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
	_show_instructions(level.intro_message)
	ready_for_play.emit()


func _show_instructions(text: String, show_controls: bool = true) -> void:
	phase = Phase.INSTRUCTIONS
	_set_simulation_active(false)
	hud.show_instructions(text, show_controls)


func _on_instructions_acknowledged() -> void:
	if phase in [Phase.PAUSED, Phase.LEVELS] and phase_before_pause == Phase.INSTRUCTIONS:
		phase_before_pause = Phase.PLAYING
		return
	if phase == Phase.SETTINGS and phase_before_settings == Phase.PAUSED and phase_before_pause == Phase.INSTRUCTIONS:
		phase_before_pause = Phase.PLAYING
		return
	if phase == Phase.SETTINGS and phase_before_settings == Phase.INSTRUCTIONS:
		phase_before_settings = Phase.PLAYING
		return
	if phase != Phase.INSTRUCTIONS or restarting:
		return
	phase = Phase.PLAYING
	_set_simulation_active(true)


func _set_simulation_active(active: bool) -> void:
	level.environment.set_active(active)
	player.controls_enabled = active
	player.set_physics_process(active)
	player.velocity = Vector2.ZERO
	if not active:
		player.animated_sprite.play(StringName("idle_" + String(player.facing)))
	for child in gameplay.get_node("Chickens").get_children():
		(child as EnemyChicken).active = active
		(child as EnemyChicken).set_audio_paused(not active)
	projectiles.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	for sound in sound_effects.get_children():
		(sound as AudioStreamPlayer2D).stream_paused = not active
	sound_effects.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	audio.set_gameplay_active(active)


func open_audio_settings() -> void:
	if restarting or phase in [Phase.LOADING, Phase.LEVELS] or hud.settings_panel.visible:
		return
	phase_before_settings = phase
	phase = Phase.SETTINGS
	_set_simulation_active(false)
	hud.settings_panel.open()


func _on_audio_settings_closed(saved: bool) -> void:
	if restarting:
		return
	phase = phase_before_settings
	_set_simulation_active(phase == Phase.PLAYING)
	if phase == Phase.PLAYING:
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null:
			focused.release_focus()
	if not saved:
		hud.show_message("Audio settings could not be saved to disk.", 5.0)


func toggle_pause_menu() -> void:
	if phase == Phase.PAUSED:
		resume_from_pause()
	elif phase not in [Phase.LOADING, Phase.SETTINGS, Phase.LEVELS] and not restarting:
		phase_before_pause = phase
		phase = Phase.PAUSED
		_set_simulation_active(false)
		hud.show_pause_menu()


func resume_from_pause() -> void:
	if phase != Phase.PAUSED or restarting:
		return
	phase = phase_before_pause
	hud.hide_pause_menu()
	_set_simulation_active(phase == Phase.PLAYING)
	if phase == Phase.PLAYING:
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null:
			focused.release_focus()


func open_pause_levels() -> void:
	if phase != Phase.PAUSED or restarting:
		return
	phase = Phase.LEVELS
	hud.pause_overlay.hide()
	hud.pause_levels.refresh_levels()
	hud.pause_levels.show()
	hud.pause_levels.focus_default()


func close_pause_levels() -> void:
	if phase != Phase.LEVELS or restarting:
		return
	hud.pause_levels.hide()
	phase = Phase.PAUSED
	hud.pause_overlay.show()
	hud.pause_levels_button.grab_focus()


func _start_selected_level(id: int) -> void:
	if phase != Phase.LEVELS or restarting or not progress.begin_level(id, 3):
		return
	restarting = true
	call_deferred("_reload_level")


func _process(delta: float) -> void:
	if phase == Phase.PLAYING:
		elapsed_seconds += delta
		hud.set_timer(elapsed_seconds)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if phase == Phase.LEVELS:
		# The embedded picker owns its own records/settings/back navigation.
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("level_select") or event.is_action_pressed("ui_cancel"):
		toggle_pause_menu()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("audio_settings"):
		open_audio_settings()
		get_viewport().set_input_as_handled()
	elif phase == Phase.PAUSED:
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("restart_level") and phase != Phase.LOADING:
		request_restart()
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
	audio.set_player_health(current, phase == Phase.LOADING)
	if phase == Phase.PLAYING and current > 0:
		hud.show_message("Ouch! You are briefly protected. Keep moving!", 2.0)


func _on_pickup_collected(pickup: MeadowPickup) -> void:
	if phase != Phase.PLAYING:
		return
	if pickup.kind == MeadowPickup.Kind.KEY:
		has_key = true
		exit.set_unlocked(true)
		hud.set_objective("Take the key to the old coop")
		_show_instructions(level.key_found_message, false)
		if is_instance_valid(exit.nearby_player):
			_on_exit_proximity_changed(true)
	else:
		eggs += 1
	hud.set_collectibles(eggs, total_eggs, has_key)


func _on_chicken_defeated(at_position: Vector2) -> void:
	if phase == Phase.PLAYING:
		defeated_chickens += 1
		audio.play_chicken_death(at_position, sound_effects)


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
	_set_simulation_active(false)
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


func _exit_tree() -> void:
	if is_instance_valid(audio) and audio.is_inside_tree():
		audio.set_gameplay_active(false)
