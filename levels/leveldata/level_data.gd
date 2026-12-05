@tool
extends Node
class_name LevelData

const BLOCK_REGISTRY := preload("res://resources/block_registry.tres") as BlockRegistry

@export_tool_button("Scan level data") var scan_cells = scan_level_layer

# Per-cell data
@export
var interactable_cell_data: Dictionary[Vector2i, BlockData]

const linkable_blocks = [Constants.TELEPORTER, Constants.BUTTON] 

func scan_level_layer() -> void:
	# TODO: Verify non-safe function
	var layer := get_parent() as TileMapLayer
	if layer == null:
		push_error("LevelData must be a child of a TileMapLayer")
		return
		
	# We have to make a new dict and then replace for godot to realise the property changed
	var new_dict: Dictionary[Vector2i, BlockData] = {}
	
	for tile_coords in layer.get_used_cells():
		var atlas_coords := layer.get_cell_atlas_coords(tile_coords)
		# Skip non-interactable blocks - TODO: Make this a list
		if atlas_coords not in linkable_blocks:
			continue
		
		var existing_data:BlockData = interactable_cell_data.get(tile_coords)
		if (existing_data != null and atlas_coords == existing_data.cell_type_id):
			# Unchanged block
			new_dict[tile_coords] = existing_data
		else:
			# New/changed block
			var block = BlockData.new()
			block.cell_type_id = atlas_coords
			block.interaction_tag = -1
			new_dict[tile_coords] = block
			
	
	interactable_cell_data = new_dict
	
	# Refresh in inspector
	if Engine.is_editor_hint():
		notify_property_list_changed()
		EditorInterface.mark_scene_as_unsaved()
	
	# Print coordinates to the developer
	print_level_interactables(new_dict)

func print_level_interactables(level_data:Dictionary[Vector2i, BlockData]) -> void:
	var cell_type_coord_lists: Dictionary[Vector2i, Array] = {}
	for cell:Vector2i in level_data.keys():
		var cell_type = level_data[cell].cell_type_id
		if cell_type not in cell_type_coord_lists:
			cell_type_coord_lists[cell_type] = []
		cell_type_coord_lists[cell_type].append(cell)
	
	for cell_type:Vector2i in cell_type_coord_lists.keys():
		cell_type_coord_lists[cell_type].sort_custom(func (block1:Vector2i, block2:Vector2i): return block1.x < block2.x if (block1.y == block2.y) else block1.y < block2.y)
	
	for cell_type:Vector2i in cell_type_coord_lists.keys():
		var display_name := BLOCK_REGISTRY.get_block(cell_type).name
		print(display_name + "s", ": ", cell_type_coord_lists[cell_type])
	pass
