class_name ExplorationHUD
extends CanvasLayer

@onready var level_name: Label = $Screen/TopPanel/Margin/VBox/LevelName


func set_level_title(title: String) -> void:
	level_name.text = title
