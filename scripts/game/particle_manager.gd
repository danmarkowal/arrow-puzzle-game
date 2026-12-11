extends Node2D
class_name ParticleManager


const PLACE_PARTICLES := preload("res://scenes/game/place_particles.tscn")
const MAZE_TILE_SET := preload("res://resources/maze_tile_set.tres")


func spawn_place_particles(cell: Vector2i, block_id: Vector2i) -> void:
	var source := MAZE_TILE_SET.get_source(0) as TileSetAtlasSource
	if source == null or not source.has_tile(block_id):
		return
	var data: TileData = source.get_tile_data(block_id, 0)
	var tile_color: Color = data.modulate.lerp(Color.BLACK, 0.25)
	
	var particles := PLACE_PARTICLES.instantiate()
	var cell_center := Vector2(cell) + Vector2(0.5, 0.5)
	particles.position = Vector2(MAZE_TILE_SET.tile_size) * cell_center
	particles.color = tile_color
	particles.emitting = true
	particles.finished.connect(func():
		remove_child(particles)
		particles.queue_free())
	add_child(particles)


func clear_particles() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
