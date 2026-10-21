class_name GameAudioController
extends Node
## Persistent music transport and mixer. Spatial effects remain in the game world.

const MUSIC_STREAM = preload("res://Assets/Audio/flowerbed_fields_background.wav")
const DEATH_STREAM = preload("res://Assets/Audio/chicken_die.wav")
const MUSIC_SPEED_BY_HEARTS := {1: 1.20, 2: 1.10, 3: 1.0}
# A full 3-to-1-heart change takes two seconds, without restarting the recording.
const MUSIC_SPEED_CHANGE_PER_SECOND := 0.10
const BUS_SETTINGS := {
	"master_volume": &"Master", "music_volume": &"Music", "sfx_volume": &"SFX",
	"chicken_volume": &"ChickenCalls", "chicken_death_volume": &"ChickenDeaths",
}

var progress: ProgressStore
var music: AudioStreamPlayer
var gameplay_active: bool = false
var music_started: bool = false
var music_start_count: int = 0
var target_music_speed: float = 1.0


static func get_or_create(tree: SceneTree) -> GameAudioController:
	# Also supports standalone --script test runners, which do not create autoloads.
	var service := tree.root.get_node_or_null("GameAudio") as GameAudioController
	if service == null:
		service = GameAudioController.new()
		service.name = "GameAudio"
		tree.root.add_child(service)
	return service


func _ready() -> void:
	_ensure_buses()
	progress = get_node("/root/Progress") as ProgressStore
	progress.settings_changed.connect(apply_volumes)
	apply_volumes()
	music = AudioStreamPlayer.new()
	music.name = "Music"
	# Loop points are baked by the WAV importer; the source file stays untouched.
	music.stream = MUSIC_STREAM
	music.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	music.bus = &"Music"
	# The recordings differ greatly in level. These trims precede the user sliders.
	music.volume_db = -8.0
	add_child(music)


func _process(delta: float) -> void:
	if gameplay_active:
		music.pitch_scale = move_toward(music.pitch_scale, target_music_speed, MUSIC_SPEED_CHANGE_PER_SECOND * delta)


func set_player_health(hearts: int, reset_transition: bool = false) -> void:
	target_music_speed = MUSIC_SPEED_BY_HEARTS[clampi(hearts, 1, 3)]
	if reset_transition:
		# A new attempt must not inherit the previous attempt's danger intensity.
		music.pitch_scale = target_music_speed


func set_gameplay_active(active: bool) -> void:
	gameplay_active = active
	if active and not music_started:
		# The headless Dummy driver has no output and retains looping WAV playbacks.
		# Keep the transport state testable there without allocating an inaudible loop.
		if AudioServer.get_driver_name() != "Dummy":
			music.play()
		music_started = true
		music_start_count += 1
	music.stream_paused = not active


func apply_volumes() -> void:
	for key in BUS_SETTINGS:
		var index := AudioServer.get_bus_index(BUS_SETTINGS[key])
		var value := float(progress.settings.get(key, ProgressStore.DEFAULT_SETTINGS[key]))
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.0001)))
		AudioServer.set_bus_mute(index, value <= 0.0)


func play_chicken_death(at_position: Vector2, world_parent: Node2D) -> AudioStreamPlayer2D:
	var sound := AudioStreamPlayer2D.new()
	sound.name = "ChickenDeath"
	sound.stream = DEATH_STREAM
	sound.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	sound.bus = &"ChickenDeaths"
	sound.volume_db = -12.0
	sound.max_distance = 320.0
	sound.attenuation = 1.1
	sound.panning_strength = 0.6
	world_parent.add_child(sound)
	sound.global_position = at_position
	# Owned by the level, not the chicken: queue_free on the bird cannot cut it off.
	sound.finished.connect(sound.queue_free)
	if AudioServer.get_driver_name() != "Dummy":
		sound.play()
	else:
		# No mixer output in headless tests; mirror one-shot cleanup without a voice.
		var cleanup := Timer.new()
		cleanup.wait_time = DEATH_STREAM.get_length()
		cleanup.one_shot = true
		sound.add_child(cleanup)
		cleanup.timeout.connect(sound.queue_free)
		cleanup.start()
	return sound


func _ensure_buses() -> void:
	for name in [&"Master", &"Music", &"SFX", &"ChickenCalls", &"ChickenDeaths"]:
		if AudioServer.get_bus_index(name) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, name)
	for name in [&"Music", &"SFX", &"ChickenCalls", &"ChickenDeaths"]:
		AudioServer.set_bus_send(AudioServer.get_bus_index(name), &"SFX" if name in [&"ChickenCalls", &"ChickenDeaths"] else &"Master")


func _exit_tree() -> void:
	# Explicitly release a paused transport, including with the headless audio driver.
	if is_instance_valid(music):
		music.stream_paused = false
		music.stop()
		music.stream = null
