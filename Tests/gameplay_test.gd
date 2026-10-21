extends SceneTree
## Integration checks for the complete Stage 2 loop. No real save files are touched.
## Godot --headless --path . --fixed-fps 60 --script Tests/gameplay_test.gd

const MAIN_SCENE = preload("res://Scenes/Main.tscn")
const LASER_SCENE = preload("res://Scenes/Combat/Laser.tscn")

var game: Node2D
var player: CatPlayer
var level: GameLevel
var failures: int = 0
var checks: int = 0
var capture_folder: String = ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	ProgressStore.install_test_store(self)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			capture_folder = argument.trim_prefix("--capture-dir=")
	game = MAIN_SCENE.instantiate() as Node2D
	root.add_child(game)
	current_scene = game
	await game.ready_for_play
	await _ack_instructions()
	_refresh_references()
	_freeze_chickens()
	_check(game.phase == game.Phase.PLAYING, "The attempt starts in the playing state")
	_check(player.health == 3, "The cat starts with three hearts")
	_check(game.total_eggs == 20 and game.total_chickens == 5, "Twenty eggs and five chickens are authored")
	_check(level.navigation_ready, "Navigation is initialized from actual world collisions")
	_check_pickup_placement()
	var cross_river := level.find_path(Vector2(600, 328), Vector2(664, 328))
	var uses_bridge := false
	for point in cross_river:
		if point.x >= 608.0 and point.x <= 656.0 and is_equal_approx(point.y, 376.0):
			uses_bridge = true
	_check(uses_bridge, "AI paths across the river use the bridge")
	await _capture("stage2-spawn.png")

	await _place(Vector2(200, 536))
	_check(game.eggs == 1, "Walking over an egg collects it")
	_check(not game.gameplay.get_node("Pickups").has_node("Egg01"), "A collected egg disappears")
	var duplicate_test := game.gameplay.get_node("Pickups/Egg02") as MeadowPickup
	duplicate_test.collect(player)
	duplicate_test.collect(player)
	_check(game.eggs == 2, "Repeated collection callbacks cannot duplicate an egg")
	_check(player.take_damage(player.global_position - Vector2(16, 0)), "Enemy damage removes a heart")
	_check(player.health == 2, "Exactly one heart is removed per hit")
	_check(not player.take_damage(player.global_position), "Invulnerability blocks consecutive damage")
	_check(not player.take_damage(player.global_position, 0), "Zero damage cannot grant protection")
	await _wait(72)
	_check(player.health == 2, "Invulnerability does not regenerate a lost heart")
	_check(player.take_damage(player.global_position - Vector2(16, 0)), "Damage works again after protection expires")
	await _wait(72)
	player.take_damage(player.global_position - Vector2(16, 0))
	_check(player.health == 0 and game.phase == game.Phase.DEAD, "The third hit ends the attempt")
	_check(not player.controls_enabled and not player.fire(), "Death disables movement and shooting")
	_check(game.hud.result_overlay.visible, "Death opens the retry screen")
	var stopped_time: float = game.elapsed_seconds
	await _wait(10)
	_check(is_equal_approx(stopped_time, game.elapsed_seconds), "The level timer stops on death")
	await _capture("stage2-death.png")
	await _restart_with_input()
	_check(player.health == 3 and game.eggs == 0 and not game.has_key, "Retry restores hearts and clears attempt inventory")
	_check(game.gameplay.get_node("Pickups").get_child_count() == 21, "Retry restores every egg and the key")
	_check(game.gameplay.get_node("Chickens").get_child_count() == 5, "Retry restores every chicken")

	# Actual keyboard, gamepad aim, and fire input plumbing (hardware is not required).
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_RIGHT_X
	stick.axis_value = 1.0
	Input.parse_input_event(stick)
	await _wait(2)
	_check(player.aim_direction.is_equal_approx(Vector2.RIGHT), "Right-stick input aims the blaster")
	stick = InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_RIGHT_X
	stick.axis_value = 0.0
	Input.parse_input_event(stick)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	Input.parse_input_event(key)
	await _wait(2)
	key = InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.pressed = false
	Input.parse_input_event(key)
	_check(game.projectiles.get_child_count() > 0, "Space fires a real laser projectile")
	_check(not player.fire(), "The weapon cooldown prevents firing every frame")
	await _wait(65)
	_check(game.projectiles.get_child_count() == 0, "Missed lasers expire and clean themselves up")

	var victim := game.gameplay.get_node("Chickens/WestGuard") as EnemyChicken
	victim.global_position = Vector2(264, 536)
	await _place(Vector2(200, 536))
	player.aim_direction = Vector2.RIGHT
	player.mouse_aim = false
	player.fire()
	await _wait(20)
	_check(victim.health == 1, "A laser damages a chicken")
	var fast_laser := _spawn_laser(Vector2(200, 531), Vector2.RIGHT, 10000.0)
	await _wait(3)
	_check(not is_instance_valid(victim), "Two laser hits destroy a chicken")
	_check(game.defeated_chickens == 1, "Chicken defeats are counted once")
	_check(not is_instance_valid(fast_laser), "A high-speed laser cannot tunnel through a chicken")
	var behind_water := game.gameplay.get_node("Chickens/BridgeGuard") as EnemyChicken
	behind_water.global_position = Vector2(664, 328)
	await _wait(2)
	var blocked_laser := _spawn_laser(Vector2(600, 328), Vector2.RIGHT, 10000.0)
	await _wait(3)
	_check(behind_water.health == 2 and not is_instance_valid(blocked_laser), "Solid terrain stops lasers before targets behind it")

	await _test_chicken_ai()
	_freeze_chickens()
	await _place(Vector2(872, 168))
	_check(game.exit.nearby_player == player, "Approaching the coop enables interaction")
	await _interact()
	_check(game.phase == game.Phase.PLAYING, "The coop stays locked without the key")
	await _place(Vector2(200, 152))
	_check(game.has_key and game.exit.unlocked, "Collecting the orchard key unlocks the coop")
	await _capture("stage2-key.png")
	await _interact()
	_check(game.phase == game.Phase.PLAYING, "The key cannot finish a level away from its exit")
	await _place(Vector2(872, 168))
	await _interact()
	_check(game.phase == game.Phase.COMPLETE, "Using the key at the coop completes the map")
	_check(game.completion_summary["eggs"] < game.total_eggs, "Egg collection is optional for completion")
	_check(game.completion_summary["hearts"] == player.health, "Completion preserves the surviving-heart count for the next level")
	_check(not player.controls_enabled and game.hud.result_overlay.visible, "Completion freezes gameplay and shows results")
	stopped_time = game.elapsed_seconds
	await _wait(10)
	_check(is_equal_approx(stopped_time, game.elapsed_seconds), "The timer stops at completion")
	_check(ExplorationHUD.format_time(125.9) == "02:05", "The timer uses readable minutes and seconds")
	await _capture("stage2-complete.png")
	await _restart_with_input()
	_check(game.phase == game.Phase.PLAYING and not game.exit.unlocked, "A completed level can be replayed with its door locked again")
	_check(game.defeated_chickens == 0 and game.elapsed_seconds < 1.0, "Retry clears kills and the timer")

	print("Stage 2 checks: %d passed, %d failed." % [checks - failures, failures])
	game.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)


