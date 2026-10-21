extends "res://Tools/build_later_levels.gd"
## Only bakes level four. Never changes existing day maps; refuses accidental rebuilds.

const TORCH = preload("res://Scenes/World/Torch.tscn")
const NIGHT_MAPS: Array[Dictionary] = [{
	"id": 4, "nighttime": true, "size": Vector2i(88, 58),
	"spawn": Vector2i(9, 49), "key": Vector2i(73, 9), "exit": Vector2i(78, 51),
	"water": [Rect2i(43, 2, 3, 54), Rect2i(2, 23, 84, 3), Rect2i(2, 40, 41, 3), Rect2i(46, 32, 40, 3), Rect2i(46, 43, 40, 3)],
	"bridges": [Rect2i(18, 39, 1, 5), Rect2i(30, 22, 1, 5), Rect2i(42, 13, 5, 1), Rect2i(66, 22, 1, 5), Rect2i(80, 31, 1, 5), Rect2i(54, 42, 1, 5)],
	"routes": [
		[Vector2i(9, 49), Vector2i(18, 49), Vector2i(18, 33), Vector2i(30, 33), Vector2i(30, 13), Vector2i(66, 13), Vector2i(66, 9), Vector2i(73, 9)],
		[Vector2i(66, 13), Vector2i(66, 29), Vector2i(80, 29), Vector2i(80, 39), Vector2i(54, 39), Vector2i(54, 49), Vector2i(68, 49), Vector2i(68, 51), Vector2i(78, 51)],
		[Vector2i(18, 49), Vector2i(35, 49)],
		[Vector2i(18, 33), Vector2i(12, 33)],
	],
	"fences": [Rect2i(10, 29, 25, 8), Rect2i(61, 5, 20, 13), Rect2i(70, 47, 14, 8)],
	"gates": [Rect2i(17, 36, 3, 1), Rect2i(29, 29, 3, 1), Rect2i(61, 12, 1, 3), Rect2i(65, 17, 3, 1), Rect2i(70, 50, 1, 3)],
	"eggs": [Vector2i(12, 49), Vector2i(16, 49), Vector2i(18, 46), Vector2i(18, 44), Vector2i(18, 38), Vector2i(18, 34), Vector2i(22, 33), Vector2i(28, 33), Vector2i(30, 30), Vector2i(30, 27), Vector2i(30, 21), Vector2i(30, 17), Vector2i(33, 13), Vector2i(39, 13), Vector2i(48, 13), Vector2i(55, 13), Vector2i(60, 13), Vector2i(66, 11), Vector2i(70, 9), Vector2i(77, 9), Vector2i(66, 19), Vector2i(66, 27), Vector2i(80, 31), Vector2i(80, 36), Vector2i(75, 39), Vector2i(62, 39), Vector2i(54, 41), Vector2i(54, 47), Vector2i(81, 51), Vector2i(26, 49), Vector2i(35, 49), Vector2i(12, 33)],
	"homes": [Vector2i(18, 45), Vector2i(18, 35), Vector2i(26, 33), Vector2i(30, 27), Vector2i(30, 18), Vector2i(39, 13), Vector2i(51, 13), Vector2i(62, 13), Vector2i(73, 12), Vector2i(70, 28), Vector2i(75, 38), Vector2i(74, 51)],
	"torches": [Vector2i(10, 48), Vector2i(17, 44), Vector2i(17, 38), Vector2i(20, 34), Vector2i(29, 28), Vector2i(29, 21), Vector2i(31, 14), Vector2i(41, 12), Vector2i(47, 12), Vector2i(58, 14), Vector2i(72, 8), Vector2i(67, 18), Vector2i(67, 27), Vector2i(79, 30), Vector2i(79, 36), Vector2i(68, 38), Vector2i(55, 41), Vector2i(55, 47), Vector2i(68, 50), Vector2i(79, 52), Vector2i(34, 48)],
	"speed": 72.0, "detection": 116.0, "health": 3,
	"hint": "inside the northeast torchlit courtyard", "objective": "Follow the torches to the northern key",
	"intro": "Your torch lights the way. Cross the western bridges north, then east to the courtyard key. Watch for faster night patrols!",
	"key_message": "Key found! Cross south, then follow the torches east across the next river. Head west to the last bridge, then southeast to the final coop.",
}]


func _build() -> void:
	_build_maps(NIGHT_MAPS)


func _build_props() -> void:
	super._build_props()
	for index in config["torches"].size():
		var torch := TORCH.instantiate() as Node2D
		torch.name = "Torch%02d" % (index + 1)
		torch.position = _center(config["torches"][index])
		torch.set("flicker_phase", index * 2.399)
		_attach(props, torch, level)
