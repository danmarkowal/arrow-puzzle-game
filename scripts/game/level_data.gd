extends Node
class_name LevelData

enum UPDATE {
	PLACE,
	REMOVE
}

# Persisted to disk and loaded into the maze controller
@export var level_cell_data: Dictionary[Vector2i, BlockData]

# In-game, the level can be modified by the user. 
# Then, when they hit the clear button, the level data should be reset to the initial.
# This gets setup by init_level_data so it can be restored at any point.
var initial_level_data: Dictionary[Vector2i, BlockData]

# Assigned in inspector
@export var level_annotations: LevelAnnotations

@onready var build_manager := $"../BuildManager"


func init_level_data(level:Level) -> void:
	# Load cell data from level
	var saved_level_data:LevelData = level.get_node("LevelLayer/LevelData")
	level_cell_data = saved_level_data.level_cell_data.duplicate(true)
	initial_level_data = saved_level_data.level_cell_data.duplicate(true)

	level_annotations.update_level_annotations(self)


func reset_level_data() -> void:
	level_cell_data = initial_level_data.duplicate(true)
	level_annotations.update_level_annotations(self)


# User tried to place a tag
func on_place_tag(cell:Vector2i, tag:int) -> void:
	if can_place_tag(cell) and place_tag(cell, tag):
		print("Placed interaction tag ", tag, " onto cell at ", cell)
		level_annotations.update_level_annotations(self)


# User tried to clear a tag
func on_clear_tag(cell:Vector2i) -> void:
	clear_tag(cell)
	level_annotations.update_level_annotations(self)


# Placing interaction tags - for the level creator right now
func can_place_tag(cell: Vector2i) -> bool:
	# Cell must have a block in it, i.e, cannot be blank.
	# Can be in user layer or disabled.

	# Cell is not used
	if not (build_manager.user_has_block_at(cell)):
		push_error("Error: Tried to place tag at ", cell, ", which is not in the user layer.")
		return false	

	return true


func place_tag(cell: Vector2i, tag:int) -> bool:
	# Set level data at that cell to the current interaction tag

	# If cell not in level data, add
	if cell not in level_cell_data:
		if build_manager.user_has_block_at(cell):
			var cell_type: Vector2i = build_manager.get_user_block_type_at(cell)
			var new_data := BlockData.new(cell_type, tag)
			level_cell_data[cell] = new_data
			return true
		else:
			push_error("Tried to place tag on a block not placed by the user.")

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


func clear_data_at(cell:Vector2i) -> void:
	level_cell_data.erase(cell)
	level_annotations.update_level_annotations(self)


func get_tag_at(cell:Vector2i) -> int:
	if cell not in level_cell_data:
		return -1
	else:
		return level_cell_data[cell].interaction_tag


func get_linked_block_type_at(cell: Vector2i) -> Vector2i:
	if cell not in level_cell_data:
		push_error("Linked cell not in level data")
		return Vector2.ZERO
	else:
		return level_cell_data[cell].links_to


func get_block_data_at(cell:Vector2i) -> BlockData:
	if cell not in level_cell_data:
		return null
	else:
		return level_cell_data[cell]


# When a placed block is removed, we need to know which stack data to update based on the tag at that cell.
# This method "reverse-engineers" the stack data
func get_stack_data_at(cell:Vector2i) -> ItemStackData:
	# Get interaction tag at that cell so we can update the right stack item
	var stack_data:ItemStackData = null
	if cell in level_cell_data and level_cell_data[cell].interaction_tag != -1:
		stack_data = ItemStackData.new(get_tag_at(cell))
	return stack_data


func process_block_place(cell:Vector2i, old_block_type:Vector2i, selected_stack:ItemStack) -> void:
	var selected_block_type = selected_stack.block.atlas_coords
	var selected_tag = selected_stack.get_interaction_tag()

	# If block type is unchanged, do nothing
	if (old_block_type == selected_block_type):
		return

	# If old cell was in the level data, remove it
	if (cell in level_cell_data):
		level_cell_data.erase(cell)

	# Add new to level data if it has a tag
	if selected_tag != -1:
		var new_data := BlockData.new(selected_block_type, selected_tag)
		level_cell_data[cell] = new_data

	level_annotations.update_level_annotations(self)


func process_block_remove(cell:Vector2i) -> void:
	level_cell_data.erase(cell)
	level_annotations.update_level_annotations(self)


func process_block_move(cell_info:Cell, new_pos:Vector2i) -> void:
	# Clear destination data
	level_cell_data.erase(new_pos)

	# Move original data to destination if there is any to write
	if cell_info.block_data:
		level_cell_data[new_pos] = cell_info.block_data

	level_annotations.update_level_annotations(self)


func is_one_use(cell:Vector2i) -> bool:
	if cell not in level_cell_data:
		push_error("Tried to look up data that is not in data")
	return level_cell_data[cell].is_one_use


# Given a cell type, searches level data to find all blocks in the level with that cell type
# Returns a list of cell positions that match
func find_blocks_of_type(cell_type:Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for key in level_cell_data.keys():
		if level_cell_data[key].cell_type_id == cell_type:
			result.append(key)
	return result


# Given a cell type and desired tag, searches level data to find all blocks in the level with that cell type and tag
# Returns a list of cell positions that match
func find_blocks_of_type_and_tag(cell_type:Vector2i, tag:int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for key in level_cell_data.keys():
		if (level_cell_data[key].cell_type_id == cell_type) and (level_cell_data[key].interaction_tag == tag):
			result.append(key)
	return result


# Given a desired tag, searches level data to find all blocks in the level with that tag
# Returns a list of cell positions that match
func find_blocks_of_tag(tag:int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for key in level_cell_data.keys():
		if (level_cell_data[key].interaction_tag == tag):
			result.append(key)
	return result


func disable_block_at(cell:Vector2i) -> void:
	if cell not in level_cell_data:
		var cell_type: Vector2i = build_manager.get_user_block_type_at(cell)
		var new_data := BlockData.new(cell_type, -1)
		level_cell_data[cell] = new_data

	level_cell_data[cell].disabled = true
	level_annotations.update_level_annotations(self)


func enable_block_at(cell: Vector2i) -> void:
	if cell not in level_cell_data or not is_disabled(cell):
		return

	level_cell_data[cell].disabled = false
	level_annotations.update_level_annotations(self)


func is_disabled(cell:Vector2i) -> bool:
	if cell not in level_cell_data:
		return false
	else:
		return level_cell_data[cell].disabled