func _test_chicken_ai() -> void:
	var chicken := game.gameplay.get_node("Chickens/EastGuard") as EnemyChicken
	chicken.home = Vector2(360, 456)
	chicken.global_position = chicken.home
	chicken.state = EnemyChicken.State.IDLE
	chicken.wait_left = 0.05
	chicken.active = true
	await _place(Vector2(168, 536))
	await _wait(55)
	_check(chicken.global_position.distance_to(chicken.home) > 4.0, "An idle chicken begins patrolling near its nest")
	await _place(Vector2(360, 504))
	await _wait(3)
	_check(chicken.state == EnemyChicken.State.CHASE, "A nearby visible cat triggers the chase state")
	var distance_before := chicken.global_position.distance_to(player.global_position)
	await _wait(20)
	_check(chicken.global_position.distance_to(player.global_position) < distance_before, "A chasing chicken closes the distance")
	await _capture("stage2-chase.png")
	await _place(Vector2(168, 536))
	await _wait(3)
	_check(chicken.state == EnemyChicken.State.RETURN, "Losing the cat sends a chicken back home")
	await _wait(180)
	_check(chicken.global_position.distance_to(chicken.home) < 32.0, "The chicken returns to its designated nest area")
	chicken.global_position = chicken.home + Vector2(140, 0)
	chicken.state = EnemyChicken.State.CHASE
	await _place(chicken.global_position + Vector2(10, 0))
	_check(chicken.state == EnemyChicken.State.RETURN, "The home leash prevents an endless chase")
	chicken.home = Vector2(200, 152)
	chicken.global_position = chicken.home
	chicken.state = EnemyChicken.State.IDLE
	chicken.wait_left = 5.0
	await _place(Vector2(200, 104))
	_check(chicken.state == EnemyChicken.State.IDLE, "A fence blocks line of sight and prevents detection")
	chicken.home = Vector2(168, 536)
	chicken.global_position = chicken.home
	chicken.state = EnemyChicken.State.IDLE
	chicken.wait_left = 5.0
	player.reset_health()
	await _place(chicken.home)
	await _wait(12)
	_check(player.health == 2, "Physical chicken contact removes only one heart during protection")
	chicken.active = false


