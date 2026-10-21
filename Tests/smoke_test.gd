extends SceneTree
## Run with --headless --path . --script Tests/smoke_test.gd
## For rendered previews, omit --headless and append -- --capture-dir=<folder>.

const MAIN_SCENE = preload("res://Scenes/Main.tscn")

var game: Node2D
var player: CatPlayer
var failures: int = 0
var checks: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	ProgressStore.install_test_store(self)
	game = MAIN_SCENE.instantiate() as Node2D
	root.add_child(game)
	current_scene = game
	player = game.get_node("Player") as CatPlayer
	await game.ready_for_play
	game.hud.ok_button.pressed.emit()
	await game.hud.instructions_acknowledged
	# Isolate geometry/controller regression checks from the new combat loop.
	for chicken in game.get_node("Level01/Gameplay/Chickens").get_children():
		chicken.active = false
	await _settle()
	var spawn := player.global_position
	_check(spawn.is_equal_approx(Vector2(168, 536)), "Cat starts at the clearing marker")
	_check(player.animated_sprite.animation == &"idle_down", "Idle animation is ready")
	_check(player.camera.limit_right == 1024 and player.camera.limit_bottom == 704,
		"Camera limits match the large map")
	_check(player.camera.zoom.is_equal_approx(Vector2(1.5, 1.5)), "Camera is moderately zoomed out")
	_check(ProjectSettings.get_setting("display/window/size/mode") == Window.MODE_MAXIMIZED,
		"The game starts maximized without changing camera zoom")
	if DisplayServer.get_name() != "headless":
		_check(root.mode == Window.MODE_MAXIMIZED, "The actual game window is maximized")
	_check(not player.camera.position_smoothing_enabled, "Camera follow has no easing trail")
	_check(player.camera.process_callback == Camera2D.CAMERA2D_PROCESS_PHYSICS,
		"Camera follows in the same update loop as movement")
	_check(ProjectSettings.get_setting("display/window/stretch/mode") == "canvas_items",
		"Pixel art is rendered at window resolution before scaling")
	_check(player.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "The cat keeps sharp nearest-neighbor filtering")
	for direction in ["down", "up", "left", "right"]:
		_check(is_equal_approx(player.animated_sprite.sprite_frames.get_animation_speed("walk_" + direction), 10.0),
			"Walking animation has a snappier cadence: " + direction)
	_check(player.animated_sprite.sprite_frames.get_animation_names().size() == 8,
		"Four walking and four idle animations are available")
	_check(InputMap.action_get_events("move_left").size() == 3,
		"Keyboard, arrows, and gamepad movement are mapped")
	await _capture_previews()

	await _place(spawn)
	await _move([&"move_right"], 30)
	var cardinal_distance := player.global_position.distance_to(spawn)
	_check(cardinal_distance > 30.0 and cardinal_distance < 45.0, "WASD moves the cat")
	_check(player.facing == &"right", "Movement updates the cat's facing")
	_check(player.animated_sprite.animation == &"idle_right", "Stopping uses the matching idle")
	await _place(spawn)
	await _move([&"move_right", &"move_up"], 30)
	var diagonal_distance := player.global_position.distance_to(spawn)
	_check(absf(diagonal_distance - cardinal_distance) < 2.0,
		"Diagonal movement is not faster than straight movement")
	await _place(Vector2(424, 376))
	await _move([&"move_right"], 8)
	_check(player.camera.get_screen_center_position().distance_to(player.global_position) < 1.0,
		"The camera stays with the cat rather than catching up after stopping")

	await _place(Vector2(600, 328))
	await _move([&"move_right"], 30)
	_check(player.global_position.x < 605.0, "The river blocks the cat away from the bridge")
	await _place(Vector2(584, 376))
	await _move([&"move_right"], 90)
	_check(player.global_position.x > 668.0, "The wooden bridge crosses the river")
	_check(absf(player.global_position.y - 376.0) < 1.0, "The bridge does not push the cat sideways")

	await _place(Vector2(200, 104))
	await _move([&"move_down"], 30)
	_check(player.global_position.y < 116.0, "Orchard fencing is solid")
	await _place(Vector2(200, 312))
	await _move([&"move_up"], 60)
	_check(player.global_position.y < 270.0, "The orchard gate remains passable")
	await _place(Vector2(132, 168))
	await _move([&"move_right"], 30)
	_check(player.global_position.x < 144.0, "Tree trunks are solid")
	await _place(Vector2(56, 536))
	await _move([&"move_left"], 60)
	_check(player.global_position.x >= 36.0, "The coastline prevents leaving the map")

	await _place(Vector2(56, 56))
	var camera_center := player.camera.get_screen_center_position()
	var half_view := Vector2(640, 360) / player.camera.zoom * 0.5
	_check(camera_center.x >= half_view.x - 1.0 and camera_center.y >= half_view.y - 1.0,
		"The camera does not reveal space beyond the upper map edges")
	await _place(Vector2(968, 648))
	camera_center = player.camera.get_screen_center_position()
	_check(camera_center.x <= 1024.0 - half_view.x + 1.0 and camera_center.y <= 704.0 - half_view.y + 1.0,
		"The camera does not reveal space beyond the lower map edges")

	game.reset_player()
	await _settle()
	_check(player.global_position.is_equal_approx(spawn), "Spawn placement returns the cat to the clearing")
	_check_map_connectivity()

	print("Stage 1 checks: %d passed, %d failed." % [checks - failures, failures])
	game.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)


