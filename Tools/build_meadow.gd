extends SceneTree
## One-time authoring tool, NOT a runtime map generator.
## Saves ordinary TileMapLayers and props that can be edited in Godot afterwards.
## Run: Godot --headless --path . --script Tools/build_meadow.gd
## Regenerating overwrites Level01.tscn and meadow_tiles.tres; back up edits first.

const LEVEL_SCRIPT = preload("res://Scripts/Levels/base_level.gd")
const TILE_SIZE := 16
const MAP_SIZE := Vector2i(64, 44)
const LAND := Rect2i(2, 2, 60, 40)
const SPAWN_CELL := Vector2i(10, 33)
const BRIDGE_Y := 23
const LEVEL_PATH := "res://Scenes/Levels/Level01.tscn"
const TILES_PATH := "res://Resources/World/meadow_tiles.tres"

var level: Node2D
var props: Node2D
var tile_set: TileSet
var paths: Dictionary = {}
var occupied: Dictionary = {}
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	call_deferred("_build")


func _build() -> void:
	rng.seed = 1042
	DirAccess.make_dir_recursive_absolute("res://Scenes/Levels")
	DirAccess.make_dir_recursive_absolute("res://Resources/World")
	tile_set = _create_tile_set()
	var result := ResourceSaver.save(tile_set, TILES_PATH)
	if result != OK:
		push_error("Could not save tileset: %s" % error_string(result))
		quit(1)
		return
	tile_set.take_over_path(TILES_PATH)
	level = LEVEL_SCRIPT.new()
	level.name = "Level01"
	level.y_sort_enabled = true
	level.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	level.set("level_title", "Meadow Crossing")
	level.set("world_bounds", Rect2i(Vector2i.ZERO, MAP_SIZE * TILE_SIZE))
	_create_paths()
	_create_terrain()
	props = Node2D.new()
	props.name = "Props"
	props.y_sort_enabled = true
	_attach(level, props)
	_create_fences()
	_create_landmarks()
	_create_trees_and_rocks()
	_scatter_decoration()
	var spawn := Marker2D.new()
	spawn.name = "SpawnPoint"
	spawn.position = _cell_center(SPAWN_CELL)
	_attach(level, spawn)
	var exit_point := Marker2D.new()
	exit_point.name = "FutureExitPoint"
	exit_point.position = _cell_center(Vector2i(54, 10))
	_attach(level, exit_point)
	# Keep authored gameplay placements separate from the terrain rebuild.
	var gameplay_scene := load("res://Scenes/Levels/MeadowGameplay.tscn") as PackedScene
	var gameplay := gameplay_scene.instantiate()
	_attach(level, gameplay)
	var scene := PackedScene.new()
	result = scene.pack(level)
	if result == OK:
		result = ResourceSaver.save(scene, LEVEL_PATH)
	level.free()
	if result != OK:
		push_error("Could not save meadow: %s" % error_string(result))
		quit(1)
		return
	print("Saved editable Meadow Crossing: 64 x 44 tiles (1024 x 704 pixels).")
	quit(0)


func _create_tile_set() -> TileSet:
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tiles.add_physics_layer()
	tiles.set_physics_layer_collision_layer(0, 1)
	tiles.set_physics_layer_collision_mask(0, 0)
	_add_atlas(tiles, 0, "res://Assets/Tilesets/Grass.png")
	_add_atlas(tiles, 1, "res://Assets/Tilesets/Water.png")
	_add_atlas(tiles, 2, "res://Assets/Tilesets/Water.png", true)
	_add_atlas(tiles, 3, "res://Assets/Tilesets/Tilled_Dirt_v2.png")
	_add_atlas(tiles, 4, "res://Assets/Objects/Wood_Bridge.png")
	_add_atlas(tiles, 5, "res://Assets/Tilesets/Fences.png")
	var fence_atlas := tiles.get_source(5) as TileSetAtlasSource
	for index in fence_atlas.get_tiles_count():
		var coordinate := fence_atlas.get_tile_id(index)
		var data := fence_atlas.get_tile_data(coordinate, 0)
		data.set_collision_polygons_count(0, 1)
		var half_size := Vector2(2, 8) if coordinate.x == 0 else Vector2(8, 2)
		data.set_collision_polygon_points(0, 0, _rectangle_polygon(half_size))
	return tiles


func _add_atlas(tiles: TileSet, source_id: int, path: String, solid: bool = false) -> void:
	var atlas := TileSetAtlasSource.new()
	atlas.texture = load(path) as Texture2D
	atlas.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tiles.add_source(atlas, source_id)
	var grid := Vector2i(atlas.texture.get_size()) / TILE_SIZE
	for y in grid.y:
		for x in grid.x:
			var coordinate := Vector2i(x, y)
			atlas.create_tile(coordinate)
			if solid:
				var data := atlas.get_tile_data(coordinate, 0)
				data.set_collision_polygons_count(0, 1)
				data.set_collision_polygon_points(0, 0, _rectangle_polygon(Vector2(8, 8)))


