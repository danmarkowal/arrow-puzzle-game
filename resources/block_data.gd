@tool
extends Resource
class_name BlockData

@export var cell_type_id:Vector2i
# blocks with the same cell type and interaction tag will interact
# eg two portals with interaction tag 1, 2, 3, ...
@export var interaction_tag:int = -1 # -1 represents no interaction_tag 

# Different buttons might link to different things
# A portal will always link to a portal
@export var links_to: Vector2i 

# Could be helpful
@export var placed_by_user:bool = false

func _init(cell_type_idx: Vector2i = Vector2i(-5, -5), tag:int = -1) -> void:
	cell_type_id = cell_type_idx
	interaction_tag = tag 
