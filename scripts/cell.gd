class_name Cell

var position: Vector2i
var atlas_coords: Vector2i
var block_rotation: int

func _init(p_pos: Vector2i, p_atlas_coords: Vector2i, p_block_rotation: int) -> void:
	position = p_pos
	atlas_coords = p_atlas_coords
	block_rotation = p_block_rotation
