extends Node2D
## Visible four-frame flame and a gentle, independent light-energy flicker.

@export var flicker_phase: float = 0.0
@onready var flame: AnimatedSprite2D = $Flame
@onready var light: PointLight2D = $Light

var elapsed: float = 0.0
var active: bool = true
var base_energy: float = 0.48


func _ready() -> void:
	base_energy = light.energy
	flame.frame = posmod(roundi(flicker_phase), 4)


func _process(delta: float) -> void:
	if not active:
		return
	elapsed += delta
	light.energy = base_energy * (1.0 + 0.045 * sin(elapsed * 5.1 + flicker_phase) + 0.025 * sin(elapsed * 9.7 + flicker_phase))


func set_active(value: bool) -> void:
	active = value
	if active:
		flame.play()
	else:
		flame.pause()
