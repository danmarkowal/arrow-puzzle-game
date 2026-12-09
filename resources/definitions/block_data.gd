@tool
extends Resource
class_name BlockData

@export var cell_type_id: Vector2i
# blocks with the same cell type and interaction tag will interact
# eg two portals with interaction tag 1, 2, 3, ...
@export var interaction_tag: int = -1 # -1 represents no interaction_tag
@export var is_one_use: bool = false # For buttons, if we want them to be one-shots, they will be single use, then become disabled.
@export var disabled: bool

# Could be helpful
@export var placed_by_user: bool = false


func _init(cell_type_idx: Vector2i = Vector2i(-5, -5), tag:int = -1) -> void:
	cell_type_id = cell_type_idx
	interaction_tag = tag 
