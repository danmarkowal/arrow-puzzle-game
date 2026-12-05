@tool
extends Node
class_name LevelData

# Persisted to disk and loaded into the maze controller
@export
var interactable_cell_data: Dictionary[Vector2i, BlockData]