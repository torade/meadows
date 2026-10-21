extends SceneTree
## Campaign flow, menu, geometry, difficulty, and isolated on-disk save checks.

const MAIN = preload("res://Scenes/Main.tscn")
const MENU = preload("res://Scenes/UI/LevelSelect.tscn")

var progress: ProgressStore
var game: Node2D
var failures: int = 0
var checks: int = 0
var capture_folder: String = ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	progress = ProgressStore.install_test_store(self)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			capture_folder = argument.trim_prefix("--capture-dir=")
	_check(progress.is_unlocked(1) and not progress.is_unlocked(2), "A fresh campaign unlocks only level one")
	_check(not progress.begin_level(2), "Locked levels cannot be selected through the progress API")
	var menu := MENU.instantiate() as Control
	root.add_child(menu)
	current_scene = menu
	await process_frame
	_check(not menu.play_buttons[0].disabled and menu.play_buttons[1].disabled and menu.play_buttons[2].disabled and menu.play_buttons[3].disabled, "Level picker enforces initial locks")
	_check(menu.play_buttons[0].has_focus(), "The playable card receives keyboard and gamepad focus")
	menu.start_level(2)
	_check(not menu.starting, "Calling a locked card cannot bypass progression")
	await _capture("stage3-level-select-fresh.png")
	var accept := InputEventJoypadButton.new()
	accept.button_index = JOY_BUTTON_A
	accept.pressed = true
	_check(InputMap.event_is_action(accept, "ui_accept"), "Gamepad A is explicitly mapped to menu acceptance")
	Input.parse_input_event(accept)
	await _wait(2)
	accept = InputEventJoypadButton.new()
	accept.button_index = JOY_BUTTON_A
	Input.parse_input_event(accept)
	await _wait(2)
	# Headless windows do not always dispatch real device events through GUI focus.
	if is_instance_valid(menu) and current_scene == menu and not menu.starting:
		menu.play_buttons[0].pressed.emit()
	await _wait_for_game()
	_check(game.level_id == 1 and game.player.health == 3, "Selecting level one starts the correct map with three hearts")
	var previous_speed := 0.0
	var previous_count := 0
	for id in range(1, LevelCatalog.COUNT + 1):
		_freeze_enemies()
		_check_map(id)
		var chicken := game.gameplay.get_node("Chickens").get_child(0) as EnemyChicken
		_check(chicken.chase_speed > previous_speed and game.total_chickens > previous_count, "Enemy speed and count increase in level %d" % id)
		previous_speed = chicken.chase_speed
		previous_count = game.total_chickens
		if id == 2:
			_check(game.player.health == 2, "Level two receives level one's two surviving hearts")
			game.player.take_damage(game.player.global_position, 2)
			_check(game.phase == game.Phase.DEAD, "Death works after a carried-heart transition")
			game.hud.retry_button.pressed.emit()
			await _wait_for_game()
			_freeze_enemies()
			_check(game.level_id == 2 and game.player.health == 3, "Retry stays on level two and restores three hearts")
			_check(game.eggs == 0 and game.total_chickens == 7, "Retry restores the selected map's inventory and enemies")
		if id == 3:
			_check(game.player.health == 1, "Level three receives level two's one surviving heart")
			_check(chicken.max_health == 3, "Bramble Watch chickens require three hits")
		await _capture_map(id)
		if id < 3:
			game.player.take_damage(game.player.global_position, id)
		await _complete_current_map()
		_check(game.phase == game.Phase.COMPLETE, "Level %d can be completed with its own key and exit" % id)
		_check(progress.is_completed(id), "Completion records level %d" % id)
		_check(not progress.get_record(id).get("runs", []).is_empty(), "Level %d stores a ranked clear" % id)
		await _capture("stage3-results-%d.png" % id)
		if id < LevelCatalog.COUNT:
			_check(progress.is_unlocked(id + 1) and game.hud.next_button.visible, "Completion unlocks the next map")
			game.hud.next_button.pressed.emit()
			await _wait_for_game()
	_check(not game.hud.next_button.visible, "The final result never offers a nonexistent fifth map")
	_check(game.hud.get_node("Screen/ResultOverlay/Center/Panel/Margin/Rows/Heading").text == "ALL MEADOWS CLEARED", "The fourth exit shows the campaign victory screen")
	# Fill the in-memory leaderboard to exercise its full-height menu layout.
	for index in 9:
		progress.record_completion(1, _summary(30.0 + index, index))
	game.hud.menu_button.pressed.emit()
	await _wait(8)
	menu = current_scene as Control
	_check(menu != null and menu.has_node("RecordsOverlay"), "Result menu returns to the level picker")
	_check(not menu.play_buttons[3].disabled and not menu.records_buttons[3].disabled, "Cleared campaign exposes every map and its records")
	await _capture("stage3-level-select-cleared.png")
	menu.records_buttons[0].pressed.emit()
	_check(menu.records_overlay.visible, "TOP 10 opens the selected map's saved rankings")
	_check(menu.get_node("RecordsOverlay/Center/Panel/Margin/Rows/Records").text.get_slice_count("\n") == 11, "The ranking overlay displays all ten runs plus its heading")
	await _capture("stage3-top10.png")
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	Input.parse_input_event(cancel)
	await _wait(2)
	_check(not menu.records_overlay.visible, "Cancel closes rankings and restores menu focus")
	Input.action_release("ui_cancel")
	menu.play_buttons[1].pressed.emit()
	await _wait_for_game()
	_check(game.level_id == 2 and game.player.health == 3, "Selecting an unlocked map starts a fresh three-heart attempt")
	var clears_before := int(progress.get_record(2)["clears"])
	var back := InputEventAction.new()
	back.action = &"level_select"
	back.pressed = true
	Input.parse_input_event(back)
	await _wait(8)
	_check(current_scene == game and game.phase == game.Phase.PAUSED and int(progress.get_record(2)["clears"]) == clears_before, "Esc pauses the unfinished attempt without creating a record")
	Input.action_release("level_select")
	_test_disk_saves()
	print("Stage 3 checks: %d passed, %d failed." % [checks - failures, failures])
	current_scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)


