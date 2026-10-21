extends SceneTree
## Bakes two distinct editable maps; not used at runtime. Level 1 is never touched.
## Rebuilding existing maps requires: -- --overwrite (back up editor changes first).

const LEVEL_SCRIPT = preload("res://Scripts/Levels/base_level.gd")
const TILES = preload("res://Resources/World/meadow_tiles.tres")
const CHICKEN = preload("res://Scenes/Actors/Chicken.tscn")
const PICKUP = preload("res://Scenes/Gameplay/Pickup.tscn")
const EXIT = preload("res://Scenes/Gameplay/LevelExit.tscn")
const BIOME = preload("res://Assets/Objects/Basic_Grass_Biom_things.png")

const MAPS: Array[Dictionary] = [{
	"id": 2, "size": Vector2i(72, 48), "spawn": Vector2i(10, 38),
	"key": Vector2i(59, 36), "exit": Vector2i(61, 9),
	"water": [Rect2i(38, 2, 3, 44), Rect2i(2, 24, 68, 3)],
	"bridges": [Rect2i(20, 23, 1, 5), Rect2i(54, 23, 1, 5), Rect2i(37, 12, 5, 1)],
	"routes": [
		[Vector2i(10, 38), Vector2i(20, 38), Vector2i(20, 12), Vector2i(54, 12), Vector2i(54, 36), Vector2i(59, 36)],
		[Vector2i(54, 12), Vector2i(54, 9), Vector2i(61, 9)],
		[Vector2i(20, 16), Vector2i(10, 16)],
		[Vector2i(20, 38), Vector2i(29, 38)],
		[Vector2i(54, 18), Vector2i(65, 18)],
	],
	"fences": [Rect2i(49, 31, 17, 11)],
	"gates": [Rect2i(53, 31, 3, 1), Rect2i(49, 35, 1, 3)],
	"eggs": [Vector2i(12, 38), Vector2i(17, 38), Vector2i(20, 34), Vector2i(20, 29), Vector2i(20, 21), Vector2i(20, 16), Vector2i(24, 12), Vector2i(30, 12), Vector2i(35, 12), Vector2i(43, 12), Vector2i(49, 12), Vector2i(54, 16), Vector2i(54, 21), Vector2i(54, 29), Vector2i(54, 33), Vector2i(57, 36), Vector2i(62, 38), Vector2i(64, 34), Vector2i(46, 35), Vector2i(59, 12), Vector2i(61, 10), Vector2i(10, 16), Vector2i(29, 37), Vector2i(65, 18)],
	"homes": [Vector2i(20, 30), Vector2i(15, 16), Vector2i(31, 12), Vector2i(48, 12), Vector2i(54, 20), Vector2i(54, 34), Vector2i(62, 36)],
	"speed": 62.0, "detection": 100.0, "health": 2,
	"hint": "inside the southeast fruit grove", "objective": "Find the fruit grove key",
	"intro": "Cross north, then east. The key is in the southeast grove.",
	"key_message": "Key found! Return north across the eastern bridge to the coop.",
}, {
	"id": 3, "size": Vector2i(80, 52), "spawn": Vector2i(9, 44),
	"key": Vector2i(64, 9), "exit": Vector2i(69, 44),
	"water": [Rect2i(2, 17, 76, 3), Rect2i(49, 20, 3, 30), Rect2i(2, 35, 47, 3)],
	"bridges": [Rect2i(18, 16, 1, 5), Rect2i(32, 34, 1, 5), Rect2i(48, 28, 5, 1)],
	"routes": [
		[Vector2i(9, 44), Vector2i(32, 44), Vector2i(32, 28), Vector2i(18, 28), Vector2i(18, 12), Vector2i(42, 12), Vector2i(42, 16), Vector2i(64, 16), Vector2i(64, 9)],
		[Vector2i(32, 28), Vector2i(59, 28), Vector2i(59, 44), Vector2i(69, 44)],
	],
	"fences": [Rect2i(8, 23, 22, 10), Rect2i(56, 5, 17, 10), Rect2i(57, 39, 17, 9)],
	"gates": [Rect2i(17, 23, 3, 1), Rect2i(29, 27, 1, 3), Rect2i(63, 14, 3, 1), Rect2i(58, 39, 3, 1), Rect2i(73, 43, 1, 3)],
	"eggs": [Vector2i(12, 44), Vector2i(17, 44), Vector2i(26, 44), Vector2i(32, 43), Vector2i(32, 39), Vector2i(32, 33), Vector2i(28, 28), Vector2i(23, 28), Vector2i(18, 26), Vector2i(18, 22), Vector2i(18, 15), Vector2i(22, 12), Vector2i(28, 12), Vector2i(35, 12), Vector2i(42, 14), Vector2i(47, 16), Vector2i(54, 16), Vector2i(60, 16), Vector2i(64, 13), Vector2i(68, 10), Vector2i(43, 28), Vector2i(47, 28), Vector2i(55, 28), Vector2i(59, 32), Vector2i(59, 38), Vector2i(62, 44), Vector2i(67, 44), Vector2i(69, 46)],
	"homes": [Vector2i(23, 44), Vector2i(32, 40), Vector2i(32, 31), Vector2i(21, 28), Vector2i(18, 21), Vector2i(30, 12), Vector2i(54, 16), Vector2i(64, 12), Vector2i(60, 36)],
	"speed": 68.0, "detection": 112.0, "health": 3,
	"hint": "inside the northeast courtyard", "objective": "Find the northern courtyard key",
	"intro": "Follow the bridges north. The courtyard key opens the eastern coop.",
	"key_message": "Key found! Head back south, then cross east to the coop.",
}]

