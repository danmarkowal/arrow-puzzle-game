extends Node
class_name LevelSaver

const TEMPLATE_LEVEL: PackedScene = preload("res://levels/template.tscn")
const BUILD_AREA_TILESET: TileSet = preload("res://resources/build_area_tile_set.tres")

@export var build_manager: BuildManager

var editing_existing: bool
var save_metadata: LevelMetadata


func init(p_editing_existing: bool, p_metadata: LevelMetadata) -> void:
	editing_existing = p_editing_existing
	save_metadata = p_metadata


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
	
	# If editing an existing level, copy over its build area layer as well so it's preserved
	if editing_existing:
		var template_build_area: TileMapLayer = template_level.get_node("BuildAreaLayer")
		# Make sure its using the right tile set
		template_build_area.tile_set = BUILD_AREA_TILESET

		template_build_area.tile_map_data = build_manager.build_area_layer.tile_map_data

	# Copy level data
	template_level_data.level_cell_data = cell_data.duplicate(true)
	if editing_existing:
		template_level.metadata = save_metadata.duplicate(true)

	# Scene that the layer will be saved into
	var destination_scene = PackedScene.new()
	
	# Pack the user level into the file
	destination_scene.pack(template_level)
	
	template_level.free()
	# Persist to disk
	ResourceSaver.save(destination_scene, "res://saved/latest.tscn")
