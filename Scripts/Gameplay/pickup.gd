class_name MeadowPickup
extends Area2D

signal collected(pickup: MeadowPickup)

enum Kind { EGG, KEY }

const EGG_TEXTURE = preload("res://Assets/Objects/Egg_item.png")
const KEY_TEXTURE = preload("res://Assets/KeyIcons.png")

@export var kind: Kind = Kind.EGG

@onready var sprite: Sprite2D = $Sprite2D

var consumed: bool = false
var bob_time: float = 0.0


func _ready() -> void:
	bob_time = position.x * 0.13
	if kind == Kind.KEY:
		var atlas := AtlasTexture.new()
		atlas.atlas = KEY_TEXTURE
		atlas.region = Rect2(32, 0, 32, 32)
		sprite.texture = atlas
		sprite.scale = Vector2(0.5, 0.5)
	else:
		sprite.texture = EGG_TEXTURE
		sprite.scale = Vector2(0.7, 0.7)
		$Shadow.scale = Vector2(0.7, 0.7)
	body_entered.connect(collect)
	queue_redraw()


func _process(delta: float) -> void:
	bob_time += delta * 3.0
	sprite.position.y = -4.0 + sin(bob_time) * 1.5


func collect(body: Node2D) -> void:
	if consumed or not body is CatPlayer or not body.controls_enabled:
		return
	consumed = true
	hide()
	set_deferred("monitoring", false)
	collected.emit(self)
	queue_free()


func _draw() -> void:
	if kind == Kind.KEY:
		draw_circle(Vector2(0, -3), 11.0, Color(0.98, 0.86, 0.41, 0.2))