var config: Dictionary
var level: Node2D
var props: Node2D
var paths: Dictionary
var occupied: Dictionary
var reserved: Dictionary
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	call_deferred("_build")


func _build() -> void:
	_build_maps(MAPS)


func _build_maps(maps: Array[Dictionary]) -> void:
	for map_config in maps:
		var id: int = map_config["id"]
		if (FileAccess.file_exists("res://Scenes/Levels/Level%02d.tscn" % id) or FileAccess.file_exists("res://Scenes/Levels/Gameplay%02d.tscn" % id)) and not OS.get_cmdline_user_args().has("--overwrite"):
			push_error("Map already exists. Back up edits and pass -- --overwrite to rebuild.")
			quit(1)
			return
	for map_config in maps:
		config = map_config
		paths = {}
		occupied = {}
		reserved = {}
		rng.seed = 2000 + int(config["id"])
		_build_paths_and_reservations()
		level = LEVEL_SCRIPT.new()
		level.name = "Level%02d" % int(config["id"])
		level.y_sort_enabled = true
		level.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		level.set("level_number", config["id"])
		level.set("level_title", LevelCatalog.get_level(config["id"])["title"])
		level.set("world_bounds", Rect2i(Vector2i.ZERO, config["size"] * 16))
		level.set("key_hint", config["hint"])
		level.set("initial_objective", config["objective"])
		level.set("intro_message", config["intro"])
		level.set("key_found_message", config["key_message"])
		level.set("nighttime", config.get("nighttime", false))
		_build_terrain()
		_build_fences()
		_build_props()
		var spawn := Marker2D.new()
		spawn.name = "SpawnPoint"
		spawn.position = _center(config["spawn"])
		_attach(level, spawn, level)
		var gameplay := _build_gameplay()
		var gameplay_path := "res://Scenes/Levels/Gameplay%02d.tscn" % int(config["id"])
		if not _save(gameplay, gameplay_path):
			quit(1)
			return
		gameplay.free()
		var gameplay_scene := load(gameplay_path) as PackedScene
		_attach(level, gameplay_scene.instantiate(), level)
		if not _save(level, "res://Scenes/Levels/Level%02d.tscn" % int(config["id"])):
			quit(1)
			return
		print("Saved %s: %s tiles, %d eggs, %d chickens." % [level.get("level_title"), config["size"], config["eggs"].size(), config["homes"].size()])
		level.free()
	quit(0)


func _build_paths_and_reservations() -> void:
	for route in config["routes"]:
		for index in range(route.size() - 1):
			var start: Vector2i = route[index]
			var end: Vector2i = route[index + 1]
			var step := Vector2i(signi(end.x - start.x), signi(end.y - start.y))
			for distance in range(absi(end.x - start.x) + absi(end.y - start.y) + 1):
				for y in range(-1, 2):
					for x in range(-1, 2):
						paths[start + step * distance + Vector2i(x, y)] = true
	var important: Array = config["eggs"].duplicate()
	important.append_array(config["homes"])
	important.append(config["key"])
	important.append_array(config.get("torches", []))
	for cell in important:
		for y in range(-1, 2):
			for x in range(-1, 2):
				reserved[cell + Vector2i(x, y)] = true
	var exit_cell: Vector2i = config["exit"]
	for y in range(exit_cell.y - 5, exit_cell.y + 1):
		for x in range(exit_cell.x - 3, exit_cell.x + 4):
			reserved[Vector2i(x, y)] = true