func _check_pickup_placement() -> void:
	var all_clear := true
	var all_reachable := true
	for pickup in game.gameplay.get_node("Pickups").get_children():
		var cell := Vector2i((pickup.position / 16.0).floor())
		all_clear = all_clear and not level.navigation.is_point_solid(cell)
		all_reachable = all_reachable and not level.find_path(player.global_position, pickup.global_position).is_empty()
	_check(all_clear, "Every collectible is placed on unobstructed ground")
	_check(all_reachable, "Every collectible is reachable from the spawn")
	for chicken in game.gameplay.get_node("Chickens").get_children():
		var cell := Vector2i((chicken.position / 16.0).floor())
		_check(not level.navigation.is_point_solid(cell), "Nest is on clear ground: " + String(chicken.name))


func _refresh_references() -> void:
	player = game.get_node("Player") as CatPlayer
	level = game.get_node("Level01") as GameLevel


func _freeze_chickens() -> void:
	for chicken in game.gameplay.get_node("Chickens").get_children():
		chicken.active = false


func _place(position: Vector2) -> void:
	player.place_at(position)
	await _wait(4)
	if game.hud.instruction_overlay.visible:
		await _ack_instructions()
		_freeze_chickens()


func _ack_instructions() -> void:
	if game.hud.instruction_overlay.visible:
		game.hud.ok_button.pressed.emit()
		await game.hud.instructions_acknowledged


func _wait(frames: int) -> void:
	for index in frames:
		await physics_frame
	await process_frame


func _interact() -> void:
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = true
	Input.parse_input_event(event)
	await _wait(2)
	event = InputEventAction.new()
	event.action = &"interact"
	Input.parse_input_event(event)


func _restart_with_input() -> void:
	var old_id := game.get_instance_id()
	var event := InputEventAction.new()
	event.action = &"restart_level"
	event.pressed = true
	Input.parse_input_event(event)
	await _wait(8)
	game = current_scene as Node2D
	if game.phase == game.Phase.LOADING:
		await game.ready_for_play
	await _ack_instructions()
	_refresh_references()
	_freeze_chickens()
	_check(game.get_instance_id() != old_id, "Restart input reloads the actual level scene")
	event = InputEventAction.new()
	event.action = &"restart_level"
	Input.parse_input_event(event)


func _spawn_laser(at_position: Vector2, direction: Vector2, speed: float) -> LaserProjectile:
	var laser := LASER_SCENE.instantiate() as LaserProjectile
	laser.direction = direction
	laser.speed = speed
	game.projectiles.add_child(laser)
	laser.global_position = at_position
	return laser


func _check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func _capture(filename: String) -> void:
	if capture_folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(capture_folder)
	await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(capture_folder.path_join(filename))
	_check(result == OK, "Saved preview: " + filename)
