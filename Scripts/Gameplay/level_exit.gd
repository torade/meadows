class_name MeadowExit
extends Area2D

signal activation_requested
signal proximity_changed(nearby: bool)

var unlocked: bool = false
var nearby_player: CatPlayer


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(nearby_player) and nearby_player.controls_enabled:
		if event.is_action_pressed("interact"):
			activation_requested.emit()
			get_viewport().set_input_as_handled()


func set_unlocked(value: bool) -> void:
	unlocked = value
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if body is CatPlayer:
		nearby_player = body
		proximity_changed.emit(true)


func _on_body_exited(body: Node2D) -> void:
	if body == nearby_player:
		nearby_player = null
		proximity_changed.emit(false)


func _draw() -> void:
	var tint := Color(0.94, 0.82, 0.48) if not unlocked else Color(0.62, 0.93, 0.67)
	draw_arc(Vector2.ZERO, 10.0, 0.0, TAU, 24, Color(tint, 0.7), 1.0)
	draw_line(Vector2(-3, 2), Vector2(0, -2), tint, 1.0)
	draw_line(Vector2(0, -2), Vector2(3, 2), tint, 1.0)