func _build_terrain() -> void:
	var water := _layer("WaterBackground", -20)
	water.collision_enabled = false
	var ground := _layer("Ground", -19)
	var collisions := _layer("WaterCollisions", -18)
	var dirt := _layer("Paths", -17)
	var bridge_layer := _layer("Bridges", -16)
	var size: Vector2i = config["size"]
	for y in size.y:
		for x in size.x:
			var cell := Vector2i(x, y)
			var wave := Vector2i((x * 7 + y * 3) % 4, 0)
			water.set_cell(cell, 1, wave)
			if _is_water(cell):
				if not _is_bridge(cell):
					collisions.set_cell(cell, 2, wave)
			else:
				ground.set_cell(cell, 0, _edge(cell, _is_land))
				if paths.has(cell):
					dirt.set_cell(cell, 3, _edge(cell, _is_path))
	for rect in config["bridges"]:
		for y in rect.size.y:
			for x in rect.size.x:
				var atlas := Vector2i.ZERO
				if rect.size.x > rect.size.y:
					atlas = Vector2i(2 if x == 0 else (4 if x == rect.size.x - 1 else 3), 0)
				else:
					atlas = Vector2i(0, 0 if y == 0 else (2 if y == rect.size.y - 1 else 1))
				bridge_layer.set_cell(rect.position + Vector2i(x, y), 4, atlas)


func _build_fences() -> void:
	var fences := _layer("CourtyardFences", 0)
	fences.y_sort_enabled = true
	fences.y_sort_origin = 8
	for rect in config["fences"]:
		for x in range(rect.position.x, rect.end.x):
			_fence_cell(fences, Vector2i(x, rect.position.y), false)
			_fence_cell(fences, Vector2i(x, rect.end.y - 1), false)
		for y in range(rect.position.y, rect.end.y):
			_fence_cell(fences, Vector2i(rect.position.x, y), true)
			_fence_cell(fences, Vector2i(rect.end.x - 1, y), true)


func _fence_cell(fences: TileMapLayer, cell: Vector2i, vertical: bool) -> void:
	for gate in config["gates"]:
		if gate.has_point(cell):
			return
	fences.set_cell(cell, 5, Vector2i(0, 1) if vertical else Vector2i(2, 3))
	occupied[cell] = true


func _build_props() -> void:
	props = Node2D.new()
	props.name = "Props"
	props.y_sort_enabled = true
	_attach(level, props, level)
	var coop := StaticBody2D.new()
	coop.name = "ExitCoop"
	coop.position = _center(config["exit"] - Vector2i(0, 2))
	coop.collision_layer = 1
	coop.collision_mask = 0
	_attach(props, coop, level)
	var sprite := Sprite2D.new()
	sprite.texture = load("res://Assets/Objects/Free_Chicken_House.png") as Texture2D
	sprite.position = Vector2(0, -17)
	_attach(coop, sprite, level)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(32, 18)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position.y = -3
	_attach(coop, collision, level)
	var size: Vector2i = config["size"]
	for index in range(110 + int(config["id"]) * 20):
		var cell := Vector2i(rng.randi_range(4, size.x - 5), rng.randi_range(4, size.y - 5))
		if not _area_free(cell):
			continue
		var tree := StaticBody2D.new()
		tree.name = "Tree_%d_%d" % [cell.x, cell.y]
		tree.position = _center(cell)
		tree.collision_layer = 1
		tree.collision_mask = 0
		_attach(props, tree, level)
		var variant := rng.randi_range(0, 2)
		_region_sprite(tree, Rect2(0, 0, 16, 32) if variant == 0 else Rect2(16 if variant == 1 else 48, 0, 32, 32), Vector2(0, -12))
		_circle_collider(tree, 5.0)
		occupied[cell] = true
	for index in 30:
		var cell := Vector2i(rng.randi_range(4, size.x - 5), rng.randi_range(4, size.y - 5))
		if not _area_free(cell):
			continue
		var rock := StaticBody2D.new()
		rock.name = "Rock_%d_%d" % [cell.x, cell.y]
		rock.position = _center(cell)
		rock.collision_layer = 1
		rock.collision_mask = 0
		_attach(props, rock, level)
		_region_sprite(rock, Rect2(128, 16, 16, 16), Vector2(0, -4))
		_circle_collider(rock, 5.0)
		occupied[cell] = true
	var details: Array[Rect2] = [Rect2(80, 16, 16, 16), Rect2(96, 16, 16, 16), Rect2(96, 32, 16, 16), Rect2(112, 48, 16, 16), Rect2(80, 0, 16, 16)]
	for index in 340:
		var cell := Vector2i(rng.randi_range(3, size.x - 4), rng.randi_range(3, size.y - 4))
		if _cell_free(cell):
			_region_sprite(props, details[rng.randi_range(0, details.size() - 1)], _center(cell) + Vector2(0, -3))
			occupied[cell] = true


