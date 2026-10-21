extends SceneTree
## Four-map integration, moving/flickering lights, shadows, shaders, and old saves.
## Optional real-renderer previews: -- --capture-dir=<folder>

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
	_check(LevelCatalog.COUNT == 4, "The campaign contains four levels")
	_check(not progress.begin_level(4), "The night level cannot bypass normal campaign locks")
	_test_old_saves()
	progress.unlocked_level = 4
	progress.begin_level(4, 2)
	game = MAIN.instantiate()
	root.add_child(game)
	current_scene = game
	await game.ready_for_play
	var environment: Node2D = game.level.environment
	_check(game.level_id == 4 and game.level.nighttime, "Moonlit Hollow loads as a nighttime level")
	_check(game.player.health == 2 and is_equal_approx(game.audio.music.pitch_scale, 1.10), "Night transitions retain hearts and adaptive music intensity")
	_check(game.total_eggs == 32 and game.total_chickens == 12, "The harder map contains 32 optional eggs and 12 patrols")
	_check(game.level.world_bounds.size == Vector2i(1408, 928), "The night map is larger than Bramble Watch")
	_check(environment.darkness is CanvasModulate and environment.darkness.color.r < 0.25, "Blue ambient modulation darkens the world")
	_check(environment.fog is Polygon2D and environment.fog.material.shader.resource_path.ends_with("night_fog.gdshader"), "A dedicated drifting fog shader is present at night")
	_check(environment.water_material.shader.resource_path.ends_with("water_shimmer.gdshader"), "Water has a real shimmer shader")
	_check(game.level.get_node("WaterBackground").material == environment.water_material and game.level.get_node("WaterCollisions").material == environment.water_material, "Both water layers share the same synchronized shimmer")
	_check(environment.torches.size() == 21, "Animated torches mark bridges, junctions, the key, and the exit")
	_check(environment.shadow_count > 80, "Trees, rocks, fences, and the coop have actual light occluders")
	var lantern: Node2D = environment.carried_torch
	_check(lantern.get_parent() == game.player and lantern.get_node("Light").shadow_enabled, "The cat carries a shadow-casting light source")
	var light: PointLight2D = lantern.get_node("Light")
	var bird := game.gameplay.get_node("Chickens").get_child(0) as EnemyChicken
	_check(bird.chase_speed == 72.0 and bird.max_health == 3 and bird.detection_radius < light.texture.get_width() * light.texture_scale * 0.5,
		"Night patrols are faster but detectable within the lantern's light radius")
	var torch: Node2D = environment.torches[0]
	var flame: AnimatedSprite2D = torch.get_node("Flame")
	_check(flame.sprite_frames.get_frame_count("burn") == 4, "torch_anim.png supplies all four animation frames")
	_check((flame.sprite_frames.get_frame_texture("burn", 0) as AtlasTexture).atlas.resource_path.ends_with("torch_anim.png"), "The new torch artwork is actually used")
	_check(not environment.active and not flame.is_playing(), "Instructions pause world effects and flame animation")
	game.hud.ok_button.pressed.emit()
	await game.hud.instructions_acknowledged
	_freeze_enemies()
	var old_elapsed: float = environment.elapsed
	var old_energy: float = torch.get_node("Light").energy
	await _wait(24)
	_check(environment.elapsed > old_elapsed, "Water and fog use an advancing gameplay clock")
	_check(not is_equal_approx(torch.get_node("Light").energy, old_energy), "Torch lighting varies over time, not only between locations")
	_check(flame.is_playing(), "Torch flames animate during gameplay")
	var old_lantern_position := lantern.global_position
	game.player.place_at(game.player.global_position + Vector2(32, 0))
	await _wait(2)
	_check(lantern.global_position.distance_to(old_lantern_position) > 20.0, "The carried light moves with the cat")
	game.player.facing = &"left"
	await _wait(2)
	_check(lantern.position.x < 0.0, "The torch swaps hands visually when facing left")
	_check((environment.fog_material.get_shader_parameter("lantern_position") as Vector2).is_equal_approx(game.player.global_position), "Fog clears subtly around the moving lantern")
	game.player.facing = &"down"
	game.reset_player()
	await _wait(2)
	await _verify_rendered_shaders(environment)
	await _capture("night-spawn.png")
	game.player.place_at(Vector2(80 * 16 + 8, 31 * 16 + 8))
	await _wait(2)
	await _capture("night-bridge.png")
	game.toggle_pause_menu()
	var paused_elapsed: float = environment.elapsed
	var paused_energy: float = torch.get_node("Light").energy
	var paused_frame := flame.frame
	await _wait(60)
	_check(is_equal_approx(environment.elapsed, paused_elapsed) and is_equal_approx(torch.get_node("Light").energy, paused_energy) and flame.frame == paused_frame,
		"Pause freezes shader motion, light flicker, and flame frames")
	await _capture("night-pause.png")
	game.open_audio_settings()
	await _wait(5)
	_check(not environment.active and game.hud.settings_panel.visible, "Night lighting integrates with nested settings")
	game.hud.settings_panel.close()
	game.open_pause_levels()
	_check(game.hud.pause_levels.play_buttons.size() == 4 and game.hud.pause_levels.cards.columns == 2, "The paused level picker accommodates all four maps")
	game.hud.pause_levels.play_buttons[3].grab_focus()
	await _wait(3)
	_check(game.hud.pause_levels.get_node("Margin/Rows/Scroll").scroll_vertical > 0, "Gamepad focus scrolls the fourth level into view")
	await _capture("four-level-picker.png")
	game.close_pause_levels()
	game.resume_from_pause()
	_freeze_enemies()
	await _wait(2)
	_check(environment.elapsed > paused_elapsed and flame.is_playing(), "Resume restarts environmental motion without rebuilding the level")
	# The world-only fog cannot darken UI rendered on the HUD CanvasLayer.
	_check(game.hud is CanvasLayer and environment.fog.get_canvas() != game.hud.get_canvas(), "Fog and ambient darkness do not affect the HUD/menu canvas")
	game.request_restart()
	await _wait_for_game()
	_check(game.level_id == 4 and game.player.health == 3 and game.level.nighttime, "Retry preserves the night level but resets the attempt")
	_check(get_nodes_in_group("world_torches").size() == 21, "Retry does not leak duplicate torches")
	game.hud.ok_button.pressed.emit()
	await game.hud.instructions_acknowledged
	_freeze_enemies()
	game.has_key = true
	game.exit.nearby_player = game.player
	game._on_exit_activated()
	_check(progress.is_completed(4) and not game.hud.next_button.visible, "Night completion saves records without offering a fifth level")
	_check(game.hud.get_node("Screen/ResultOverlay/Center/Panel/Margin/Rows/Description").text.contains("4 keys"), "The victory message reflects the four-level campaign")
	await _capture("night-victory.png")
	game.request_level_select()
	await _wait(10)
	_check(get_nodes_in_group("world_torches").is_empty(), "Leaving night removes all torch instances")
	_check(current_scene is Control and current_scene.play_buttons.size() == 4, "The main menu exposes all four campaign cards")
	current_scene.play_buttons[0].pressed.emit()
	await _wait_for_game()
	environment = game.level.environment
	_check(not game.level.nighttime and environment.darkness == null and environment.fog == null, "Daytime levels have neither fog nor leftover night darkness")
	_check(environment.carried_torch == null and environment.torches.is_empty(), "Daytime levels do not inherit the carried torch or night lamps")
	_check(game.level.get_node("WaterBackground").material.shader.resource_path.ends_with("water_shimmer.gdshader"), "Daytime water also receives the shimmer shader")
	game.hud.ok_button.pressed.emit()
	await game.hud.instructions_acknowledged
	_freeze_enemies()
	game.player.place_at(Vector2(648, 312))
	await _wait(3)
	await _capture("day-water.png")
	print("Nighttime checks: %d passed, %d failed." % [checks - failures, failures])
	game.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)