func _check_map(id: int) -> void:
	var level: GameLevel = game.level
	var info := LevelCatalog.get_level(id)
	_check(level.level_number == id and level.level_title == info["title"], "Map metadata matches the campaign entry %d" % id)
	_check(game.total_eggs == info["eggs"] and game.total_chickens == info["chickens"], "Level %d has the configured egg and enemy counts" % id)
	_check(level.world_bounds.size.x > 640 and level.world_bounds.size.y > 360, "Level %d is larger than a screen" % id)
	var accessible := true
	for pickup in game.gameplay.get_node("Pickups").get_children():
		var cell := Vector2i((level.to_local(pickup.global_position) / 16.0).floor())
		accessible = accessible and not level.navigation.is_point_solid(cell) and not level.find_path(game.player.global_position, pickup.global_position).is_empty()
	_check(accessible, "Every egg and the key are unobstructed and reachable in level %d" % id)
	_check(not level.find_path(game.player.global_position, game.exit.global_position).is_empty(), "The exit is reachable in level %d" % id)
	var open: Dictionary = {}
	for y in level.navigation.region.size.y:
		for x in level.navigation.region.size.x:
			var cell := Vector2i(x, y)
			if not level.navigation.is_point_solid(cell):
				open[cell] = true
	var start := Vector2i((level.to_local(game.player.global_position) / 16.0).floor())
	var queue: Array[Vector2i] = [start]
	var reached: Dictionary = {start: true}
	var index := 0
	while index < queue.size():
		var cell := queue[index]
		index += 1
		for offset in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var candidate: Vector2i = cell + offset
			if open.has(candidate) and not reached.has(candidate):
				reached[candidate] = true
				queue.append(candidate)
	_check(open.size() == reached.size(), "All %d open navigation cells connect in level %d" % [open.size(), id])
	var clear_homes := true
	for chicken in game.gameplay.get_node("Chickens").get_children():
		var cell := Vector2i((level.to_local(chicken.home) / 16.0).floor())
		clear_homes = clear_homes and not level.navigation.is_point_solid(cell)
	_check(clear_homes, "Every chicken nest is on clear ground in level %d" % id)


func _complete_current_map() -> void:
	var key_position := Vector2.ZERO
	for pickup in game.gameplay.get_node("Pickups").get_children():
		if pickup.kind == MeadowPickup.Kind.KEY:
			key_position = pickup.global_position
	game.player.place_at(key_position)
	await _wait(4)
	if game.hud.instruction_overlay.visible:
		game.hud.ok_button.pressed.emit()
		await game.hud.instructions_acknowledged
		_freeze_enemies()
	game.player.place_at(game.exit.global_position)
	await _wait(4)
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = true
	Input.parse_input_event(event)
	await _wait(2)
	Input.action_release("interact")


func _wait_for_game() -> void:
	await _wait(8)
	game = current_scene as Node2D
	if game == null:
		push_error("Expected a game scene after menu/transition input.")
		quit(1)
		return
	if game.phase == game.Phase.LOADING:
		await game.ready_for_play
	if game.hud.instruction_overlay.visible:
		game.hud.ok_button.pressed.emit()
		await game.hud.instructions_acknowledged


func _freeze_enemies() -> void:
	for chicken in game.gameplay.get_node("Chickens").get_children():
		chicken.active = false