func _move(actions: Array[StringName], frame_count: int) -> void:
	for action in actions:
		Input.action_press(action)
	for index in frame_count:
		await physics_frame
	for action in actions:
		Input.action_release(action)
	await _settle()


func _place(position: Vector2) -> void:
	player.place_at(position)
	await _settle()


func _settle() -> void:
	await physics_frame
	await physics_frame
	await process_frame


func _check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func _check_map_connectivity() -> void:
	# Sample the actual colliders with the same foot radius as the player.
	var query := PhysicsShapeQueryParameters2D.new()
	var feet := CircleShape2D.new()
	feet.radius = 4.0
	query.shape = feet
	query.collision_mask = 1
	var space := player.get_world_2d().direct_space_state
	var walkable: Dictionary = {}
	for y in 44:
		for x in 64:
			var cell := Vector2i(x, y)
			query.transform = Transform2D(0.0, Vector2(cell * 16) + Vector2(8, 8))
			if space.intersect_shape(query, 1).is_empty():
				walkable[cell] = true
	var queue: Array[Vector2i] = [Vector2i(10, 33)]
	var reached: Dictionary = {Vector2i(10, 33): true}
	var index := 0
	while index < queue.size():
		var cell := queue[index]
		index += 1
		for direction in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + direction
			if walkable.has(next) and not reached.has(next):
				reached[next] = true
				queue.append(next)
	_check(walkable.size() > 1500, "The map has a substantial explorable area")
	_check(reached.has(Vector2i(54, 10)), "The future exit is reachable from the spawn")
	_check(reached.has(Vector2i(12, 12)), "The orchard is reachable from the spawn")
	_check(reached.size() == walkable.size(), "All open tile centers connect to the spawn")
	print("Map connectivity: %d / %d open tile centers reachable." % [reached.size(), walkable.size()])


func _capture_previews() -> void:
	var folder := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			folder = argument.trim_prefix("--capture-dir=")
	if folder.is_empty():
		return
	if DisplayServer.get_name() == "headless":
		_check(false, "Rendered previews require running without --headless")
		return
	DirAccess.make_dir_recursive_absolute(folder)
	await _save_preview(folder.path_join("stage1-spawn.png"))
	await _place(Vector2(632, 376))
	await _save_preview(folder.path_join("stage1-bridge.png"))
	var camera := player.camera
	var original_zoom := camera.zoom
	var original_smoothing := camera.position_smoothing_enabled
	camera.position_smoothing_enabled = false
	camera.limit_left = -10000
	camera.limit_top = -10000
	camera.limit_right = 10000
	camera.limit_bottom = 10000
	camera.zoom = Vector2(0.48, 0.48)
	game.get_node("HUD").hide()
	await _place(Vector2(512, 352))
	await _save_preview(folder.path_join("stage1-map.png"))
	game.get_node("HUD").show()
	camera.zoom = original_zoom
	camera.position_smoothing_enabled = original_smoothing
	player.set_camera_bounds(Rect2i(0, 0, 1024, 704))
	await _place(Vector2(168, 536))


func _save_preview(path: String) -> void:
	for index in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(path)
	_check(result == OK, "Saved preview: " + path.get_file())
