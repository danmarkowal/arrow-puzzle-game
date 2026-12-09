class_name Cell

var position: Vector2i
var atlas_coords: Vector2i
var block_rotation: int
var block_data: BlockData = null


func _init(p_pos: Vector2i, p_atlas_coords: Vector2i, p_block_rotation: int, p_block_data:BlockData = null) -> void:
	position = p_pos
	atlas_coords = p_atlas_coords
	block_rotation = p_block_rotation
	if p_block_data:
		block_data = p_block_data
