extends SceneTree
## Mixer, positional cues, persistent music transport, modal settings, and saves.
## Uses only an isolated save file; never changes the player's real saved volumes.

const MAIN = preload("res://Scenes/Main.tscn")
const MENU = preload("res://Scenes/UI/LevelSelect.tscn")

var progress: ProgressStore
var audio: GameAudioController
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
	var folder := OS.get_environment("LOCALAPPDATA").path_join("Temp/opencode/meadows-audio-test-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(folder)
	progress.save_path = folder.path_join("audio-settings.json")
	progress.writes_enabled = true
	var menu := MENU.instantiate() as Control
	root.add_child(menu)
	current_scene = menu
	await _wait(2)
	audio = GameAudioController.get_or_create(self)
	var transport_id := audio.music.get_instance_id()
	_check(not audio.music_started and not audio.music.playing, "Background music is silent in the initial menu")
	_check((audio.music.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "The background track is imported as a loop")
	_check(audio.music.stream.get_length() > 100.0, "The supplied full background recording is loaded")
	for name in [&"Master", &"Music", &"SFX", &"ChickenCalls", &"ChickenDeaths"]:
		_check(AudioServer.get_bus_index(name) >= 0, "Mixer category exists: " + String(name))
	_check(AudioServer.get_bus_send(AudioServer.get_bus_index("ChickenCalls")) == &"SFX", "Chicken calls route through the SFX group")
	_check(AudioServer.get_bus_send(AudioServer.get_bus_index("ChickenDeaths")) == &"SFX", "Chicken deaths route through the SFX group")
	_check(AudioServer.get_bus_effect_count(0) > 0, "The master mix has peak protection")
	menu.get_node("SettingsButton").pressed.emit()
	await _wait(2)
	var panel: AudioSettingsPanel = menu.settings_panel
	_check(panel.visible and panel.sliders.size() == 5, "Menu settings expose master, music, SFX, calls, and deaths")
	_check((panel.sliders["master_volume"] as HSlider).has_focus(), "Settings support keyboard/gamepad focus")
	menu.start_level(1)
	_check(not menu.starting, "A map cannot start behind the settings modal")
	_set_slider(panel, "music_volume", 60)
	_set_slider(panel, "chicken_volume", 35)
	_set_slider(panel, "chicken_death_volume", 85)
	_check(_bus_is("Music", 0.6), "Music volume applies immediately")
	_check(_bus_is("ChickenCalls", 0.35) and _bus_is("ChickenDeaths", 0.85), "Calls and deaths have independent volumes")
	_set_slider(panel, "chicken_volume", 0)
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("ChickenCalls")), "Zero percent mutes chicken calls completely")
	_check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("ChickenDeaths")), "Muting calls does not mute the death cue")
	_set_slider(panel, "chicken_volume", 80)
	_check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("ChickenCalls")), "Raising a muted volume unmutes its category")
	_set_slider(panel, "sfx_volume", 0)
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "The overall SFX control mutes both effect categories")
	_set_slider(panel, "sfx_volume", 100)
	var master := panel.sliders["master_volume"] as HSlider
	var before_click := master.value
	var point := master.get_global_transform_with_canvas() * (master.size * 0.5)
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = point
		click.global_position = point
		click.pressed = pressed
		root.push_input(click, true)
	_check(not is_equal_approx(before_click, master.value), "A real GUI mouse click changes a volume slider")
	_check(is_equal_approx(progress.settings["master_volume"], master.value / 100.0), "Slider clicks update saved-setting values live")
	var before_arrow := master.value
	await _action("ui_right")
	_check(master.value > before_arrow, "Keyboard/gamepad navigation adjusts the focused slider")
	await _capture("audio-settings-menu.png")
	panel.close_button.pressed.emit()
	_check(not panel.visible and FileAccess.file_exists(progress.save_path), "Closing settings writes the save file")
	var loaded := ProgressStore.new()
	loaded.save_path = progress.save_path
	root.add_child(loaded)
	var all_saved := true
	for key in ProgressStore.DEFAULT_SETTINGS:
		all_saved = all_saved and is_equal_approx(float(loaded.settings[key]), float(progress.settings[key]))
	_check(all_saved and loaded.unlocked_level == 1, "Every category survives reload without changing map unlocks")
	loaded.free()
	_check(not progress.set_volume("unknown", 0.5) and not progress.set_volume("music_volume", INF), "Invalid volume keys and nonfinite values are rejected")
	var f1 := InputEventKey.new()
	f1.physical_keycode = KEY_F1
	_check(InputMap.event_is_action(f1, "audio_settings"), "F1 is mapped to audio settings")
	await _action("audio_settings")
	_check(panel.visible, "The settings hotkey also works from the menu")
	await _action("ui_cancel")
	_check(not panel.visible, "Cancel closes and saves the settings panel")
	menu.play_buttons[0].pressed.emit()
	await _wait_for_game()
	_check(game.phase == game.Phase.INSTRUCTIONS and _music_paused(), "Entering a map waits silently for the instruction acknowledgement")
	_check(game.player.get_node("AudioListener2D").is_current(), "Positional audio listens from the cat")
	game.player.place_at(Vector2(56, 536))
	await _wait(2)
	_check(game.player.get_node("AudioListener2D").global_position == game.player.global_position,
		"The listener stays on the cat even when the camera is clamped")
	game.reset_player()
	game.hud.ok_button.pressed.emit()
	await game.hud.instructions_acknowledged
	_check(audio.gameplay_active and audio.music_started and not audio.music.stream_paused, "Acknowledging instructions starts gameplay music")
	_check(audio.music_start_count == 1, "The music transport is started only once")
	if AudioServer.get_driver_name() != "Dummy":
		_check(audio.music.playing, "The real audio backend is playing the background track")
	for chicken in game.gameplay.get_node("Chickens").get_children():
		chicken.active = false
	var bird := game.gameplay.get_node("Chickens").get_child(0) as EnemyChicken
	_check(bird.cluck is AudioStreamPlayer2D and bird.cluck.bus == &"ChickenCalls", "Every bird carries a positional cluck player")
	_check(not (bird.cluck.stream as AudioStreamWAV).stereo, "Clucks are imported in mono for reliable spatial panning")
	_check((bird.cluck.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED, "Clucks are one-shot calls, not an endless chorus")
	_check(bird.cluck.max_distance == 160.0 and bird.cluck.attenuation > 1.0, "Clucks have short range and distance falloff")
	var previous_clucks := bird.clucks_triggered
	bird.cluck_wait = 0.0
	bird._tick_cluck(0.1, bird.cluck.max_distance + 1.0)
	_check(bird.clucks_triggered == previous_clucks, "An out-of-range bird does not begin a cluck")
	bird.global_position = game.player.global_position + Vector2(32, 0)
	bird.cluck_wait = 0.0
	bird._tick_cluck(0.1, 32.0)
	_check(bird.clucks_triggered == previous_clucks + 1, "A nearby bird emits its cluck")
	if AudioServer.get_driver_name() != "Dummy":
		_check(bird.cluck.playing, "The real audio backend plays nearby chicken calls")
	bird.cluck.stop()
	var death_position := bird.global_position
	bird.take_damage(99)
	bird.take_damage(1)
	await _wait(2)
	_check(not is_instance_valid(bird) and game.sound_effects.get_child_count() == 1, "A chicken kill creates exactly one surviving death cue")
	var death := game.sound_effects.get_child(0) as AudioStreamPlayer2D
	_check(death.stream.resource_path.ends_with("chicken_die.wav") and death.bus == &"ChickenDeaths", "The kill cue uses chicken_die.wav and its own volume category")
	_check(death.global_position.is_equal_approx(death_position) and death.get_parent() == game.sound_effects, "The death cue stays at the kill location instead of being freed with the bird")
	_check(not (death.stream as AudioStreamWAV).stereo, "Death effects also use mono positional audio")
	_check((death.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED, "The death recording cannot loop indefinitely")
	game.hud.settings_button.pressed.emit()
	_check(game.phase == game.Phase.SETTINGS and game.hud.settings_panel.visible, "The compact VOL button opens in-game settings")
	_check(_music_paused(), "Settings pause the music instead of stopping or restarting it")
	_check(not game.player.take_damage(game.player.global_position), "The cat cannot take damage while adjusting audio")
	_check(death.stream_paused or (AudioServer.get_driver_name() == "Dummy" and game.sound_effects.process_mode == Node.PROCESS_MODE_DISABLED), "Settings also pause in-progress spatial effects")
	var paused_time: float = game.elapsed_seconds
	var paused_position := audio.music.get_playback_position()
	await _wait(120)
	_check(is_equal_approx(paused_time, game.elapsed_seconds), "Changing settings does not count toward the level timer")
	_check(is_instance_valid(death), "Paused death cues do not expire behind the settings panel")
	_check(absf(audio.music.get_playback_position() - paused_position) < 0.15, "The paused music transport does not advance")
	await _action("restart_level")
	_check(not game.restarting and game == current_scene, "Retry input cannot leak through the settings modal")
	await _capture("audio-settings-in-game.png")
	game.hud.settings_panel.close_button.pressed.emit()
	_check(game.phase == game.Phase.PLAYING and not audio.music.stream_paused, "Closing settings resumes gameplay and music")
	_check(audio.music.get_instance_id() == transport_id and audio.music_start_count == 1, "Settings reuse the same transport without overlapping tracks")
	if AudioServer.get_driver_name() != "Dummy":
		_check(audio.music.playing and audio.music.get_playback_position() >= paused_position - 0.15, "The real backend resumes music from its previous position")
	await death.tree_exited
	_check(game.sound_effects.get_child_count() == 0, "A finished death cue cleans itself up")
	game._show_instructions("Audio settings can be opened safely while reading.")
	await _action("audio_settings")
	_check(game.phase == game.Phase.SETTINGS, "Audio settings are accessible while reading instructions")
	game.hud.settings_panel.close()
	_check(game.phase == game.Phase.INSTRUCTIONS and game.hud.instruction_overlay.visible and _music_paused(),
		"Closing settings restores an unacknowledged instruction card")
	game.hud.ok_button.pressed.emit()
	game.open_audio_settings()
	await game.hud.instructions_acknowledged
	_check(game.phase == game.Phase.SETTINGS and _music_paused(), "An instruction fade cannot resume music behind settings")
	game.hud.settings_panel.close()
	_check(game.phase == game.Phase.PLAYING, "Closing settings after the fade never leaves the game stuck")
	game.request_level_select()
	await _wait(8)
	menu = current_scene as Control
	_check(menu != null and _music_paused(), "Returning to level selection pauses background music")
	_check(get_nodes_in_group("chickens").is_empty(), "No chicken voices survive leaving their map")
	menu.play_buttons[0].pressed.emit()
	await _wait_for_game()
	game.hud.ok_button.pressed.emit()
	await game.hud.instructions_acknowledged
	_check(audio.music.get_instance_id() == transport_id and audio.music_start_count == 1, "Starting another map session resumes the existing music track")
	_test_legacy_settings(folder)
	print("Audio checks: %d passed, %d failed." % [checks - failures, failures])
	print("Audio save tests used only: " + folder)
	game.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)


func _test_legacy_settings(folder: String) -> void:
	var path := folder.path_join("legacy.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "unlocked_level": 2, "records": {}, "settings": {"music_volume": 0.23, "sfx_volume": 0.77}}))
	file.close()
	var legacy := ProgressStore.new()
	legacy.save_path = path
	root.add_child(legacy)
	_check(legacy.unlocked_level == 2 and is_equal_approx(legacy.settings["music_volume"], 0.23), "Older saves preserve existing unlocks and music volume")
	_check(is_equal_approx(legacy.settings["sfx_volume"], 0.77) and legacy.settings.has("chicken_volume") and legacy.settings.has("chicken_death_volume"), "Older saves receive the new independent effect controls safely")
	legacy.free()


func _set_slider(panel: AudioSettingsPanel, key: String, percent: float) -> void:
	(panel.sliders[key] as HSlider).value = percent


func _bus_is(name: String, value: float) -> bool:
	return absf(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(name))) - value) < 0.001


func _music_paused() -> bool:
	# Godot reports stream_paused=false when no playback exists (initial/Dummy mode).
	return not audio.gameplay_active and (not audio.music.playing or audio.music.stream_paused)


func _action(name: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = name
		event.pressed = pressed
		root.push_input(event, true)
		await _wait(1)


func _wait_for_game() -> void:
	await _wait(8)
	game = current_scene as Node2D
	if game == null:
		push_error("Expected a game after selecting a map.")
		quit(1)
		return
	if game.phase == game.Phase.LOADING:
		await game.ready_for_play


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
