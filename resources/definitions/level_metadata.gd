extends Resource
class_name LevelMetadata

@export var item_stacks: Array[ItemStack]
@export_multiline var notes: String
@export var is_tutorial: bool
@export var dev_only: bool = false
@export var control_hints: GUI.HINT_TYPES = GUI.HINT_TYPES.NONE

func _init(p_item_stacks: Array[ItemStack] = [], p_notes: String = "", p_is_tutorial: bool = false,
p_dev_only:bool = false, p_control_hints: GUI.HINT_TYPES = GUI.HINT_TYPES.NONE) -> void:
	item_stacks = p_item_stacks
	notes = p_notes
	is_tutorial = p_is_tutorial
	dev_only = p_dev_only
	control_hints = p_control_hints
