extends Node
class_name LevelSaver

const TEMPLATE_LEVEL: PackedScene = preload("res://levels/template.tscn")

@export var build_manager: BuildManager
@export var save_stacks: Array[ItemStack]


func save_current_level(level_data:LevelData) -> void:
	var cell_data = level_data.level_cell_data
	# Need to save the level tilemap and the level data dict

	# Use the template to create a new level instance
	# Copy data into it appropriately

	var template_level:Level = TEMPLATE_LEVEL.instantiate()

	# Copy user layer data into template_level's LevelLayer
	var layer_to_save: TileMapLayer = build_manager.user_layer
	
	var template_level_layer: TileMapLayer = template_level.get_node("LevelLayer")
	var template_level_data: LevelData = template_level.get_node("LevelLayer/LevelData")

	# Copy tile data
	template_level_layer.tile_map_data = layer_to_save.tile_map_data

	# Copy level data
	template_level_data.level_cell_data = cell_data.duplicate(true)
	if save_stacks:
		template_level.item_stacks = save_stacks.duplicate(true)

	# Scene that the layer will be saved into
	var destination_scene = PackedScene.new()
	
	# Pack the user level into the file
	destination_scene.pack(template_level)
	
	# Persist to disk
	ResourceSaver.save(destination_scene, "res://saved/latest.tscn")