func _test_old_saves() -> void:
	var folder := OS.get_environment("LOCALAPPDATA").path_join("Temp/opencode/meadows-night-save-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder.path_join("legacy.json")
	var data := {"version": 1, "unlocked_level": 3, "records": {"3": {"clears": 1, "runs": [{"time": 90.0, "eggs": 12, "hearts": 2}]}}, "settings": {"music_volume": 0.42}}
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	var store := ProgressStore.new()
	store.save_path = path
	root.add_child(store)
	_check(store.is_unlocked(4) and store.is_completed(3), "Existing saves that cleared Bramble Watch automatically unlock Moonlit Hollow")
	_check(store.get_record(3)["best_eggs"] == 12 and is_equal_approx(store.settings["music_volume"], 0.42), "Save migration preserves records and audio preferences")
	data["records"] = {}
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	store.load_progress()
	_check(not store.is_unlocked(4) and store.is_unlocked(3), "Merely unlocking level three does not unlock the night map")
	store.free()


func _verify_rendered_shaders(environment: Node2D) -> void:
	if DisplayServer.get_name() == "headless":
		return
	environment.set_active(false)
	environment.water_material.set_shader_parameter("elapsed", 0.0)
	environment.fog_material.set_shader_parameter("elapsed", 0.0)
	var before := await _rendered_image()
	environment.water_material.set_shader_parameter("elapsed", 3.0)
	var after := await _rendered_image()
	var changed_water := 0
	# Sample the visible western map-edge water, never the cat or a light source.
	var transform: Transform2D = game.level.get_global_transform_with_canvas()
	for y in range(752, 832, 4):
		for x in range(4, 28, 4):
			var point := Vector2i(transform * Vector2(x, y))
			if Rect2i(Vector2i.ZERO, before.get_size()).has_point(point) and _color_changed(before.get_pixelv(point), after.get_pixelv(point)):
				changed_water += 1
	_check(changed_water > 10, "Actual rendered water pixels shimmer over time")
	environment.fog_material.set_shader_parameter("elapsed", 30.0)
	var drifting := await _rendered_image()
	var changed_fog := 0
	for y in range(180, drifting.get_height() - 20, 12):
		for x in range(20, drifting.get_width() - 20, 12):
			if _color_changed(after.get_pixel(x, y), drifting.get_pixel(x, y)):
				changed_fog += 1
	_check(changed_fog > 200, "Actual rendered fog pixels drift independently of the water")
	environment.water_material.set_shader_parameter("elapsed", environment.elapsed)
	environment.fog_material.set_shader_parameter("elapsed", environment.elapsed)
	environment.set_active(true)


func _rendered_image() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _color_changed(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.005


func _freeze_enemies() -> void:
	for bird in game.gameplay.get_node("Chickens").get_children():
		bird.active = false


func _wait_for_game() -> void:
	await _wait(10)
	game = current_scene as Node2D
	if game.phase == game.Phase.LOADING:
		await game.ready_for_play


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
	_check(root.get_texture().get_image().save_png(capture_folder.path_join(filename)) == OK, "Saved preview: " + filename)


func _check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)
