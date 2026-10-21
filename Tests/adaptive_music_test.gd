extends SceneTree
## Health-driven tempo, smooth transitions, pause/resume, and attempt boundaries.
## Progress stays in memory; safe with both headless and real audio backends.

const MAIN = preload("res://Scenes/Main.tscn")

var game: Node2D
var audio: GameAudioController
var progress: ProgressStore
var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	progress = ProgressStore.install_test_store(self)
	game = MAIN.instantiate()
	root.add_child(game)
	current_scene = game
	await game.ready_for_play
	audio = game.audio
	var transport_id := audio.music.get_instance_id()
	var original_music_volume := audio.music.volume_db
	var original_bus_volume := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
	_check(_speed_is(1.0) and is_equal_approx(audio.target_music_speed, 1.0), "Three-heart attempts start at normal music speed")
	_check(not audio.gameplay_active, "Initial instructions remain silent")
	await _acknowledge()
	_check(audio.gameplay_active and audio.music_start_count == 1, "Acknowledgement starts a single music transport")
	if AudioServer.get_driver_name() != "Dummy":
		_check(audio.music.playing, "The real backend is playing the adaptive track")
	var calls := (game.gameplay.get_node("Chickens").get_child(0) as EnemyChicken).cluck
	var original_call_pitch := calls.pitch_scale
	_check(game.player.take_damage(game.player.global_position + Vector2.RIGHT), "Real player damage triggers the music update")
	_check(is_equal_approx(audio.target_music_speed, 1.10), "Two hearts target ten percent faster music")
	_check(_speed_is(1.0), "Damage changes the target without an abrupt pitch jump")
	await _wait(24)
	_check(audio.music.pitch_scale > 1.0 and audio.music.pitch_scale < 1.10, "The tempo ramps gradually over time")
	game.toggle_pause_menu()
	var paused_speed := audio.music.pitch_scale
	var paused_position := audio.music.get_playback_position()
	await _wait(90)
	_check(_speed_is(paused_speed), "The tempo transition freezes in the pause menu")
	_check(not audio.gameplay_active and absf(audio.music.get_playback_position() - paused_position) < 0.15,
		"Paused adaptive music does not advance its transport")
	game.open_audio_settings()
	await _wait(30)
	_check(_speed_is(paused_speed), "Opening nested settings does not advance the tempo blend")
	game.hud.settings_panel.close()
	game.open_pause_levels()
	await _wait(30)
	_check(_speed_is(paused_speed), "Browsing levels leaves the same tempo transition paused")
	game.close_pause_levels()
	game.resume_from_pause()
	_check(_speed_is(paused_speed) and audio.gameplay_active, "Resume continues from the paused music speed")
	await _wait(90)
	_check(_speed_is(1.10), "The two-heart transition settles at exactly 1.10x")
	game.player.invulnerability_left = 0.0
	_check(game.player.take_damage(game.player.global_position + Vector2.RIGHT), "A second hit lowers the player to one heart")
	_check(is_equal_approx(audio.target_music_speed, 1.20) and _speed_is(1.10), "One heart targets 1.20x without jumping immediately")
	await _wait(90)
	_check(_speed_is(1.20), "One-heart music settles at twenty percent faster")
	_check(is_equal_approx(audio.music.volume_db, original_music_volume) and is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), original_bus_volume),
		"Adaptive intensity does not change the player's music volume")
	_check(is_equal_approx(calls.pitch_scale, original_call_pitch), "Music tempo does not change chicken sound pitch")
	_check(audio.music.get_instance_id() == transport_id and audio.music_start_count == 1, "Health changes reuse the same recording without restarting or layering tracks")
	game._show_instructions("Take the key to the coop.", false)
	await _wait(60)
	_check(_speed_is(1.20) and not audio.gameplay_active, "Instruction cards pause urgent music too")
	await _acknowledge()
	game.player.invulnerability_left = 0.0
	game.player.take_damage(game.player.global_position + Vector2.RIGHT)
	await _wait(10)
	_check(game.phase == game.Phase.DEAD and not audio.gameplay_active, "Death stops gameplay music rather than speeding it up further")
	_check(_speed_is(1.20), "Zero hearts never produce an unsafe or out-of-range tempo")
	game.request_restart()
	await _wait_for_game()
	_check(game.player.health == 3 and _speed_is(1.0) and is_equal_approx(audio.target_music_speed, 1.0), "Retry resets music intensity to normal before gameplay starts")
	_check(game.phase == game.Phase.INSTRUCTIONS and not audio.gameplay_active, "Retry music remains paused behind instructions")
	await _acknowledge()
	_check(audio.music.get_instance_id() == transport_id and audio.music_start_count == 1, "Retry changes intensity without restarting the persistent track")
	game.player.take_damage(game.player.global_position + Vector2.RIGHT)
	await _wait(90)
	game.has_key = true
	game.exit.nearby_player = game.player
	game._on_exit_activated()
	_check(game.phase == game.Phase.COMPLETE and not audio.gameplay_active, "Successful results pause the adaptive track")
	game.request_next_level()
	await _wait_for_game()
	_check(game.level_id == 2 and game.player.health == 2, "Next level carries the surviving two hearts")
	_check(_speed_is(1.10) and is_equal_approx(audio.target_music_speed, 1.10), "The next level starts at the intensity matching its carried hearts")
	await _acknowledge()
	game.request_level_select()
	await _wait(10)
	_check(current_scene is Control and not audio.gameplay_active, "The main picker keeps adaptive music paused")
	current_scene.play_buttons[0].pressed.emit()
	await _wait_for_game()
	_check(game.player.health == 3 and _speed_is(1.0), "Starting fresh from level selection clears the previous danger intensity")
	await _acknowledge()
	# Future healing must reduce intensity smoothly too, not only retries.
	game.player.reset_health(1)
	await _wait(150)
	_check(_speed_is(1.20), "Health signals also support a direct one-heart state")
	game.player.reset_health(3)
	_check(_speed_is(1.20) and is_equal_approx(audio.target_music_speed, 1.0), "Restoring health begins a smooth return to normal")
	await _wait(60)
	_check(audio.music.pitch_scale > 1.0 and audio.music.pitch_scale < 1.20, "Recovery eases downward instead of abruptly changing pitch")
	await _wait(90)
	_check(_speed_is(1.0), "Recovered health eventually restores normal music speed")
	_check(audio.music_start_count == 1, "All campaign and health transitions use just one music transport")
	print("Adaptive music checks: %d passed, %d failed." % [checks - failures, failures])
	game.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)


func _acknowledge() -> void:
	game.hud.ok_button.pressed.emit()
	await game.hud.instructions_acknowledged
	# Keep damage/tempo checks deterministic without free-running nearby enemies.
	for bird in game.gameplay.get_node("Chickens").get_children():
		bird.active = false


func _wait_for_game() -> void:
	await _wait(10)
	game = current_scene as Node2D
	if game.phase == game.Phase.LOADING:
		await game.ready_for_play


func _speed_is(speed: float) -> bool:
	return is_equal_approx(audio.music.pitch_scale, speed)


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