func _build_gameplay() -> Node2D:
	var root_node := Node2D.new()
	root_node.name = "Gameplay"
	root_node.y_sort_enabled = true
	var chickens := Node2D.new()
	chickens.name = "Chickens"
	chickens.y_sort_enabled = true
	_attach(root_node, chickens, root_node)
	var nests := Node2D.new()
	nests.name = "Nests"
	nests.z_index = -1
	_attach(root_node, nests, root_node)
	for index in config["homes"].size():
		var home: Vector2i = config["homes"][index]
		var chicken := CHICKEN.instantiate() as EnemyChicken
		chicken.name = "Guard%02d" % (index + 1)
		chicken.position = _center(home)
		chicken.chase_speed = config["speed"]
		chicken.detection_radius = config["detection"]
		chicken.home_leash = 144.0 if int(config["id"]) == 2 else 160.0
		chicken.max_health = config["health"]
		_attach(chickens, chicken, root_node)
		var nest := Sprite2D.new()
		nest.name = "Nest%02d" % (index + 1)
		nest.position = _center(home)
		nest.texture = load("res://Assets/Characters/Egg_And_Nest.png") as Texture2D
		nest.region_enabled = true
		nest.region_rect = Rect2(48, 0, 16, 16)
		_attach(nests, nest, root_node)
	var pickups := Node2D.new()
	pickups.name = "Pickups"
	pickups.y_sort_enabled = true
	_attach(root_node, pickups, root_node)
	for index in config["eggs"].size():
		var egg := PICKUP.instantiate() as MeadowPickup
		egg.name = "Egg%02d" % (index + 1)
		egg.position = _center(config["eggs"][index])
		_attach(pickups, egg, root_node)
	var key := PICKUP.instantiate() as MeadowPickup
	key.name = "LevelKey"
	key.kind = MeadowPickup.Kind.KEY
	key.position = _center(config["key"])
	_attach(pickups, key, root_node)
	var exit_node := EXIT.instantiate() as MeadowExit
	exit_node.position = _center(config["exit"])
	_attach(root_node, exit_node, root_node)
	return root_node


func _is_water(cell: Vector2i) -> bool:
	var size: Vector2i = config["size"]
	if not Rect2i(2, 2, size.x - 4, size.y - 4).has_point(cell):
		return true
	for rect in config["water"]:
		if rect.has_point(cell):
			return true
	return false


func _is_land(cell: Vector2i) -> bool:
	return not _is_water(cell)


func _is_path(cell: Vector2i) -> bool:
	return paths.has(cell) and _is_land(cell)


func _is_bridge(cell: Vector2i) -> bool:
	for rect in config["bridges"]:
		if rect.has_point(cell):
			return true
	return false


func _cell_free(cell: Vector2i) -> bool:
	return _is_land(cell) and not paths.has(cell) and not reserved.has(cell) and not occupied.has(cell) and cell.distance_to(config["spawn"]) > 4.0


func _area_free(cell: Vector2i) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			if not _cell_free(cell + Vector2i(x, y)):
				return false
	return true


func _edge(cell: Vector2i, contains: Callable) -> Vector2i:
	var x := 0 if not contains.call(cell + Vector2i.LEFT) else (2 if not contains.call(cell + Vector2i.RIGHT) else 1)
	var y := 0 if not contains.call(cell + Vector2i.UP) else (2 if not contains.call(cell + Vector2i.DOWN) else 1)
	return Vector2i(x, y)


func _layer(title: String, depth: int) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = title
	layer.tile_set = TILES
	layer.z_index = depth
	_attach(level, layer, level)
	return layer


func _region_sprite(parent: Node2D, region: Rect2, offset: Vector2) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = BIOME
	sprite.region_enabled = true
	sprite.region_rect = region
	sprite.position = offset
	_attach(parent, sprite, level)


func _circle_collider(parent: Node2D, radius: float) -> void:
	var collider := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = radius
	collider.shape = shape
	_attach(parent, collider, level)


func _attach(parent: Node, child: Node, owner_node: Node) -> void:
	parent.add_child(child)
	child.owner = owner_node


func _center(cell: Vector2i) -> Vector2:
	return Vector2(cell * 16) + Vector2(8, 8)


func _save(node: Node, path: String) -> bool:
	var scene := PackedScene.new()
	var result := scene.pack(node)
	if result == OK:
		result = ResourceSaver.save(scene, path)
	if result != OK:
		push_error("Could not save %s: %s" % [path, error_string(result)])
	return result == OK