func _wait(frames: int) -> void:
	for index in frames:
		await physics_frame
	await process_frame


func _test_disk_saves() -> void:
	var folder := OS.get_environment("LOCALAPPDATA").path_join("Temp/opencode/meadows-save-test-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(folder)
	var store := ProgressStore.new()
	store.save_path = folder.path_join("progress.json")
	root.add_child(store)
	_check(store.unlocked_level == 1, "Missing save files start safely at level one")
	_check(store.record_completion(1, _summary(45.0, 20)), "A completed level saves successfully to an isolated file")
	store.settings = {"music_volume": 0.35, "sfx_volume": 0.7}
	for index in 12:
		store.record_completion(1, _summary(30.0 - index, index))
	var record := store.get_record(1)
	_check(record["clears"] == 13 and record["runs"].size() == 10, "Save stores all clear counts but only ten ranked runs")
	_check(is_equal_approx(record["best_time"], 19.0) and record["best_eggs"] == 20, "Best time and most eggs are tracked independently")
	_check(record["runs"][0]["time"] < record["runs"][9]["time"], "Ranked times are sorted fastest first")
	var loaded := ProgressStore.new()
	loaded.save_path = store.save_path
	root.add_child(loaded)
	_check(loaded.unlocked_level == 2 and loaded.get_record(1)["clears"] == 13, "Unlocks and records survive a new store instance")
	_check(is_equal_approx(loaded.settings["music_volume"], 0.35) and is_equal_approx(loaded.settings["sfx_volume"], 0.7), "The save schema preserves volume settings for the settings screen")
	var backup_before := FileAccess.get_file_as_string(store.save_path + ".bak")
	_write_text(store.save_path, "{broken save")
	_check(loaded.load_progress() and not loaded.get_record(1).is_empty(), "A corrupt primary save recovers from the backup")
	_check(not loaded.last_notice.is_empty(), "Backup recovery is reported without crashing")
	_check(loaded.record_completion(2, _summary(80.0, 18)) and loaded.unlocked_level == 3, "Recovered progress can save and unlock the third map")
	_check(FileAccess.get_file_as_string(store.save_path + ".bak") == backup_before, "Recovery does not overwrite a good backup with corrupt data")
	var malformed_path := folder.path_join("malformed.json")
	_write_text(malformed_path, "[]")
	loaded.save_path = malformed_path
	_check(not loaded.load_progress() and loaded.unlocked_level == 1, "An invalid save without a backup falls back safely")
	_check(FileAccess.get_file_as_string(malformed_path) == "[]", "Loading invalid data never deletes or overwrites the original file")
	_write_text(malformed_path, JSON.stringify({"version": 1, "unlocked_level": 100000, "records": {"1": {"clears": "invalid", "best_eggs": {}, "runs": [null, {}, {"time": "bad"}, _summary(9.0, 999)]}}, "settings": {"music_volume": "invalid", "sfx_volume": -50}}))
	_check(loaded.load_progress() and loaded.unlocked_level == LevelCatalog.COUNT, "Malformed fields are validated and bounded")
	_check(loaded.get_record(1)["best_eggs"] == 20 and loaded.settings["sfx_volume"] == 0.0, "Invalid record totals and settings cannot escape their valid ranges")
	var blocked := folder.path_join("directory_not_file")
	DirAccess.make_dir_recursive_absolute(blocked)
	loaded.save_path = blocked
	_check(not loaded.save_progress() and not loaded.last_notice.is_empty(), "An unwritable save destination reports failure without crashing")
	store.free()
	loaded.free()
	print("Save tests used only: " + folder)


func _summary(seconds: float, eggs: int) -> Dictionary:
	return {"time": seconds, "eggs": eggs, "chickens": 2, "hearts": 2}


func _write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func _capture_map(id: int) -> void:
	if capture_folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	var camera: Camera2D = game.player.camera
	var bounds: Rect2i = game.level.world_bounds
	var old_zoom := camera.zoom
	var old_position: Vector2 = game.player.global_position
	camera.limit_left = -10000
	camera.limit_top = -10000
	camera.limit_right = 10000
	camera.limit_bottom = 10000
	camera.zoom = Vector2.ONE * minf(600.0 / bounds.size.x, 328.0 / bounds.size.y)
	game.hud.hide()
	game.player.place_at(Vector2(bounds.size) * 0.5)
	await _wait(2)
	await _capture("stage3-map-%d.png" % id)
	game.hud.show()
	camera.zoom = old_zoom
	game.player.set_camera_bounds(bounds)
	game.player.place_at(old_position)
	await _wait(2)


func _capture(filename: String) -> void:
	if capture_folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(capture_folder)
	await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(capture_folder.path_join(filename)) == OK, "Saved preview: " + filename)
