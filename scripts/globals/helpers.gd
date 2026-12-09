extends Node


func copy_cell(cell: Vector2i, from: TileMapLayer, to: TileMapLayer) -> void:
	to.set_cell(cell,
		from.get_cell_source_id(cell),
		from.get_cell_atlas_coords(cell),
		from.get_cell_alternative_tile(cell))