func _rectangle_polygon(half: Vector2) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-half.x, -half.y), Vector2(half.x, -half.y),
		Vector2(half.x, half.y), Vector2(-half.x, half.y),
	])


func _create_paths() -> void:
	var route: Array[Vector2i] = [
		SPAWN_CELL, Vector2i(22, 33), Vector2i(22, 23),
		Vector2i(47, 23), Vector2i(47, 11), Vector2i(54, 11),
	]
	for index in range(route.size() - 1):
		_add_path_segment(route[index], route[index + 1])
	_add_path_segment(Vector2i(22, 27), Vector2i(12, 27))
	_add_path_segment(Vector2i(12, 27), Vector2i(12, 13))
	_add_path_segment(Vector2i(47, 23), Vector2i(53, 23))
	_add_path_segment(Vector2i(53, 23), Vector2i(53, 33))
	for y in range(31, 36):
		for x in range(8, 13):
			paths[Vector2i(x, y)] = true


func _add_path_segment(start: Vector2i, end: Vector2i) -> void:
	var distance := absi(end.x - start.x) + absi(end.y - start.y)
	var step := Vector2i(signi(end.x - start.x), signi(end.y - start.y))
	for index in range(distance + 1):
		var center := start + step * index
		for y in range(-1, 2):
			for x in range(-1, 2):
				paths[center + Vector2i(x, y)] = true


func _create_terrain() -> void:
	var water := _tile_layer("WaterBackground", -20)
	var ground := _tile_layer("Ground", -19)
	var obstacles := _tile_layer("WaterCollisions", -18)
	var dirt := _tile_layer("Paths", -17)
	var bridge := _tile_layer("Bridge", -16)
	# Decorative water is underneath everything. Only WaterCollisions is solid.
	water.collision_enabled = false
	for y in MAP_SIZE.y:
		for x in MAP_SIZE.x:
			var cell := Vector2i(x, y)
			var water_tile := Vector2i((x * 7 + y * 3) % 4, 0)
			water.set_cell(cell, 1, water_tile)
			if _is_water(cell):
				if not (y == BRIDGE_Y and x >= 38 and x <= 40):
					obstacles.set_cell(cell, 2, water_tile)
				continue
			ground.set_cell(cell, 0, _edge_tile(cell, _is_land))
			if paths.has(cell):
				dirt.set_cell(cell, 3, _edge_tile(cell, _is_path))
	for x in range(37, 42):
		var atlas_x := 2 if x == 37 else (4 if x == 41 else 3)
		bridge.set_cell(Vector2i(x, BRIDGE_Y), 4, Vector2i(atlas_x, 0))


func _edge_tile(cell: Vector2i, contains: Callable) -> Vector2i:
	var x := 1
	var y := 1
	if not contains.call(cell + Vector2i.LEFT):
		x = 0
	elif not contains.call(cell + Vector2i.RIGHT):
		x = 2
	if not contains.call(cell + Vector2i.UP):
		y = 0
	elif not contains.call(cell + Vector2i.DOWN):
		y = 2
	return Vector2i(x, y)


func _is_water(cell: Vector2i) -> bool:
	return (
		not LAND.has_point(cell)
		or (cell.x >= 38 and cell.x <= 40)
		or Rect2i(34, 29, 11, 7).has_point(cell)
	)


func _is_land(cell: Vector2i) -> bool:
	return not _is_water(cell)


func _is_path(cell: Vector2i) -> bool:
	return paths.has(cell) and _is_land(cell)


func _tile_layer(layer_name: String, depth: int) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = tile_set
	layer.z_index = depth
	_attach(level, layer)
	return layer


func _create_fences() -> void:
	var fences := _tile_layer("OrchardFence", 0)
	fences.y_sort_enabled = true
	fences.y_sort_origin = 8
	for x in range(6, 19):
		_fence_cell(fences, Vector2i(x, 7), Vector2i(2, 3))
		if x < 11 or x > 13:
			_fence_cell(fences, Vector2i(x, 17), Vector2i(2, 3))
	for y in range(7, 18):
		_fence_cell(fences, Vector2i(6, y), Vector2i(0, 1))
		_fence_cell(fences, Vector2i(18, y), Vector2i(0, 1))
	for x in range(7, 16):
		var coordinate := 1 if x == 7 else (3 if x == 15 else 2)
		_fence_cell(fences, Vector2i(x, 38), Vector2i(coordinate, 3))


