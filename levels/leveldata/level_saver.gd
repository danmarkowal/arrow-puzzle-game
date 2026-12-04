extends Node
class_name LevelSaver

func save_current_level() -> void:
	var layer_to_save := $"../UserLayer" as TileMapLayer
	
	# Scene that the layer will be saved into
	var destination_scene = PackedScene.new()
	
	# Pack the user level into the file
	destination_scene.pack(layer_to_save)
	
	# Persist to disk
	ResourceSaver.save(destination_scene, "res://saved/latest.tscn")
