extends Node2D
## Stage 1 composition. Later, level transitions can replace the level instance here.

@onready var level: GameLevel = $Level01
@onready var player: CatPlayer = $Player
@onready var hud: ExplorationHUD = $HUD


func _ready() -> void:
	player.set_camera_bounds(level.world_bounds)
	reset_player()
	hud.set_level_title(level.level_title)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("reset_position"):
		reset_player()
		get_viewport().set_input_as_handled()


func reset_player() -> void:
	player.place_at(level.get_spawn_position())
