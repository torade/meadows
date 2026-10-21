class_name LevelCatalog
extends RefCounted
## Single ordered campaign definition, shared by the level picker and game loop.

const COUNT := 4
const MENU_SCENE := "res://Scenes/UI/LevelSelect.tscn"
const GAME_SCENE := "res://Scenes/Main.tscn"
const LEVELS: Array[Dictionary] = [
	{"id": 1, "title": "Meadow Crossing", "chapter": "THE QUIET FIELDS", "difficulty": "GENTLE", "description": "An orchard key and a single river crossing.", "scene": "res://Scenes/Levels/Level01.tscn", "eggs": 20, "chickens": 5},
	{"id": 2, "title": "Riverbend Grove", "chapter": "THE LONG WAY ROUND", "difficulty": "WATCHFUL", "description": "Three bridges and a guarded fruit grove.", "scene": "res://Scenes/Levels/Level02.tscn", "eggs": 24, "chickens": 7},
	{"id": 3, "title": "Bramble Watch", "chapter": "THE BRAMBLE GAUNTLET", "difficulty": "FIERCE", "description": "Fenced courtyards and a tougher flock.", "scene": "res://Scenes/Levels/Level03.tscn", "eggs": 28, "chickens": 9},
	{"id": 4, "title": "Moonlit Hollow", "chapter": "THE NIGHT WATCH", "difficulty": "RELENTLESS", "description": "Follow torchlit bridges through drifting fog.", "scene": "res://Scenes/Levels/Level04.tscn", "eggs": 32, "chickens": 12},
]


static func get_level(id: int) -> Dictionary:
	return LEVELS[id - 1] if id >= 1 and id <= COUNT else {}
