extends SceneTree
## Visual proportions, compact HUD, and acknowledgement-controlled instruction flow.
## All progress is in memory. Optional rendered previews: -- --capture-dir=<folder>

const MAIN = preload("res://Scenes/Main.tscn")

var game: Node2D
var failures: int = 0
var checks: int = 0
var acknowledgements: int = 0
var capture_folder: String = ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	ProgressStore.install_test_store(self)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			capture_folder = argument.trim_prefix("--capture-dir=")
	game = MAIN.instantiate() as Node2D
	root.add_child(game)
	current_scene = game
	await game.ready_for_play
	var hud: ExplorationHUD = game.hud
	var player: CatPlayer = game.player
	hud.instructions_acknowledged.connect(func() -> void: acknowledgements += 1)
	_check(game.phase == game.Phase.INSTRUCTIONS and hud.instruction_overlay.visible,
		"A new map waits for acknowledgement of its instructions")
	_check(hud.ok_button.has_focus(), "OK receives keyboard/gamepad focus")
	_check(not player.controls_enabled and not player.is_physics_processing(), "Reading instructions pauses the player")
	_check(not player.take_damage(player.global_position), "The cat cannot be hurt while reading")
	var all_frozen := true
	for chicken in game.gameplay.get_node("Chickens").get_children():
		all_frozen = all_frozen and not chicken.active
		_check(chicken.get_node("Sprite2D").scale.is_equal_approx(Vector2(1.1, 1.1)), "Chicken visuals are exactly ten percent larger")
	_check(all_frozen, "Chickens wait while instructions are open")
	var first_chicken := game.gameplay.get_node("Chickens").get_child(0) as EnemyChicken
	_check(is_equal_approx((first_chicken.get_node("CollisionShape2D").shape as CircleShape2D).radius, 5.0),
		"Larger chicken art does not change navigation collision size")
	var all_eggs_scaled := true
	var collection_range_unchanged := true
	var key_scale_unchanged := true
	for pickup in game.gameplay.get_node("Pickups").get_children():
		if pickup.kind == MeadowPickup.Kind.EGG:
			all_eggs_scaled = all_eggs_scaled and pickup.sprite.scale.is_equal_approx(Vector2(0.7, 0.7))
			collection_range_unchanged = collection_range_unchanged and is_equal_approx((pickup.get_node("CollisionShape2D").shape as CircleShape2D).radius, 8.0)
		else:
			key_scale_unchanged = pickup.sprite.scale.is_equal_approx(Vector2(0.5, 0.5))
	_check(all_eggs_scaled, "Every egg is exactly thirty percent smaller")
	_check(collection_range_unchanged, "Smaller eggs retain their forgiving pickup radius")
	_check(key_scale_unchanged, "The key is not accidentally resized with eggs")
	_check(hud.level_name.get_theme_font_size("font_size") == 10, "Gameplay HUD text is reduced from fourteen to ten")
	_check(not hud.get_node("Screen").has_node("BottomPanel"), "The permanent full-width control strip is removed")
	await _wait(2)
	var title_panel := hud.get_node("Screen/TopPanel") as Control
	var stats_panel := hud.get_node("Screen/StatsPanel") as Control
	var hud_area := title_panel.size.x * title_panel.size.y + stats_panel.size.x * stats_panel.size.y
	hud_area += hud.settings_button.size.x * hud.settings_button.size.y
	hud_area += hud.pause_button.size.x * hud.pause_button.size.y
	_check(hud_area < (270.0 * 76.0 + 224.0 * 64.0 + 612.0 * 30.0) * 0.3,
		"Permanent HUD panels occupy less than thirty percent of their previous area")
	var starting_position := player.global_position
	Input.action_press("move_right")
	Input.action_press("fire")
	await _wait(480)
	Input.action_release("move_right")
	Input.action_release("fire")
	_check(hud.instruction_overlay.visible and is_equal_approx(hud.instruction_overlay.modulate.a, 1.0),
		"Instructions remain fully visible after eight seconds without OK")
	_check(player.global_position.is_equal_approx(starting_position) and game.projectiles.get_child_count() == 0,
		"Movement and fire cannot run behind the instructions")
	_check(is_zero_approx(game.elapsed_seconds), "Reading time is excluded from the level timer")
	await _capture("instructions-before-ok.png")
	var button_center := hud.ok_button.get_global_transform_with_canvas() * (hud.ok_button.size * 0.5)
	# push_input(..., true) takes logical viewport coordinates, not window pixels.
	var click_position := button_center
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = click_position
		click.global_position = click_position
		click.pressed = pressed
		root.push_input(click, true)
	_check(hud.dismissing_instructions, "A mouse click on OK acknowledges the instructions")
	if not hud.dismissing_instructions:
		# Finish the suite with a failure instead of hanging on a missed test click.
		hud.ok_button.pressed.emit()
	_check(hud.dismissing_instructions and hud.ok_button.disabled, "OK marks acknowledgement and prevents repeated clicks")
	await _wait(6)
	_check(hud.instruction_overlay.visible and hud.instruction_overlay.modulate.a > 0.0 and hud.instruction_overlay.modulate.a < 1.0,
		"Acknowledged instructions visibly fade rather than disappearing instantly")
	_check(game.phase == game.Phase.INSTRUCTIONS, "Gameplay remains paused until the fade finishes")
	hud.ok_button.pressed.emit()
	await hud.instructions_acknowledged
	_check(acknowledgements == 1 and not hud.instruction_overlay.visible, "Duplicate OK clicks produce only one completed acknowledgement")
	_check(game.phase == game.Phase.PLAYING and player.controls_enabled and player.is_physics_processing(),
		"Gameplay resumes after the acknowledged instructions disappear")
	await _wait(3)
	_check(game.elapsed_seconds > 0.0, "The timer starts after acknowledgement")
	_check(not hud.banner.visible, "Dismissed mission instructions do not reappear as a timed banner")
	for chicken in game.gameplay.get_node("Chickens").get_children():
		chicken.active = false
	player.place_at(Vector2(360, 456))
	await _wait(2)
	await _capture("compact-hud-and-proportions.png")
	player.aim_direction = Vector2.DOWN
	player.fire_cooldown = 0.0
	player.fire()
	player.invulnerability_left = 0.7
	player.place_at(Vector2(200, 152))
	await _wait(4)
	_check(game.has_key and game.phase == game.Phase.INSTRUCTIONS, "Finding the key opens its own acknowledged route instructions")
	_check(not hud.controls_label.visible, "Follow-up instructions omit the repeated control guide")
	var laser := game.projectiles.get_child(0) as LaserProjectile
	var laser_position := laser.global_position
	var protected_time := player.invulnerability_left
	var paused_time: float = game.elapsed_seconds
	await _wait(100)
	_check(is_instance_valid(laser) and laser.global_position.is_equal_approx(laser_position), "Projectiles freeze while follow-up instructions are open")
	_check(is_equal_approx(protected_time, player.invulnerability_left), "Reading does not consume damage protection")
	_check(is_equal_approx(paused_time, game.elapsed_seconds), "Follow-up instruction time is also excluded from records")
	await _capture("key-instructions-before-ok.png")
	hud.ok_button.pressed.emit()
	await hud.instructions_acknowledged
	_check(acknowledgements == 2 and game.phase == game.Phase.PLAYING, "Follow-up OK resumes the same attempt")
	_check(game.projectiles.process_mode == Node.PROCESS_MODE_INHERIT, "Projectiles resume after acknowledgement")
	print("Presentation checks: %d passed, %d failed." % [checks - failures, failures])
	game.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)


func _wait(frames: int) -> void:
	for index in frames:
		await physics_frame
	await process_frame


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
	_check(root.get_texture().get_image().save_png(capture_folder.path_join(filename)) == OK, "Saved preview: " + filename)
