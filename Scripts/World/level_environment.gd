extends Node2D
## Level-scoped visuals. No CanvasLayer: fog/darkness never cover the HUD or menus.

const WATER_SHADER = preload("res://Shaders/water_shimmer.gdshader")
const FOG_SHADER = preload("res://Shaders/night_fog.gdshader")
const TORCH = preload("res://Scenes/World/Torch.tscn")

var elapsed: float = 0.0
var active: bool = false
var water_material: ShaderMaterial
var fog_material: ShaderMaterial
var fog: Polygon2D
var darkness: CanvasModulate
var torches: Array[Node2D] = []
var carried_torch: Node2D
var player: CatPlayer
var shadow_count: int = 0


func setup(level: Node2D) -> void:
	water_material = ShaderMaterial.new()
	water_material.shader = WATER_SHADER
	for name in ["WaterBackground", "WaterCollisions"]:
		var water := level.get_node_or_null(NodePath(name)) as TileMapLayer
		if water != null:
			water.material = water_material
	if not level.nighttime:
		return
	darkness = CanvasModulate.new()
	darkness.name = "NightAmbient"
	darkness.color = Color(0.16, 0.20, 0.34)
	add_child(darkness)
	fog_material = ShaderMaterial.new()
	fog_material.shader = FOG_SHADER
	fog = Polygon2D.new()
	fog.name = "DriftingFog"
	fog.z_index = 90
	fog.material = fog_material
	var bounds: Rect2i = level.world_bounds
	fog.polygon = PackedVector2Array([Vector2(bounds.position), Vector2(bounds.end.x, bounds.position.y), Vector2(bounds.end), Vector2(bounds.position.x, bounds.end.y)])
	add_child(fog)
	for prop in level.get_node("Props").get_children():
		if prop.is_in_group("world_torches"):
			torches.append(prop)
		elif prop is StaticBody2D:
			var shape := PackedVector2Array([Vector2(-4, -3), Vector2(4, -3), Vector2(4, 3), Vector2(-4, 3)])
			if prop.name == "ExitCoop":
				shape = PackedVector2Array([Vector2(-16, -12), Vector2(16, -12), Vector2(16, 6), Vector2(-16, 6)])
			_add_shadow(prop, shape)
	var fences := level.get_node_or_null("CourtyardFences") as TileMapLayer
	if fences != null:
		for cell in fences.get_used_cells():
			var center := fences.map_to_local(cell)
			var half := Vector2(2, 8) if fences.get_cell_atlas_coords(cell) == Vector2i(0, 1) else Vector2(8, 2)
			_add_shadow(fences, PackedVector2Array([center - half, center + Vector2(half.x, -half.y), center + half, center + Vector2(-half.x, half.y)]))
	set_active(false)


func configure_player(cat: CatPlayer) -> void:
	if darkness == null:
		return
	player = cat
	carried_torch = TORCH.instantiate() as Node2D
	carried_torch.name = "CarriedTorch"
	carried_torch.remove_from_group("world_torches")
	cat.add_child(carried_torch)
	carried_torch.position = Vector2(7, -4)
	carried_torch.get_node("Flame").scale = Vector2.ONE * 0.75
	# Radius ~154 pixels: patrols are visible before their 116-pixel detection range.
	carried_torch.get_node("Light").texture_scale = 1.2
	carried_torch.get_node("Light").color = Color(1.0, 0.88, 0.72)
	carried_torch.base_energy = 0.5
	carried_torch.get_node("Light").energy = 0.5
	carried_torch.set_active(active)
	_update_lantern()


func set_active(value: bool) -> void:
	active = value
	for torch in torches:
		torch.set_active(active)
	if is_instance_valid(carried_torch):
		carried_torch.set_active(active)


func _process(delta: float) -> void:
	if active:
		elapsed += delta
		water_material.set_shader_parameter("elapsed", elapsed)
		if fog_material != null:
			fog_material.set_shader_parameter("elapsed", elapsed)
	_update_lantern()


func _update_lantern() -> void:
	if not is_instance_valid(player):
		return
	carried_torch.position.x = -7.0 if player.facing == &"left" else 7.0
	carried_torch.z_index = -1 if player.facing == &"up" else 1
	fog_material.set_shader_parameter("lantern_position", player.global_position)


func _add_shadow(parent: Node2D, points: PackedVector2Array) -> void:
	var occluder := LightOccluder2D.new()
	var polygon := OccluderPolygon2D.new()
	polygon.polygon = points
	occluder.occluder = polygon
	parent.add_child(occluder)
	shadow_count += 1
