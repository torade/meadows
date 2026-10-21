extends SceneTree
## Completes all four maps using movement/aim/fire/interaction input only.
## No teleporting, disabling enemies, damage overrides, or inventory injection.
## Godot --headless --path . --fixed-fps 60 --script Tests/playthrough_test.gd

const MAIN_SCENE = preload("res://Scenes/Main.tscn")

var game: Node2D
var player: CatPlayer
var level: GameLevel


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	ProgressStore.install_test_store(self)
	game = MAIN_SCENE.instantiate() as Node2D
	root.add_child(game)
	current_scene = game
	await game.ready_for_play
	await _ack_instructions()
	for id in range(1, LevelCatalog.COUNT + 1):
		player = game.get_node("Player") as CatPlayer
		level = game.level
		var key_position := Vector2.ZERO
		for pickup in game.gameplay.get_node("Pickups").get_children():
			if pickup.kind == MeadowPickup.Kind.KEY:
				key_position = pickup.global_position
		var reached_key: bool = await _walk_to(key_position)
		if not reached_key or not game.has_key:
			_fail("Level %d: could not reach and collect the key." % id)
			return
		var reached_exit: bool = await _walk_to(game.exit.global_position)
		if not reached_exit:
			_fail("Level %d: could not reach the coop." % id)
			return
		for index in 4:
			await physics_frame
		var interact := InputEventAction.new()
		interact.action = &"interact"
		interact.pressed = true
		Input.parse_input_event(interact)
		await physics_frame
		await process_frame
		if game.phase != game.Phase.COMPLETE or player.health <= 0:
			_fail("Level %d: exit did not complete the live attempt." % id)
			return
		print("PASS: %s cleared alive: %s, %d hearts, %d eggs, %d chickens defeated." % [
			level.level_title, ExplorationHUD.format_time(game.elapsed_seconds), player.health,
			game.eggs, game.defeated_chickens,
		])
		_release_input()
		if id < LevelCatalog.COUNT:
			game.hud.next_button.pressed.emit()
			for index in 8:
				await physics_frame
			game = current_scene as Node2D
			if game.phase == game.Phase.LOADING:
				await game.ready_for_play
			await _ack_instructions()
	print("PASS: Entire campaign completed with all enemies active and no teleports.")
	_release_input()
	game.queue_free()
	await process_frame
	quit(0)


func _walk_to(destination: Vector2) -> bool:
	var path := level.find_path(player.global_position, destination)
	if path.is_empty():
		return false
	var index := 0
	for frame in 5000:
		await physics_frame
		if game.phase == game.Phase.INSTRUCTIONS:
			_release_input()
			await _ack_instructions()
		if game.phase != game.Phase.PLAYING:
			_release_input()
			return false
		while index < path.size() and player.global_position.distance_to(path[index]) < 3.0:
			index += 1
		if index == path.size():
			_release_input()
			for settle_frame in 4:
				await physics_frame
			return true
		var direction := player.global_position.direction_to(path[index])
		_set_vector("move", direction)
		_aim_and_fire()
	_release_input()
	return false


func _aim_and_fire() -> void:
	var nearest: EnemyChicken = null
	# Do not give the bot knowledge of night enemies outside its torchlit area.
	var distance := 140.0 if level.nighttime else 180.0
	for child in game.gameplay.get_node("Chickens").get_children():
		var chicken := child as EnemyChicken
		if chicken.state == EnemyChicken.State.DEAD:
			continue
		var candidate_distance := player.global_position.distance_to(chicken.global_position)
		if candidate_distance < distance and level.has_line_of_sight(player.global_position, chicken.global_position):
			distance = candidate_distance
			nearest = chicken
	if is_instance_valid(nearest):
		var direction := player.blaster.global_position.direction_to(nearest.global_position + Vector2(0, -4))
		_set_vector("aim", direction)
		Input.action_press("fire")
	else:
		_set_vector("aim", Vector2.ZERO)
		Input.action_release("fire")


func _ack_instructions() -> void:
	if game.hud.instruction_overlay.visible:
		game.hud.ok_button.pressed.emit()
		await game.hud.instructions_acknowledged


func _set_vector(prefix: String, value: Vector2) -> void:
	_set_action(prefix + "_left", maxf(0.0, -value.x))
	_set_action(prefix + "_right", maxf(0.0, value.x))
	_set_action(prefix + "_up", maxf(0.0, -value.y))
	_set_action(prefix + "_down", maxf(0.0, value.y))


func _set_action(action: String, strength: float) -> void:
	if strength > 0.01:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _release_input() -> void:
	_set_vector("move", Vector2.ZERO)
	_set_vector("aim", Vector2.ZERO)
	Input.action_release("fire")


func _fail(message: String) -> void:
	_release_input()
	push_error(message + " Position: %s, hearts: %d, phase: %s, defeated: %d" % [player.global_position, player.health, game.phase, game.defeated_chickens])
	game.queue_free()
	await process_frame
	quit(1)
