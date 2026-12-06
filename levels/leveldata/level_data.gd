extends Node
class_name LevelData

# Persisted to disk and loaded into the maze controller
@export
var level_cell_data: Dictionary[Vector2i, BlockData]

# When a child of maze controller, it is a sibling of level layer
@onready
var level_annotations: LevelAnnotations = $"../LevelLayer/LevelAnnotations"

func init_level_data(level:Level) -> void:
	# Load cell data from level
	var saved_level_data:LevelData = level.get_node("LevelLayer/LevelData")
	level_cell_data = saved_level_data.level_cell_data.duplicate(true)

	level_annotations.update_level_annotations(self)

# User tried to place a tag
func on_place_tag(cell:Vector2i, tag:int) -> void:
	if can_place_tag(cell) and place_tag(cell, tag):
		print("Painted interaction tag ", tag, " onto cell at ", cell)
		level_annotations.update_level_annotations(self)

# User tried to clear a tag
func on_clear_tag(cell:Vector2i) -> void:
	clear_tag(cell)
	level_annotations.update_level_annotations(self)

# Placing/painting interaction tags - for the level creator
func can_place_tag(cell: Vector2i) -> bool:
	# Cell must have a block in it, i.e, cannot be blank.
	# So must be in one of the layers.
	var layer: TileMapLayer
	for potential_layer: TileMapLayer in [$"../UserLayer", $"../ObstacleLayer"]: # Maybe need to add LevelLayer to this
		if cell in potential_layer.get_used_cells():
			layer = potential_layer

	# Cell is not used
	if not layer:
		print("No block at this cell, can't place tag")
		return false	

	return true

func place_tag(cell: Vector2i, tag:int) -> bool:
	# Set level data at that cell to the current interaction tag

	# If cell is already the right number, do nothing
	if level_cell_data[cell].interaction_tag == tag:
		return false

	level_cell_data[cell].interaction_tag = tag
	return true

func clear_tag(cell: Vector2i) -> void:
	if (cell not in level_cell_data) or (level_cell_data[cell].interaction_tag == -1):
		print("No tag to clear at ", cell)
		return
	
	var currTag: int = level_cell_data[cell].interaction_tag
	level_cell_data[cell].interaction_tag = -1
	print("Cleared tag ", currTag, " from", cell)

enum UPDATE {
	PLACE,
	REMOVE
}

func process_block_update(cell:Vector2i, update:UPDATE, old_block_type:Vector2i, new_block_type:Vector2i) -> void:
	match update:
		UPDATE.PLACE:
			# If block type is unchanged, do nothing
			if (old_block_type == new_block_type):
				return
				
			# If old cell was in the level data, remove it
			if (cell in level_cell_data):
				level_cell_data.erase(cell)
				
			# Add new to level data if linkable
			if new_block_type in Constants.LINKABLE_BLOCKS:
				level_cell_data[cell] = BlockData.new()
				level_cell_data[cell].cell_type_id = new_block_type
		UPDATE.REMOVE:
			level_cell_data.erase(cell)
	level_annotations.update_level_annotations(self)