func _fence_cell(layer: TileMapLayer, cell: Vector2i, atlas: Vector2i) -> void:
	layer.set_cell(cell, 5, atlas)
	occupied[cell] = true


func _create_landmarks() -> void:
	for cell in [Vector2i(9, 10), Vector2i(15, 10), Vector2i(9, 14), Vector2i(15, 14)]:
		_add_tree(cell, 2)
	var coop := StaticBody2D.new()
	coop.name = "OldCoop_FutureExit"
	coop.position = _cell_center(Vector2i(54, 8))
	coop.collision_layer = 1
	coop.collision_mask = 0
	_attach(props, coop)
	var sprite := Sprite2D.new()
	sprite.texture = load("res://Assets/Objects/Free_Chicken_House.png") as Texture2D
	sprite.position = Vector2(0, -17)
	_attach(coop, sprite)
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(32, 18)
	collision.shape = shape
	collision.position = Vector2(0, -3)
	_attach(coop, collision)
	for y in range(5, 10):
		for x in range(51, 58):
			occupied[Vector2i(x, y)] = true


func _create_trees_and_rocks() -> void:
	# Border trees frame the map without enclosing the player's starting area.
	for x in range(4, 61, 3):
		_try_tree(Vector2i(x, 4))
		_try_tree(Vector2i(x, 40))
	for y in range(8, 39, 4):
		_try_tree(Vector2i(4, y))
		_try_tree(Vector2i(60, y))
	for index in 70:
		var cell := Vector2i(rng.randi_range(4, 60), rng.randi_range(5, 39))
		_try_tree(cell)
	for index in 20:
		var cell := Vector2i(rng.randi_range(5, 59), rng.randi_range(6, 38))
		if not _is_free(cell):
			continue
		var rock := StaticBody2D.new()
		rock.name = "Rock_%d_%d" % [cell.x, cell.y]
		rock.position = _cell_center(cell)
		rock.collision_layer = 1
		rock.collision_mask = 0
		_attach(props, rock)
		_add_region_sprite(rock, Rect2(128, 16, 16, 16), Vector2(0, -4))
		_add_circle_collision(rock, 5.0)
		occupied[cell] = true


func _try_tree(cell: Vector2i) -> void:
	for y in range(-1, 2):
		for x in range(-1, 2):
			if not _is_free(cell + Vector2i(x, y)):
				return
	_add_tree(cell, rng.randi_range(0, 2))


func _add_tree(cell: Vector2i, variant: int) -> void:
	var tree := StaticBody2D.new()
	tree.name = "Tree_%d_%d" % [cell.x, cell.y]
	tree.position = _cell_center(cell)
	tree.collision_layer = 1
	tree.collision_mask = 0
	_attach(props, tree)
	var region := Rect2(0, 0, 16, 32)
	if variant == 1:
		region = Rect2(16, 0, 32, 32)
	elif variant == 2:
		region = Rect2(48, 0, 32, 32)
	_add_region_sprite(tree, region, Vector2(0, -12))
	_add_circle_collision(tree, 5.0)
	occupied[cell] = true


func _scatter_decoration() -> void:
	var regions: Array[Rect2] = [
		Rect2(80, 16, 16, 16), Rect2(96, 16, 16, 16),
		Rect2(96, 32, 16, 16), Rect2(112, 48, 16, 16),
		Rect2(80, 48, 16, 16), Rect2(80, 0, 16, 16),
	]
	for index in 240:
		var cell := Vector2i(rng.randi_range(3, 60), rng.randi_range(3, 40))
		if not _is_free(cell):
			continue
		var sprite := _add_region_sprite(props, regions[rng.randi_range(0, regions.size() - 1)])
		sprite.name = "Decoration_%03d" % index
		sprite.position = _cell_center(cell) + Vector2(rng.randi_range(-3, 3), -3)
		occupied[cell] = true


func _is_free(cell: Vector2i) -> bool:
	return (
		_is_land(cell)
		and not paths.has(cell)
		and not occupied.has(cell)
		and cell.distance_to(SPAWN_CELL) > 3.0
	)


func _add_region_sprite(parent: Node2D, region: Rect2, offset: Vector2 = Vector2.ZERO) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load("res://Assets/Objects/Basic_Grass_Biom_things.png") as Texture2D
	sprite.region_enabled = true
	sprite.region_rect = region
	sprite.position = offset
	_attach(parent, sprite)
	return sprite


func _add_circle_collision(parent: Node2D, radius: float) -> void:
	var collision := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = radius
	collision.shape = shape
	_attach(parent, collision)


func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2(cell * TILE_SIZE) + Vector2(8, 8)


func _attach(parent: Node, child: Node) -> void:
	parent.add_child(child)
	child.owner = level
