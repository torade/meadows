extends SceneTree
## Pause navigation and nested screens must preserve the exact current attempt.

const MAIN = preload("res://Scenes/Main.tscn")

var game: Node2D
var progress: ProgressStore
var checks: int = 0
var failures: int = 0
var capture_folder: String = ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	progress = ProgressStore.install_test_store(self)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			capture_folder = argument.trim_prefix("--capture-dir=")
	game = MAIN.instantiate()
	root.add_child(game)
	current_scene = game
	await game.ready_for_play
	var hud: ExplorationHUD = game.hud
	var audio: GameAudioController = game.audio
	var initial_id := game.get_instance_id()
	await _escape()
	_check(game.phase == game.Phase.PAUSED and hud.pause_overlay.visible, "Esc opens the pause menu over instructions")
	_check(hud.resume_button.has_focus(), "Resume is the default keyboard/gamepad action")
	await _action("ui_focus_next")
	_check(hud.pause_settings_button.has_focus(), "Tab navigation wraps inside the pause menu")
	await _action("ui_up")
	_check(hud.resume_button.has_focus(), "Keyboard/gamepad navigation cannot escape behind the pause menu")
	_check(hud.pause_settings_button.text == "SETTINGS" and hud.pause_levels_button.text == "LEVELS" and hud.resume_button.text == "RESUME", "The menu provides the three requested options")
	await _escape()
	_check(game.phase == game.Phase.INSTRUCTIONS and hud.ok_button.has_focus(), "A second Esc restores instructions and their focus")
	_check(not game.player.controls_enabled, "Resuming an instruction card still requires OK")
	hud.ok_button.pressed.emit()
	await hud.instructions_acknowledged
	game.player.health = 2
	game.player.invulnerability_left = 0.8
	game.eggs = 2
	game.has_key = true
	game._on_shot_fired(game.player.global_position, Vector2.RIGHT)
	var projectile := game.projectiles.get_child(0) as Node2D
	_click(hud.pause_button)
	_check(game.phase == game.Phase.PAUSED, "A real click on MENU opens the pause menu")
	var time_before: float = game.elapsed_seconds
	var player_position: Vector2 = game.player.global_position
	var projectile_position := projectile.global_position
	var enemy_positions: Array[Vector2] = []
	for bird in game.gameplay.get_node("Chickens").get_children():
		enemy_positions.append(bird.global_position)
	_check(not game.player.controls_enabled and not game.player.is_physics_processing(), "The player is disabled while paused")
	_check(not game.player.take_damage(player_position), "Paused players cannot lose hearts")
	_check(not audio.gameplay_active, "Opening the menu pauses background music")
	Input.action_press("move_right")
	Input.action_press("fire")
	await _wait(100)
	Input.action_release("move_right")
	Input.action_release("fire")
	_check(game.player.global_position == player_position, "Movement cannot run behind the pause menu")
	_check(is_equal_approx(game.elapsed_seconds, time_before), "The record timer does not count paused time")
	_check(is_equal_approx(game.player.invulnerability_left, 0.8), "Invulnerability time is preserved while paused")
	_check(projectile.global_position == projectile_position and game.projectiles.get_child_count() == 1, "Existing lasers freeze and no new lasers are fired")
	var birds_still := true
	for index in enemy_positions.size():
		birds_still = birds_still and game.gameplay.get_node("Chickens").get_child(index).global_position == enemy_positions[index]
	_check(birds_still, "Chicken positions are frozen")
	await _action("restart_level")
	_check(not game.restarting and current_scene == game, "Retry shortcuts do not leak through the pause menu")
	var repeated_escape := InputEventKey.new()
	repeated_escape.physical_keycode = KEY_ESCAPE
	repeated_escape.pressed = true
	repeated_escape.echo = true
	root.push_input(repeated_escape, true)
	_check(game.phase == game.Phase.PAUSED, "Held Esc repeats do not toggle the menu repeatedly")
	await _capture("pause-menu.png")
	_click(hud.pause_settings_button)
	_check(game.phase == game.Phase.SETTINGS and hud.settings_panel.visible, "Settings opens the existing audio panel from the pause menu")
	await _escape()
	_check(game.phase == game.Phase.PAUSED and hud.pause_settings_button.has_focus(), "Esc in settings returns to the pause menu, not gameplay")
	_check(not audio.gameplay_active and is_equal_approx(game.elapsed_seconds, time_before), "Closing nested settings leaves gameplay and music paused")
	_click(hud.pause_levels_button)
	var picker: Control = hud.pause_levels
	_check(game.phase == game.Phase.LEVELS and picker.visible, "Levels opens the shared level picker within the paused attempt")
	_check(picker.cards.get_child_count() == LevelCatalog.COUNT, "All campaign level cards are available from pause")
	_check(not picker.play_buttons[0].disabled and picker.play_buttons[1].disabled, "Paused level selection respects campaign locks")
	_check(current_scene == game and game.get_instance_id() == initial_id, "Browsing levels does not replace the current game")
	await _capture("pause-levels.png")
	await _action("restart_level")
	_check(not game.restarting, "The retry shortcut cannot restart behind level selection")
	picker.get_node("SettingsButton").pressed.emit()
	_check(picker.settings_panel.visible, "The level picker's existing Settings button still works")
	await _escape()
	_check(game.phase == game.Phase.LEVELS and picker.visible and not picker.settings_panel.visible, "Esc closes picker settings back to levels")
	progress.record_completion(1, {"time": 30.0, "eggs": 2, "total_eggs": 20, "chickens": 1, "total_chickens": 5, "hearts": 2})
	picker.show_records(1)
	_check(picker.records_overlay.visible, "Saved rankings can be opened while browsing paused levels")
	await _escape()
	_check(game.phase == game.Phase.LEVELS and not picker.records_overlay.visible, "Esc closes TOP 10 before leaving the level picker")
	await _escape()
	_check(game.phase == game.Phase.PAUSED and hud.pause_levels_button.has_focus(), "Esc from levels goes back to the pause menu")
	_check(game.player.health == 2 and game.eggs == 2 and game.has_key, "Hearts, eggs, and key survive nested menu navigation")
	_click(hud.resume_button)
	_check(game.phase == game.Phase.PLAYING and not hud.pause_overlay.visible, "Resume continues the existing game")
	_check(current_scene == game and game.get_instance_id() == initial_id, "Resume reuses the exact same level instance")
	_check(game.player.global_position == player_position and is_instance_valid(projectile), "Resume preserves player position and in-flight lasers")
	_check(game.player.controls_enabled and audio.gameplay_active, "Resume re-enables player controls and music")
	await _wait(3)
	_check(game.elapsed_seconds > time_before, "The timer continues after Resume")
	await _escape()
	await _escape()
	_check(game.phase == game.Phase.PLAYING, "Esc during action toggles pause and resume without a click")
	await _action("level_select")
	_check(game.phase == game.Phase.PAUSED, "The existing gamepad menu action opens pause rather than abandoning the level")
	await _action("ui_cancel")
	_check(game.phase == game.Phase.PLAYING, "Gamepad cancel also resumes from pause")
	hud.settings_button.pressed.emit()
	_check(game.phase == game.Phase.SETTINGS, "The direct VOL shortcut still opens audio settings")
	await _escape()
	_check(game.phase == game.Phase.PLAYING, "Direct settings return directly to gameplay as before")
	game._show_instructions("Keep the key safe.", false)
	hud.ok_button.pressed.emit()
	game.toggle_pause_menu()
	await hud.instructions_acknowledged
	_check(game.phase == game.Phase.PAUSED and not audio.gameplay_active, "An instruction fade cannot resume action behind the pause menu")
	game.resume_from_pause()
	_check(game.phase == game.Phase.PLAYING, "Resume after the hidden instruction fade never leaves the game stuck")
	game._on_player_died()
	_check(game.phase == game.Phase.DEAD and hud.result_overlay.visible, "The death result screen remains available")
	await _escape()
	hud.pause_settings_button.pressed.emit()
	await _escape()
	await _escape()
	_check(game.phase == game.Phase.DEAD and hud.result_overlay.visible and not audio.gameplay_active, "Nested menus restore results rather than reviving a finished attempt")
	_check(hud.retry_button.has_focus(), "Returning to results restores a useful focused action")
	await _escape()
	hud.pause_levels_button.pressed.emit()
	picker.play_buttons[0].pressed.emit()
	await _wait(10)
	game = current_scene as Node2D
	if game.phase == game.Phase.LOADING:
		await game.ready_for_play
	_check(game.get_instance_id() != initial_id and game.level_id == 1, "PLAY from paused Levels replaces the old attempt with the selected map")
	_check(game.player.health == 3 and game.eggs == 0 and not game.has_key, "Choosing a level begins a fresh three-heart attempt")
	_check(game.phase == game.Phase.INSTRUCTIONS, "Newly selected maps retain their instruction acknowledgement")
	game.hud.ok_button.pressed.emit()
	await game.hud.instructions_acknowledged
	game.has_key = true
	game.exit.nearby_player = game.player
	game._on_exit_activated()
	await _escape()
	game.open_pause_levels()
	_check(not game.hud.pause_levels.play_buttons[1].disabled and not game.hud.pause_levels.records_buttons[0].disabled,
		"Paused levels refresh newly saved records and unlocks after a clear")
	game.close_pause_levels()
	await _escape()
	_check(game.phase == game.Phase.COMPLETE and game.hud.result_overlay.visible, "Pause navigation also restores successful results")
	game.hud.menu_button.pressed.emit()
	await _wait(8)
	_check(current_scene is Control and current_scene.has_node("Margin/Rows/Scroll/Cards"), "The explicit result Levels button still opens the main level picker")
	print("Pause checks: %d passed, %d failed." % [checks - failures, failures])
	current_scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)


func _escape() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_ESCAPE
		event.keycode = KEY_ESCAPE
		event.pressed = pressed
		root.push_input(event, true)
		await _wait(1)


func _action(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		root.push_input(event, true)
		await _wait(1)


func _click(button: Button) -> void:
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		root.push_input(event, true)


func _wait(frames: int) -> void:
	for index in frames:
		await physics_frame
	await process_frame


func _capture(filename: String) -> void:
	if capture_folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(capture_folder)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(capture_folder.path_join(filename))


func _check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)
